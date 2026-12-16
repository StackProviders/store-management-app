// Warranty stock (docs/RETURNS_WARRANTY_PLAN.md §3.3): the supplier exchange
// register. A unit sent to a supplier is pending until their replacement is
// received into stock, which completes it. The server derives every row and
// decides what is late — these tests check the page shows it, asks for the
// right filter, and only offers the actions the role and the row allow.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/features/warranty/warranty_stock_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';


DateTime _days(int days) => DateTime.now().add(Duration(days: days));

Map<String, Object?> _row({
  String id = 'pr1:l1',
  String source = 'return',
  String status = 'sent',
  String? purchaseReturnId = 'pr1',
  String? claimId,
  String? claimNumber,
  String? customerName,
  String? customerPhone,
  String itemName = 'AC Remote',
  String supplierName = 'Smart Tech Distribution',
  int quantity = 1,
  int receivedQty = 0,
  String? serialNo,
  DateTime? expectedAt,
  DateTime? receivedAt,
  int daysOverdue = 0,
  int? turnaroundDays,
  bool canReceive = true,
  String? outcome,
  num creditAmount = 0,
}) => {
      'id': id,
      'source': source,
      'status': status,
      'purchaseReturnId': purchaseReturnId,
      'claimId': claimId,
      'claimNumber': claimNumber,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'supplierPartyId': status == 'pending' ? null : 'p9',
      'supplierName': supplierName.isEmpty ? null : supplierName,
      'referenceNumber': status == 'pending' ? null : 'PUR-221',
      'supplierClaimRef': null,
      'itemId': 'i3',
      'itemName': itemName,
      'quantity': quantity,
      'receivedQty': receivedQty,
      'serialNo': serialNo,
      'sentAt': status == 'pending' ? null : _days(-10).toIso8601String(),
      'since': _days(-10).toIso8601String(),
      'expectedAt': expectedAt?.toIso8601String(),
      'receivedAt': receivedAt?.toIso8601String(),
      'replacementPurchaseId': status == 'completed' ? 'pu9' : null,
      'overdue': daysOverdue > 0,
      'daysOverdue': daysOverdue,
      'turnaroundDays': turnaroundDays,
      'canReceive': canReceive,
      'canSettle': canReceive,
      'outcome': outcome ?? (status == 'completed' ? 'replaced' : null),
      'creditAmount': creditAmount,
      'canSendToSupplier': status == 'pending',
    };

final _defaultRows = <Map<String, Object?>>[
  _row(
    id: 'claim:wc9',
    source: 'claim',
    status: 'pending',
    purchaseReturnId: null,
    claimId: 'wc9',
    claimNumber: 'WC-1050',
    customerName: 'Rina',
    itemName: 'Smart Switch',
    supplierName: '',
    serialNo: 'SN-BROKEN',
    canReceive: false,
  ),
  _row(
    id: 'pr1:l1',
    claimId: 'wc2',
    claimNumber: 'WC-1043',
    customerName: 'Karim',
    customerPhone: '01811-223344',
    serialNo: 'SN-OLD',
    expectedAt: _days(-3),
    daysOverdue: 3,
  ),
  _row(id: 'pr2:l1', purchaseReturnId: 'pr2', itemName: 'Ceiling Fan', quantity: 2, expectedAt: _days(5)),
  _row(
    id: 'pr3:l1',
    status: 'completed',
    purchaseReturnId: 'pr3',
    itemName: 'Smart LED Bulb',
    receivedQty: 1,
    receivedAt: _days(-2),
    turnaroundDays: 8,
    canReceive: false,
  ),
];

Map<String, Object> _summary({
  int pending = 1,
  int sent = 3,
  int overdue = 1,
  int completed = 1,
  int? recoveryRate = 50,
  int suppliers = 1,
}) => {
      'data': {
        'pending': pending,
        'sent': sent,
        'overdue': overdue,
        'completed': completed,
        'dueBack': 2,
        'recoveryRate': recoveryRate,
        'suppliers': suppliers,
        'averageTurnaroundDays': 8,
      },
    };

Map<String, Object Function(RequestOptions)> _stockRoutes({
  List<Map<String, Object?>>? rows,
  Map<String, Object>? summary,
  List<String>? asked,
  List<Map<String, Object?>>? posted,
}) => {
      ...routes(),
      '/warranty/stock': (options) {
        asked?.add(options.uri.query);
        final status = options.uri.queryParameters['status'];
        final search = (options.uri.queryParameters['search'] ?? '').toLowerCase();
        // The server filters; the fake does the same so the tabs are real.
        final all = rows ?? _defaultRows;
        final shown = all.where((r) {
          if (status == 'overdue' && r['overdue'] != true) return false;
          if (status != null && status != 'overdue' && r['status'] != status) return false;
          return search.isEmpty || (r['itemName'] as String).toLowerCase().contains(search);
        }).toList();
        return {
          'data': shown,
          'meta': {'total': shown.length, 'limit': 20, 'offset': 0, 'hasMore': false},
        };
      },
      '/warranty/stock/summary': (_) => summary ?? _summary(),
      '/warranty/stock/send': (options) {
        posted?.add((options.data as Map).cast<String, Object?>());
        return {'data': {'sent': 1}};
      },
      '/warranty/stock/undo': (options) {
        posted?.add((options.data as Map).cast<String, Object?>());
        return {'data': {'at': 'supplier'}};
      },
    };

/// The register inside a tiny real router, so a tap that opens a claim, a
/// return or the send-to-supplier form lands on a page that says which one.
Future<void> _pump(
  WidgetTester tester,
  List<Object> overrides, {
  String location = '/warranty/stock',
}) async {
  tester.view.physicalSize = const Size(412, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/warranty/stock',
        builder: (_, state) => WarrantyStockScreen(initialStatus: state.uri.queryParameters['status']),
      ),
      GoRoute(path: '/warranty/claims/:id', builder: (_, state) => Scaffold(body: Text('claim page ${state.pathParameters['id']}'))),
      GoRoute(path: '/warranty/received', builder: (_, state) => Scaffold(body: Text('settle ${state.uri.query}'))),
      GoRoute(path: '/purchases/:id', builder: (_, state) => Scaffold(body: Text('purchase page ${state.pathParameters['id']}'))),
      GoRoute(path: '/purchase-returns/new', builder: (_, state) => Scaffold(body: Text('new return ${state.uri.query}'))),
      GoRoute(path: '/purchase-returns/:id', builder: (_, state) => Scaffold(body: Text('return page ${state.pathParameters['id']}'))),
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

/// Tap a filter tab. The bar scrolls sideways on a phone, so the later tabs
/// have to be brought into view first.
Future<void> _tapTab(WidgetTester tester, String label) async {
  final pill = find.descendant(of: find.byType(FilterPill), matching: find.text(label));
  // The bar lays out lazily, so a later tab is not built until it is scrolled
  // to: find the bar's own (horizontal) scrollable and walk it.
  final bar = find.descendant(of: find.byType(FilterBar), matching: find.byType(Scrollable));
  if (pill.evaluate().isEmpty) {
    await tester.scrollUntilVisible(pill, 150, scrollable: bar);
    await tester.pumpAndSettle();
  }
  expect(pill, findsOneWidget);
  await tester.ensureVisible(pill);
  await tester.pumpAndSettle();
  await tester.tap(pill);
  await tester.pumpAndSettle();
}

/// A real viewer: may read the register, may not send or receive anything.
/// (`demoStore(role: 'viewer')` carries the seller's permissions, which include
/// `warranty:update`, so it cannot stand in for one here.)
StoreContext _readOnly() => StoreContext(
      id: 's1',
      name: 'Shakib Electronics',
      role: 'viewer',
      memberId: 'm1',
      permissions: const {
        'warranty': ['read'],
        'purchase': ['read'],
        'items': ['read'],
        'sales': ['read'],
        'parties': ['read'],
      },
      viewPurchasePrice: false,
      manageAllSales: false,
      itemSettings: ItemSettings.fromJson(const {}),
    );

void main() {
  group('the warranty stock register', () {
    testWidgets('lists units at a supplier, late ones first, pending by default', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));

      expect(find.text('Warranty stock'), findsOneWidget);
      // The overdue unit, its customer and serial, before the one not yet due.
      expect(find.text('AC Remote'), findsOneWidget);
      expect(find.text('3 days late'), findsOneWidget);
      expect(find.textContaining('Smart Tech Distribution · SN-OLD · For Karim'), findsOneWidget);
      expect(find.text('Ceiling Fan × 2'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('AC Remote')).dy,
        lessThan(tester.getTopLeft(find.text('Ceiling Fan × 2')).dy),
      );
      // Each row says where its unit is. (Scoped to the chips: the tabs
      // carry the same words.)
      Finder chip(String label) =>
          find.descendant(of: find.byType(StatusChip), matching: find.text(label));
      expect(chip('Pending'), findsOneWidget);
      expect(chip('At supplier'), findsNWidgets(2));
      // A finished one says how it ended.
      expect(chip('Gave another'), findsOneWidget);
    });

    testWidgets('shows how much is out, how much came back and the recovery rate', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));

      expect(find.text('In your shop'), findsWidgets);
      expect(find.text('At the supplier'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Overdue'), findsWidgets);
      expect(
        find.text('50% of units due back have come back · 1 supplier(s) holding stock now'),
        findsOneWidget,
      );
    });

    testWidgets('asks the server for the tab that was tapped', (tester) async {
      final asked = <String>[];
      await _pump(tester, await baseOverrides(_stockRoutes(asked: asked)));
      expect(asked.first, isNot(contains('status=')));

      await _tapTab(tester, 'Completed');
      expect(asked.last, contains('status=completed'));
      expect(find.text('Smart LED Bulb'), findsOneWidget);
      expect(find.text('AC Remote'), findsNothing);

      await _tapTab(tester, 'Overdue');
      expect(asked.last, contains('status=overdue'));
      expect(find.text('AC Remote'), findsOneWidget);
      expect(find.text('Ceiling Fan × 2'), findsNothing);
    });

    testWidgets('opens on the tab a deep link names', (tester) async {
      await _pump(
        tester,
        await baseOverrides(_stockRoutes()),
        location: '/warranty/stock?status=overdue',
      );
      expect(find.text('AC Remote'), findsOneWidget);
      expect(find.text('Ceiling Fan × 2'), findsNothing);
    });

    testWidgets('searches by item', (tester) async {
      final asked = <String>[];
      await _pump(tester, await baseOverrides(_stockRoutes(asked: asked)));

      await tester.enterText(find.byType(TextField).first, 'ceiling');
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(asked.last, contains('search=ceiling'));
      expect(find.text('Ceiling Fan × 2'), findsOneWidget);
      expect(find.text('AC Remote'), findsNothing);
    });

    testWidgets('says what the register is for when it is empty', (tester) async {
      await _pump(
        tester,
        await baseOverrides(
          _stockRoutes(rows: const [], summary: _summary(pending: 0, sent: 0, completed: 0)),
        ),
      );
      expect(find.text('No warranty units to track'), findsOneWidget);
      expect(find.textContaining('lands here as pending'), findsOneWidget);
      // The empty state offers the one action that creates a row.
      expect(find.widgetWithText(FilledButton, 'Send to supplier'), findsOneWidget);
    });
  });

  group('one unit', () {
    testWidgets('tells the whole story: supplier, purchase, customer and dates', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('AC Remote'));
      await tester.pumpAndSettle();

      expect(find.text('Smart Tech Distribution'), findsWidgets);
      expect(find.text('PUR-221'), findsOneWidget);
      expect(find.text('S/N SN-OLD'), findsNothing);
      expect(find.text('SN-OLD'), findsOneWidget);
      expect(find.text('Karim'), findsOneWidget);
      expect(find.text('Sent to the supplier'), findsOneWidget);
      expect(find.text('Expected back'), findsOneWidget);
    });

    testWidgets('a completed unit shows what came back and how long it took', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('Smart LED Bulb'));
      await tester.pumpAndSettle();

      expect(find.text('Units received'), findsOneWidget);
      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.text('Turnaround'), findsOneWidget);
      expect(find.text('8 days'), findsOneWidget);
      // Nothing left to write down, and the purchase it came on is a tap away:
      // deleting that is what takes a replacement back.
      expect(find.widgetWithText(FilledButton, 'Write what came'), findsNothing);
      expect(find.text('This was a mistake'), findsNothing);
      await tester.tap(find.text('Open the purchase it came on'));
      await tester.pumpAndSettle();
      expect(find.text('purchase page pu9'), findsOneWidget);
    });

    testWidgets('says what else a supplier did, and takes it back when it was a mistake', (tester) async {
      final posted = <Map<String, Object?>>[];
      final credited = _row(
        status: 'completed',
        claimId: 'wc2',
        claimNumber: 'WC-1043',
        canReceive: false,
        receivedAt: _days(-1),
        outcome: 'credited',
        creditAmount: 2400,
      );
      await _pump(tester, await baseOverrides(_stockRoutes(rows: [credited], posted: posted)));
      expect(find.descendant(of: find.byType(StatusChip), matching: find.text('Took it off the account')), findsOneWidget);
      await tester.tap(find.text('AC Remote'));
      await tester.pumpAndSettle();
      expect(find.text('Taken off the account'), findsOneWidget);
      expect(find.textContaining('2,400'), findsOneWidget);
      expect(find.text('Units received'), findsNothing);

      await tester.tap(find.text('This was a mistake'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pumpAndSettle();
      expect(posted.single, {'claimId': 'wc2'});
    });

    testWidgets("a unit from a claim opens the customer's claim", (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('AC Remote'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open WC-1043'));
      await tester.pumpAndSettle();
      expect(find.text('claim page wc2'), findsOneWidget);
    });

    testWidgets('a unit with no claim opens the return it went out on', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('Ceiling Fan × 2'));
      await tester.pumpAndSettle();
      final openReturn = find.widgetWithText(OutlinedButton, 'Open the return');
      expect(openReturn, findsOneWidget);
      await tester.tap(openReturn);
      await tester.pumpAndSettle();
      expect(find.text('return page pr2'), findsOneWidget);
    });

    testWidgets('what the supplier did is written on one page, opened on this unit', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('AC Remote'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Write what came'));
      await tester.pumpAndSettle();
      expect(find.text('settle supplier=p9&unit=wc2'), findsOneWidget);
    });

    testWidgets('a role that cannot buy is shown the register but no way to change it', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes(), store: _readOnly()));

      expect(find.text('AC Remote'), findsOneWidget);
      expect(find.widgetWithText(FloatingActionButton, 'Send to supplier'), findsNothing);

      await tester.tap(find.text('AC Remote'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Write what came'), findsNothing);
    });

    testWidgets('a unit left behind after a swap says it is in the shop, with no supplier yet', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));

      // This is what was missing: replacing from stock settles the customer
      // and leaves the shop holding their broken unit.
      expect(find.text('Smart Switch'), findsOneWidget);
      expect(find.textContaining('In your shop · SN-BROKEN · For Rina'), findsOneWidget);

      await tester.tap(find.text('Smart Switch'));
      await tester.pumpAndSettle();
      expect(find.text('Where it is'), findsOneWidget);
      expect(find.text('In hand since'), findsOneWidget);
      expect(find.text('Sent to the supplier'), findsNothing);
      // Nothing to receive until it has been sent.
      expect(find.widgetWithText(FilledButton, 'Write what came'), findsNothing);
    });

    testWidgets('draws the three steps so the shop can see where a unit has got to', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));

      await tester.tap(find.text('Smart Switch'));
      await tester.pumpAndSettle();
      // The whole loop is on screen, with the next move spelled out.
      expect(find.text('Pending'), findsWidgets);
      expect(find.text('At supplier'), findsWidgets);
      expect(find.text('Completed'), findsWidgets);
      expect(find.text('This unit is on your shelf. Send it to its supplier to be exchanged.'), findsOneWidget);

      // A fresh tree each time: the open sheet covers the list.
      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('Ceiling Fan × 2'));
      await tester.pumpAndSettle();
      expect(find.text('The supplier has it. Receive their replacement when it arrives.'), findsOneWidget);

      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('Smart LED Bulb'));
      await tester.pumpAndSettle();
      expect(find.textContaining('replacement is in your stock'), findsOneWidget);
    });

    testWidgets('a late unit says how late instead of the next step', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('AC Remote'));
      await tester.pumpAndSettle();
      expect(find.text('3 days late'), findsWidgets);
    });

    testWidgets('sending that unit on asks for the supplier and posts its claim', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pump(tester, await baseOverrides(_stockRoutes(posted: posted)));

      await tester.tap(find.text('Smart Switch'));
      await tester.pumpAndSettle();
      expect(find.textContaining('added to your stock'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Send to supplier'));
      await tester.pumpAndSettle();

      // Nobody knows who this one was bought from: the picker comes first.
      await tester.tap(find.text('Smart Tech Distribution').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Send to supplier'));
      await tester.pumpAndSettle();

      expect(posted, hasLength(1));
      expect(posted.single['claimIds'], ['wc9']);
      expect(posted.single['supplierPartyId'], isA<String>().having((id) => id.isNotEmpty, 'set', true));
      // And the list that goes with it.
      expect(find.text('Give this list with the goods, so nothing goes missing.'), findsOneWidget);
    });

    testWidgets('a role that cannot update warranty cannot send a unit on', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes(), store: _readOnly()));
      await tester.tap(find.text('Smart Switch'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Send to supplier'), findsNothing);
    });

    testWidgets('send to supplier opens the purchase return on the replacement type', (tester) async {
      await _pump(tester, await baseOverrides(_stockRoutes()));
      await tester.tap(find.text('Send to supplier'));
      await tester.pumpAndSettle();
      expect(find.text('new return type=replacement'), findsOneWidget);
    });
  });
}
