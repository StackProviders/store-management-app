import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'barcode.dart';
import 'models/models.dart';
import 'network/api_exception.dart';
import 'providers.dart';
import 'utils/json.dart';

/// On-device copy of the store's catalog (items, categories, units) for
/// instant search, barcode lookup and the price checker — even offline.
/// Delta-synced from `GET /catalog/sync`; see ARCHITECTURE.md §7.
class CatalogState {
  const CatalogState({
    this.items = const [],
    this.categories = const [],
    this.units = const [],
    this.loaded = false,
    this.syncing = false,
    this.lastSyncedAt,
    this.error,
  });

  final List<Item> items;
  final List<Category> categories;
  final List<Unit> units;
  final bool loaded;
  final bool syncing;
  final DateTime? lastSyncedAt;
  final String? error;

  CatalogState copyWith({
    List<Item>? items,
    List<Category>? categories,
    List<Unit>? units,
    bool? loaded,
    bool? syncing,
    DateTime? lastSyncedAt,
    String? error,
  }) =>
      CatalogState(
        items: items ?? this.items,
        categories: categories ?? this.categories,
        units: units ?? this.units,
        loaded: loaded ?? this.loaded,
        syncing: syncing ?? this.syncing,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        error: error,
      );

  Item? byId(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Exact (case-insensitive) item code match — what a barcode scan resolves to.
  /// A UPC-A code also matches its EAN-13 spelling (leading `0`) and back,
  /// because scanners and manual entry disagree on which one they produce.
  Item? byCode(String code) {
    final needles = barcodeKeys(code);
    if (needles.isEmpty) return null;
    for (final item in items) {
      final itemCode = item.itemCode;
      if (itemCode != null && barcodeKeys(itemCode).any(needles.contains)) return item;
    }
    return null;
  }

  String categoryName(String id) {
    for (final category in categories) {
      if (category.id == id) return category.name;
    }
    return '';
  }

  /// Token search: every word must appear in name or code. Ranked so exact
  /// code hits and name prefixes come first.
  List<Item> search(String query, {String? type, bool activeOnly = false, int limit = 60}) {
    final tokens = query.trim().toLowerCase().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final results = <(Item, int)>[];
    for (final item in items) {
      if (type != null && item.type != type) continue;
      if (activeOnly && item.status != 'active') continue;
      if (tokens.isEmpty) {
        results.add((item, 0));
        continue;
      }
      final haystack = item.searchText;
      if (!tokens.every(haystack.contains)) continue;
      var score = 1;
      final code = (item.itemCode ?? '').toLowerCase();
      if (code == tokens.join(' ')) score += 100;
      if (item.name.toLowerCase().startsWith(tokens.first)) score += 10;
      results.add((item, score));
    }
    results.sort((a, b) {
      final byScore = b.$2.compareTo(a.$2);
      return byScore != 0 ? byScore : a.$1.name.toLowerCase().compareTo(b.$1.name.toLowerCase());
    });
    return results.take(limit).map((r) => r.$1).toList();
  }
}

class CatalogController extends Notifier<CatalogState> {
  String? _storeId;
  String? _serverTime;
  Future<void>? _syncing;

  @override
  CatalogState build() {
    final storeId = ref.watch(activeStoreIdProvider);
    _storeId = storeId;
    _serverTime = null;
    _syncing = null;
    if (storeId != null) {
      Future<void>(() => _loadThenSync(storeId));
    }
    return const CatalogState();
  }

  Future<File> _file(String storeId) async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}catalog_$storeId.json');
  }

  Future<void> _loadThenSync(String storeId) async {
    try {
      final file = await _file(storeId);
      if (await file.exists()) {
        final json = jsonDecode(await file.readAsString()) as Json;
        if (_storeId != storeId || !ref.mounted) return;
        _serverTime = json.strOrNull('serverTime');
        state = state.copyWith(
          items: json.objList('items').map(Item.fromJson).toList(),
          categories: json.objList('categories').map(Category.fromJson).toList(),
          units: json.objList('units').map(Unit.fromJson).toList(),
          loaded: true,
          lastSyncedAt: DateTime.tryParse(json.str('savedAt')),
        );
      }
    } catch (_) {
      // Corrupt cache: a full sync replaces it.
      _serverTime = null;
    }
    await sync();
  }

  /// Delta sync; safe to call often (concurrent calls share one request).
  Future<void> sync({bool full = false}) {
    if (full) _serverTime = null;
    return _syncing ??= _doSync().whenComplete(() => _syncing = null);
  }

  Future<void> _doSync() async {
    final storeId = _storeId;
    if (storeId == null) return;
    state = state.copyWith(syncing: true, error: null);
    try {
      final data = await ref.read(apiClientProvider).getJson(
        '/catalog/sync',
        query: {if (_serverTime != null) 'since': _serverTime},
      );
      if (_storeId != storeId || !ref.mounted) return;

      final changed = data.objList('items').map(Item.fromJson).toList();
      final liveIds = data.strList('ids').toSet();
      final full = data.boolean('full');
      final byId = <String, Item>{
        if (!full)
          for (final item in state.items) item.id: item,
      };
      for (final item in changed) {
        byId[item.id] = item;
      }
      byId.removeWhere((id, _) => !liveIds.contains(id));
      final items = byId.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      _serverTime = data.str('serverTime');
      final categories = data.objList('categories').map(Category.fromJson).toList();
      final units = data.objList('units').map(Unit.fromJson).toList();
      state = state.copyWith(
        items: items,
        categories: categories,
        units: units,
        loaded: true,
        syncing: false,
        lastSyncedAt: DateTime.now(),
      );
      await _persist(storeId);
    } catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(syncing: false, loaded: true, error: ApiException.from(error).message);
    }
  }

  Future<void> _persist(String storeId) async {
    try {
      final file = await _file(storeId);
      await file.writeAsString(jsonEncode({
        'serverTime': _serverTime,
        'savedAt': DateTime.now().toIso8601String(),
        'items': state.items.map((i) => i.toCacheJson()).toList(),
        'categories': state.categories.map((c) => c.toJson()).toList(),
        'units': state.units.map((u) => u.toJson()).toList(),
      }));
    } catch (_) {}
  }
}

final catalogProvider = NotifierProvider<CatalogController, CatalogState>(CatalogController.new);
