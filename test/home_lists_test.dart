// NEXT_TASKS ৫৬: Home lists who owes the shop, what ran out and what runs
// low; on a phone under the latest memos, on a computer shared between the two
// columns, so neither ends in empty space. Driven through the app's real
// router, so "See all" must land on the filtered list it promises.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/features/home/home_lists.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// The fixture catalog plus a product that ran out without an alert set,
/// changed long ago, and one with nothing left that is no longer sold.
List<Map<String, Object?>> _catalog() => [
      ...items(),
      {'id': 'i8', 'name': 'Old 10W charger', 'type': 'product', 'status': 'inactive', 'salePrice': 300, 'currentStock': 0, 'minStockAlert': 5, 'stockManagement': true},
      {'id': 'i9', 'name': 'Nokia 105', 'type': 'product', 'salePrice': 1900, 'currentStock': 0, 'minStockAlert': 0, 'stockManagement': true, 'updatedAt': '2026-01-01T00:00:00Z'},
      {'id': 'i10', 'name': 'Walton fan 16"', 'type': 'product', 'salePrice': 4200, 'currentStock': 1, 'minStockAlert': 3, 'stockManagement': true},
    ];

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder.first);
  await settleApp(tester);
}

/// The texts [within] shows, top to bottom, among [names].
List<String> _inOrder(WidgetTester tester, Finder within, List<String> names) {
  final found = [
    for (final name in names)
      if (find.descendant(of: within, matching: find.text(name)).evaluate().isNotEmpty) (name, tester.getTopLeft(find.descendant(of: within, matching: find.text(name)).first).dy),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (name, _) in found) name];
}

void main() {
  setUp(() => demoCatalogItems = _catalog());
  tearDown(() => demoCatalogItems = const []);

  group('on a phone', () {
    testWidgets('lists the customers who owe, the most first, under the latest memos', (tester) async {
      await pumpRoutedApp(tester, routes: routes(), size: const Size(412, 2600));

      final card = find.byType(DuesHomeCard);
      expect(find.text('Who owes you'), findsOneWidget);
      expect(find.text('Customers who owe: 3'), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('৳46,700')), findsOneWidget);
      // Karim owes nothing; suppliers are not customers.
      expect(_inOrder(tester, card, ['Dhaka Gadget House', 'Sumon Ahmed', 'Nusrat Jahan', 'Karim Traders', 'Smart Tech Distribution']), [
        'Dhaka Gadget House',
        'Sumon Ahmed',
        'Nusrat Jahan',
      ]);
      expect(tester.getTopLeft(card).dy, greaterThan(tester.getTopLeft(find.text('Latest memos')).dy));
    });

    testWidgets('"See all" opens Customers on those who owe; a row opens the customer', (tester) async {
      final router = await pumpRoutedApp(tester, routes: routes(), size: const Size(412, 2600));
      await _tap(tester, find.descendant(of: find.byType(DuesHomeCard), matching: find.text('See all')));

      expect(find.byType(PartiesScreen), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is FilterPill && w.active && w.label.startsWith('To collect'), skipOffstage: false), findsOneWidget);
      expect(find.text('Karim Traders'), findsNothing);
      expect(find.text('Nusrat Jahan'), findsWidgets);

      router.go('/home');
      await settleApp(tester);
      await _tap(tester, find.descendant(of: find.byType(DuesHomeCard), matching: find.text('Dhaka Gadget House')));
      expect(find.byType(PartyDetailScreen), findsOneWidget);
    });

    testWidgets('lists what ran out and what runs low, each in its own order', (tester) async {
      await pumpRoutedApp(tester, routes: routes(), size: const Size(412, 2600));

      final lists = find.byType(StockListsHomeCard);
      expect(find.text('Out of stock · 2'), findsOneWidget);
      expect(find.text('Low stock · 2'), findsOneWidget);
      // Watched (alert set) before not; low by how far under its alert.
      expect(_inOrder(tester, lists, ['Out of stock · 2', 'Anker 33W Charger', 'Nokia 105', 'Low stock · 2', 'Walton fan 16"', 'Redmi Note 13 (8/256)', 'Old 10W charger']), [
        'Out of stock · 2',
        'Anker 33W Charger',
        'Nokia 105',
        'Low stock · 2',
        'Walton fan 16"',
        'Redmi Note 13 (8/256)',
      ]);
      // The shortcuts near the top stay on a phone.
      expect(find.text('2 out of stock'), findsOneWidget);

      await _tap(tester, find.descendant(of: lists, matching: find.text('Walton fan 16"')));
      expect(find.byType(ItemDetailScreen), findsOneWidget);
    });
  });

  testWidgets('on a computer the two columns share the lists, without the shortcuts', (tester) async {
    await pumpRoutedApp(tester, routes: routes(), size: const Size(1400, 2600));

    final dues = find.byType(DuesHomeCard);
    expect(find.text('Who owes you'), findsOneWidget);
    expect(find.text('2 out of stock'), findsNothing);
    final memos = tester.getTopLeft(find.text('Latest memos'));
    // Out of stock under the memos, on the left …
    final out = tester.getTopLeft(find.text('Out of stock · 2'));
    expect(out.dx, memos.dx);
    expect(out.dy, greaterThan(memos.dy));
    // … who owes and, under it, what runs low on the right.
    expect(tester.getTopLeft(dues).dx, greaterThan(tester.getTopRight(find.text('Latest memos')).dx));
    final low = tester.getTopLeft(find.text('Low stock · 2'));
    expect(low.dx, greaterThan(tester.getTopRight(find.text('Out of stock · 2')).dx));
    expect(low.dy, greaterThan(tester.getBottomLeft(dues).dy));
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
