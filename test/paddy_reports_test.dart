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

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextFormField)), text);
  await tester.pumpAndSettle();
}

Map<String, Object> _rates() => {
      'data': {
        'items': [
          {'id': 'v1', 'name': 'Miniket paddy', 'buyRate': 1380, 'salePrice': 1500, 'stockKg': 20000, 'averageCost': 1300},
          {'id': 'v2', 'name': 'BRRI-28 paddy', 'buyRate': null, 'salePrice': 0, 'stockKg': 65},
        ],
      },
    };

void main() {
  setUpAll(loadAppFonts);
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  group("today's rates", () {
    testWidgets('a paddy shop keeps a buying and a selling rate for each variety, and sends only what changed', (tester) async {
      final asked = <String>[];
      final sent = <Object?>[];
      await _pump(tester, const DailyPriceScreen(), paddyTestShop(), extra: {
        '/paddy/rates': (RequestOptions options) {
          asked.add(options.method);
          if (options.method == 'POST') {
            sent.add(options.data);
            return {'data': {'changed': 1}};
          }
          return _rates();
        },
        '/modules/daily-prices': (RequestOptions options) => {
              'data': {
                'items': [
                  {'id': 'v1', 'name': 'Miniket paddy', 'salePrice': 1500, 'yesterday': 1480, 'changedToday': true},
                ],
              },
            },
      });
      // The paddy shop's own page, not the one-price page.
      expect(find.byType(PaddyRatesScreen), findsOneWidget);
      expect(find.textContaining('Yesterday'), findsNothing);
      expect(find.text("Today's rates"), findsOneWidget);
      expect(find.text('Miniket paddy'), findsOneWidget);
      // 20,000 kg is 500 maunds; the average cost shows for the owner.
      expect(find.text('In stock: 500 maund · Avg cost ৳1,300'), findsOneWidget);
      expect(find.text('In stock: 1 maund 25 kg'), findsOneWidget);
      expect(find.text('Buying rate'), findsNWidgets(2));
      expect(find.text('Selling rate'), findsNWidgets(2));

      await _type(tester, 'paddy-buy-v1', '1400');
      await _type(tester, 'paddy-sell-v2', '1450');
      await tester.tap(find.byKey(const Key('paddy-rates-save')));
      await tester.pumpAndSettle();
      expect(sent.single, {
        'rates': [
          {'itemId': 'v1', 'buyRate': 1400},
          {'itemId': 'v2', 'salePrice': 1450},
        ],
      });
      expect(asked, ['GET', 'POST', 'GET']);
    });

    testWidgets('a seller reads the rates without the average cost and cannot change them', (tester) async {
      await _pump(tester, const PaddyRatesScreen(), paddyTestShop(owner: false), extra: {
        '/paddy/rates': (RequestOptions _) => {
              'data': {
                'items': [
                  {'id': 'v1', 'name': 'Miniket paddy', 'buyRate': 1380, 'salePrice': 1500, 'stockKg': 20000},
                ],
              },
            },
      });
      expect(find.text('In stock: 500 maund'), findsOneWidget);
      expect(find.textContaining('Avg cost'), findsNothing);
      expect(find.byKey(const Key('paddy-rates-save')), findsNothing);
    });

    for (final type in [ShopTypeId.construction, ShopTypeId.grocery]) {
      testWidgets('${type.name}: today\'s price is the page it always was', (tester) async {
        final asked = <String>[];
        await _pump(tester, const DailyPriceScreen(), paddyTestShop(type: type, modules: {'dailyPrice'}), extra: {
          '/paddy/rates': (RequestOptions _) {
            asked.add('paddy');
            return _rates();
          },
          '/modules/daily-prices': (RequestOptions _) {
            asked.add('generic');
            return {
              'data': {
                'items': [
                  {'id': 'i1', 'name': 'BSRM rod 12mm', 'salePrice': 98000, 'yesterday': 97500, 'changedToday': true},
                ],
              },
            };
          },
        });
        expect(find.text('BSRM rod 12mm'), findsOneWidget);
        expect(find.text('Buying rate'), findsNothing);
        expect(asked, ['generic']);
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
      expect(await menuFor(tester, paddyTestShop()), containsAll(['/paddy/trucks', '/paddy/rates', '/paddy/report']));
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
