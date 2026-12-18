import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'barcode.dart';
import 'models/models.dart';
import 'network/api_exception.dart';
import 'providers.dart';
import 'utils/json.dart';
import 'utils/search_text.dart';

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

  /// Some item, or a size of one, has a code, so a barcode scan has something to find.
  bool get hasItemCodes =>
      items.any((item) => (item.itemCode ?? '').trim().isNotEmpty || item.variants.any((variant) => (variant.code ?? '').isNotEmpty));

  /// Exact (case-insensitive) item code match — what a barcode scan resolves to.
  /// A UPC-A code also matches its EAN-13 spelling (leading `0`) and back,
  /// because scanners and manual entry disagree on which one they produce.
  Item? byCode(String code) => matchCode(code)?.$1;

  /// [byCode], with the size or colour when the code is its own barcode
  /// (NEXT_TASKS ৫৮): that one is known without asking.
  (Item, ItemVariant?)? matchCode(String code) {
    final needles = barcodeKeys(code);
    if (needles.isEmpty) return null;
    for (final item in items) {
      final itemCode = item.itemCode;
      if (itemCode != null && barcodeKeys(itemCode).any(needles.contains)) return (item, null);
    }
    for (final item in items) {
      for (final variant in item.variants) {
        if (variant.code case final own? when barcodeKeys(own).any(needles.contains)) return (item, variant.isSellable ? variant : null);
      }
    }
    return null;
  }

  String categoryName(String id) {
    for (final category in categories) {
      if (category.id == id) return category.name;
    }
    return '';
  }

  /// Search by name or code that forgives how people type at a counter.
  /// Every word of [query] has to match the item: as written, as the same
  /// sound in the other script ("ফ্যান" finds "Fan", "samsung" finds
  /// "স্যামসাং"), within a typo ("chargr"), or inside a word.
  ///
  /// Items whose words share only their consonants with the query ("tep"
  /// and "Type") are a last resort, listed only when nothing closer is
  /// found. [closeOnly] leaves out those and the inside-a-word matches too,
  /// for suggesting the item someone means rather than everything it
  /// could be.
  List<Item> search(String query, {String? type, bool activeOnly = false, int limit = 60, bool closeOnly = false}) {
    final search = _SearchQuery(query);
    final results = <(Item, _Match)>[];
    for (final item in items) {
      if (type != null && item.type != type) continue;
      if (activeOnly && item.status != 'active') continue;
      final match = search.isEmpty ? const _Match(0, _Strength.exact) : search.match(item);
      if (match == null || (closeOnly && match.weakest < _Strength.close)) continue;
      results.add((item, match));
    }
    if (results.any((r) => r.$2.weakest > _Strength.consonants)) {
      results.removeWhere((r) => r.$2.weakest <= _Strength.consonants);
    }
    results.sort((a, b) {
      final byScore = b.$2.score.compareTo(a.$2.score);
      return byScore != 0 ? byScore : a.$1.name.toLowerCase().compareTo(b.$1.name.toLowerCase());
    });
    return results.take(limit).map((r) => r.$1).toList();
  }
}

/// How closely one query word matches an item, strongest first.
abstract final class _Strength {
  static const exact = 100; // the same word
  static const prefix = 80; // the start of a word
  static const sameSound = 75; // the same word in the other script
  static const soundPrefix = 70; // the start of that word
  static const nearSound = 60; // a vowel or so apart in the other script
  static const nearSoundPrefix = 52; // the same, on the start of a longer word
  static const typo = 50; // an edit or two from the start of a word
  static const inside = 40; // inside a word: "phone" in "Headphone"
  static const consonants = 20; // the same consonants, vowels apart

  /// The weakest match a suggestion may rest on.
  static const close = typo;
}

class _Match {
  const _Match(this.score, this.weakest);
  final int score;

  /// The strength of the query word that matched least well.
  final int weakest;
}

/// What search compares an item by, worked out once per item: the catalog
/// is searched on every keystroke, its items only change on a sync.
class _ItemKeys {
  _ItemKeys._(Item item)
      : name = normalizeSearch(item.name),
        code = normalizeSearch(item.itemCode ?? '') {
    final nameWords = searchWords(name);
    nameWordCount = nameWords.length;
    words = [...nameWords, ...searchWords(code), ...searchWords(normalizeSearch(item.genericName ?? ''))];
    spellings = words.map(romanize).toList();
    skeletons = spellings.map(skeletonOf).toList();
    banglaSpellings = [
      for (var k = 0; k < words.length; k++)
        if (words[k].runes.any((c) => c >= 0x0980 && c <= 0x09FF)) spellings[k],
    ];
    // Capitals in the name as typed: "LED" also reads as এলইডি.
    acronyms = [
      for (final word in searchWords(item.name))
        if (word == word.toUpperCase()) ?acronymSpelling(word),
    ];
    nameSpelling = spellings.take(nameWordCount).join(' ');
    nameConsonants = skeletons.take(nameWordCount).join();
    // The name run together from each word on, for "powerbank" and "typec".
    runTogether = [for (var k = 0; k < nameWordCount; k++) nameWords.skip(k).join()];
  }

  factory _ItemKeys.of(Item item) => _cache[item] ??= _ItemKeys._(item);
  static final _cache = Expando<_ItemKeys>('search keys');

  final String name;
  final String code;
  late final int nameWordCount;
  late final List<String> words;
  late final List<String> spellings;
  late final List<String> skeletons;
  late final List<String> banglaSpellings;
  late final List<String> acronyms;
  late final String nameSpelling;
  late final String nameConsonants;
  late final List<String> runTogether;
}

class _SearchQuery {
  _SearchQuery(String text) : normalized = normalizeSearch(text).trim() {
    words = searchWords(normalized);
    compact = compactSearch(normalized);
    spellings = words.map(romanize).toList();
    skeletons = spellings.map(skeletonOf).toList();
    // "led" typed in English may mean an item written এলইডি (and only that:
    // "tep" spelled out as letters is not "TP" spelled out).
    acronyms = [for (final word in words) word.runes.length <= 4 ? acronymSpelling(word) : null];
    consonants = skeletons.join();
  }

  final String normalized;
  late final List<String> words;
  late final String compact;
  late final List<String> spellings;
  late final List<String> skeletons;
  late final List<String?> acronyms;
  late final String consonants;

  bool get isEmpty => words.isEmpty;

  /// Null when [item] does not match.
  _Match? match(Item item) {
    final keys = _ItemKeys.of(item);
    var strengths = [for (var i = 0; i < words.length; i++) _strength(i, keys)];
    // A phrase whose consonants run on in the name ("পাওয়ার ব্যাংক" for
    // "Power Bank") is close even where one word alone is not.
    if (words.length > 1 && consonants.length >= 5 && keys.nameConsonants.contains(consonants)) {
      strengths = [for (final s in strengths) s > _Strength.nearSound ? s : _Strength.nearSound];
    }
    // Typed without its spaces or dashes, from the start of a word: "typec"
    // is Type-C, nearer than the one-letter typo that makes it Type-B.
    final weakest = strengths.reduce((a, b) => a < b ? a : b);
    if (weakest < _Strength.prefix && compact.runes.length >= 4 && keys.runTogether.any((rest) => rest.startsWith(compact))) {
      strengths = [_Strength.prefix];
    } else if (weakest == 0) {
      return null;
    }

    var score = strengths.fold(0, (sum, s) => sum + s);
    if (keys.code.isNotEmpty && keys.code == normalized) score += 300;
    if (keys.name == normalized) {
      score += 200;
    } else if (keys.name.startsWith(normalized)) {
      score += 60;
    } else if (keys.nameSpelling == spellings.join(' ')) {
      // The same name in the other script.
      score += 100;
    }
    // Of two names that match as well, the one with fewer other words is nearer.
    score -= 2 * (keys.nameWordCount - words.length).clamp(0, 50);
    return _Match(score, strengths.reduce((a, b) => a < b ? a : b));
  }

  int _strength(int i, _ItemKeys keys) {
    final word = words[i];
    var best = 0;
    for (final other in keys.words) {
      if (other == word) return _Strength.exact;
      if (other.startsWith(word)) best = _Strength.prefix;
    }
    if (best > 0) return best;

    // The same sound in the other script. A lone letter ("ফ") is not enough.
    final spelling = spellings[i];
    if (spelling.runes.length >= 2) {
      final acronym = acronyms[i];
      if (acronym != null && keys.banglaSpellings.any((other) => other.startsWith(acronym))) return _Strength.sameSound;
      final skeleton = skeletons[i];
      final allowed = _soundEdits(spelling);
      for (final other in [...keys.spellings, ...keys.acronyms]) {
        if (other == spelling) return _Strength.sameSound;
        if (other.startsWith(spelling)) {
          best = _Strength.soundPrefix;
          continue;
        }
        if (allowed == 0 || best >= _Strength.nearSound) continue;
        // Near means the vowels differ and the consonants agree: "মাউস"
        // is "mouse", not "MARCEL" or the start of "music".
        final otherSkeleton = skeletonOf(other);
        if (otherSkeleton == skeleton && editDistance(spelling, other, allowed) <= allowed) {
          best = _Strength.nearSound;
        } else if (spelling.runes.length >= 5 && otherSkeleton.startsWith(skeleton) && prefixDistance(spelling, other, allowed) <= allowed) {
          best = _Strength.nearSoundPrefix;
        }
      }
      if (best > 0) return best;
    }

    // A typo, past the first letter ("glass" is not "classic"). Not for
    // numbers, where one digit off is another model.
    final length = word.runes.length;
    if (length >= 4 && !word.contains(_digit)) {
      final allowed = length >= 8 ? 2 : 1;
      final first = word.runes.first;
      if (keys.words.any((other) => other.runes.first == first && prefixDistance(word, other, allowed) <= allowed)) return _Strength.typo;
    }

    if (length >= 2 && (keys.name.contains(word) || keys.code.contains(word))) return _Strength.inside;

    final skeleton = skeletons[i];
    if (skeleton.length >= 2 && keys.skeletons.any((other) => other.startsWith(skeleton))) return _Strength.consonants;
    return 0;
  }

  /// Vowels a spelling may be off by: none in a short word, where one
  /// vowel is the difference between "fan" and "phone"; two in a long one
  /// (রাউটার is "rautar", router "router").
  static int _soundEdits(String spelling) {
    final length = spelling.runes.length;
    return length <= 3 ? 0 : (length <= 5 ? 1 : 2);
  }

  static final _digit = RegExp('[0-9]');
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

  /// Where the catalog is kept between launches. Null in the browser, which
  /// has no app folder: there it lives in memory for the visit, and the next
  /// visit downloads it again.
  Future<File?> _file(String storeId) async {
    if (kIsWeb) return null;
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}catalog_$storeId.json');
  }

  Future<void> _loadThenSync(String storeId) async {
    try {
      final file = await _file(storeId);
      if (file != null && await file.exists()) {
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
  /// A memo kept on the phone (plan step 4খ) took these off the shelf, in
  /// each item's stock unit. The counts on this phone follow at once, until
  /// the memo reaches the server and the next sync brings the shop's own
  /// numbers. Not saved: the server's count is the one that lasts.
  void takeOffline(Map<String, double> taken) {
    if (taken.isEmpty) return;
    state = state.copyWith(items: [
      for (final item in state.items)
        if (taken[item.id] case final quantity? when item.tracksStock && !item.countsByOption)
          Item.fromJson({...item.toCacheJson(), 'currentStock': item.currentStock - quantity})
        else
          item,
    ]);
  }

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
      if (file == null) return;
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
