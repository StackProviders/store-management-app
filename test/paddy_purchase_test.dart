// Buying from a farmer in a paddy shop (NEXT_TASKS ১৭): the purchase form
// takes a weighing for each line, shows gross, deducted and net weight with
// the amount, and sends the weighing for the server to work out. Every other
// shop's purchase form is as it was.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/features/paddy/paddy_math.dart';
import 'package:store_management_app/features/paddy/paddy_purchase.dart';
import 'package:store_management_app/features/purchases/purchase_payment_sheet.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/l10n/app_localizations_en.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'paddy_shop_test.dart' show paddyTestShop;
import 'screens/fixtures.dart';
import 'screens/harness.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// The new-purchase form in [store], with one item picked and every saved
/// body collected in [posted].
Future<void> _pumpForm(WidgetTester tester, List<Map<String, Object?>> posted, StoreContext store) async {
  tester.view.physicalSize = const Size(412, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, _) => Scaffold(body: TextButton(onPressed: () => context.push('/new'), child: const Text('open')))),
      GoRoute(path: '/new', builder: (_, _) => const PurchaseFormScreen()),
    ],
  );
  addTearDown(router.dispose);
  final overrides = await baseOverrides({
    ...routes(),
    '/purchases': (RequestOptions options) {
      if (options.method == 'POST') {
        posted.add((options.data as Map).cast<String, Object?>());
        return {'data': {'id': 'pu1'}};
      }
      return {'data': <Object>[], 'meta': {'total': 0}};
    },
  }, store: store);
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
  await tester.pumpAndSettle();
  await _tap(tester, find.text('open'));
  await _tap(tester, find.text('Search or add item'));
  await tester.enterText(find.descendant(of: find.byType(ItemPickerPanel), matching: find.byType(TextField)), 'Type-C');
  await tester.pumpAndSettle();
  await _tap(tester, find.descendant(of: find.byType(ItemPickerPanel), matching: find.text('Type-C to Lightning cable')));
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextFormField)), text);
  await tester.pumpAndSettle();
}

Finder _inPayment(Finder finder) => find.descendant(of: find.byType(PurchasePaymentSheet), matching: finder);

void main() {
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  group('a paddy shop', () {
    testWidgets('weighs the line and sends the weighing', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpForm(tester, posted, paddyTestShop());
      expect(find.text('Buy paddy'), findsOneWidget);

      // The weighing opens by itself: 50 bags weighing 2,050 kg, 1 kg off a
      // bag and 1 kg off a maund, ৳1,455 a maund.
      expect(find.text('Weight and rate'), findsOneWidget);
      expect(find.byKey(const Key('paddy-percent')), findsNothing);
      await _type(tester, 'paddy-gross', '2050');
      await _type(tester, 'paddy-bags', '50');
      await _type(tester, 'paddy-bag-deduct', '1');
      await _type(tester, 'paddy-maund-deduct', '1');
      await _type(tester, 'paddy-rate', '1455');
      // Gross, deducted, net and the amount, one under the other.
      expect(find.text('2,050 kg · 50 bags'), findsOneWidget);
      expect(find.text('- 100 kg (bags 50 · dholta 50)'), findsOneWidget);
      expect(find.text('1,950 kg · 48 maund 30 kg'), findsOneWidget);
      expect(find.text('৳70,931.25'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('paddy-weigh-done')));

      // The bill holds the weighed line and comes to its amount.
      expect(find.byType(PaddyPurchaseLineCard), findsOneWidget);
      expect(find.text('1,950 kg · 48 maund 30 kg'), findsOneWidget);
      await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));
      await _tap(tester, _inPayment(find.text('Receive stock')));

      final line = (posted.single['items'] as List).single as Map;
      expect(line['paddy'], {'grossKg': 2050, 'bags': 50, 'bagDeductKg': 1, 'maundDeductKg': 1, 'ratePerMaund': 1455});
      expect(line['quantity'], 1950);
      expect(posted.single['paidAmount'], 70931.25);
    });

    testWidgets('will not take a line with nothing left after the cuts', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpForm(tester, posted, paddyTestShop());
      await _type(tester, 'paddy-gross', '40');
      await _type(tester, 'paddy-bags', '50');
      await _type(tester, 'paddy-bag-deduct', '1');
      await _tap(tester, find.byKey(const Key('paddy-weigh-done')));
      expect(find.text('Nothing is left of the weight after the cuts'), findsOneWidget);
      expect(find.text('Weight and rate'), findsOneWidget);
    });

    testWidgets('takes a percentage cut once the shop switched it on', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpForm(tester, posted, paddyTestShop(modules: {'dualUnit', 'dailyPrice', 'paddyPercent'}));
      await _type(tester, 'paddy-gross', '1000');
      await _type(tester, 'paddy-percent', '2');
      await _type(tester, 'paddy-rate', '1200');
      expect(find.text('- 20 kg (percent 20)'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('paddy-weigh-done')));
      await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));
      await _tap(tester, _inPayment(find.text('Receive stock')));
      final line = (posted.single['items'] as List).single as Map;
      expect(line['paddy'], {'grossKg': 1000, 'deductPercent': 2, 'ratePerMaund': 1200});
    });
  });

  group('every other shop', () {
    for (final type in [ShopTypeId.grocery, ShopTypeId.construction, null]) {
      testWidgets('${type?.name ?? 'a shop with no type'}: no weighing, and none is sent', (tester) async {
        final posted = <Map<String, Object?>>[];
        await _pumpForm(tester, posted, paddyTestShop(type: type, modules: {'dualUnit'}));
        expect(find.text('Weight and rate'), findsNothing);
        expect(find.text('Buy paddy'), findsNothing);
        expect(find.byType(PaddyPurchaseLineCard), findsNothing);
        await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));
        await _tap(tester, _inPayment(find.text('Receive stock')));
        final line = (posted.single['items'] as List).single as Map;
        expect(line.containsKey('paddy'), isFalse);
        expect(line['quantity'], 1);
        expect(line['unitPrice'], 369);
      });
    }
  });

  group('a weighed line on the memo', () {
    final en = AppLocalizationsEn();

    test('prints gross, deducted and net weight under the name', () {
      expect(
        paddyMemoLines(en, {'grossKg': 2050, 'bags': 50, 'bagDeduct': 50, 'maundDeduct': 50, 'percentDeduct': 0, 'netKg': 1950, 'ratePerMaund': 1455, 'maundKg': 40, 'amount': 70931.25}),
        ['Gross weight: 2,050 kg · 50 bags', 'Deducted: 100 kg (bags 50 · dholta 50)', 'Net weight: 1,950 kg'],
      );
      // Nothing was cut: no deduction line.
      expect(paddyMemoLines(en, {'grossKg': 65, 'netKg': 65, 'ratePerMaund': 1400, 'maundKg': 40, 'amount': 2275}), ['Gross weight: 65 kg', 'Net weight: 65 kg']);
    });

    test('is read off a purchase line; a line without one has none', () {
      final weighed = PurchaseLine.fromJson({'id': 'l1', 'itemId': 'i1', 'itemName': 'মিনিকেট ধান', 'quantity': 1950, 'costPrice': 36.38, 'total': 70931.25, 'paddy': {'grossKg': 2050, 'netKg': 1950}});
      expect(weighed.paddy?['netKg'], 1950);
      expect(PurchaseLine.fromJson({'id': 'l2', 'itemId': 'i1', 'itemName': 'Cable', 'quantity': 1, 'costPrice': 369, 'total': 369}).paddy, isNull);
    });
  });
}
