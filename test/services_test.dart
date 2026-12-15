// Services (NEXT_TASKS ৪১): a repair, labour, a ride. The form asks only what
// a service has, the till sells one like a product at a charge that can be
// changed, and Home and Reports say what they brought in.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/icons.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/features/items/category_picker.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/l10n/app_localizations_en.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

StoreContext _shop() => StoreContext.fromJson({
      'store': {'id': 's1', 'name': 'Rahim Electronics'},
      'role': 'owner',
      'permissions': {
        for (final r in ['sales', 'items', 'report', 'parties', 'purchase', 'payment']) r: ['create', 'read', 'update'],
      },
      'criteria': {'viewPurchasePrice': true},
      'shopProfile': {'type': 'electronics'},
      'modules': ['warranty', 'loose'],
      'itemSettings': {'category': true, 'taxRate': true, 'mrpPrice': true, 'wholesalePrice': true, 'warranty': {'enabled': true}},
    });

void main() {
  final en = AppLocalizationsEn();
  late List<Json> posted;

  Future<GoRouter> open(WidgetTester tester, String route, {Size size = const Size(412, 1400), num services = 0, Map<String, Object> prefs = const {}}) async {
    posted = [];
    demoCatalogItems = [
      {'id': 'fan', 'name': 'Walton Fan', 'type': 'product', 'status': 'active', 'salePrice': 2500, 'purchasePrice': 2000, 'stockManagement': true, 'currentStock': 9},
      {'id': 'tv', 'name': 'টিভি মেরামত', 'type': 'service', 'status': 'active', 'salePrice': 300, 'purchasePrice': 0},
      {'id': 'old', 'name': 'Old service', 'type': 'service', 'status': 'active', 'salePrice': 10, 'unitId': 'u1', 'unit': {'id': 'u1', 'fullName': 'Strip', 'shortName': 'strip'}},
      {
        'id': 'shirt', 'name': 'Shirt', 'type': 'product', 'status': 'active', 'salePrice': 900, 'stockManagement': true, 'currentStock': 5,
        'variantFields': ['Color'],
        'variants': [
          {'id': 'red', 'options': {'Color': 'Red'}, 'label': 'Red', 'stock': 3},
          {'id': 'blue', 'options': {'Color': 'Blue'}, 'label': 'Blue', 'stock': 2},
        ],
      },
      {'id': 'ride', 'name': 'Transport', 'type': 'service', 'status': 'active', 'salePrice': 0},
    ];
    addTearDown(() => demoCatalogItems = const []);
    final base = routes();
    Object keep(RequestOptions o, String id) {
      posted.add(Json.from(jsonDecode(jsonEncode(o.data)) as Map));
      return (201, {'data': {'id': id, 'invoiceNumber': 'INV-A-1', ...posted.last}});
    }

    final summary = salesSummary()['data']! as Map;
    final report = salesReport()['data']! as Map;
    final router = await pumpRoutedApp(tester, store: _shop(), size: size, prefs: prefs, routes: {
      ...base,
      '/items/old': (_) => {'data': demoCatalogItems.firstWhere((item) => item['id'] == 'old')},
      '/items/old/transactions': (_) => {
            'data': [
              {'id': 'r1', 'type': 'sales-return', 'change': 1, 'amount': -40, 'referenceId': 'rt1', 'referenceNumber': 'INV-A-7', 'createdAt': '2026-12-16T10:00:00.000Z'},
              {'id': 'h1', 'type': 'sale', 'change': -2, 'amount': 250, 'referenceId': 'sa3', 'referenceNumber': 'INV-A-7', 'partyName': 'Karim', 'createdAt': '2026-12-16T09:00:00.000Z'},
            ],
          },
      '/items': (o) => o.method == 'POST' ? keep(o, 'new') : base['/items']!(o),
      '/sales': (o) => o.method == 'POST' ? keep(o, 'sa9') : base['/sales']!(o),
      '/sales/summary': (_) => {'data': {...summary, 'serviceAmount': services}},
      '/reports/sales': (_) => {
            'data': {
              ...report,
              'summary': {...report['summary'] as Map, 'services': services},
              'products': [
                {'itemId': 'fan', 'name': 'Walton Fan', 'isService': false, 'quantity': 1, 'orders': 1, 'revenue': 2500},
                if (services > 0) {'itemId': 'tv', 'name': 'টিভি মেরামত', 'isService': true, 'quantity': 2, 'orders': 2, 'revenue': services},
              ],
            },
          },
    });
    unawaited(router.push(route));
    await settleApp(tester);
    return router;
  }

  testWidgets('a service asks its name, charge, category and tax, and nothing else', (tester) async {
    await open(tester, '/items/new');
    await tester.tap(find.text('Service'));
    await settleApp(tester);
    for (final gone in [en.unitField, en.itemCodeBarcode, en.purchasePrice, en.mrp, en.wholesalePrice, en.openingStock, en.photo, en.warranty, en.itemMoreInfo]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    for (final kept in [en.serviceCharge, en.taxRate]) {
      expect(find.text(kept), findsWidgets, reason: kept);
    }
    expect(find.byType(CategoryPickerField), findsOneWidget);
    final boxes = find.byType(TextField);
    await tester.enterText(boxes.at(0), 'Fridge repair');
    await tester.enterText(boxes.at(1), '800');
    await tester.tap(find.widgetWithText(FilledButton, en.save));
    await settleApp(tester);
    expect(posted.single, allOf(containsPair('type', 'service'), containsPair('name', 'Fridge repair'), containsPair('salePrice', 800)));
    for (final key in ['unitId', 'purchasePrice', 'mrp', 'images', 'itemCode', 'openingStock', 'customFields']) {
      expect(posted.single.containsKey(key), isFalse, reason: key);
    }
  });

  testWidgets('a unit an older service was given is not shown', (tester) async {
    await open(tester, '/items/old');
    expect(find.text('৳10'), findsOneWidget);
    expect(find.textContaining('strip'), findsNothing);
  });

  testWidgets('its page lists its sales, and one opens the memo', (tester) async {
    final router = await open(tester, '/items/old');
    expect(find.text(en.serviceHistory), findsOneWidget);
    expect(find.text('Sale · INV-A-7'), findsOneWidget);
    expect(find.text('৳250'), findsOneWidget);
    expect(find.textContaining('Karim · ${en.serviceTimes('2')}'), findsOneWidget);
    expect(find.text('-৳40'), findsOneWidget);
    await tester.tap(find.text('Sale · INV-A-7'));
    await settleApp(tester);
    expect(router.state.uri.path, '/sales/sa3');
  });

  test('a movement opens its bill, where there is one this role may see', () {
    final shop = _shop();
    Json row(String type, num change, [String? reason]) => {'type': type, 'change': change, 'referenceId': 'x', 'reason': ?reason};
    expect(movementRoute(shop, row('sale', -1)), '/sales/x');
    expect(movementRoute(shop, row('purchase', 5)), '/purchases/x');
    expect(movementRoute(shop, row('cancel', 1)), '/sales/x');
    expect(movementRoute(shop, row('cancel', -1)), '/purchases/x');
    expect(movementRoute(shop, row('cancel', -1, 'Purchase deleted')), isNull);
    expect(movementRoute(shop, row('adjust-in', 1)), isNull);
    expect(movementRoute(shop, {'type': 'sale', 'change': -1}), isNull);
    final seller = StoreContext.fromJson({'store': {'id': 's1', 'name': 'S'}, 'role': 'seller', 'permissions': {'sales': ['read']}});
    expect(movementRoute(seller, row('purchase', 5)), isNull);
  });

  testWidgets('New sale and New purchase say how to add an item, with the same button', (tester) async {
    await open(tester, '/pos');
    final onSale = tester.getSize(find.widgetWithText(AddItemsButton, en.addItem));
    expect(find.widgetWithText(OutlinedButton, en.addItem), findsOneWidget);
    expect(tester.getSize(find.widgetWithText(OutlinedButton, en.addItem)).height, lessThanOrEqualTo(48));

    await tester.pumpWidget(const SizedBox());
    await open(tester, '/purchases/new');
    expect(tester.getSize(find.byType(AddItemsButton)).height, onSale.height);
    await tester.tap(find.text(en.addPurchaseItem));
    await settleApp(tester);
    await tester.tap(find.text('Walton Fan').last);
    await settleApp(tester);
    expect(find.text(en.addPurchaseItem), findsNothing);
    expect(find.text(en.addMoreItems), findsOneWidget);
  });

  testWidgets('in the list its name and charge are level with its picture', (tester) async {
    await open(tester, '/items?type=service');
    await tester.tap(find.textContaining('Services').first);
    await settleApp(tester);
    final row = find.ancestor(of: find.text('Transport'), matching: find.byType(ItemTile));
    double middle(Finder f) => tester.getCenter(f).dy;
    final picture = middle(find.descendant(of: row, matching: find.byType(AppAvatar)));
    expect(middle(find.text('Transport')), moreOrLessEquals(picture, epsilon: 1.5));
    expect(middle(find.descendant(of: row, matching: find.byType(ItemPrice))), moreOrLessEquals(picture, epsilon: 1.5));
  });

  testWidgets('a product still asks all it did', (tester) async {
    await open(tester, '/items/new');
    expect(find.text(en.salePrice), findsOneWidget);
    expect(find.text(en.openingStock), findsOneWidget);
    expect(find.text(en.serviceCharge), findsNothing);
  });

  Future<void> add(WidgetTester tester, String typed, String name) async {
    await tester.tap(find.text(en.searchOrAddItem));
    await settleApp(tester);
    await tester.enterText(find.byType(TextField).last, typed);
    await settleApp(tester);
    // "Service" where a product says what it cost (the owner, 2026-12-16).
    expect(find.text('Service'), findsOneWidget);
    expect(find.textContaining('Cost'), findsNothing);
    await tester.tap(find.text(name).last);
    await settleApp(tester);
  }

  testWidgets('the till finds it by name, with its charge, which can be lowered', (tester) async {
    await open(tester, '/pos');
    await add(tester, 'টিভি', 'টিভি মেরামত');
    // The charge alone: "৳300 / unit" says nothing of a repair.
    expect(find.text('৳300'), findsWidgets);
    expect(find.textContaining('৳300 /'), findsNothing);
    // "By taka" would make ৳250 a 0.83 of a repair.
    expect(find.text(en.byTakaShort), findsNothing);
    await tester.tap(find.text('টিভি মেরামত'));
    await settleApp(tester);
    expect(find.text(en.serviceCharge), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '250');
    await tester.tap(find.text(en.apply).last);
    await settleApp(tester);
    expect(find.text('৳250'), findsWidgets);
  });

  testWidgets('one with no charge of its own asks for it as it is added', (tester) async {
    await open(tester, '/pos');
    await add(tester, 'Transport', 'Transport');
    expect(find.text(en.serviceCharge), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField).last).controller?.text, isEmpty);
    await tester.enterText(find.byType(TextField).last, '120');
    await tester.tap(find.text(en.apply).last);
    await settleApp(tester);
    expect(find.text('৳120'), findsWidgets);
  });

  testWidgets('money is not taken until the charge is typed; 0 means free', (tester) async {
    await open(tester, '/pos');
    await add(tester, 'Transport', 'Transport');
    // Backed out of the box: the line says what is missing.
    Navigator.of(tester.element(find.text(en.apply))).pop();
    await settleApp(tester);
    expect(find.text(en.typeServiceCharge), findsOneWidget);

    Future<void> collect() async {
      await tester.tap(find.text(en.collect));
      await settleApp(tester);
    }

    await collect();
    expect(find.text(en.serviceCharge), findsOneWidget);
    // Nothing typed is not an answer.
    await tester.tap(find.text(en.apply));
    await settleApp(tester);
    expect(find.text(en.serviceChargeNeeded), findsOneWidget);
    expect(find.byType(CheckoutSheet), findsNothing);
    Navigator.of(tester.element(find.text(en.apply))).pop();
    await settleApp(tester);
    expect(find.byType(CheckoutSheet), findsNothing);

    await collect();
    await tester.enterText(find.byType(TextField).last, '0');
    await tester.tap(find.text(en.apply));
    await settleApp(tester);
    expect(find.byType(CheckoutSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(CheckoutSheet))).pop();
    await settleApp(tester);
    expect(find.text(en.typeServiceCharge), findsNothing);

    // Given free once, it is not asked again.
    await collect();
    expect(find.byType(CheckoutSheet), findsOneWidget);
  });

  testWidgets('a charge or price typed on the bill stays when the quantity changes', (tester) async {
    await open(tester, '/pos');
    await add(tester, 'টিভি', 'টিভি মেরামত');
    await tester.tap(find.text('টিভি মেরামত'));
    await settleApp(tester);
    await tester.enterText(find.byType(TextField).last, '250');
    await tester.tap(find.text(en.apply).last);
    await settleApp(tester);
    await tester.tap(find.descendant(of: find.ancestor(of: find.text('টিভি মেরামত'), matching: find.byType(Dismissible)), matching: find.byIcon(AppIcons.add)));
    await settleApp(tester);
    expect(find.text('৳250'), findsWidgets);
    expect(find.text('৳500'), findsWidgets);
    expect(find.text('৳600'), findsNothing);
  });

  testWidgets('a bill left half done comes back with the colour picked and a service still free', (tester) async {
    await open(tester, '/pos', prefs: {
      'draft.pos.s1': jsonEncode({
        'v': 1,
        'lines': [
          {'item': {'id': 'shirt', 'name': 'Shirt'}, 'quantity': 1, 'unitPrice': 900, 'variantId': 'red'},
          {'item': {'id': 'ride', 'name': 'Transport', 'type': 'service'}, 'quantity': 1, 'unitPrice': 0, 'free': true},
        ],
      }),
    });
    expect(find.text('Shirt'), findsWidgets);
    expect(find.text('Red'), findsWidgets);
    expect(find.text(en.typeServiceCharge), findsNothing);
    await tester.tap(find.text(en.collect));
    await settleApp(tester);
    expect(find.byType(CheckoutSheet), findsOneWidget);
  });

  for (final (name, size) in [('a phone', const Size(360, 1400)), ('a computer', const Size(1366, 900))]) {
    testWidgets('Home says it small beside the cash and the credit, on $name', (tester) async {
      final router = await open(tester, '/home', size: size, services: 500);
      router.go('/home');
      await settleApp(tester);
      expect(find.text('Service ৳500'), findsOneWidget);
    });
  }

  testWidgets('Home says nothing of services when there were none', (tester) async {
    final router = await open(tester, '/home');
    router.go('/home');
    await settleApp(tester);
    expect(find.textContaining('Service ৳'), findsNothing);
  });

  testWidgets('Reports has them apart from the goods, only when some were sold', (tester) async {
    await open(tester, '/reports', size: const Size(412, 3000), services: 550);
    expect(find.text(en.servicesTotal), findsOneWidget);
    expect(find.text('টিভি মেরামত'), findsOneWidget);
    expect(find.text(en.serviceTimes('2')), findsOneWidget);
    expect(find.text('Walton Fan'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester, '/reports', size: const Size(412, 3000));
    expect(find.text(en.servicesTotal), findsNothing);
    expect(find.text('Walton Fan'), findsOneWidget);
  });
}
