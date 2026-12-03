// New purchase's scan button beside "Search or add item" follows the store's
// serial tracking, as New sale's does: a scan finds an item by its item code or
// by a serial, so a store that tracks no serials and has no item with a code
// gets a plain search and a hint that does not mention scanning. It follows a
// change to the setting while the form is open.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _withScan = 'Search or scan the items you’re buying.';
const _withoutScan = 'Search for the items you’re buying.';

StoreContext _store({required bool serials}) {
  final base = demoStore();
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: ItemSettings.fromJson({'serialNoTracking': serials}),
  );
}

/// The demo catalog with no item codes: a shop that uses no barcodes.
List<Map<String, Object?>> _itemsWithoutCodes() => [
      for (final item in items()) {...item}..remove('itemCode'),
    ];

/// What GET /stores/current answers: the demo owner, tracking serials or not
/// as [serials] says when it is asked.
var _serverTracks = true;

Map<String, Object?> _contextJson() => {
      'store': {'id': 's1', 'name': 'Shakib Electronics'},
      'role': 'owner',
      'memberId': 'm1',
      'permissions': ownerPermissions(),
      'criteria': {'viewPurchasePrice': true, 'manageAllSales': true},
      'itemSettings': {'serialNoTracking': _serverTracks},
    };

Future<void> _pumpForm(WidgetTester tester, {required bool serials, required bool codes}) async {
  demoCatalogItems = codes ? items() : _itemsWithoutCodes();
  _serverTracks = serials;
  tester.view.physicalSize = const Size(412, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const PurchaseFormScreen())]);
  addTearDown(router.dispose);
  final overrides = await baseOverrides(
    {...routes(), '/stores/current': (_) => {'data': _contextJson()}},
    store: _store(serials: serials),
  );
  await tester.pumpWidget(ProviderScope(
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
  ));
  await settleApp(tester);
}

/// Item settings saved elsewhere: the store context reloads, as it does after
/// Save settings or a live update from another device.
Future<void> _switchTracking(WidgetTester tester, bool on) async {
  _serverTracks = on;
  final container = ProviderScope.containerOf(tester.element(find.byType(PurchaseFormScreen)));
  await tester.runAsync(() => container.read(storeContextProvider.notifier).reload());
  await settleApp(tester);
}

/// The scan tile beside the search.
Finder get _scan => find.byTooltip('Scan items');

void main() {
  tearDown(() => demoCatalogItems = const []);

  testWidgets('tracking on: the scan button and a hint that mentions it', (tester) async {
    await _pumpForm(tester, serials: true, codes: true);
    expect(find.text('Search or add item'), findsOneWidget);
    expect(_scan, findsOneWidget);
    expect(find.text(_withScan), findsOneWidget);
  });

  testWidgets('tracking off but items have barcodes: the scan button stays', (tester) async {
    await _pumpForm(tester, serials: false, codes: true);
    expect(_scan, findsOneWidget);
    expect(find.text(_withScan), findsOneWidget);
  });

  testWidgets('tracking off and no item codes: search only', (tester) async {
    await _pumpForm(tester, serials: false, codes: false);
    expect(find.text('Search or add item'), findsOneWidget);
    expect(_scan, findsNothing);
    expect(find.text(_withoutScan), findsOneWidget);
  });

  testWidgets('the open form follows the setting both ways', (tester) async {
    await _pumpForm(tester, serials: false, codes: false);
    expect(_scan, findsNothing);

    await _switchTracking(tester, true);
    expect(_scan, findsOneWidget);
    expect(find.text(_withScan), findsOneWidget);

    await _switchTracking(tester, false);
    expect(_scan, findsNothing);
    expect(find.text(_withoutScan), findsOneWidget);
  });
}
