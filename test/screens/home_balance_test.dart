// Home on a computer keeps its two columns about level whatever the shop has
// (the owner, 2026-12-18): a new shop, a small one, a busy one, one that owes
// nothing and is out of nothing, and while it all loads. Where there is too
// little for two columns it takes the full width instead.
//
// Pictures of each: HOME_SHOTS=1 flutter test --update-goldens test/screens/home_balance_test.dart
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/widgets/balanced_columns.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/features/auth/app_lock.dart';
import 'package:store_management_app/features/home/home_lists.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/parties/party_directory.dart';

import 'fixtures.dart';
import 'harness.dart';

final _shots = Platform.environment['HOME_SHOTS'] != null;

/// What a shop has.
class _Shop {
  const _Shop({this.memos = 0, this.owing = 0, this.out = 0, this.low = 0, this.stepsDone = false});
  final int memos, owing, out, low;
  final bool stepsDone;

  List<Map<String, Object?>> get items => [
        for (var i = 0; i < out; i++) _item('o$i', 'শেষ পণ্য ${i + 1}', 0, 5),
        for (var i = 0; i < low; i++) _item('l$i', 'কম পণ্য ${i + 1}', 1, 5),
      ];

  static Map<String, Object?> _item(String id, String name, int stock, int alert) =>
      {'id': id, 'name': name, 'type': 'product', 'salePrice': 900, 'currentStock': stock, 'minStockAlert': alert, 'stockManagement': true};

  Map<String, Object Function(RequestOptions)> get answers => {
        ...routes(),
        '/sales': (_) => page([for (var i = 0; i < memos; i++) {...sales()[i % 8], 'id': 'm$i'}]),
        '/parties': (_) => page([
              for (var i = 0; i < owing; i++)
                {'id': 'p$i', 'name': 'কাস্টমার ${i + 1}', 'type': 'customer', 'contactInfo': {'phone': '0171122334${i % 10}'}, 'balance': 9000 - i * 100},
            ]),
        '/setup/progress': (_) => {'data': {for (final step in ['items', 'sale', 'staff', 'creditSale']) step: stepsDone}},
        '/reports/profit': (_) => _month,
      };
}

const _month = {
  'data': {
    'statement': {'sales': 53678, 'returns': 0, 'tax': 0, 'expenses': 120, 'loanRepaid': 0, 'grossProfit': 10975, 'netProfit': 10855},
  },
};

const _shops = {
  'new': _Shop(),
  'new_steps_done': _Shop(stepsDone: true),
  'first_memo': _Shop(memos: 1),
  'small': _Shop(memos: 3, owing: 1, low: 1),
  'healthy': _Shop(memos: 12, stepsDone: true),
  'many_out': _Shop(memos: 2, out: 12, stepsDone: true),
  'many_owe': _Shop(memos: 12, owing: 12, stepsDone: true),
  'usual': _Shop(memos: 12, owing: 7, out: 5, low: 2, stepsDone: true),
  'busy': _Shop(memos: 12, owing: 12, out: 12, low: 12),
};

/// How far down each column's last card ends, and how many columns there are.
({double left, double right, bool two}) _columns(WidgetTester tester) {
  final area = tester.getRect(find.byType(BalancedColumns));
  var left = area.top, right = area.top, two = false;
  for (final element in find.descendant(of: find.byType(BalancedColumns), matching: find.byType(BalancedCell)).evaluate()) {
    final rect = tester.getRect(find.byWidget((element.widget as BalancedCell).child).first);
    if (rect.height == 0) continue;
    if (rect.width > area.width * 0.9) {
      // Under both.
      if (rect.bottom > left) (left, right) = (rect.bottom, rect.bottom);
    } else if (rect.left < area.center.dx) {
      left = left > rect.bottom ? left : rect.bottom;
    } else {
      two = true;
      right = right > rect.bottom ? right : rect.bottom;
    }
  }
  return (left: left, right: right, two: two);
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await initializeDateFormatting();
  });
  tearDown(() => demoCatalogItems = const []);

  for (final MapEntry(key: name, value: shop) in _shops.entries) {
    testWidgets('$name: neither side ends in empty space', (tester) async {
      demoCatalogItems = shop.items;
      for (final width in [1200.0, 1440.0, 1920.0]) {
        await pumpRoutedApp(tester, routes: shop.answers, size: Size(width, 2400));
        await settleApp(tester);
        expect(tester.takeException(), isNull);
        final (:left, :right, :two) = _columns(tester);
        // Less than two rows of a list.
        expect((left - right).abs(), lessThan(two ? 120 : 1), reason: '$name at $width: left ends at $left, right at $right');
      }
    });

    testWidgets('$name, picture', skip: !_shots, (tester) async {
      demoCatalogItems = shop.items;
      await shootApp(
        tester,
        'home_balance_$name',
        location: '/home',
        overrides: [
          ...await baseOverrides(shop.answers, store: demoStore()),
          catalogProvider.overrideWith(FakeCatalog.new),
          appLockProvider.overrideWith(FakeUnlocked.new),
        ],
        locale: const Locale('bn'),
        size: const Size(1440, 1400),
      );
    });
  }

  // What the owner saw: the memos still on their way, the rest there.
  for (final (name, shop, extra) in [
    ('memos', const _Shop(owing: 7, out: 5, low: 2, stepsDone: true), [homeTodayProvider.overrideWith((ref) => Completer<Never>().future)]),
    (
      'memos and customers',
      const _Shop(out: 1, stepsDone: true),
      [homeTodayProvider.overrideWith((ref) => Completer<Never>().future), partyDirectoryProvider.overrideWith((ref, type) => Completer<Never>().future)],
    ),
  ]) {
    testWidgets('$name still loading: no empty side either', (tester) async {
      demoCatalogItems = shop.items;
      await pumpRoutedApp(tester, routes: shop.answers, size: const Size(1440, 2400), extra: extra);
      await settleApp(tester);
      final (:left, :right, two: _) = _columns(tester);
      expect((left - right).abs(), lessThan(120), reason: 'left ends at $left, right at $right');
    });
  }

  testWidgets('a row that does not fit is not there for the keyboard either', (tester) async {
    const shop = _Shop(memos: 12, owing: 12, stepsDone: true);
    demoCatalogItems = shop.items;
    await pumpRoutedApp(tester, routes: shop.answers, size: const Size(1440, 2400));
    await settleApp(tester);
    final all = find.descendant(of: find.byType(DuesHomeCard), matching: find.byType(AppListRow, skipOffstage: false), skipOffstage: false);
    final shown = find.descendant(of: find.byType(DuesHomeCard), matching: find.byType(AppListRow));
    expect(all.evaluate().length, homeListMost);
    expect(shown.evaluate().length, lessThan(homeListMost));
    bool reachable(Element row) => Focus.of(row).descendantsAreFocusable;
    final rows = all.evaluate().toList();
    expect(reachable(rows.first), isTrue);
    expect(reachable(rows.last), isFalse);
  });

  testWidgets('a list shows more only where a column has room for it', (tester) async {
    demoCatalogItems = const _Shop(out: 12).items;
    await pumpRoutedApp(tester, routes: const _Shop(memos: 2, out: 12, stepsDone: true).answers, size: const Size(1440, 2400));
    await settleApp(tester);
    final rows = find.descendant(of: find.byType(StockListsHomeCard), matching: find.byType(AppListRow));
    expect(rows.evaluate().length, inInclusiveRange(homeListRows, homeListMost));
  });

  testWidgets('a phone keeps to five of each', (tester) async {
    demoCatalogItems = const _Shop(out: 12).items;
    await pumpRoutedApp(tester, routes: const _Shop(memos: 12, owing: 12, out: 12).answers, size: const Size(412, 3600));
    await settleApp(tester);
    expect(find.descendant(of: find.byType(StockListsHomeCard), matching: find.byType(AppListRow)), findsNWidgets(homeListRows));
    expect(find.descendant(of: find.byType(DuesHomeCard), matching: find.byType(AppListRow)), findsNWidgets(homeListRows));
    expect(find.textContaining('INV-10'), findsNWidgets(homeListRows));
  });
}
