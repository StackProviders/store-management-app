// Plan step 5ক: the main store's owner sees every shop of the group. Home
// has an "All branches · today" card with the five totals and a line per
// shop; it opens one page with a period's accounts per shop, the drawers,
// low stock, stock value and customers' dues. A customer's page shows their
// due in the other shops. Profit and stock value follow the cost rules (ছ২).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/branches/all_shops.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _owner = StoreBranchInfo(mainStoreId: 's1', mainStoreName: 'Shakib Electronics', isMain: true, branchCount: 1, seesAllShops: true);
const _notOwner = StoreBranchInfo(mainStoreId: 's1', mainStoreName: 'Shakib Electronics', isMain: true, branchCount: 1);

const _main = {'id': 's1', 'name': 'Shakib Electronics', 'code': null, 'isMain': true};
const _mirpur = {'id': 's2', 'name': 'Mirpur', 'code': 'MIR', 'isMain': false};

Map<String, Object?> _figures(num sales, num received, num newDue, num expenses, num? profit) => {
      'sales': sales,
      'received': received,
      'newDue': newDue,
      'expenses': expenses,
      'profit': profit,
      'returns': 0,
      'orders': 1,
    };

final asked = <String, Map<String, dynamic>>{};

Map<String, Object Function(RequestOptions)> _routes({bool canViewProfit = true}) => {
      ...routes(),
      '/branches/totals': (options) {
        asked['totals'] = options.queryParameters;
        return {
          'data': {
            'canViewProfit': canViewProfit,
            'currentStoreId': 's1',
            'shops': [
              {..._main, ..._figures(5000, 4500, 500, 200, canViewProfit ? 900 : null)},
              {..._mirpur, ..._figures(3000, 3700, 0, 100, canViewProfit ? -50 : null)},
            ],
            'total': _figures(8000, 8200, 500, 300, canViewProfit ? 850 : null),
          },
        };
      },
      '/branches/cash': (_) => {
            'data': {
              'expectedNow': 6400,
              'shops': [
                {
                  ..._main,
                  'expectedNow': 4000,
                  'people': [
                    {
                      'userId': 'u1',
                      'name': 'Rahim',
                      'role': 'owner',
                      'countedToday': true,
                      'lastClose': {'closedAt': '2026-12-10T05:00:00Z', 'expected': 1500, 'counted': 1400, 'difference': -100},
                      'expectedNow': 4000,
                    },
                  ],
                },
                {
                  ..._mirpur,
                  'expectedNow': 2400,
                  'people': [
                    {'userId': 'u2', 'name': 'Karim', 'role': 'seller', 'countedToday': false, 'lastClose': null, 'expectedNow': 2400},
                  ],
                },
              ],
            },
          },
      '/branches/stock': (_) => {
            'data': {
              'canViewCost': canViewProfit,
              'value': canViewProfit ? 150000 : null,
              'shops': [
                {..._main, 'lowCount': 0, 'low': <Object>[], 'value': canViewProfit ? 120000 : null},
                {
                  ..._mirpur,
                  'lowCount': 2,
                  'low': [
                    {'id': 'i1', 'name': 'Walton Fan', 'itemCode': null, 'currentStock': 2, 'minStockAlert': 5},
                  ],
                  'value': canViewProfit ? 30000 : null,
                },
              ],
            },
          },
      '/branches/dues': (_) => {
            'data': {
              'shops': [_main, _mirpur],
              'count': 2,
              'total': 9500,
              'customers': [
                {
                  'phone': '01711-000111',
                  'name': 'Jamal Hossain',
                  'total': 5500,
                  'shops': [
                    {'storeId': 's1', 'partyId': 'p1', 'name': 'Jamal Hossain', 'due': 2000},
                    {'storeId': 's2', 'partyId': 'p9', 'name': 'Jamal Bhai', 'due': 3500},
                  ],
                },
                {
                  'phone': null,
                  'name': 'Rokeya',
                  'total': 4000,
                  'shops': [
                    {'storeId': 's2', 'partyId': 'p8', 'name': 'Rokeya', 'due': 4000},
                  ],
                },
              ],
            },
          },
      '/branches/customer-due/p3': (_) => {
            'data': {
              'phone': '01911-889900',
              'total': 34500,
              'shops': [
                {..._main, 'partyId': 'p3', 'due': 32000},
                {..._mirpur, 'partyId': 'p7', 'due': 2500},
              ],
            },
          },
    };

Future<void> _pumpScreen(WidgetTester tester, Widget screen, List<Object> overrides) async {
  tester.view.physicalSize = const Size(412, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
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
    ),
  );
  await settleApp(tester);
}

void main() {
  setUp(asked.clear);

  group('the Home card', () {
    testWidgets("shows the owner today's totals and a line per shop, and opens the page", (tester) async {
      await pumpRoutedApp(tester, routes: _routes(), store: demoStore(branch: _owner));
      expect(find.text('All branches · today'), findsOneWidget);
      // Today, as the shop's own day.
      expect(asked['totals']?['from'], asked['totals']?['to']);
      expect(find.text('with due collected'), findsOneWidget);
      expect(find.text('৳8,200'), findsOneWidget);
      expect(find.text('New due'), findsOneWidget);
      expect(find.text('Mirpur (MIR)'), findsOneWidget);
      expect(find.text('Profit ৳900'), findsOneWidget);
      expect(find.text('Profit -৳50'), findsOneWidget);

      await tester.tap(find.text('All branches · today'));
      await settleApp(tester);
      expect(find.byType(AllShopsScreen), findsOneWidget);
    });

    testWidgets('is not there for anyone but the main store owner', (tester) async {
      await pumpRoutedApp(tester, routes: _routes(), store: demoStore(branch: _notOwner));
      expect(find.text('All branches · today'), findsNothing);
      expect(asked['totals'], isNull, reason: 'nothing asked of the server');
    });

    testWidgets('leaves profit out on a device that hides cost', (tester) async {
      await pumpRoutedApp(tester, routes: _routes(), store: demoStore(branch: _owner), prefs: {'pref.hideCost': true});
      expect(find.text('All branches · today'), findsOneWidget);
      expect(find.textContaining('Profit'), findsNothing);
      expect(find.text('৳8,000'), findsOneWidget);
    });
  });

  group('the page', () {
    testWidgets('has each shop, the total, the drawers, low stock, stock value and dues', (tester) async {
      final overrides = await baseOverrides(_routes(), store: demoStore(branch: _owner));
      await _pumpScreen(tester, const AllShopsScreen(), overrides);

      // Accounts: a card per shop and one for all of them.
      expect(find.text('Shakib Electronics'), findsWidgets);
      expect(find.text('Main'), findsOneWidget);
      expect(find.text('All branches together'), findsWidgets);
      expect(find.text('৳8,000'), findsOneWidget);
      expect(find.text('৳850'), findsOneWidget);

      // Drawers: counted short today, or not counted.
      expect(find.text('In the drawers now: ৳4,000'), findsOneWidget);
      expect(find.text('Rahim'), findsOneWidget);
      expect(find.text('৳100 short'), findsOneWidget);
      expect(find.text('Not counted today'), findsOneWidget);

      // Low stock per shop.
      expect(find.text('Nothing is low'), findsOneWidget);
      expect(find.text('Walton Fan'), findsOneWidget);
      expect(find.text('2 left · alert at 5'), findsOneWidget);
      expect(find.text('1 more'), findsOneWidget);

      // Stock value at cost.
      expect(find.text('STOCK VALUE AT COST'), findsOneWidget);
      expect(find.text('৳1,50,000'), findsOneWidget);

      // Customers' dues, one row a person, by number.
      expect(find.text('Jamal Hossain'), findsOneWidget);
      expect(find.text('01711-000111'), findsOneWidget);
      expect(find.text('Shakib Electronics ৳2,000 · Mirpur (MIR) ৳3,500'), findsOneWidget);
      expect(find.text('No number'), findsOneWidget);
      expect(find.text('৳9,500'), findsOneWidget);
    });

    testWidgets('asks for the period picked', (tester) async {
      final overrides = await baseOverrides(_routes(), store: demoStore(branch: _owner));
      await _pumpScreen(tester, const AllShopsScreen(), overrides);
      final today = asked['totals']!;
      expect(today['from'], today['to']);

      await tester.tap(find.text('Today'));
      await settleApp(tester);
      await tester.tap(find.text('This month').last);
      await settleApp(tester);
      expect(asked['totals']!['from'], endsWith('-01'));
    });

    testWidgets('has no profit or stock value without cost', (tester) async {
      final overrides = await baseOverrides(_routes(canViewProfit: false), store: demoStore(branch: _owner));
      await _pumpScreen(tester, const AllShopsScreen(), overrides);
      expect(find.text('Profit'), findsNothing);
      expect(find.text('STOCK VALUE AT COST'), findsNothing);
      expect(find.text('Walton Fan'), findsOneWidget);
    });

    testWidgets('has no profit or stock value on a device that hides cost', (tester) async {
      final overrides = await baseOverrides(_routes(), store: demoStore(branch: _owner), prefs: {'pref.hideCost': true});
      await _pumpScreen(tester, const AllShopsScreen(), overrides);
      expect(find.text('Profit'), findsNothing);
      expect(find.text('STOCK VALUE AT COST'), findsNothing);
      expect(find.text('Sales'), findsWidgets);
    });
  });

  group("a customer's page", () {
    testWidgets('shows their due in every shop for the owner', (tester) async {
      final overrides = await baseOverrides(_routes(), store: demoStore(branch: _owner));
      await _pumpScreen(tester, const PartyDetailScreen(id: 'p3'), overrides);
      expect(find.text('Due in all branches'), findsOneWidget);
      expect(find.text('৳34,500'), findsOneWidget);
      expect(find.text('Mirpur (MIR)'), findsOneWidget);
      expect(find.text('৳2,500'), findsOneWidget);
    });

    testWidgets('says nothing when only this shop knows the customer, or to anyone else', (tester) async {
      final alone = {
        ..._routes(),
        '/branches/customer-due/p3': (RequestOptions _) => {
              'data': {
                'phone': '01911-889900',
                'total': 32000,
                'shops': [
                  {..._main, 'partyId': 'p3', 'due': 32000},
                ],
              },
            },
      };
      await _pumpScreen(tester, const PartyDetailScreen(id: 'p3'), await baseOverrides(alone, store: demoStore(branch: _owner)));
      expect(find.text('Due in all branches'), findsNothing);

      await _pumpScreen(tester, const PartyDetailScreen(id: 'p3'), await baseOverrides(_routes(), store: demoStore(branch: _notOwner)));
      expect(find.text('Due in all branches'), findsNothing);
    });
  });
}
