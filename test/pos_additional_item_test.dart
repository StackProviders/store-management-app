// The till's additional items: lines typed onto the bill with a name, a price
// and a quantity, added from the "Additional item" button or from a search
// that matched nothing, and optionally saved to Items.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _name = 'Fan repair';

/// The demo store with warranty on and one custom field, so the catalog
/// line sheet would show both.
StoreContext _store({String role = 'owner', bool canAddItems = true}) {
  final base = demoStore(role: role, canAddItems: canAddItems);
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: ItemSettings.fromJson(const {
      'warranty': {'enabled': true},
      'customFields': [
        {'name': 'Colors', 'type': 'option', 'options': ['Green', 'Red']},
      ],
    }),
  );
}

Future<void> _pump(WidgetTester tester, {String role = 'owner', bool canAddItems = true, Map<String, Object Function(RequestOptions)>? extra}) async {
  tester.view.physicalSize = const Size(412, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), ...?extra}, store: _store(role: role, canAddItems: canAddItems));
  final router = GoRouter(
    initialLocation: '/sales/new',
    routes: [
      GoRoute(path: '/sales/new', builder: (_, _) => const PosScreen()),
      // Same query parameters as the app router's /items/new.
      GoRoute(
        path: '/items/new',
        builder: (_, state) => ItemFormScreen(
          initialType: state.uri.queryParameters['type'] ?? 'product',
          initialCode: state.uri.queryParameters['code'],
          initialName: state.uri.queryParameters['name'],
          initialSalePrice: double.tryParse(state.uri.queryParameters['price'] ?? ''),
          returnCreated: state.uri.queryParameters['pick'] == '1',
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
      child: MaterialApp.router(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Adds [_name] at ৳150 × 2 from the "Additional item" button.
Future<void> _addFromButton(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(TextButton, 'Additional item'));
  await tester.pumpAndSettle();
  await tester.enterText(fieldWithLabel('Name'), _name);
  await tester.enterText(fieldWithLabel('Sale price'), '150');
  await tester.enterText(fieldWithLabel('Quantity'), '2');
  await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  testWidgets('an empty additional item is not added, and says why', (tester) async {
    await _pump(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Additional item'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pumpAndSettle();

    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Enter a price'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget, reason: 'the sheet stays open to be fixed');

    // Each message goes as soon as its field is fixed, not on the next tap.
    await tester.enterText(fieldWithLabel('Name'), _name);
    await tester.pump();
    expect(find.text('Required'), findsNothing);
    expect(find.text('Enter a price'), findsOneWidget);
    await tester.enterText(fieldWithLabel('Sale price'), '150');
    await tester.pump();
    expect(find.text('Enter a price'), findsNothing);
  });

  group('a name the shop already sells', () {
    testWidgets('is suggested in the other script and goes on the bill as the item', (tester) async {
      await _pump(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Additional item'));
      await tester.pumpAndSettle();
      // "Anker 33W Charger" is in the catalog in English.
      await tester.enterText(fieldWithLabel('Name'), 'চার্জার');
      await tester.enterText(fieldWithLabel('Quantity'), '2');
      await tester.pumpAndSettle();

      expect(find.text('Already in your Items'), findsOneWidget);
      expect(find.text('Anker 33W Charger'), findsOneWidget);
      await tester.tap(find.text('Anker 33W Charger'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Anker 33W Charger'), findsOneWidget);
      expect(find.text('Additional'), findsNothing, reason: 'a catalog line, which counts stock');
      expect(find.text(formatMoney(2 * 1650)), findsWidgets, reason: 'the quantity typed, at the item price');
    });

    testWidgets('replaces an additional line where it stands', (tester) async {
      await _pump(tester);
      await _addFromButton(tester);
      await tester.tap(find.text(_name));
      await tester.pumpAndSettle();
      expect(find.text('Already in your Items'), findsNothing, reason: 'no item sounds like "$_name"');

      await tester.enterText(fieldWithLabel('Name'), 'স্যামসাং');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Samsung Galaxy A35'));
      await tester.pumpAndSettle();

      expect(find.text(_name), findsNothing);
      expect(find.text('Samsung Galaxy A35'), findsOneWidget);
      expect(find.text('Additional'), findsNothing);
      expect(find.text(formatMoney(2 * 38900)), findsWidgets, reason: 'the line keeps its quantity of 2');
    });
  });

  testWidgets('editing an additional item shows the fields it was added with', (tester) async {
    await _pump(tester);
    await _addFromButton(tester);
    expect(find.text(_name), findsOneWidget);
    expect(find.text('Additional'), findsOneWidget);

    await tester.tap(find.text(_name));
    await tester.pumpAndSettle();

    expect(find.text('Edit additional item'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, _name), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '150'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '2'), findsOneWidget);
    // The store has both turned on; neither belongs to a line with no item.
    expect(find.text('Warranty'), findsNothing);
    expect(find.text('Colors'), findsNothing);

    await tester.enterText(fieldWithLabel('Name'), 'Ceiling fan repair');
    await tester.enterText(fieldWithLabel('Sale price'), '200');
    await tester.enterText(fieldWithLabel('Quantity'), '3');
    await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Ceiling fan repair'), findsOneWidget);
    expect(find.text(formatMoney(600)), findsWidgets, reason: '3 × ৳200');
  });

  testWidgets('an item with no purchase price shows no profit', (tester) async {
    // Saved with the purchase price left empty, which the server keeps as 0.
    demoCatalogItems = [
      ...items(),
      {'id': 'i0', 'name': 'Screen cleaner', 'type': 'product', 'salePrice': 15, 'purchasePrice': 0, 'currentStock': 5, 'stockManagement': true},
    ];
    await _pump(tester);
    await tester.tap(find.text('Search or add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Screen cleaner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Screen cleaner'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Apply'), findsOneWidget, reason: 'the line sheet opened, as an owner');
    expect(find.text('Purchase price'), findsNothing);
    expect(find.text('Profit'), findsNothing, reason: 'all ৳15 would read as profit');
  });

  testWidgets('a catalog line still edits its warranty and custom fields', (tester) async {
    // A seller, so the sheet has no cost card: that is not what this checks.
    await _pump(tester, role: 'seller');
    await tester.tap(find.text('Search or add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Samsung Galaxy A35'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Samsung Galaxy A35'));
    await tester.pumpAndSettle();

    expect(find.text('Warranty'), findsOneWidget);
    expect(find.text('Colors'), findsOneWidget);
    // An option field is a dropdown of its choices, saved on the line.
    final colors = find.ancestor(of: find.text('Colors'), matching: find.byType(LabeledField));
    await tester.tap(find.descendant(of: colors, matching: find.byType(DropdownButtonFormField<String>)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Red').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Samsung Galaxy A35'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.ancestor(of: find.text('Colors'), matching: find.byType(LabeledField)), matching: find.text('Red')), findsOneWidget);
  });

  group('a searched name that matches nothing', () {
    Future<void> search(WidgetTester tester, String query) async {
      await tester.tap(find.text('Search or add item'));
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(of: find.byType(ItemPickerPanel), matching: find.byType(TextField)), query);
      // The search waits for typing to pause before it runs.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
    }

    testWidgets('goes to the cart as an additional item, named as searched', (tester) async {
      await _pump(tester);
      await search(tester, _name);

      await tester.tap(find.text('Add "$_name" to the cart'));
      await tester.pumpAndSettle();

      expect(find.byType(ItemPickerPanel), findsNothing);
      expect(find.text('Additional item'), findsWidgets, reason: 'the additional item sheet opened');
      expect(find.widgetWithText(TextFormField, _name), findsOneWidget);
      await tester.enterText(fieldWithLabel('Sale price'), '500');
      await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
      await tester.pumpAndSettle();

      expect(find.text(_name), findsOneWidget);
      expect(find.text('Additional'), findsOneWidget);
      expect(find.text(formatMoney(500)), findsWidgets);
    });

    testWidgets('is offered beside items that only partly match', (tester) async {
      await _pump(tester);
      await search(tester, 'Samsung');

      expect(find.text('Add "Samsung" to the cart'), findsOneWidget);
      expect(find.text('Samsung Galaxy A35'), findsOneWidget);
    });

    testWidgets('is not offered for a name the catalog already has', (tester) async {
      await _pump(tester);
      await search(tester, 'samsung galaxy a35');

      expect(find.textContaining('to the cart'), findsNothing);
      expect(find.text('Samsung Galaxy A35'), findsOneWidget);
    });
  });

  group('save to Items', () {
    testWidgets('creates the item from the line and the line then uses it', (tester) async {
      Object? posted;
      await _pump(tester, extra: {
        '/items': (options) {
          posted = options.data;
          return {
            'data': {'id': 'i99', 'name': _name, 'type': 'product', 'salePrice': 150, 'currentStock': 0, 'stockManagement': true},
          };
        },
      });
      await _addFromButton(tester);
      await tester.tap(find.text(_name));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save with more details'));
      await tester.pumpAndSettle();

      expect(find.byType(ItemFormScreen), findsOneWidget);
      expect(find.widgetWithText(TextFormField, _name), findsOneWidget, reason: 'named as on the bill');
      expect(find.widgetWithText(TextFormField, '150'), findsOneWidget, reason: 'priced as on the bill');
      await tester.tap(find.widgetWithText(FilledButton, 'Create item'));
      await tester.pumpAndSettle();

      final body = posted as Map;
      expect(body['name'], _name);
      expect(body['salePrice'], 150);
      expect(find.byType(ItemFormScreen), findsNothing);
      expect(find.text(_name), findsOneWidget);
      expect(find.text('Additional'), findsNothing, reason: 'the line is a catalog item now');
      expect(find.text('$_name is in your Items now, and this sale uses it'), findsOneWidget);
      expect(find.text(formatMoney(300)), findsWidgets, reason: 'the price and quantity on the bill stay');

      // The autosaved cart now sends the item, so the sale moves its stock.
      await tester.pump(const Duration(seconds: 1));
      final prefs = await SharedPreferences.getInstance();
      final draft = PosDraft.fromJson(jsonDecode(prefs.getString('draft.pos.s1')!) as Map<String, dynamic>);
      final line = draft.lines.single;
      expect(line.isAdditional, isFalse);
      expect(line.toPayload()['itemId'], 'i99');
      expect(line.quantity, 2);
      expect(line.unitPrice, 150);
    });

    testWidgets('is not offered without the right to create items', (tester) async {
      await _pump(tester, role: 'seller', canAddItems: false);
      await tester.tap(find.widgetWithText(TextButton, 'Additional item'));
      await tester.pumpAndSettle();

      await tester.enterText(fieldWithLabel('Name'), _name);
      await tester.pumpAndSettle();
      expect(find.text('Save and add to cart'), findsNothing);
      expect(find.text('Save with more details'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Add to cart'), findsOneWidget);
    });
  });

  // NEXT_TASKS ৪ and ৫: a new name saved in one step, its stock what this
  // sale takes; a name the shop already has is offered instead.
  group('quick save', () {
    Future<void> fill(WidgetTester tester, String name, {String? cost}) async {
      await tester.tap(find.widgetWithText(TextButton, 'Additional item'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('Name'), name);
      await tester.enterText(fieldWithLabel('Sale price'), '150');
      await tester.enterText(fieldWithLabel('Quantity'), '2');
      await tester.pumpAndSettle();
      if (cost != null) await tester.enterText(fieldWithLabel('Purchase price'), cost);
      await tester.ensureVisible(find.text('Save and add to cart'));
      await tester.tap(find.text('Save and add to cart'));
      await tester.pumpAndSettle();
    }

    const created = {'id': 'i99', 'name': _name, 'type': 'product', 'salePrice': 150, 'currentStock': 2, 'stockManagement': true};

    testWidgets('saves the name with its cost and stock, and the line uses the item', (tester) async {
      final posted = <Map<Object?, Object?>>[];
      await _pump(tester, extra: {
        '/items': (options) {
          posted.add(options.data as Map<Object?, Object?>);
          return {'data': created};
        },
        '/items/i99': (_) => {'data': created},
      });
      await fill(tester, _name, cost: '100');

      expect(posted.single['name'], _name);
      expect(posted.single['salePrice'], 150);
      expect(posted.single['purchasePrice'], 100);
      expect(posted.single['openingStock'], 2, reason: 'what this sale takes, so it ends at 0');
      expect(posted.single.containsKey('allowDuplicate'), isFalse);
      expect(find.text('Additional'), findsNothing, reason: 'the line is a catalog item now');
      expect(find.text('$_name is in your Items now, and this sale uses it'), findsOneWidget);
    });

    testWidgets('is not offered for the very item the shop has', (tester) async {
      await _pump(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Additional item'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('Name'), 'A35 Samsung Galaxy');
      await tester.pumpAndSettle();

      expect(find.text('Samsung Galaxy A35'), findsOneWidget, reason: 'offered to pick');
      expect(find.text('Save and add to cart'), findsNothing);
    });

    testWidgets("the server's same-named item can still be passed over", (tester) async {
      final posted = <Map<Object?, Object?>>[];
      await _pump(tester, extra: {
        '/items': (options) {
          posted.add(Map.of(options.data as Map<Object?, Object?>));
          if (posted.length == 1) {
            return (409, {
              'error': {'code': 'SIMILAR_ITEM', 'message': 'An item with the same name already exists', 'details': {'id': 'i7', 'name': 'Fan Repair Service'}},
            });
          }
          return {'data': created};
        },
        '/items/i99': (_) => {'data': created},
      });
      await fill(tester, _name);

      expect(find.text('Fan Repair Service'), findsOneWidget);
      await tester.tap(find.text('Create a new one anyway'));
      await tester.pumpAndSettle();

      expect(posted, hasLength(2));
      expect(posted.last['allowDuplicate'], isTrue);
      expect(find.text('Additional'), findsNothing);
    });
  });

  group('where to tap', () {
    testWidgets('the tile under the cart opens the item list and then reads "Add more items"', (tester) async {
      await _pump(tester);
      expect(find.text('Add more items'), findsNothing);
      await tester.ensureVisible(find.text('Add item'));
      await tester.tap(find.text('Add item'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anker 33W Charger').last);
      await tester.pumpAndSettle();

      expect(find.text('Add item'), findsNothing);
      expect(find.text('Add more items'), findsOneWidget);
    });

    testWidgets('the arrow on the customer card opens the customer list', (tester) async {
      await _pump(tester);
      expect(find.text('Customer'), findsNothing);
      await tester.tap(find.byIcon(AppIcons.chevronRight));
      await tester.pumpAndSettle();
      expect(find.text('Customer'), findsOneWidget);
    });
  });
}
