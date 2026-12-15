import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../utils/json.dart';
import '../utils/memo_number.dart';

/// Memo numbers this phone keeps in hand (plan step 4খ).
///
/// While online the phone takes the next run of its member's book from the
/// server (`POST /sales/memo-numbers`, 20 at a time), and every memo it makes,
/// online or offline, takes the next one. A memo made without the internet
/// therefore has its number at the counter, and two phones of the same member
/// never hand out the same one. Kept per member and shop
/// (`memonums.<userId>.<storeId>`).
class MemoNumbers {
  MemoNumbers(this._ref);

  final Ref _ref;
  Future<void>? _topping;

  /// Fewer left than this, and the phone asks for more while it can.
  static const lowMark = 5;
  static const batch = 20;

  String? get _key {
    final userId = _ref.read(sessionProvider).user?.id;
    final storeId = _ref.read(activeStoreIdProvider);
    if (userId == null || storeId == null) return null;
    return 'memonums.$userId.$storeId';
  }

  List<String> _read(String key) {
    try {
      final raw = _ref.read(preferencesProvider).getString(key);
      if (raw == null) return [];
      // Numbers taken before NEXT_TASKS ১৫ (ক-১২৫) go out in today's style
      // (INV-A-125): the same book and serial, so still this phone's alone.
      return [for (final number in jsonDecode(raw) as List) modernMemoNumber('$number')];
    } catch (_) {
      return [];
    }
  }

  void _save(String key, List<String> numbers) {
    final prefs = _ref.read(preferencesProvider);
    unawaited(numbers.isEmpty ? prefs.remove(key) : prefs.setString(key, jsonEncode(numbers)));
  }

  int get left {
    final key = _key;
    return key == null ? 0 : _read(key).length;
  }

  /// The next number for a new memo, or null when the phone has none (the
  /// server then gives one when the memo arrives).
  String? take() {
    final key = _key;
    if (key == null) return null;
    final numbers = _read(key);
    if (numbers.isEmpty) return null;
    final next = numbers.removeAt(0);
    _save(key, numbers);
    if (numbers.length < lowMark) unawaited(topUp());
    return next;
  }

  /// A number taken for a memo that was never made: it is the next one again.
  void giveBack(String number) {
    final key = _key;
    if (key == null || number.isEmpty) return;
    final numbers = _read(key);
    final back = modernMemoNumber(number);
    if (numbers.contains(back)) return;
    _save(key, [back, ...numbers]);
  }

  /// Asks for the next run when few are left. Quiet: offline, or a member who
  /// may not sell, simply keeps what it has.
  Future<void> topUp() => _topping ??= _topUp().whenComplete(() => _topping = null);

  Future<void> _topUp() async {
    final key = _key;
    if (key == null || _read(key).length >= lowMark) return;
    if (!(_ref.read(storeProvider)?.can('sales', 'create') ?? false)) return;
    try {
      final created = await _ref.read(apiClientProvider).create('/sales/memo-numbers', const {'count': batch});
      if (created is! Map) return;
      final fresh = Json.from(created).strList('numbers');
      // The store may have switched while the request was out.
      if (_key != key || fresh.isEmpty) return;
      _save(key, [..._read(key), ...fresh]);
    } catch (_) {}
  }
}

final memoNumbersProvider = Provider<MemoNumbers>(MemoNumbers.new);
