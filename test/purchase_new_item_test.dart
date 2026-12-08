import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';


const _name = 'Ericson 60uF Capacitor';

Future<void> _pump(WidgetTester tester, List<Object> overrides) async {
  tester.view.physicalSize = const Size(412, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/purchases/new',
    routes: [
      GoRoute(path: '/purchases/new', builder: (_, _) => const PurchaseFormScreen()),
      // Same query parameters as the app router's /items/new.
      GoRoute(
        path: '/items/new',
        builder: (_, state) => ItemFormScreen(
          initialType: state.uri.queryParameters['type'] ?? 'product',
          initialCode: state.uri.queryParameters['code'],
          initialName: state.uri.queryParameters['name'],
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

/// Opens "Select item" and searches for something the catalog lacks.
Future<void> _searchMissing(WidgetTester tester) async {
  await tester.tap(find.text('Search or add item'));
  await tester.pumpAndSettle();
  await tester.enterText(find.descendant(of: find.byType(ItemPickerPanel), matching: find.byType(TextField)), _name);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  testWidgets('a missing item is created from the picker and lands on the purchase', (tester) async {
    Object? posted;
    await _pump(tester, await baseOverrides({
      ...routes(),
      '/items': (options) {
        posted = options.data;
        return {
          'data': {'id': 'i99', 'name': _name, 'type': 'product', 'salePrice': 450, 'purchasePrice': 300, 'currentStock': 0, 'stockManagement': true},
        };
      },
    }));

    await _searchMissing(tester);
    expect(find.text('New'), findsOneWidget);
    await tester.tap(find.text('Create item'));
    await tester.pumpAndSettle();

    expect(find.text('New product'), findsOneWidget, reason: 'the item form opened');
    expect(find.text(_name), findsOneWidget, reason: 'named as searched');
    await tester.enterText(fieldWithLabel('Sale price'), '450');
    // Everything past the first fields is under "More details".
    await tester.ensureVisible(find.text('More details'));
    await tester.tap(find.text('More details'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Purchase price'), '300');
    await tester.tap(find.widgetWithText(FilledButton, 'Create item'));
    await tester.pumpAndSettle();

    expect((posted as Map)['name'], _name);
    expect(find.byType(ItemFormScreen), findsNothing);
    expect(find.byType(ItemPickerPanel), findsNothing, reason: 'the picker closed with the new item');
    expect(find.text(_name), findsOneWidget, reason: 'the purchase has a line for it');
    expect(find.text('৳300 / unit'), findsOneWidget, reason: 'at its purchase price');
  });

  testWidgets('without the right to create items there is no New', (tester) async {
    await _pump(tester, await baseOverrides(routes(), store: demoStore(role: 'seller', canAddItems: false)));

    await _searchMissing(tester);
    expect(find.text('New'), findsNothing);
    expect(find.text('Create item'), findsNothing);
  });
}
