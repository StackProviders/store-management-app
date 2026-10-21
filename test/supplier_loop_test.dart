// Supplier loop (docs/RETURNS_WARRANTY_PLAN.md §3.4, Phase D): what each
// supplier is holding, and the purchase-returns list narrowed to the units
// still waiting at a supplier. The server decides what is late and what the
// recovery rate is — these tests check the app shows it and asks for it.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/returns/returns_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

DateTime _days(int days) => DateTime.now().add(Duration(days: days));

Map<String, Object> _party({String type = 'supplier'}) => {
      'data': {'id': 'p9', 'name': 'Smart Tech Distribution', 'type': type, 'contactInfo': {'phone': '01811-223344'}, 'balance': 0},
    };

Map<String, Object?> _unit({
  String source = 'return',
  String? purchaseReturnId = 'pr1',
  String? claimId,
  String? claimNumber,
  String? customerName,
  String itemName = 'AC Remote',
  int quantity = 1,
  String? serialNo,
  DateTime? expectedAt,
  int daysOverdue = 0,
}) => {
      'source': source,
      'purchaseReturnId': purchaseReturnId,
      'claimId': claimId,
      'claimNumber': claimNumber,
      'customerName': customerName,
      'referenceNumber': 'PUR-221',
      'supplierClaimRef': null,
      'itemId': 'i3',
      'itemName': itemName,
      'quantity': quantity,
      'serialNo': serialNo,
      'sentAt': _days(-10).toIso8601String(),
      'expectedAt': expectedAt?.toIso8601String(),
      'overdue': daysOverdue > 0,
      'daysOverdue': daysOverdue,
    };

Map<String, Object> _supplierUnits({
  List<Map<String, Object?>>? units,
  int overdue = 1,
  int recovered = 8,
  int dueBack = 10,
  int? recoveryRate = 80,
}) {
  final rows = units ??
      [
        _unit(purchaseReturnId: 'pr1', claimId: 'wc2', claimNumber: 'WC-1043', customerName: 'Karim', serialNo: 'SN-OLD', expectedAt: _days(-3), daysOverdue: 3),
        _unit(source: 'claim', purchaseReturnId: null, claimId: 'wc1', claimNumber: 'WC-1031', customerName: 'Rina', itemName: 'Smart LED Bulb', expectedAt: _days(5)),
        _unit(purchaseReturnId: 'pr2', itemName: 'Ceiling Fan', quantity: 2),
      ];
  return {
    'data': {
      'partyId': 'p9',
      'units': rows,
      'withSupplier': rows.fold<int>(0, (sum, u) => sum + (u['quantity'] as int)),
      'overdue': overdue,
      'recovered': recovered,
      'dueBack': dueBack,
      'recoveryRate': recoveryRate,
    },
  };
}

/// Party page (or a list) inside a tiny real router, so a tap that opens a
/// claim or a return lands on a page that says which one.
Future<void> _pump(WidgetTester tester, String location, List<Object> overrides) async {
  tester.view.physicalSize = const Size(412, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // A fresh tree each time: a second pump in the same test must not reuse the
  // first one's ProviderScope (and its cached answers).
  await tester.pumpWidget(const SizedBox());
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(path: '/parties/:id', builder: (_, state) => PartyDetailScreen(id: state.pathParameters['id']!)),
      GoRoute(path: '/purchase-returns', builder: (_, _) => const ReturnsListScreen(kind: ReturnKind.purchase)),
      GoRoute(path: '/purchase-returns/:id', builder: (_, state) => Scaffold(body: Text('return page ${state.pathParameters['id']}'))),
      GoRoute(path: '/sales-returns', builder: (_, _) => const ReturnsListScreen(kind: ReturnKind.sales)),
      GoRoute(path: '/warranty/claims/:id', builder: (_, state) => Scaffold(body: Text('claim page ${state.pathParameters['id']}'))),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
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

Map<String, Object Function(RequestOptions)> _partyRoutes({
  String type = 'supplier',
  Map<String, Object>? units,
  List<String>? asked,
}) => {
      ...routes(),
      '/parties/p9': (_) => _party(type: type),
      '/parties/p9/transactions': (_) => {'data': <Object>[]},
      '/purchase-returns/suppliers/p9': (options) {
        asked?.add(options.uri.path);
        return units ?? _supplierUnits();
      },
    };

void main() {
  group("a supplier's page", () {
    testWidgets('lists what the supplier holds, late units first, with the recovery rate', (tester) async {
      await _pump(tester, '/parties/p9', await baseOverrides(_partyRoutes()));

      // Section labels are set in capitals.
      expect(find.text('WITH THIS SUPPLIER'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('Recovery rate'), findsOneWidget);
      expect(find.text('8 of 10 units due back have come back'), findsOneWidget);
      expect(find.text('3 days late'), findsOneWidget);
      // The claim, its customer and the unit's serial, in the server's order.
      expect(find.textContaining('WC-1043 · Karim · S/N SN-OLD'), findsOneWidget);
      expect(find.textContaining('WC-1031 · Rina'), findsOneWidget);
      expect(find.text('Ceiling Fan × 2'), findsOneWidget);
      expect(find.textContaining('No date given'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('AC Remote')).dy,
        lessThan(tester.getTopLeft(find.text('Smart LED Bulb')).dy),
      );
    });

    testWidgets("a unit opens its customer's claim, or the return when there is none", (tester) async {
      await _pump(tester, '/parties/p9', await baseOverrides(_partyRoutes()));
      await tester.tap(find.text('AC Remote'));
      await tester.pumpAndSettle();
      expect(find.text('claim page wc2'), findsOneWidget);

      await _pump(tester, '/parties/p9', await baseOverrides(_partyRoutes()));
      await tester.tap(find.text('Ceiling Fan × 2'));
      await tester.pumpAndSettle();
      expect(find.text('return page pr2'), findsOneWidget);
    });

    testWidgets('says when nothing is out and nothing is due back yet', (tester) async {
      await _pump(
        tester,
        '/parties/p9',
        await baseOverrides(_partyRoutes(units: _supplierUnits(units: [], overdue: 0, recovered: 4, dueBack: 4, recoveryRate: 100))),
      );
      expect(find.text('Nothing is with this supplier right now'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);

      await _pump(
        tester,
        '/parties/p9',
        await baseOverrides(_partyRoutes(units: _supplierUnits(units: [_unit(expectedAt: _days(4))], overdue: 0, recovered: 0, dueBack: 0, recoveryRate: null))),
      );
      expect(find.text('Nothing is due back yet'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('a supplier that never had a replacement gets no section', (tester) async {
      await _pump(
        tester,
        '/parties/p9',
        await baseOverrides(_partyRoutes(units: _supplierUnits(units: [], overdue: 0, recovered: 0, dueBack: 0, recoveryRate: null))),
      );
      expect(find.text('WITH THIS SUPPLIER'), findsNothing);
    });

    testWidgets('is not asked for on a customer, nor for a role that cannot see purchases', (tester) async {
      final asked = <String>[];
      await _pump(tester, '/parties/p9', await baseOverrides(_partyRoutes(type: 'customer', asked: asked)));
      expect(find.text('WITH THIS SUPPLIER'), findsNothing);

      await _pump(tester, '/parties/p9', await baseOverrides(_partyRoutes(asked: asked), store: demoStore(owner: false)));
      expect(find.text('WITH THIS SUPPLIER'), findsNothing);
      expect(asked, isEmpty);
    });
  });

  group('purchase returns list', () {
    testWidgets('one tap narrows it to returns still waiting for a replacement', (tester) async {
      final queries = <Map<String, String>>[];
      await _pump(
        tester,
        '/purchase-returns',
        await baseOverrides({
          ...routes(),
          '/purchase-returns': (options) {
            queries.add(options.uri.queryParameters);
            final waiting = options.uri.queryParameters['status'] == 'awaiting_replacement';
            return page([
              {
                'id': 'pr1',
                'returnDate': _days(-3).toIso8601String(),
                'totalRefundAmount': 0,
                'status': 'awaiting_replacement',
                'type': 'replacement',
                'purchase': {'referenceNumber': 'PUR-221', 'partyName': 'Smart Tech Distribution'},
                'items': [{'itemId': 'i3', 'quantity': 1}],
              },
              if (!waiting)
                {
                  'id': 'pr0',
                  'returnDate': _days(-9).toIso8601String(),
                  'totalRefundAmount': 4500,
                  'status': 'completed',
                  'type': 'refund',
                  'purchase': {'referenceNumber': 'PUR-198', 'partyName': 'Dhaka Wholesale'},
                  'items': [{'itemId': 'i1', 'quantity': 1}],
                },
            ]);
          },
          '/purchase-returns/summary': (_) => {'data': {'totalRefund': 4500, 'totalCount': 2}},
        }),
      );
      expect(find.text('Dhaka Wholesale'), findsOneWidget);
      expect(queries.last.containsKey('status'), isFalse);

      await tester.tap(find.text('Awaiting replacement').first);
      await tester.pumpAndSettle();
      expect(queries.last['status'], 'awaiting_replacement');
      expect(queries.last['type'], 'replacement');
      expect(find.text('Dhaka Wholesale'), findsNothing);
      expect(find.text('Smart Tech Distribution'), findsOneWidget);

      // Tapping again shows everything.
      await tester.tap(find.text('Awaiting replacement').first);
      await tester.pumpAndSettle();
      expect(queries.last.containsKey('status'), isFalse);
      expect(find.text('Dhaka Wholesale'), findsOneWidget);
    });

    testWidgets('says so when no unit is waiting at a supplier', (tester) async {
      await _pump(
        tester,
        '/purchase-returns',
        await baseOverrides({
          ...routes(),
          '/purchase-returns': (_) => page(<Object>[]),
          '/purchase-returns/summary': (_) => {'data': {'totalRefund': 0, 'totalCount': 0}},
        }),
      );
      await tester.tap(find.text('Awaiting replacement'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing is waiting for a supplier'), findsOneWidget);
    });

    testWidgets('sales returns have no supplier filter', (tester) async {
      await _pump(
        tester,
        '/sales-returns',
        await baseOverrides({
          ...routes(),
          '/sales-returns': (_) => page(<Object>[]),
          '/sales-returns/summary': (_) => {'data': {'totalRefund': 0, 'totalCount': 0}},
        }),
      );
      expect(find.text('Awaiting replacement'), findsNothing);
    });
  });
}
