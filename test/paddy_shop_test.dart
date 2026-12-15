// The paddy and rice shop (NEXT_TASKS ১৭, docs/SHOP_TYPES.md): a seventh kind
// of shop with farmers and mills, maunds over kilos and its own switches. No
// other kind of shop sees any of it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/party_labels.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/features/paddy/paddy_math.dart';
import 'package:store_management_app/features/shop/more_features_screen.dart';
import 'package:store_management_app/l10n/app_localizations_bn.dart';
import 'package:store_management_app/l10n/app_localizations_en.dart';
import 'package:store_management_app/l10n/l10n.dart';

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

Future<void> _pump(WidgetTester tester, Widget screen, StoreContext store) async {
  tester.view.physicalSize = const Size(412, 2400);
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

  group('farmers and mills', () {
    test('a paddy shop buys from farmers and sells to mills', () {
      final words = partyWords(bn, paddyTestShop());
      expect(words.supplier, 'কৃষক');
      expect(words.customer, 'মিল/পার্টি');
      expect(words.addSupplier, 'কৃষক যোগ করুন');
      expect(words.chooseCustomer, 'মিল/পার্টি বেছে নিন');
      expect(partyWords(en, paddyTestShop()).suppliersCount(3), '3 farmers');
    });

    test('every other shop keeps its customers and suppliers, word for word', () {
      for (final type in <ShopTypeId?>[...others, null]) {
        final words = partyWords(en, paddyTestShop(type: type));
        expect(
          [words.customer, words.customers, words.supplier, words.suppliers, words.addCustomer, words.addSupplier, words.chooseCustomer, words.chooseSupplier, words.noCustomersYet, words.noSuppliersYet, words.customersCount(2), words.suppliersCount(1)],
          [en.customer, en.customers, en.supplier, en.suppliers, en.addCustomer, en.addSupplier, en.chooseCustomer, en.chooseSupplier, en.noCustomersYet, en.noSuppliersYet, en.partyCustomersCount(2), en.partySuppliersCount(1)],
          reason: '$type',
        );
      }
      expect(partyWords(en, null).customer, en.customer);
    });
  });

  group('modules', () {
    const extras = ['paddyRice', 'paddyCommission', 'paddyPercent'];

    test('rice, commission and the percentage cut are offered to a paddy shop only', () {
      expect([for (final m in ShopCatalog.modulesFor(ShopTypeId.paddy)) m.id], containsAll(extras));
      for (final type in <ShopTypeId?>[...others, null]) {
        final ids = [for (final m in ShopCatalog.modulesFor(type)) m.id];
        for (final id in extras) {
          expect(ids, isNot(contains(id)), reason: '$type');
        }
        // And nothing it was offered before went missing.
        expect(ids, [for (final m in ShopCatalog.modules) if (m.onlyFor == null) m.id], reason: '$type');
      }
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
      expect(amountFor(12500, 36000, 40, perTon: true), 450000);
    });

    test('a weighing is sent without what was left empty, and read back', () {
      const weigh = PaddyWeigh(grossKg: 2050, bags: 50, bagDeductKg: 1, ratePerMaund: 1455);
      expect(weigh.toJson(), {'grossKg': 2050, 'bags': 50, 'bagDeductKg': 1, 'ratePerMaund': 1455});
      expect(PaddyWeigh.fromJson({...weigh.toJson(), 'netKg': 2000, 'amount': 72750}), weigh);
      expect(PaddyWeigh.fromJson(null), isNull);
    });

    test('a truck loses its fare from the profit only when the shop pays it', () {
      expect(truckProfit(amount: 450000, cost: 400000, fare: 12000, fareByShop: true, labour: 3000), 35000);
      expect(truckProfit(amount: 450000, cost: 400000, fare: 12000, fareByShop: false, labour: 3000), 47000);
      expect(truckProfit(amount: 450000, cost: 400000, fare: 12000, fareByShop: false, labour: 3000, commission: 2500), 44500);
    });
  });

  group('More features', () {
    setUpAll(loadAppFonts);

    testWidgets('a paddy shop sees its maund and its three switches', (tester) async {
      await _pump(tester, const MoreFeaturesScreen(), paddyTestShop());
      expect(find.text('Paddy & rice'), findsOneWidget);
      expect(find.text('One maund = 40 kg'), findsOneWidget);
      for (final name in ['Rice too', 'Broker commission', 'Cut by percent']) {
        expect(find.text(name, skipOffstage: false), findsOneWidget, reason: name);
      }
    });

    testWidgets('a grocery shop sees none of them', (tester) async {
      await _pump(tester, const MoreFeaturesScreen(), paddyTestShop(type: ShopTypeId.grocery, modules: {'mrp', 'dualUnit'}));
      expect(find.textContaining('maund', skipOffstage: false), findsNothing);
      for (final name in ['Rice too', 'Broker commission', 'Cut by percent']) {
        expect(find.text(name, skipOffstage: false), findsNothing, reason: name);
      }
    });
  });
}
