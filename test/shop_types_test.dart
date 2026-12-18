// Shop types and modules (plan step 1, docs/SHOP_TYPES.md): what the server
// says is on decides which pages a shop sees, Home's tiles follow the kind of
// shop and the role, and a store from before types is asked its type once.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/home/home_tiles.dart';
import 'package:store_management_app/features/shop/more_features_screen.dart';
import 'package:store_management_app/features/store/store_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// [demoStore] as a shop of [type] with [modules] on.
StoreContext _shop({ShopTypeId? type, Set<String>? modules, bool owner = true, String? role}) {
  final base = demoStore(owner: owner, role: role);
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
    shopProfile: type == null ? null : ShopProfile(type: type),
    modules: modules,
  );
}

List<String> _tiles(StoreContext store) => [for (final t in HomeTile.forStore(lookupAppLocalizations(const Locale('en')), store)) t.id];

Future<void> _pump(WidgetTester tester, Widget screen, StoreContext store) async {
  tester.view.physicalSize = const Size(412, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides(routes(), store: store);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        setCurrentL10n(context.l10n);
        return child!;
      },
      home: screen,
    ),
  ));
  await settleApp(tester);
}

void main() {
  group('ShopProfile.fromJson', () {
    test('reads the type and both lists', () {
      final p = ShopProfile.fromJson({
        'type': 'grocery',
        'extraOn': ['shopLoan'],
        'presetOff': ['mrp'],
      })!;
      expect(p.type, ShopTypeId.grocery);
      expect(p.extraOn, {'shopLoan'});
      expect(p.presetOff, {'mrp'});
    });

    test('null for nothing, or a type this app does not know', () {
      expect(ShopProfile.fromJson(null), isNull);
      expect(ShopProfile.fromJson({'type': 'bakery'}), isNull);
      expect(ShopProfile.fromJson('grocery'), isNull);
    });
  });

  group('normalizeBdMobile', () {
    test('the ways a BD mobile is typed', () {
      expect(normalizeBdMobile('01712345678'), '01712345678');
      expect(normalizeBdMobile('+880 1712-345678'), '01712345678');
      expect(normalizeBdMobile('8801712345678'), '01712345678');
      expect(normalizeBdMobile('০১৭১২৩৪৫৬৭৮'), '01712345678');
    });

    test('anything else is not one', () {
      expect(normalizeBdMobile(''), isNull);
      expect(normalizeBdMobile('0171234567'), isNull);
      expect(normalizeBdMobile('01212345678'), isNull);
      expect(normalizeBdMobile('017123456789'), isNull);
    });
  });

  group('StoreContext', () {
    test('a server without modules: everything is on, nothing is asked', () {
      final store = _shop();
      expect(store.isOn('shopLoan'), isTrue);
      expect(store.needsShopType, isFalse);
    });

    test('only what the server lists is on', () {
      final store = _shop(type: ShopTypeId.grocery, modules: {'mrp', 'wholesale'});
      expect(store.isOn('mrp'), isTrue);
      expect(store.isOn('serial'), isFalse);
    });

    test('a store from before types asks its owner, not its staff', () {
      expect(_shop(modules: {'serial'}).needsShopType, isTrue);
      expect(_shop(modules: {'serial'}, owner: false).needsShopType, isFalse);
      expect(_shop(type: ShopTypeId.other, modules: const {}).needsShopType, isFalse);
    });

    test('fromJson reads shopProfile and modules', () {
      final store = StoreContext.fromJson({
        'store': {'id': 's1', 'name': 'Rahim Store'},
        'role': 'owner',
        'permissions': <String, Object>{},
        'shopProfile': {'type': 'pharmacy'},
        'modules': ['mrp', 'dualUnit'],
      });
      expect(store.shopProfile?.type, ShopTypeId.pharmacy);
      expect(store.modules, {'mrp', 'dualUnit'});
    });
  });

  group("Home's tiles", () {
    test('electronics: the three every shop has, then serial and warranty', () {
      expect(_tiles(_shop(type: ShopTypeId.electronics, modules: {'serial', 'warranty'})), ['purchase', 'khata', 'stock', 'serial', 'warranty']);
    });

    test('a type tile without a page yet is filled from memo, expense, report', () {
      expect(_tiles(_shop(type: ShopTypeId.grocery, modules: {'mrp'})), ['purchase', 'khata', 'stock', 'memo', 'expense']);
      expect(_tiles(_shop(type: ShopTypeId.other, modules: const {})), ['purchase', 'khata', 'stock', 'expense', 'report']);
    });

    test('warranty switched off takes its tile with it; Scan & sell follows serial numbers', () {
      expect(_tiles(_shop(type: ShopTypeId.electronics, modules: {'serial'})), ['purchase', 'khata', 'stock', 'serial', 'memo']);
      expect(_tiles(_shop(type: ShopTypeId.electronics, modules: {'warranty'})), ['purchase', 'khata', 'stock', 'warranty', 'memo']);
    });

    test('staff see only what their role opens', () {
      final seller = _shop(type: ShopTypeId.electronics, modules: {'serial', 'warranty'}, owner: false);
      expect(_tiles(seller), ['khata', 'stock', 'serial', 'warranty', 'memo']);
    });

    test('installments come sixth where the shop sells on them, and displace nothing (NEXT_TASKS ১৮)', () {
      expect(
        _tiles(_shop(type: ShopTypeId.electronics, modules: {'serial', 'warranty', 'emi'})),
        ['purchase', 'khata', 'stock', 'serial', 'warranty', 'emi'],
      );
      // A server from before modules says nothing about them.
      expect(_tiles(_shop()), isNot(contains('emi')));
    });

    test('never more than five (আরও comes after them)', () {
      for (final type in ShopTypeId.values) {
        expect(_tiles(_shop(type: type, modules: {'serial', 'warranty'})).length, lessThanOrEqualTo(5));
      }
    });
  });

  group('roles', () {
    test('owner and staff, until detailed permissions are on', () {
      expect(rolesFor(_shop(type: ShopTypeId.other, modules: const {})), ['owner', 'seller']);
      expect(rolesFor(_shop(type: ShopTypeId.other, modules: {'customRoles'})), memberRoles);
    });

    test("a member's own role stays offered", () {
      expect(rolesFor(_shop(type: ShopTypeId.other, modules: const {}), current: 'manager'), ['owner', 'manager', 'seller']);
    });
  });

  group('screens', () {
    setUpAll(loadAppFonts);

    testWidgets('Home asks an owner of a store from before types, once', (tester) async {
      await _pump(tester, const HomeScreen(), _shop(modules: {'serial', 'warranty'}));
      expect(find.text('What kind of shop is this?'), findsOneWidget);
      expect(find.text('Grocery'), findsOneWidget);
    });

    testWidgets('Home of a typed shop shows its tiles and আরও', (tester) async {
      await _pump(tester, const HomeScreen(), _shop(type: ShopTypeId.electronics, modules: {'serial', 'warranty'}));
      expect(find.text('What kind of shop is this?'), findsNothing);
      for (final label in ['Buy stock', 'Dues book', 'Stock', 'Scan & sell', 'Warranty', 'More']) {
        expect(find.text(label), findsWidgets, reason: label);
      }
    });

    testWidgets('More features: by the work each is for, and found by typing', (tester) async {
      await _pump(tester, const MoreFeaturesScreen(), _shop(type: ShopTypeId.grocery, modules: {'mrp', 'wholesale', 'dualUnit'}));
      expect(find.text('Grocery'), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);
      expect(find.text('SALES'), findsOneWidget);
      expect(find.text('ITEMS AND STOCK'), findsOneWidget);
      // The list is longer than the screen.
      await tester.scrollUntilVisible(find.text('TEAM AND BIGGER SHOPS'), 400, scrollable: find.byType(Scrollable).first);
      await tester.scrollUntilVisible(find.text('Change'), -400, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'expiry');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Switch), findsOneWidget);
      expect(find.text('SALES'), findsNothing);
      await tester.enterText(find.byType(TextField), 'xyzzy');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('No feature matches "xyzzy"'), findsOneWidget);
      await tester.pumpAndSettle();
    });

    test('every module is in one group, and listed once', () {
      final ids = [for (final m in ShopCatalog.modules) m.id];
      expect(ids.toSet().length, ids.length);
      expect(ids.length, 23);
    });

    testWidgets('More features: staff see what is on but cannot switch', (tester) async {
      await _pump(tester, const MoreFeaturesScreen(), _shop(type: ShopTypeId.grocery, modules: {'mrp'}, owner: false));
      expect(find.text('Change'), findsNothing);
      final switches = tester.widgetList<Switch>(find.byType(Switch));
      expect(switches, isNotEmpty);
      expect(switches.every((s) => s.onChanged == null), isTrue);
    });
  });
}
