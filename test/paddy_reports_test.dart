// A paddy shop's rates and day book (NEXT_TASKS ১৭): a buying and a selling
// rate per maund for each variety, and maunds bought and sold a day with the
// money owed either way. Every other shop keeps its own "today's price" and
// its own menu.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/menu.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/items/shop_modules.dart';
import 'package:store_management_app/features/paddy/paddy_reports.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'paddy_shop_test.dart' show paddyTestShop;
import 'screens/fixtures.dart';
import 'screens/harness.dart';

Future<void> _pump(WidgetTester tester, Widget screen, StoreContext store, {Map<String, Object Function(RequestOptions)> extra = const {}}) async {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), ...extra}, store: store);
  await tester.pumpWidget(ProviderScope(
    overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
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
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  group("today's price", () {
    // One page for every kind of shop, and only the selling price on it (the
    // owner, NEXT_TASKS ২৫): a paddy shop's buying rate follows what it paid.
    for (final type in [ShopTypeId.paddy, ShopTypeId.construction, ShopTypeId.grocery]) {
      testWidgets('${type.name}: sets selling prices, says which unit each is for, and shows no cost', (tester) async {
        final sent = <Object?>[];
        demoCatalogItems = [
          {
            ...items().first,
            'id': 'v1',
            'unitId': 'u1',
            'unit': {'id': 'u1', 'fullName': 'Maund', 'shortName': 'maund'},
            'secondaryUnitId': 'u2',
            'secondaryUnit': {'id': 'u2', 'fullName': 'Kilogram', 'shortName': 'kg'},
            'conversionRate': 40,
            'purchasePrice': 1300,
          },
        ];
        await _pump(tester, const DailyPriceScreen(), paddyTestShop(type: type, modules: {'dailyPrice'}), extra: {
          '/modules/daily-prices': (RequestOptions options) {
            if (options.method == 'POST') {
              sent.add(options.data);
              return {'data': {'changed': 1, 'pushed': 0}};
            }
            return {
              'data': {
                'items': [
                  {'id': 'v1', 'name': 'Miniket', 'salePrice': 1500, 'yesterday': 1480, 'changedToday': true},
                ],
              },
            };
          },
        });
        expect(find.text('Miniket'), findsOneWidget);
        expect(find.textContaining('Yesterday'), findsOneWidget);
        expect(find.text('/ maund'), findsOneWidget);
        expect(find.textContaining('1,300'), findsNothing, reason: 'the cost');
        expect(find.byType(MoneyField), findsOneWidget);
        await tester.enterText(find.descendant(of: find.byType(MoneyField), matching: find.byType(TextFormField)), '1520');
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FilledButton).last);
        await tester.pumpAndSettle();
        expect((sent.single! as Map)['prices'], [
          {'itemId': 'v1', 'salePrice': 1520},
        ]);
      });
    }
  });

  group('the day book', () {
    Map<String, Object> side(num kg, num amount, num rate) => {'kg': kg, 'maunds': kg / 40, 'amount': amount, 'rate': rate};

    testWidgets('says what was bought and sold in maunds with the average rate, and where the money stands', (tester) async {
      final asked = <Map<String, String>>[];
      await _pump(tester, const PaddyReportScreen(), paddyTestShop(), extra: {
        '/paddy/report': (RequestOptions options) {
          asked.add(options.uri.queryParameters);
          return {
            'data': {
              'maundKg': 40,
              'days': [
                {'date': '2026-12-15', 'bought': side(2000, 71000, 1420), 'sold': side(12080, 449250, 1487.58)},
                {'date': '2026-12-14', 'bought': side(2000, 70000, 1400), 'sold': side(0, 0, 0)},
              ],
              'totals': {'bought': side(4000, 141000, 1410), 'sold': side(12080, 449250, 1487.58)},
              'money': {'owedToFarmers': 70000, 'farmersAdvance': 15000, 'millsOwe': 346250, 'millsAdvance': 0},
            },
          };
        },
      });
      expect(find.text('Paddy day book'), findsOneWidget);
      // The money, as it stands now.
      expect(find.text('Owed to farmers'), findsOneWidget);
      expect(find.text('৳70,000'), findsWidgets);
      expect(find.text('Mills owe'), findsOneWidget);
      expect(find.text('৳3,46,250'), findsOneWidget);
      expect(find.text('Dadon with farmers'), findsOneWidget);
      expect(find.text('৳15,000'), findsOneWidget);
      expect(find.text("Mills' advance held"), findsNothing);
      // The last 30 days: 100 maunds bought at ৳1,410 on average.
      expect(find.text('100 maund · avg ৳1,410 a maund'), findsOneWidget);
      expect(find.text('302 maund · avg ৳1,487.58 a maund'), findsNWidgets(2));
      expect(find.text('50 maund · avg ৳1,420 a maund'), findsOneWidget);
      // A day nothing was sold reads as a dash.
      expect(find.text('—'), findsOneWidget);
      expect(asked.single.keys, containsAll(['from', 'to']));
    });
  });

  group('More', () {
    List<String> routesOf(List<MenuGroup> groups) => [for (final group in groups) for (final entry in group.entries) entry.route];

    Future<List<String>> menuFor(WidgetTester tester, StoreContext store) async {
      late List<MenuGroup> groups;
      await _pump(tester, Consumer(builder: (context, ref, _) {
        groups = appMenu(context, ref);
        return const SizedBox();
      }), store);
      return routesOf(groups);
    }

    testWidgets('a paddy shop has its trucks, rates and day book', (tester) async {
      expect(await menuFor(tester, paddyTestShop()), containsAll(['/paddy/trucks', '/items/daily-price', '/paddy/report']));
    });

    testWidgets('no other shop has any of them', (tester) async {
      for (final type in <ShopTypeId?>[for (final t in ShopTypeId.values) if (t != ShopTypeId.paddy) t, null]) {
        final menu = await menuFor(tester, paddyTestShop(type: type, modules: {'dailyPrice', 'challan'}));
        expect(menu.where((route) => route.startsWith('/paddy')), isEmpty, reason: '$type');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
