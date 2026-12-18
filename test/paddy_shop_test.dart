// The paddy and rice shop (docs/SHOP_TYPES.md): a shop like any other whose
// products are priced by the maund and counted in kilos, and which buys first:
// Purchases has the tab and the big button, Sales is a page (NEXT_TASKS ২৯).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/features/home/home_tiles.dart';
import 'package:store_management_app/features/paddy/paddy_math.dart';
import 'package:store_management_app/l10n/app_localizations_bn.dart';
import 'package:store_management_app/l10n/app_localizations_en.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// [demoStore] as a shop of [type] with [modules] on.
StoreContext paddyTestShop({ShopTypeId? type = ShopTypeId.paddy, Set<String> modules = const {'dualUnit', 'dailyPrice'}, bool owner = true, double? maundKg}) {
  final base = demoStore(owner: owner);
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: ItemSettings.fromJson(const {}),
    billing: base.billing,
    shopProfile: type == null ? null : ShopProfile(type: type),
    modules: modules,
    paddyMaundKg: type == ShopTypeId.paddy ? (maundKg ?? 40) : null,
  );
}

void main() {
  final en = AppLocalizationsEn();
  final bn = AppLocalizationsBn();
  final others = [for (final type in ShopTypeId.values) if (type != ShopTypeId.paddy) type];

  group('the type', () {
    test('is read from the store, with its maund', () {
      final store = StoreContext.fromJson({
        'store': {'id': 's1', 'name': 'রহিম ট্রেডার্স'},
        'role': 'owner',
        'permissions': <String, Object>{},
        'shopProfile': {'type': 'paddy'},
        'modules': ['dualUnit', 'dailyPrice'],
        'paddy': {'maundKg': 42},
      });
      expect(store.shopProfile?.type, ShopTypeId.paddy);
      expect(store.isPaddy, isTrue);
      expect(store.maundKg, 42);
    });

    test('a paddy shop on a server that sends no maund counts 40 kg', () {
      expect(paddyTestShop().maundKg, 40);
    });

    test('no other kind of shop is one', () {
      for (final type in others) {
        expect(paddyTestShop(type: type).isPaddy, isFalse, reason: type.name);
      }
      expect(paddyTestShop(type: null).isPaddy, isFalse);
      final grocery = StoreContext.fromJson({
        'store': {'id': 's1', 'name': 'Rahim Store'},
        'role': 'owner',
        'permissions': <String, Object>{},
        'shopProfile': {'type': 'grocery'},
        'modules': ['mrp'],
      });
      expect(grocery.isPaddy, isFalse);
      expect(grocery.paddyMaundKg, isNull);
    });

    test('is called ধান-চাল', () {
      expect(ShopCatalog.type(ShopTypeId.paddy).name(bn), 'ধান-চাল');
      expect(ShopCatalog.type(ShopTypeId.paddy).name(en), 'Paddy & rice');
    });
  });

  group('a shop like any other', () {
    test('has no switches and no pages of its own', () {
      expect([for (final m in ShopCatalog.modules) if (m.id.startsWith('paddy')) m.id], isEmpty);
      expect([for (final t in HomeTile.all(en, paddyTestShop())) if (t.route.startsWith('/paddy')) t.id], isEmpty);
    });

    test('buys first, unless the member may not see purchases', () {
      expect(paddyTestShop().buysFirst, isTrue);
      for (final type in others) {
        expect(paddyTestShop(type: type).buysFirst, isFalse, reason: type.name);
      }
      final seller = StoreContext.fromJson({
        'store': {'id': 's1', 'name': 'রহিম ট্রেডার্স'},
        'role': 'staff',
        'permissions': {'sales': ['create', 'read']},
        'shopProfile': {'type': 'paddy'},
        'modules': <String>[],
      });
      expect(seller.buysFirst, isFalse);
    });

    test('its Home starts with sales, where others have purchases', () {
      List<String> tiles(StoreContext store) => [for (final t in HomeTile.forStore(en, store)) t.id];
      expect(tiles(paddyTestShop()), ['sale', 'khata', 'stock', 'dailyPrice', 'expense']);
      expect(tiles(paddyTestShop(type: ShopTypeId.other, modules: const {})).first, 'purchase');
    });
  });

  group('maunds and kilos', () {
    test('a weight reads the way a trader says it', () {
      expect(maundParts(65, 40), (maunds: 1, kg: 25.0));
      expect(maundParts(2137, 40), (maunds: 53, kg: 17.0));
      expect(maundParts(100, 37.5), (maunds: 2, kg: 25.0));
      expect(formatMaunds(en, 65, 40), '1 maund 25 kg');
      expect(formatMaunds(en, 80, 40), '2 maund');
      expect(formatMaunds(en, 12.5, 40), '12.5 kg');
      expect(formatMaunds(bn, 65, 40), contains('মণ'));
    });

    test('a weighing comes to what the server works out (lib/paddy.ts)', () {
      // 50 bags weighing 2,050 kg; 1 kg off a bag; 1 kg off a maund; ৳1,400 a maund.
      final w = const PaddyWeigh(grossKg: 2050, bags: 50, bagDeductKg: 1, maundDeductKg: 1, ratePerMaund: 1400).weighed(40);
      expect([w.bagDeduct, w.maundDeduct, w.percentDeduct, w.deductKg, w.netKg, w.amount], [50, 50, 0, 100, 1950, 68250]);
      final part = const PaddyWeigh(grossKg: 65, maundDeductKg: 2, ratePerMaund: 1400).weighed(40);
      expect([part.maundDeduct, part.netKg, part.amount], [3.25, 61.75, 2161.25]);
      final percent = const PaddyWeigh(grossKg: 1010, bags: 10, bagDeductKg: 1, deductPercent: 2.5, ratePerMaund: 1200).weighed(40);
      expect([percent.percentDeduct, percent.netKg, percent.amount], [25, 975, 29250]);
      expect(const PaddyWeigh(grossKg: 40, bags: 100, bagDeductKg: 1, ratePerMaund: 1400).weighed(40).netKg, 0);
      expect(const PaddyWeigh(grossKg: 420, maundDeductKg: 1, ratePerMaund: 1470).weighed(42).amount, 14350);
      // ৳1,455 a maund is ৳36.375 a kilo: by the kilo it would be ৳72,760.
      expect(amountFor(2000, 1455, 40), 72750);
    });

    test('a weighing is sent without what was left empty, and read back', () {
      const weigh = PaddyWeigh(grossKg: 2050, bags: 50, bagDeductKg: 1, ratePerMaund: 1455);
      expect(weigh.toJson(), {'grossKg': 2050, 'bags': 50, 'bagDeductKg': 1, 'ratePerMaund': 1455});
      expect(PaddyWeigh.fromJson({...weigh.toJson(), 'netKg': 2000, 'amount': 72750}), weigh);
      expect(PaddyWeigh.fromJson(null), isNull);
    });
  });

  group('the tabs', () {
    setUpAll(loadAppFonts);

    Future<void> open(WidgetTester tester, StoreContext store) async {
      final router = await pumpRoutedApp(tester, routes: routes(), store: store, size: const Size(412, 900));
      router.go('/home');
      await settleApp(tester);
    }

    Finder tab(String label) => find.descendant(of: find.byType(BackdropFilter), matching: find.text(label));

    testWidgets('Purchases is where Sales is elsewhere, and the big button buys', (tester) async {
      await open(tester, paddyTestShop());
      expect(tab('Purchases'), findsOneWidget);
      expect(tab('Sales'), findsNothing);
      expect(find.text('New purchase'), findsOneWidget);
      await tester.tap(tab('Purchases'));
      await settleApp(tester);
      // The tab's own list, with one button to add, not two.
      expect(find.text('New purchase'), findsOneWidget);
      // Sales opens from Home as a page, with a way back and its own button.
      await tester.tap(tab('Home'));
      await settleApp(tester);
      await tester.tap(find.text('Sales').first);
      await settleApp(tester);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('New sale'), findsOneWidget);
    });

    testWidgets('every other shop keeps Sales', (tester) async {
      await open(tester, paddyTestShop(type: ShopTypeId.grocery));
      expect(tab('Sales'), findsOneWidget);
      expect(tab('Purchases'), findsNothing);
      expect(find.text('New sale'), findsOneWidget);
    });
  });
}
