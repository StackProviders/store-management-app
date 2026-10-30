// Warranty service (docs/RETURNS_WARRANTY_PLAN.md): the coverage gate, the
// stock queue and the handover, driven through the real screens against canned
// API responses. The server owns the rules — these tests check the app asks the
// right questions and sends the right calls.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/features/warranty/claim_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

DateTime _ago(int days) => DateTime.now().subtract(Duration(days: days));

/// The server's status machine (`CLAIM_TRANSITIONS` in lib/warranty.ts), as it
/// arrives on a claim's `nextStatuses`.
const _next = {
  'open': ['in_repair', 'awaiting_stock', 'with_supplier', 'resolved', 'rejected', 'cancelled'],
  'in_repair': ['resolved', 'awaiting_stock', 'with_supplier', 'rejected', 'cancelled'],
  'awaiting_stock': ['ready_for_handover', 'with_supplier', 'resolved', 'rejected', 'cancelled'],
  'with_supplier': ['awaiting_stock', 'ready_for_handover', 'resolved', 'rejected', 'cancelled'],
  'ready_for_handover': ['resolved', 'awaiting_stock', 'rejected', 'cancelled'],
};

Map<String, Object?> _claim({
  String id = 'wc1',
  String number = 'WC-1001',
  String status = 'open',
  String coverage = 'in_warranty',
  int available = 2,
  List<String> serials = const ['SN-NEW-1', 'SN-NEW-2'],
  DateTime? promisedDate,
  String? replacementSerialNo,
  String? resolution,
  String? purchaseReturnId,
  bool canSendToSupplier = false,
  String supplierState = 'none',
}) => {
      'id': id,
      'claimNumber': number,
      'status': status,
      'nextStatuses': _next[status] ?? const <String>[],
      'canSendToSupplier': canSendToSupplier,
      'supplierState': supplierState,
      'resolution': resolution,
      'purchaseReturnId': purchaseReturnId,
      'handedOverAt': replacementSerialNo == null ? null : _ago(0).toIso8601String(),
      'coverage': coverage,
      'saleId': 'sa3',
      'saleItemId': 'line-1',
      'invoiceNumber': 'INV-1046',
      'itemId': 'i3',
      'itemName': 'Smart LED Bulb',
      'serialNo': 'SN-OLD-1',
      'quantity': 1,
      'customerName': 'Karim Traders',
      'customerPhone': '01711000000',
      'issue': 'Flickers after two months',
      'accessories': 'Box',
      'images': <String>[],
      'soldAt': _ago(20).toIso8601String(),
      'expiryDate': DateTime.now().add(const Duration(days: 345)).toIso8601String(),
      'warrantyLabel': '1 Year',
      'warrantyDays': 365,
      'repairCost': 0,
      'priority': 'normal',
      'replacementQty': 1,
      'replacementSerialNo': replacementSerialNo,
      'promisedDate': promisedDate?.toIso8601String(),
      'createdAt': _ago(1).toIso8601String(),
      'events': [
        {'id': 'e1', 'type': 'opened', 'toStatus': 'open', 'note': 'Flickers after two months', 'createdAt': _ago(1).toIso8601String()},
      ],
      'replacement': {
        'itemId': 'i3',
        'itemName': 'Smart LED Bulb',
        'currentStock': available + 1,
        'reservedStock': 1,
        'available': available,
        'serials': serials,
        'waitingAhead': 0,
      },
      'sale': {'id': 'sa3', 'invoiceNumber': 'INV-1046', 'total': 24000},
    };

Map<String, Object> _summary({int ready = 1, int awaiting = 2, int supplier = 0, int overdue = 1}) => {
      'data': {
        'open': 3,
        'inRepair': 0,
        'awaitingStock': awaiting,
        'withSupplier': supplier,
        'readyForHandover': ready,
        'resolved': 5,
        'rejected': 0,
        'cancelled': 0,
        'overdue': overdue,
        'replacementCount': 4,
        'averageTurnaroundDays': 2.5,
      },
    };

Map<String, Object> _eligibility({
  String coverage = 'in_warranty',
  int available = 2,
  List<String>? serials,
  int daysRemaining = 345,
  bool canClaim = true,
  bool canOverride = true,
  String? blockedReason,
  Map<String, Object?>? openClaim,
}) => {
      'data': {
        'query': 'SN-OLD-1',
        'claimsEnabled': true,
        'canOverride': canOverride,
        'lines': [
          {
            'saleId': 'sa3',
            'saleItemId': 'line-1',
            'invoiceNumber': 'INV-1046',
            'invoiceDate': _ago(20).toIso8601String(),
            'itemId': 'i3',
            'itemName': 'Smart LED Bulb',
            'serialNo': 'SN-OLD-1',
            'quantity': 1,
            'unitPrice': 1200,
            'partyId': 'p3',
            'customerName': 'Karim Traders',
            'customerPhone': '01711000000',
            'warrantyLabel': '1 Year',
            'warrantyDays': 365,
            'expiryDate': DateTime.now().add(Duration(days: daysRemaining)).toIso8601String(),
            'daysRemaining': daysRemaining,
            'coverage': coverage,
            'warrantyStatus': coverage == 'in_warranty' ? 'active' : 'expired',
            'returnedQty': 0,
            'claimableQty': 1,
            'openClaim': openClaim,
            'pastClaims': <Object>[],
            'replacement': {
              'itemId': 'i3',
              'itemName': 'Smart LED Bulb',
              'currentStock': available,
              'reservedStock': 0,
              'available': available,
              'serials': serials ?? (available > 0 ? ['SN-NEW-1'] : <String>[]),
              'waitingAhead': available > 0 ? 0 : 1,
            },
            'canClaim': canClaim,
            'blockedReason': blockedReason,
          },
        ],
      },
    };

Future<void> _pump(WidgetTester tester, Widget screen, List<Object> overrides) async {
  // A phone-shaped surface: the default 800x600 test window is shorter than
  // any real device and makes long cards look like overflow bugs.
  tester.view.physicalSize = const Size(412, 892);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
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
  await tester.pumpAndSettle();
}

/// The new-claim screen inside a tiny real router: after opening a claim it
/// pops itself and pushes the claim page.
Future<void> _pumpNewClaim(WidgetTester tester, List<Object> overrides) async {
  tester.view.physicalSize = const Size(412, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/warranty/claims/new',
    routes: [
      GoRoute(
        path: '/warranty/claims',
        builder: (_, _) => const Scaffold(body: Text('claims list')),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const NewClaimScreen(initialQuery: 'SN-OLD-1')),
          GoRoute(path: ':id', builder: (_, state) => Scaffold(body: Text('claim page ${state.pathParameters['id']}'))),
        ],
      ),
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

/// Fakes the claim endpoints a new claim touches, recording every POST.
Map<String, Object Function(RequestOptions)> _openFlowRoutes(Map<String, Object> eligibility, Map<String, Object?> posted) => {
      '/warranty/claims/eligibility': (_) => eligibility,
      '/warranty/claims': (options) {
        posted['/warranty/claims'] = options.data;
        return {'data': {'id': 'wc9', 'claimNumber': 'WC-1009'}};
      },
      '/warranty/claims/wc9/replace': (options) {
        posted['/warranty/claims/wc9/replace'] = options.data;
        return {'data': _claim(id: 'wc9', status: 'resolved')};
      },
    };

Future<void> _describeAndOpen(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Problem the customer reported (optional)'),
    'No power',
  );
  await tester.tap(find.widgetWithText(FilledButton, 'Open claim'));
  await tester.pumpAndSettle();
}

void main() {
  group('claims list', () {
    testWidgets('leads with what the shop owes and lists each claim', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/summary': (_) => _summary(),
        '/warranty/claims': (_) => page([_claim(status: 'ready_for_handover')]),
      });

      await _pump(tester, const ClaimsListScreen(), overrides);

      expect(find.text('Ready to hand over'), findsWidgets);
      expect(find.text('Smart LED Bulb'), findsOneWidget);
      expect(find.textContaining('WC-1001'), findsOneWidget);
      // The overdue tile only appears when something is actually overdue.
      expect(find.text('Overdue'), findsWidgets);
    });

    testWidgets('a resolved claim says where its broken unit is, not just Resolved', (tester) async {
      // The complaint: WC-1001 read "Resolved" for ever, even after its unit
      // went out to the supplier.
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/summary': (_) => _summary(ready: 0, awaiting: 0, overdue: 0),
        '/warranty/claims': (_) => page([
              _claim(id: 'wc1', status: 'resolved', resolution: 'replaced', replacementSerialNo: 'SN-1', supplierState: 'to_send'),
              _claim(id: 'wc2', number: 'WC-1002', status: 'resolved', resolution: 'replaced', replacementSerialNo: 'SN-2', supplierState: 'with_supplier'),
              _claim(id: 'wc3', number: 'WC-1003', status: 'resolved', resolution: 'replaced', replacementSerialNo: 'SN-3', supplierState: 'received'),
              _claim(id: 'wc4', number: 'WC-1004', status: 'resolved', resolution: 'repaired', replacementSerialNo: 'SN-4'),
            ]),
      });
      await _pump(tester, const ClaimsListScreen(), overrides);

      Finder chip(String label) => find.descendant(of: find.byType(StatusChip), matching: find.text(label));
      expect(chip('Resolved'), findsNWidgets(4));
      // Each one also says what its unit is doing.
      expect(chip('Pending'), findsOneWidget);
      expect(chip('At supplier'), findsOneWidget);
      expect(chip('Replacement received'), findsOneWidget);
      // A repaired unit went back to the customer: nothing to recover.
      expect(chip('Resolved').evaluate().length, 4);
    });

    testWidgets('the supplier tab asks by the supplier side, not the status', (tester) async {
      final asked = <Map<String, dynamic>>[];
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/summary': (_) => _summary(ready: 0, awaiting: 0, overdue: 0),
        '/warranty/claims': (options) {
          asked.add(Map<String, dynamic>.of(options.queryParameters));
          return page(const []);
        },
      });

      await _pump(tester, const ClaimsListScreen(), overrides);
      final pill = find.widgetWithText(FilterPill, 'With supplier');
      await tester.scrollUntilVisible(
        pill,
        150,
        scrollable: find.descendant(of: find.byType(FilterBar), matching: find.byType(Scrollable)),
      );
      await tester.pumpAndSettle();
      await tester.tap(pill);
      await tester.pumpAndSettle();

      // A resolved claim whose unit is out would be missed by a status filter.
      expect(asked.last['supplierState'], 'with_supplier');
      expect(asked.last.containsKey('status'), isFalse);
    });

    testWidgets('a status tab asks the server for just those statuses', (tester) async {
      final asked = <Map<String, dynamic>>[];
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/summary': (_) => _summary(ready: 0, awaiting: 0, overdue: 0),
        '/warranty/claims': (options) {
          asked.add(Map<String, dynamic>.of(options.queryParameters));
          return page([_claim(status: 'awaiting_stock')]);
        },
      });

      await _pump(tester, const ClaimsListScreen(), overrides);
      await tester.tap(find.widgetWithText(FilterPill, 'Open'));
      await tester.pumpAndSettle();

      expect(asked.last['status'], 'open,in_repair');
    });

    testWidgets('says so, kindly, when there is nothing to show', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/summary': (_) => _summary(ready: 0, awaiting: 0, overdue: 0),
        '/warranty/claims': (_) => page(const []),
      });

      await _pump(tester, const ClaimsListScreen(), overrides);

      expect(find.text('No warranty claims yet'), findsOneWidget);
      expect(find.text('Start claim'), findsOneWidget);
    });
  });

  group('the coverage gate', () {
    testWidgets('an in-warranty unit shows the days left and the free stock', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/eligibility': (_) => _eligibility(),
      });

      await _pump(tester, const NewClaimScreen(initialQuery: 'SN-OLD-1'), overrides);

      expect(find.text('345 days of warranty left'), findsOneWidget);
      expect(find.text('2 available now'), findsOneWidget);
      expect(find.text('Open claim'), findsOneWidget);
      // No override section while the unit is covered.
      expect(find.text('Accept outside warranty'), findsNothing);
    });

    testWidgets('an expired unit asks for a reason before it can be accepted', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/eligibility': (_) => _eligibility(
              coverage: 'out_of_warranty',
              daysRemaining: -12,
              canClaim: false,
              blockedReason: 'Warranty ended 12 day(s) ago.',
            ),
      });

      await _pump(tester, const NewClaimScreen(initialQuery: 'SN-OLD-1'), overrides);

      expect(find.text('Warranty ended 12 days ago'), findsOneWidget);
      // The override section sits below the fold.
      await tester.scrollUntilVisible(
        find.text('Accept outside warranty'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Accept outside warranty'), findsOneWidget);
      expect(find.text('Why are you accepting it?'), findsOneWidget);
    });

    testWidgets('a seller cannot take an expired unit when the store wants a manager', (tester) async {
      final overrides = await baseOverrides(
        {
          ...routes(),
          '/warranty/claims/eligibility': (_) => _eligibility(
                coverage: 'out_of_warranty',
                daysRemaining: -12,
                canClaim: false,
                canOverride: false,
                blockedReason: 'Warranty ended 12 day(s) ago.',
              ),
        },
        store: demoStore(owner: false),
      );

      await _pump(tester, const NewClaimScreen(initialQuery: 'SN-OLD-1'), overrides);

      // The unit is listed with the reason, but cannot be picked.
      expect(find.textContaining('Warranty ended 12 day(s) ago.'), findsOneWidget);
      await tester.tap(find.text('Smart LED Bulb'));
      await tester.pumpAndSettle();
      expect(find.text('Open claim'), findsNothing);
      expect(find.text('Accept outside warranty'), findsNothing);
    });

    testWidgets('nothing found is said plainly', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/eligibility': (_) => {
              'data': {'query': 'zzz', 'claimsEnabled': true, 'lines': <Object>[]},
            },
      });

      await _pump(tester, const NewClaimScreen(initialQuery: 'zzz'), overrides);

      expect(find.textContaining('Nothing found'), findsOneWidget);
    });
  });

  group('opening a claim', () {
    testWidgets('the shop then chooses what happens; deciding later sends nothing more', (tester) async {
      final posted = <String, Object?>{};
      final overrides = await baseOverrides({...routes(), ..._openFlowRoutes(_eligibility(), posted)});

      await _pumpNewClaim(tester, overrides);
      await _describeAndOpen(tester);

      expect(posted['/warranty/claims'], containsPair('saleItemId', 'line-1'));
      expect(posted['/warranty/claims'], containsPair('serialNo', 'SN-OLD-1'));
      // Nothing is handed out without the shop saying so.
      expect(find.text('What happens next?'), findsOneWidget);
      expect(find.text('Replace now · 2 available now'), findsOneWidget);
      expect(find.text('Send for repair'), findsOneWidget);
      await tester.tap(find.text('Decide later'));
      await tester.pumpAndSettle();

      expect(posted.keys, ['/warranty/claims']);
      expect(find.text('claim page wc9'), findsOneWidget);
    });

    testWidgets('opens a claim with nothing written down: the problem is optional', (tester) async {
      final posted = <String, Object?>{};
      final overrides = await baseOverrides({...routes(), ..._openFlowRoutes(_eligibility(), posted)});

      await _pumpNewClaim(tester, overrides);
      // Straight to Open claim, without typing the problem.
      await tester.tap(find.widgetWithText(FilledButton, 'Open claim'));
      await tester.pumpAndSettle();

      final body = posted['/warranty/claims'] as Map<String, Object?>?;
      expect(body, isNotNull);
      expect(body, containsPair('saleItemId', 'line-1'));
      // An empty box sends no issue at all rather than an empty string.
      expect(body!.containsKey('issue'), isFalse);
      expect(find.text('What happens next?'), findsOneWidget);
    });

    testWidgets('replacing an item without serials hands over any unit', (tester) async {
      final posted = <String, Object?>{};
      final overrides = await baseOverrides({
        ...routes(),
        ..._openFlowRoutes(_eligibility(serials: const []), posted),
      });

      await _pumpNewClaim(tester, overrides);
      await _describeAndOpen(tester);
      await tester.tap(find.text('Replace now · 2 available now'));
      await tester.pumpAndSettle();

      expect(posted['/warranty/claims/wc9/replace'], isNot(contains('replacementSerialNo')));
      expect(find.text('claim page wc9'), findsOneWidget);
    });

    testWidgets('with no free stock the choice is to wait, not to replace', (tester) async {
      final posted = <String, Object?>{};
      final overrides = await baseOverrides({...routes(), ..._openFlowRoutes(_eligibility(available: 0), posted)});

      await _pumpNewClaim(tester, overrides);
      await _describeAndOpen(tester);

      expect(find.textContaining('Replace now'), findsNothing);
      expect(find.text('Wait for stock'), findsOneWidget);
    });
  });

  group('claim actions', () {
    ({ClaimAction? primary, List<ClaimAction> more}) actions(
      Map<String, Object?> claim, {
      bool canUpdate = true,
      bool canManage = true,
      bool canDelete = true,
      bool canReceive = true,
    }) =>
        claimActionsFor(claim.cast(), canUpdate: canUpdate, canManage: canManage, canDelete: canDelete, canReceive: canReceive);

    test('only moves the server allows: a waiting claim is never sent for repair', () {
      final waiting = actions(_claim(status: 'awaiting_stock', available: 0));
      expect(waiting.primary, ClaimAction.supplier);
      expect(waiting.more, isNot(contains(ClaimAction.repair)));
      expect(waiting.more, isNot(contains(ClaimAction.queue)));

      final ready = actions(_claim(status: 'ready_for_handover'));
      expect(ready.primary, ClaimAction.fulfill);
      expect(ready.more, containsAll([ClaimAction.queue, ClaimAction.refund, ClaimAction.cancel]));
      expect(ready.more, isNot(contains(ClaimAction.supplier)));
    });

    test('a unit with the supplier is received on its return, never sent twice', () {
      final withReturn = actions(_claim(status: 'with_supplier', available: 0, purchaseReturnId: 'pr1'));
      expect(withReturn.primary, ClaimAction.receive);
      expect(withReturn.more, isNot(contains(ClaimAction.supplier)));

      expect(actions(_claim(status: 'with_supplier', available: 0)).primary, isNull);
      expect(actions(_claim(status: 'with_supplier', available: 0, purchaseReturnId: 'pr1'), canReceive: false).primary, isNull);
    });

    test('refunds are for owners and managers; a viewer gets nothing', () {
      expect(actions(_claim(), canManage: false, canDelete: false).more, isNot(contains(ClaimAction.refund)));
      final viewer = actions(_claim(), canUpdate: false, canManage: false, canDelete: false);
      expect(viewer.primary, isNull);
      expect(viewer.more, isEmpty);
    });

    test('a swap from stock leaves the broken unit to send on, ahead of the slip', () {
      // The customer is finished; their unit is not. This is the step that was
      // missing: the claim is resolved, so the status machine offers nothing.
      final held = actions(_claim(
        status: 'resolved',
        resolution: 'replaced',
        replacementSerialNo: 'SN-NEW-2',
        canSendToSupplier: true,
      ));
      expect(held.primary, ClaimAction.supplier);
      // The slip is still reachable, just not the headline.
      expect(held.more, contains(ClaimAction.slip));

      // A role that cannot update warranty is offered the slip instead.
      final readOnly = actions(
        _claim(status: 'resolved', resolution: 'replaced', replacementSerialNo: 'SN-NEW-2', canSendToSupplier: true),
        canUpdate: false,
      );
      expect(readOnly.primary, ClaimAction.slip);
      expect(readOnly.more, isNot(contains(ClaimAction.supplier)));
    });

    test('a handed-over claim offers its slip, and an owner may still delete it (the server undoes it)', () {
      final done = actions(_claim(status: 'resolved', resolution: 'replaced', replacementSerialNo: 'SN-NEW-2'));
      expect(done.primary, ClaimAction.slip);
      expect(done.more, [ClaimAction.delete]);

      expect(actions(_claim(status: 'resolved', resolution: 'replaced', replacementSerialNo: 'SN-NEW-2'), canDelete: false).more, isEmpty);
    });
  });

  group('claim detail', () {
    testWidgets('a ready claim says to hand it over, and fulfill carries the serial', (tester) async {
      final posted = <String, Object?>{};
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/wc1': (_) => {'data': _claim(status: 'ready_for_handover')},
        '/warranty/claims/wc1/fulfill': (options) {
          posted['path'] = '/warranty/claims/wc1/fulfill';
          posted['body'] = options.data;
          posted['key'] = options.headers['Idempotency-Key'];
          return {'data': _claim(status: 'resolved', replacementSerialNo: 'SN-NEW-2')};
        },
      });

      await _pump(tester, const ClaimDetailScreen(id: 'wc1'), overrides);

      expect(find.text('Stock arrived — hand it to the customer.'), findsOneWidget);
      expect(find.text('Hand over now'), findsOneWidget);

      await tester.tap(find.text('Hand over now'));
      await tester.pumpAndSettle();
      // Serial-tracked item: the exact unit is picked before anything is sent.
      expect(find.text('Pick serial'), findsOneWidget);
      await tester.tap(find.text('SN-NEW-2'));
      await tester.pumpAndSettle();

      expect(posted['path'], '/warranty/claims/wc1/fulfill');
      expect(posted['body'], containsPair('replacementSerialNo', 'SN-NEW-2'));
      expect(posted['key'], isNotNull);
    });

    testWidgets('with no free stock the primary action is the queue', (tester) async {
      final posted = <String, Object?>{};
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/wc1': (_) => {'data': _claim(available: 0, serials: const [])},
        '/warranty/claims/wc1/queue': (options) {
          posted['body'] = options.data;
          return {'data': _claim(status: 'awaiting_stock', available: 0)};
        },
      });

      await _pump(tester, const ClaimDetailScreen(id: 'wc1'), overrides);

      expect(find.text('Wait for stock'), findsOneWidget);
      await tester.tap(find.text('Wait for stock'));
      await tester.pumpAndSettle();
      // The sheet explains what waiting means, then queues it.
      expect(find.textContaining('The claim waits'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Wait for stock').last);
      await tester.pumpAndSettle();

      expect(posted['body'], isNotNull);
    });

    testWidgets('a seller gets the counter actions, not the delete', (tester) async {
      final overrides = await baseOverrides(
        {
          ...routes(),
          '/warranty/claims/wc1': (_) => {'data': _claim(status: 'resolved')},
        },
        store: demoStore(owner: false),
      );

      await _pump(tester, const ClaimDetailScreen(id: 'wc1'), overrides);

      expect(find.text('Delete claim'), findsNothing);
      expect(find.text('Resolved'), findsWidgets);
    });

    testWidgets('an owner can delete a closed claim', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/wc1': (_) => {'data': _claim(status: 'rejected')},
      });

      await _pump(tester, const ClaimDetailScreen(id: 'wc1'), overrides);
      await tester.tap(find.byTooltip('Claim actions'));
      await tester.pumpAndSettle();

      expect(find.text('Delete claim'), findsOneWidget);
    });

    testWidgets('the timeline and the unit are on screen', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/warranty/claims/wc1': (_) => {'data': _claim()},
      });

      await _pump(tester, const ClaimDetailScreen(id: 'wc1'), overrides);

      expect(find.text('Flickers after two months'), findsWidgets);
      expect(find.text('S/N SN-OLD-1'), findsOneWidget);
      expect(find.text('Karim Traders'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Timeline'), 250, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('Timeline'), findsOneWidget);
    });
  });
}
