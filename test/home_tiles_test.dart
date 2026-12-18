// Home's buttons, arranged by whoever uses the phone (NEXT_TASKS ৩১, ৫৭).
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/features.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/tile_grid.dart';
import 'package:store_management_app/features/home/home_tiles.dart';
import 'package:store_management_app/features/home/home_tiles_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

final _en = lookupAppLocalizations(const Locale('en'));

/// [demoStore] as a shop of [type] with [modules] on.
StoreContext _shop({ShopTypeId type = ShopTypeId.electronics, required Set<String> modules, bool owner = true}) {
  final base = demoStore(owner: owner);
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: base.itemSettings,
    billing: base.billing,
    shopProfile: ShopProfile(type: type),
    modules: modules,
  );
}

List<String> _names(WidgetTester tester) => [for (final tile in tester.widgetList<MenuTile>(find.byType(MenuTile))) tile.label];

/// The buttons on the page that arranges them, as they stand, row by row.
List<String> _order(WidgetTester tester) {
  final tiles = find.byType(MenuTile).evaluate().toList();
  Offset at(Element e) => tester.getTopLeft(find.byElementPredicate((other) => other == e));
  tiles.sort((a, b) => (at(a).dy - at(b).dy).abs() > 1 ? at(a).dy.compareTo(at(b).dy) : at(a).dx.compareTo(at(b).dx));
  return [for (final tile in tiles) (tile.widget as MenuTile).label];
}

Finder _tile(String name) => find.widgetWithText(MenuTile, name);

/// The tick box of [name]'s row.
Finder _box(String name) => find.descendant(of: find.ancestor(of: find.text(name), matching: find.byType(SettingsRow)), matching: find.byType(Checkbox));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await settleApp(tester);
}

void main() {
  List<String> ids(StoreContext store, [List<String>? chosen]) => [for (final t in HomeTile.forStore(_en, store, chosen: chosen)) t.id];

  test('the ones picked, in their order; the shop\'s own when none can be shown', () {
    final store = demoStore();
    expect(ids(store, ['report', 'khata']), ['report', 'khata']);
    // A tile whose feature was switched off since, or that is gone, is skipped.
    expect(ids(store, ['report', 'paddyTruck']), ['report']);
    expect(ids(store, ['paddyTruck']), ids(store));
    expect(ids(store, const []), ids(store));
  });

  group('what can be on Home', () {
    final everything = {for (final module in ShopCatalog.modules) module.id};

    test('every feature that is on and has a page of its own', () {
      final shop = _shop(modules: everything);
      final all = [for (final tile in HomeTile.all(_en, shop)) tile.id];
      expect(all, containsAll(['shopLoan', 'siteDue', 'onlineStore', 'salary', 'leaves', 'purchaseReturns', 'newItem', 'memoSettings', 'report']));
      expect(all.toSet(), hasLength(all.length), reason: 'two features by one name');
      // Not a new sale, nor what is only a field on another page.
      for (final id in ['newSale', 'mrp', 'wholesale', 'dualUnit', 'batch', 'shelf', 'variants', 'photoSearch']) {
        expect(all, isNot(contains(id)));
      }
      // Nothing of the list is left out but those.
      expect([for (final f in appFeatures(_en, shop)) if (f.id.isEmpty) f.title], isEmpty);
    });

    test('not what is off, nor what the role may not open', () {
      final off = [for (final tile in HomeTile.all(_en, _shop(modules: {'shopLoan'}))) tile.id];
      expect(off, contains('shopLoan'));
      expect(off, isNot(contains('siteDue')));
      final seller = [for (final tile in HomeTile.all(_en, _shop(modules: everything, owner: false))) tile.id];
      expect(seller, isNot(contains('shopLoan')));
      expect(seller, contains('khata'));
    });

    test('the names the types have for their buttons are still there', () {
      // Kept on phones since ৩১: none may change its name.
      final all = {for (final type in ShopTypeId.values) ...HomeTile.all(_en, _shop(type: type, modules: everything)).map((tile) => tile.id)};
      expect(
        all,
        containsAll(['purchase', 'khata', 'stock', 'sale', 'memo', 'expense', 'report', 'returns', 'serial', 'warranty', 'quickSale', 'loose', 'expiry', 'generic', 'dailyPrice', 'challan', 'emi', 'payment', 'cashClose', 'priceChecker', 'restock']),
      );
    });

    test('three rows on a phone at most', () {
      expect([for (final tiles in [1, 5, 6, 7, 8]) ((tiles + 1) / HomeTile.phoneColumns(tiles)).ceil()], [1, 2, 2, 2, 3]);
    });
  });

  testWidgets('holding a button opens the page; a change shows on Home, and Reset undoes it', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), size: const Size(412, 4200));
    final before = _names(tester);
    await tester.longPress(find.byType(MenuTile).first);
    await settleApp(tester);
    expect(find.text("Arrange Home's buttons"), findsOneWidget);
    expect(find.text('Reset'), findsNothing);

    // Take the first away, then tick it again: it goes to the end.
    await tester.tap(find.byTooltip('Remove').first);
    await settleApp(tester);
    expect(find.text('Reset'), findsOneWidget);
    router.pop();
    await settleApp(tester);
    expect(_names(tester), before.skip(1));

    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    await _tap(tester, find.widgetWithText(SettingsRow, before.first));
    router.pop();
    await settleApp(tester);
    expect(_names(tester), [...before.skip(1).take(before.length - 2), before.first, before.last]);

    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    await tester.tap(find.text('Reset'));
    await settleApp(tester);
    router.pop();
    await settleApp(tester);
    expect(_names(tester), before);
  });

  testWidgets('eight at the most, and it says why no more', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), store: _shop(modules: {'shopLoan', 'siteDue', 'serial', 'warranty'}), size: const Size(412, 4200));
    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    expect(find.text('5 on Home, room for 3 more'), findsOneWidget);
    for (final name in ['Loans', 'Sites', 'Payments']) {
      await _tap(tester, _box(name));
    }
    expect(find.textContaining('8 is the most Home holds'), findsOneWidget);
    expect(tester.widget<Checkbox>(_box('Cash close')).onChanged, isNull);
    await _tap(tester, find.widgetWithText(SettingsRow, 'Cash close'));
    expect(tester.widget<Checkbox>(_box('Cash close')).value, isFalse);
    expect(find.byTooltip('Remove'), findsNWidgets(8));

    // One off, and there is room again.
    await _tap(tester, _box('Loans'));
    expect(find.text('7 on Home, room for 1 more'), findsOneWidget);
    router.pop();
    await settleApp(tester);
    expect(_names(tester), ['Buy stock', 'Dues book', 'Stock', 'Scan & sell', 'Warranty', 'Sites', 'Payments', 'More']);
  });

  testWidgets('one switched off leaves Home and comes back to its place', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), store: _shop(modules: {'shopLoan'}), size: const Size(412, 4200));
    final container = ProviderScope.containerOf(tester.element(find.byType(MenuTile).first), listen: false);
    // The warranty button was picked while the feature was on.
    await container.read(homeTilesProvider.notifier).set(['khata', 'warranty', 'stock', 'report']);
    await settleApp(tester);
    expect(_names(tester), ['Dues book', 'Stock', 'Accounts', 'More']);

    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    final from = tester.getCenter(_tile('Accounts'));
    final drag = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 400));
    await drag.moveTo(tester.getCenter(_tile('Dues book')));
    await tester.pump(const Duration(milliseconds: 200));
    await drag.up();
    await settleApp(tester);
    expect(_order(tester), ['Accounts', 'Dues book', 'Stock', 'More']);
    expect(container.read(homeTilesProvider), ['report', 'warranty', 'khata', 'stock']);
    await _tap(tester, _box('Loans'));
    expect(container.read(homeTilesProvider), ['report', 'warranty', 'khata', 'stock', 'shopLoan']);
  });

  testWidgets('a finger holds and drags, a mouse drags at once; a swipe only scrolls', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    final before = _order(tester);
    final step = tester.getCenter(_tile(before[1])) - tester.getCenter(_tile(before[0]));

    // To the place after the next one, the others moving up while it is held.
    var drag = await tester.startGesture(tester.getCenter(_tile(before[0])));
    await tester.pump(const Duration(milliseconds: 400));
    await drag.moveBy(step);
    await tester.pump(const Duration(milliseconds: 250));
    await drag.moveBy(step);
    await tester.pump(const Duration(milliseconds: 250));
    await drag.up();
    await settleApp(tester);
    expect(_order(tester).take(3), [before[1], before[2], before[0]]);

    // A mouse brings it back, and it can't go past "More".
    drag = await tester.startGesture(tester.getCenter(_tile(before[0])), kind: PointerDeviceKind.mouse);
    await drag.moveBy(-step);
    await tester.pump(const Duration(milliseconds: 50));
    await drag.moveBy(-step);
    await tester.pump(const Duration(milliseconds: 250));
    await drag.up();
    await settleApp(tester);
    expect(_order(tester), before);

    drag = await tester.startGesture(tester.getCenter(_tile(before[0])), kind: PointerDeviceKind.mouse);
    await drag.moveBy(step);
    await drag.moveTo(tester.getBottomRight(_tile('More')));
    await tester.pump(const Duration(milliseconds: 250));
    await drag.up();
    await settleApp(tester);
    expect(_order(tester), [...before.skip(1).take(before.length - 2), before[0], 'More']);

    // A quick swipe over the buttons moves the page, not a button.
    final order = _order(tester);
    final top = tester.getTopLeft(_tile(order[0])).dy;
    await tester.drag(_tile(order[0]), const Offset(0, -120));
    await settleApp(tester);
    expect(tester.getTopLeft(_tile(order[0])).dy, lessThan(top - 60));
    expect(_order(tester), order);
  });

  testWidgets('a computer has the buttons beside the list', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), size: const Size(1440, 900));
    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    expect(tester.takeException(), isNull);
    final page = find.byType(HomeTilesScreen);
    final right = tester.getTopRight(find.descendant(of: page, matching: _tile('More'))).dx;
    expect(tester.getTopLeft(find.descendant(of: page, matching: find.byType(SettingsSection)).first).dx, greaterThan(right - 1));
  });

  group('every name fits, in either language', () {
    setUpAll(loadAppFonts);
    // Bangla lines are higher than English ones: the page broke on them.
    for (final code in ['bn', 'en']) {
      for (final width in [320.0, 360.0, 412.0, 1280.0]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets('$code, $width wide, text at $scale', (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final store = _shop(modules: {for (final module in ShopCatalog.modules) module.id});
            await tester.pumpWidget(ProviderScope(
              overrides: (await baseOverrides(routes(), store: store, prefs: {
                'pref.homeTiles.${store.id}': ['purchase', 'smsSettings', 'purchaseReturns', 'onlineStore', 'serial', 'notificationSettings', 'cashClose', 'dailyPrice'],
              }))
                  .cast(),
              child: MaterialApp(
                theme: buildTheme(Brightness.light),
                locale: Locale(code),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) {
                  setCurrentL10n(context.l10n);
                  return MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!);
                },
                home: const HomeTilesScreen(),
              ),
            ));
            await settleApp(tester);
            expect(tester.takeException(), isNull);
            expect(find.byType(MenuTile), findsNWidgets(9));
          });
        }
      }
    }
  });
}
