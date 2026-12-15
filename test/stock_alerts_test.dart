// Stock alerts and the lists they open.
//
// A low-stock notification used to open the Items list unfiltered, and the
// home page's "See all" did the same, so the shop was shown every product it
// has instead of the ones running short. These tests drive the app's real
// router and shell, so a route that stops resolving, a filter that stops
// being applied, or a page that loses its way back home fails here.
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/network/http_cache.dart';
import 'package:store_management_app/core/notifications/deep_links.dart';
import 'package:store_management_app/core/notifications/notification_service.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/features/notifications/notification_detail_screen.dart';
import 'package:store_management_app/features/purchases/purchase_payment_sheet.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// An item id the way the server mints them, which the deep links require.
const _hexId = '64b00000000000000000c001';

/// The fixture catalog, plus what the filters must leave out: an inactive
/// item with nothing left (discontinued, not to be restocked), a service,
/// and one low item with a real ObjectId for the single-item notification.
List<Map<String, Object?>> _catalog() => [
      ...items(),
      {'id': 'i8', 'name': 'Old 10W charger', 'type': 'product', 'status': 'inactive', 'salePrice': 300, 'currentStock': 0, 'minStockAlert': 5, 'stockManagement': true},
      {'id': 'sv1', 'name': 'Screen repair', 'type': 'service', 'salePrice': 1200},
      {
        'id': _hexId,
        'name': 'Walton fan 16"',
        'type': 'product',
        'salePrice': 4200,
        'currentStock': 1,
        'minStockAlert': 3,
        'stockManagement': true,
        'unit': {'id': 'u1', 'name': 'Pieces', 'shortName': 'pcs'},
      },
    ];

/// What the bell lists, in the shape the production server writes today
/// (`sendOrgNotification`: a sentence of names and the bare products link).
Map<String, Object Function(RequestOptions)> _notifications() => {
      '/notifications': (_) => {
        'data': {
          'metadata': {'total': 2, 'limit': 50, 'offset': 0, 'hasMore': false},
          'data': [
            {
              'id': 'n1',
              'title': '🔴 Low Stock Alert',
              'message': 'The following items are low on stock: Redmi Note 13 (8/256) (2 left, min: 5), Anker 33W Charger (0 left, min: 5)',
              'type': 'warning',
              'isRead': false,
              'link': '/items/products',
              'createdAt': DateTime.now().toIso8601String(),
            },
            {
              'id': 'n2',
              'title': '🔴 Low Stock Alert',
              'message': 'The following items are low on stock: Walton fan 16" (1 left, min: 3)',
              'type': 'warning',
              'isRead': false,
              'link': '/items/products/edit/$_hexId',
              'createdAt': DateTime.now().toIso8601String(),
            },
          ],
        },
      },
    };

/// The app as it starts, on Home, with this file's notifications.
Future<GoRouter> _pumpApp(WidgetTester tester, {StoreContext? store}) =>
    pumpRoutedApp(tester, routes: {...routes(), ..._notifications()}, store: store);

/// Requests resolve on real time; animations on fake time.
Future<void> _settle(WidgetTester tester) => settleApp(tester);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder.first);
  await _settle(tester);
}

/// The product names the list is showing.
List<String> _listed(WidgetTester tester) => [
      for (final row in _catalog())
        if (find.descendant(of: find.byType(ItemTile), matching: find.text(row['name']! as String)).evaluate().isNotEmpty) row['name']! as String,
    ];

/// The active chip the list shows for a filter, which is also how it clears.
///
/// Built but possibly past the right edge: the test font draws every glyph a
/// full em wide, so the filter row runs longer here than on a phone.
Finder _activeChip(String label) => find.byWidgetPredicate((w) => w is FilterPill && w.active && w.label == label, skipOffstage: false);

void main() {
  setUp(() => demoCatalogItems = _catalog());
  tearDown(() => demoCatalogItems = const []);

  group('a low-stock notification', () {
    test('that covers several items opens the restock list, in both server builds', () {
      // Production today (`sendOrgNotification`) and the next server
      // (`notifyStore`) both link the bare products list.
      expect(appRouteForWebLink('/items/products'), lowStockRoute);
      expect(appRouteForWebLink('/items/products/'), lowStockRoute);
      expect(lowStockRoute, StockFilter.restock.route, reason: 'core/ and the Items feature must name the same page');

      final push = PushPayload.fromData(const {
        'source': 'store-management',
        'notificationId': 'n9',
        'storeId': 's1',
        'kind': 'low_stock',
        'route': '/items/products',
        'lowCount': '2',
      });
      expect(push.appRoute(), lowStockRoute);
    });

    test('about one item opens that item, whichever link format it has', () {
      expect(appRouteForWebLink('/items/products/edit/$_hexId'), '/items/$_hexId');
      expect(appRouteForWebLink('/items/products/$_hexId'), '/items/$_hexId');
    });

    testWidgets('tapped as a push, lands on the items running short', (tester) async {
      final router = await _pumpApp(tester);
      // The tap as the push controller handles it: the service maps the
      // payload and hands the route to the router.
      final service = NotificationService(
        api: ApiClient(tokens: TokenStore(), device: device, cache: HttpCache(directory: () async => throw const FileSystemException('memory only'))),
      );
      service.onOpenRoute = (route, _) => router.push(route);
      service.handlePayload(PushPayload.fromData(const {'notificationId': 'n9', 'storeId': 's1', 'kind': 'low_stock', 'route': '/items/products'}));
      await _settle(tester);

      expect(find.byType(ItemsScreen), findsOneWidget);
      expect(_activeChip('Low or out of stock'), findsOneWidget);
      expect(_activeChip('Active'), findsOneWidget);
      expect(_listed(tester), unorderedEquals(['Redmi Note 13 (8/256)', 'Anker 33W Charger', 'Walton fan 16"']));
      // Why each is listed, in its own unit.
      expect(find.text('Alert at 5 pcs'), findsNWidgets(2));
      expect(find.text('Alert at 3 pcs'), findsOneWidget);
    });

    testWidgets('opened from the bell lists what is short, and opens the full list', (tester) async {
      final router = await _pumpApp(tester);
      unawaited(router.push('/notifications/n1'));
      await _settle(tester);

      expect(find.byType(NotificationDetailScreen), findsOneWidget);
      // Today's stock, lowest first, from the catalog rather than the sentence.
      expect(find.text('3 items low or out of stock'), findsOneWidget);
      final rows = find.byType(StockAlertRow);
      expect(rows, findsNWidgets(3));
      expect(find.descendant(of: rows.at(0), matching: find.text('Anker 33W Charger')), findsOneWidget);
      expect(find.descendant(of: rows.at(0), matching: find.text('Out of stock')), findsOneWidget);
      expect(find.text('2 pcs left'), findsOneWidget);
      // The discontinued item is not something to reorder.
      expect(find.text('Old 10W charger'), findsNothing);

      await _tap(tester, find.text('See the full list'));
      expect(find.byType(ItemsScreen), findsOneWidget);
      expect(_activeChip('Low or out of stock'), findsOneWidget);

      // And back to the notification it came from.
      router.pop();
      await _settle(tester);
      expect(find.byType(NotificationDetailScreen), findsOneWidget);

      await _tap(tester, find.descendant(of: find.byType(StockAlertRow), matching: find.text('Redmi Note 13 (8/256)')));
      expect(find.byType(ItemDetailScreen), findsOneWidget);
    });

    // NEXT_TASKS ৯: from the alert to the bill without looking each item up.
    testWidgets('leads to a purchase with the listed items on it, quantities still to fill', (tester) async {
      final router = await _pumpApp(tester);
      unawaited(router.push(lowStockRoute));
      await _settle(tester);

      await _tap(tester, find.text('Buy these items (3)'));
      expect(find.byType(PurchaseFormScreen), findsOneWidget);
      for (final name in ['Redmi Note 13 (8/256)', 'Anker 33W Charger', 'Walton fan 16"']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expect(find.text('Old 10W charger'), findsNothing);
      // Nothing is received by accident: the bill says what it still needs.
      await _tap(tester, find.text('Receive stock'));
      expect(find.byType(PurchasePaymentSheet), findsNothing);
      expect(find.byType(PurchaseFormScreen), findsOneWidget);

      // Untouched, it closes without asking about unsaved changes.
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(find.byType(ItemsScreen), findsOneWidget);
      expect(find.byType(PurchaseFormScreen), findsNothing);
    });

    testWidgets('offers no purchase to a member who may not buy', (tester) async {
      final store = demoStore();
      final noBuying = StoreContext(
        id: store.id,
        name: store.name,
        role: 'seller',
        memberId: store.memberId,
        permissions: {...store.permissions}..remove('purchase'),
        viewPurchasePrice: false,
        manageAllSales: false,
        itemSettings: store.itemSettings,
      );
      final router = await _pumpApp(tester, store: noBuying);
      unawaited(router.push(lowStockRoute));
      await _settle(tester);
      expect(_listed(tester), hasLength(3));
      expect(find.textContaining('Buy these items'), findsNothing);
    });

    testWidgets('about one item shows that item on the details page', (tester) async {
      final router = await _pumpApp(tester);
      unawaited(router.push('/notifications/n2'));
      await _settle(tester);

      expect(find.byType(StockAlertRow), findsOneWidget);
      expect(find.text('Walton fan 16"'), findsOneWidget);
      expect(find.text('1 pcs left'), findsOneWidget);
      expect(find.text('Alert at 3 pcs'), findsOneWidget);
    });

    testWidgets('is not turned into an item list for a member who cannot read items', (tester) async {
      final store = demoStore();
      final noItems = StoreContext(
        id: store.id,
        name: store.name,
        role: 'manager',
        memberId: store.memberId,
        permissions: {...store.permissions}..remove('items'),
        viewPurchasePrice: true,
        manageAllSales: true,
        itemSettings: store.itemSettings,
      );
      final router = await _pumpApp(tester, store: noItems);
      unawaited(router.push('/notifications/n1'));
      await _settle(tester);

      expect(find.byType(NotificationDetailScreen), findsOneWidget);
      expect(find.byType(StockAlertRow), findsNothing);
    });
  });

  group('the home page', () {
    testWidgets('a shortcut opens the list already filtered, and back returns home', (tester) async {
      final router = await _pumpApp(tester);
      await _tap(tester, find.text('2 running low'));

      expect(find.byType(ItemsScreen), findsOneWidget);
      expect(_activeChip('Low stock'), findsOneWidget);

      router.pop();
      await _settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ItemsScreen), findsNothing);
    });

    testWidgets('the out-of-stock shortcut opens that filter alone, and it clears', (tester) async {
      await _pumpApp(tester);
      await _tap(tester, find.text('1 out of stock'));

      expect(_activeChip('Out of stock'), findsOneWidget);
      expect(_listed(tester), ['Anker 33W Charger']);

      // The filter is the list's own chip: opening it offers "Any".
      await _tap(tester, _activeChip('Out of stock'));
      await _tap(tester, find.text('Any'));
      expect(_activeChip('Out of stock'), findsNothing);
      expect(_listed(tester), contains('Samsung Galaxy A35'));
      // Still active items only, until that chip is cleared too.
      expect(_listed(tester), isNot(contains('Old 10W charger')));
    });

    testWidgets('the low-stock shortcut opens items with some left', (tester) async {
      await _pumpApp(tester);
      await _tap(tester, find.text('2 running low'));

      expect(_activeChip('Low stock'), findsOneWidget);
      expect(_listed(tester), unorderedEquals(['Redmi Note 13 (8/256)', 'Walton fan 16"']));
    });
  });

  group('the stock filter', () {
    test('matches what the dashboard and the alert count', () {
      Item item(num stock, {num alert = 5, bool managed = true}) =>
          Item.fromJson({'id': 'x', 'name': 'x', 'type': 'product', 'currentStock': stock, 'minStockAlert': alert, 'stockManagement': managed});

      expect(StockFilter.restock.matches(item(0)), isTrue);
      expect(StockFilter.restock.matches(item(5)), isTrue);
      expect(StockFilter.restock.matches(item(6)), isFalse);
      // Nothing left is short whatever the alert level, as on the dashboard.
      expect(StockFilter.restock.matches(item(0, alert: 0)), isTrue);
      expect(StockFilter.low.matches(item(0)), isFalse, reason: 'low means some left, as the web badges it');
      expect(StockFilter.out.matches(item(0)), isTrue);
      // An item that keeps no count is never short.
      expect(StockFilter.restock.matches(item(0, managed: false)), isFalse);
      expect(StockFilter.parse('restock'), StockFilter.restock);
      expect(StockFilter.parse('nonsense'), isNull);
    });
  });
}
