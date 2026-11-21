// Ordering the Items list: by name, when an item was added or last changed,
// price or stock. The choice is kept on the device, so the list opens the
// way the shop left it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/features/items/item_sort.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// An ObjectId minted at [seconds] past the epoch, as the server would.
String _oid(int seconds, [int serial = 1]) => '${seconds.toRadixString(16).padLeft(8, '0')}${serial.toRadixString(16).padLeft(16, '0')}';

Item _item(String id, String name, {num price = 100, num? stock, String? updatedAt, Map<String, Object?> extra = const {}}) => Item.fromJson({
      'id': id,
      'name': name,
      'type': 'product',
      'salePrice': price,
      'currentStock': stock ?? 0,
      'stockManagement': stock != null,
      'updatedAt': ?updatedAt,
      ...extra,
    });

List<String> _names(List<Item> items) => items.map((i) => i.name).toList();

Future<void> _pumpItems(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
  tester.view.physicalSize = const Size(412, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides(routes(), prefs: prefs);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: const ItemsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Top to bottom, the fixture names on screen.
List<String> _listed(WidgetTester tester) {
  final names = items().map((i) => i['name']! as String).where((n) => find.text(n).evaluate().isNotEmpty).toList();
  names.sort((a, b) => tester.getTopLeft(find.text(a).first).dy.compareTo(tester.getTopLeft(find.text(b).first).dy));
  return names;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

void main() {
  group('an item knows when it was added', () {
    test('from the ObjectId the server minted for it', () {
      final at = DateTime.utc(2026, 3, 14, 9, 30);
      final id = _oid(at.millisecondsSinceEpoch ~/ 1000);
      expect(objectIdTime(id)!.toUtc(), at);
      expect(Item.fromJson({'id': id, 'name': 'Bulb'}).createdAt!.toUtc(), at);
    });

    test('from the server, when the server says so', () {
      final item = Item.fromJson({'id': _oid(1000), 'name': 'Bulb', 'createdAt': '2026-01-02T03:04:05Z'});
      expect(item.createdAt!.toUtc(), DateTime.utc(2026, 1, 2, 3, 4, 5));
    });

    test('not at all, for an id that is no ObjectId', () {
      expect(objectIdTime('i1'), isNull);
      expect(objectIdTime('zz${'0' * 22}'), isNull);
      expect(Item.fromJson({'id': 'i1', 'name': 'Bulb'}).createdAt, isNull);
    });
  });

  group('sortItems', () {
    final bulb = _item(_oid(3000), 'bulb', price: 35, stock: 61, updatedAt: '2026-05-01T00:00:00Z');
    final fan = _item(_oid(1000), 'Fan', price: 3800, stock: 2, updatedAt: '2026-07-01T00:00:00Z');
    final charger = _item(_oid(2000), 'Charger', price: 950, stock: 0);
    final service = _item('svc-1', 'Repair', price: 500);
    final all = [bulb, fan, charger, service];

    test('by name, either way, ignoring case', () {
      expect(_names(sortItems(all, ItemSort.nameAsc)), ['bulb', 'Charger', 'Fan', 'Repair']);
      expect(_names(sortItems(all, ItemSort.nameDesc)), ['Repair', 'Fan', 'Charger', 'bulb']);
    });

    test('by when it was added; an item with no date goes last both ways', () {
      expect(_names(sortItems(all, ItemSort.newest)), ['bulb', 'Charger', 'Fan', 'Repair']);
      expect(_names(sortItems(all, ItemSort.oldest)), ['Fan', 'Charger', 'bulb', 'Repair']);
    });

    test('by last change; one never edited counts from when it was added', () {
      // Charger was never edited: added at 2000 s, long before either edit.
      expect(_names(sortItems(all, ItemSort.recentlyUpdated)), ['Fan', 'bulb', 'Charger', 'Repair']);
    });

    test('by price, either way', () {
      expect(_names(sortItems(all, ItemSort.priceLow)), ['bulb', 'Repair', 'Charger', 'Fan']);
      expect(_names(sortItems(all, ItemSort.priceHigh)), ['Fan', 'Charger', 'Repair', 'bulb']);
    });

    test('by stock; an item that keeps no count goes last both ways', () {
      expect(_names(sortItems(all, ItemSort.stockLow)), ['Charger', 'Fan', 'bulb', 'Repair']);
      expect(_names(sortItems(all, ItemSort.stockHigh)), ['bulb', 'Fan', 'Charger', 'Repair']);
    });

    test('a two-unit item compares by the unit it is bought in', () {
      // 1500 gm of rice is 1.5 kg: less than 2 fans, though 1500 > 2.
      final rice = _item(_oid(4000), 'Rice', stock: 1500, extra: {
        'unit': {'id': 'kg', 'shortName': 'kg'},
        'secondaryUnit': {'id': 'gm', 'shortName': 'gm'},
        'conversionRate': 1000,
      });
      expect(_names(sortItems([fan, rice], ItemSort.stockLow)), ['Rice', 'Fan']);
    });

    test('equal keys fall back to the name, so the order never shuffles', () {
      final a = _item(_oid(10, 1), 'Alpha', price: 50);
      final b = _item(_oid(10, 2), 'Beta', price: 50);
      expect(_names(sortItems([b, a], ItemSort.priceHigh)), ['Alpha', 'Beta']);
      expect(_names(sortItems([b, a], ItemSort.newest)), ['Alpha', 'Beta']);
    });
  });

  group('ItemSort', () {
    test('reads back what it stored, and anything unknown as the default', () {
      expect(ItemSort.parse('priceHigh'), ItemSort.priceHigh);
      expect(ItemSort.parse('somethingNewer'), ItemSort.nameAsc);
      expect(ItemSort.parse(null), ItemSort.nameAsc);
    });

    test('services are not offered a stock order, and fall back from one', () {
      expect(ItemSort.forType('service'), isNot(contains(ItemSort.stockLow)));
      expect(ItemSort.forType('product'), contains(ItemSort.stockLow));
      expect(ItemSort.stockHigh.effectiveFor('service'), ItemSort.nameAsc);
      expect(ItemSort.stockHigh.effectiveFor('product'), ItemSort.stockHigh);
    });
  });

  group('the Items tab', () {
    setUp(() => demoCatalogItems = items());
    tearDown(() => demoCatalogItems = const []);

    testWidgets('lists by name until another order is picked, then keeps it', (tester) async {
      await _pumpItems(tester);
      expect(_listed(tester).first, 'Anker 33W Charger');
      expect(find.text('Sort by'), findsOneWidget);

      await _tap(tester, find.text('Sort by'));
      await _tap(tester, find.text('Price: high to low'));

      expect(_listed(tester), [
        'Samsung Galaxy A35',
        'Redmi Note 13 (8/256)',
        'JBL Tune 510BT',
        'Xiaomi Smart Band 8',
        'Baseus 20000mAh Power Bank',
        'Anker 33W Charger',
        'Type-C to Lightning cable',
      ]);
      // The pill names the order in force.
      expect(find.text('Price: high to low'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ItemSort.prefKey), 'priceHigh');
    });

    testWidgets('opens in the order picked last time', (tester) async {
      await _pumpItems(tester, prefs: {ItemSort.prefKey: 'stockHigh'});

      expect(find.text('Stock: high to low'), findsOneWidget);
      // 120 cables, 31 power banks, 22 headphones… the Anker is out.
      expect(_listed(tester).take(3), ['Type-C to Lightning cable', 'Baseus 20000mAh Power Bank', 'JBL Tune 510BT']);
      expect(_listed(tester).last, 'Anker 33W Charger');
    });

    testWidgets('services offer no stock order', (tester) async {
      await _pumpItems(tester, prefs: {ItemSort.prefKey: 'stockLow'});
      await _tap(tester, find.text('Services'));

      // The stock order does not apply here, so the tab reads as unsorted…
      expect(find.text('Sort by'), findsOneWidget);
      await _tap(tester, find.text('Sort by'));
      expect(find.text('Stock: low to high'), findsNothing);
      expect(find.text('Price: low to high'), findsOneWidget);
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();

      // …and the products tab still has it.
      await _tap(tester, find.text('Products'));
      expect(find.text('Stock: low to high'), findsOneWidget);
    });
  });
}
