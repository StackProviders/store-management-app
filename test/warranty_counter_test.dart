// Warranty at the counter (NEXT_TASKS ৪৪): the one page in the menu, and the
// page a returned item is taken in on. The server decides coverage, stock and
// what a move does; these tests check the app asks the right questions, sends
// one call, and offers only what the role may do.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/warranty/take_in_screen.dart';
import 'package:store_management_app/features/warranty/warranty_home_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

DateTime _ago(int days) => DateTime.now().subtract(Duration(days: days));

Map<String, Object?> _unit({
  String serial = 'SN-1',
  String coverage = 'in_warranty',
  int days = 213,
  int available = 2,
  List<String> serials = const ['SN-8', 'SN-9'],
  int claimable = 1,
  num quantity = 1,
  Map<String, Object?>? openClaim,
}) => {
      'saleId': 'sa3',
      'saleItemId': 'line-1',
      'invoiceNumber': 'INV-A-1',
      'invoiceDate': _ago(152).toIso8601String(),
      'itemId': 'i3',
      'itemName': 'Archer C6',
      'serialNo': serial.isEmpty ? null : serial,
      'quantity': quantity,
      'customerName': 'Rahim',
      'customerPhone': '01712000001',
      'warrantyLabel': '1 Year',
      'warrantyDays': coverage == 'none' ? 0 : 365,
      'daysRemaining': days,
      'coverage': coverage,
      'claimableQty': claimable,
      'openClaim': openClaim,
      'pastClaims': <Object>[],
      'replacement': {
        'itemId': 'i3',
        'itemName': 'Archer C6',
        'available': available,
        'serials': available > 0 ? serials : <String>[],
      },
    };

Map<String, Object> _answer(List<Map<String, Object?>> units, {bool canOverride = true}) => {
      'data': {'claimsEnabled': true, 'canOverride': canOverride, 'lines': units},
    };

/// The screens inside a small real router, with a page under them to go back to.
Future<void> _pump(WidgetTester tester, List<Object> overrides, {String location = '/warranty/claims/new?q=SN-1'}) async {
  tester.view.physicalSize = const Size(412, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/start',
    routes: [
      GoRoute(path: '/start', builder: (_, _) => const Scaffold(body: Text('start'))),
      GoRoute(path: '/warranty', builder: (_, _) => const WarrantyHomeScreen()),
      GoRoute(
        path: '/warranty/claims/new',
        builder: (_, s) => TakeInScreen(
          initialQuery: s.uri.queryParameters['q'],
          saleId: s.uri.queryParameters['saleId'],
          saleItemId: s.uri.queryParameters['line'],
        ),
      ),
      GoRoute(path: '/warranty/claims/:id', builder: (_, s) => Scaffold(body: Text('claim page ${s.pathParameters['id']}'))),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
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
  router.push(location).ignore();
  await tester.pumpAndSettle();
}

/// Records every claim opened, and answers as the server does.
Map<String, Object Function(RequestOptions)> _server(
  Map<String, Object> answer,
  List<Map<String, Object?>> posted, {
  String? status = 'resolved',
  List<Map<String, Object?>>? asked,
}) => {
      ...routes(),
      '/warranty/claims/eligibility': (options) {
        asked?.add({...options.queryParameters});
        return answer;
      },
      '/warranty/claims': (options) {
        posted.add((options.data as Map).cast<String, Object?>());
        return {
          'data': {'id': 'wc9', 'claimNumber': 'WC-1009', 'status': ?status},
        };
      },
      '/warranty/claims/wc9': (_) => {
            'data': {'id': 'wc9', 'claimNumber': 'WC-1009', 'itemName': 'Archer C6', 'status': 'resolved'},
          },
    };

void main() {
  group('taking an item in', () {
    testWidgets('a covered unit: how long is left, who bought it, and two ways on', (tester) async {
      final overrides = await baseOverrides(_server(_answer([_unit()]), []));
      await _pump(tester, overrides);

      expect(find.text('Under warranty'), findsOneWidget);
      expect(find.text('213 days left'), findsOneWidget);
      expect(find.textContaining('Rahim'), findsOneWidget);
      expect(find.text('INV-A-1'), findsOneWidget);
      expect(find.text('Replace it'), findsOneWidget);
      expect(find.text('2 in stock'), findsOneWidget);
      expect(find.text('Repair'), findsOneWidget);
    });

    testWidgets('replacing sends one call with the serial, and says what happened', (tester) async {
      final posted = <Map<String, Object?>>[];
      final overrides = await baseOverrides(_server(_answer([_unit()]), posted));
      await _pump(tester, overrides);

      await tester.tap(find.text("Won't turn on"));
      await tester.pump();
      await tester.tap(find.text('Replace it'));
      await tester.pumpAndSettle();
      // Which unit goes out is asked before anything is sent.
      await tester.tap(find.widgetWithText(FilledButton, 'Replace it'));
      await tester.pumpAndSettle();
      expect(find.text("Scan or choose the new one's serial"), findsOneWidget);
      await tester.enterText(fieldWithLabel('Serial of the new one'), 'sn-77');
      await tester.tap(find.widgetWithText(FilledButton, 'Replace it'));
      await tester.pumpAndSettle();
      expect(find.text('sn-77 is not in stock'), findsOneWidget);
      expect(posted, isEmpty);

      await tester.enterText(fieldWithLabel('Serial of the new one'), 'sn-9');
      await tester.tap(find.widgetWithText(FilledButton, 'Replace it'));
      await tester.pumpAndSettle();

      expect(posted, [
        {
          'saleId': 'sa3',
          'saleItemId': 'line-1',
          'serialNo': 'SN-1',
          'issue': "Won't turn on",
          'action': {'type': 'replace', 'replacementSerialNo': 'SN-9'},
        },
      ]);
      expect(find.text('Replaced'), findsOneWidget);
      expect(find.textContaining('WC-1009'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('start'), findsOneWidget);
    });

    testWidgets('a serial past the ones the server listed is the server\'s to judge', (tester) async {
      final posted = <Map<String, Object?>>[];
      final many = [for (var i = 0; i < 100; i++) 'SN-${1000 + i}'];
      final overrides = await baseOverrides(_server(_answer([_unit(available: 150, serials: many)]), posted));
      await _pump(tester, overrides);
      await tester.tap(find.text('Replace it'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('Serial of the new one'), 'SN-1149');
      await tester.tap(find.widgetWithText(FilledButton, 'Replace it'));
      await tester.pumpAndSettle();
      expect(posted.single['action'], {'type': 'replace', 'replacementSerialNo': 'SN-1149'});
    });

    testWidgets('typing lists what it finds; a whole code opens it, and Back returns to the search', (tester) async {
      final overrides = await baseOverrides(_server(_answer([_unit()]), []));
      await _pump(tester, overrides, location: '/warranty/claims/new');
      await tester.enterText(find.byType(TextField), 'SN');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('What will you do?'), findsNothing);
      expect(find.textContaining('Archer C6'), findsOneWidget);

      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('Under warranty'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('start'), findsNothing);
    });

    testWidgets('a look-up that could not be made can be made again', (tester) async {
      var offline = true;
      final overrides = await baseOverrides({
        ..._server(_answer([_unit()]), []),
        '/warranty/claims/eligibility': (options) {
          if (offline) throw DioException.connectionError(requestOptions: options, reason: 'offline');
          return _answer([_unit()]);
        },
      });
      await _pump(tester, overrides, location: '/warranty/claims/new?line=line-1');
      expect(find.text('Under warranty'), findsNothing);
      offline = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Under warranty'), findsOneWidget);
    });

    testWidgets('an item without serials is still confirmed, because stock moves', (tester) async {
      final posted = <Map<String, Object?>>[];
      final overrides = await baseOverrides(_server(_answer([_unit(serial: '', serials: const [])]), posted));
      await _pump(tester, overrides);

      await tester.tap(find.text('Replace it'));
      await tester.pumpAndSettle();
      expect(posted, isEmpty);
      expect(find.text('Serial of the new one'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Replace it'));
      await tester.pumpAndSettle();
      expect(posted.single['action'], {'type': 'replace'});
      expect(posted.single.containsKey('issue'), isFalse);
    });

    testWidgets('several of one thing: asks how many came back', (tester) async {
      final posted = <Map<String, Object?>>[];
      final overrides = await baseOverrides(
        _server(_answer([_unit(serial: '', serials: const [], quantity: 4, claimable: 4)]), posted, status: 'in_repair'),
      );
      await _pump(tester, overrides);

      expect(find.text('How many came back?'), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.add).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Repair'));
      await tester.pumpAndSettle();
      expect(posted.single, containsPair('quantity', 2));
      expect(posted.single['action'], {'type': 'repair'});
      expect(find.text('Taken in for repair'), findsOneWidget);
    });

    testWidgets('nothing in stock: give later takes the place of replace', (tester) async {
      final posted = <Map<String, Object?>>[];
      final overrides = await baseOverrides(_server(_answer([_unit(available: 0)]), posted, status: 'awaiting_stock'));
      await _pump(tester, overrides);

      expect(find.text('Replace it'), findsNothing);
      await tester.tap(find.text('Give later'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Wait for stock'));
      await tester.pumpAndSettle();
      expect(posted.single['action'], {'type': 'queue'});
      expect(find.text('On the waiting list'), findsOneWidget);
    });

    testWidgets('a line that sold several: pick the one that came back', (tester) async {
      final asked = <Map<String, Object?>>[];
      final overrides = await baseOverrides(_server(
        _answer([
          _unit(),
          _unit(serial: 'SN-2', openClaim: {'id': 'wc1', 'claimNumber': 'WC-1001', 'status': 'in_repair'}, claimable: 0),
          _unit(serial: 'SN-3', coverage: 'none', days: 0),
        ]),
        [],
        asked: asked,
      ));
      await _pump(tester, overrides, location: '/warranty/claims/new?line=line-1');

      // The line is named, not searched for by its invoice number.
      expect(asked.single, {'saleItemId': 'line-1'});
      expect(find.textContaining('SN-1'), findsOneWidget);
      expect(find.text('Already taken in as WC-1001'), findsOneWidget);
      expect(find.text('Sold without a warranty'), findsOneWidget);

      await tester.tap(find.textContaining('SN-2'));
      await tester.pumpAndSettle();
      expect(find.text('What will you do?'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Open WC-1001'));
      await tester.pumpAndSettle();
      expect(find.text('claim page wc1'), findsOneWidget);
    });

    testWidgets('warranty over: a manager may take it with a reason', (tester) async {
      final posted = <Map<String, Object?>>[];
      final overrides = await baseOverrides(
        _server(_answer([_unit(coverage: 'out_of_warranty', days: -35)]), posted, status: 'in_repair'),
      );
      await _pump(tester, overrides);

      expect(find.text('Warranty is over'), findsOneWidget);
      expect(find.text('It ended 35 days ago'), findsOneWidget);
      await tester.tap(find.text('Repair'));
      await tester.pumpAndSettle();
      expect(posted, isEmpty, reason: 'the reason comes first');
      await tester.enterText(fieldWithLabel('Why are you accepting it?'), 'Old customer');
      await tester.tap(find.text('Repair'));
      await tester.pumpAndSettle();
      expect(posted.single, containsPair('coverageOverrideReason', 'Old customer'));
    });

    testWidgets('warranty over: a seller is told who can, and offered nothing', (tester) async {
      final overrides = await baseOverrides(
        _server(_answer([_unit(coverage: 'out_of_warranty', days: -35)], canOverride: false), []),
        store: demoStore(owner: false),
      );
      await _pump(tester, overrides);
      expect(find.textContaining('Only an owner or manager'), findsOneWidget);
      expect(find.text('Replace it'), findsNothing);
      expect(find.text('Repair'), findsNothing);
    });

    for (final owner in [true, false]) {
      testWidgets('other ways for ${owner ? 'an owner' : 'a seller'}: refund only for who may give money back', (tester) async {
        final overrides = await baseOverrides(_server(_answer([_unit()]), []), store: demoStore(owner: owner));
        await _pump(tester, overrides);
        await tester.tap(find.text('Other ways'));
        await tester.pumpAndSettle();
        expect(find.text('Give another model'), findsOneWidget);
        expect(find.text('Refuse it'), findsOneWidget);
        expect(find.text('Refund'), owner ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('refusing needs the reason the customer is given', (tester) async {
      final posted = <Map<String, Object?>>[];
      final overrides = await baseOverrides(_server(_answer([_unit()]), posted, status: 'rejected'));
      await _pump(tester, overrides);
      await tester.tap(find.text('Other ways'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refuse it'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).last, 'Water damage');
      await tester.tap(find.widgetWithText(FilledButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(posted.single['action'], {'type': 'reject', 'reason': 'Water damage'});
      expect(find.text('Not taken, and written down'), findsOneWidget);
    });

    testWidgets('a server that only opened the claim: its own page has the rest', (tester) async {
      final overrides = await baseOverrides(_server(_answer([_unit(serial: '', serials: const [])]), [], status: null));
      await _pump(tester, overrides);
      await tester.tap(find.text('Repair'));
      await tester.pumpAndSettle();
      expect(find.text('claim page wc9'), findsOneWidget);
    });

    testWidgets('nothing found is said plainly', (tester) async {
      final overrides = await baseOverrides(_server(_answer([]), []));
      await _pump(tester, overrides);
      expect(find.textContaining('Nothing found'), findsOneWidget);
    });
  });

  group('the warranty page', () {
    Map<String, Object?> claim(String id, String status, {DateTime? promised}) => {
          'id': id,
          'claimNumber': 'WC-$id',
          'status': status,
          'itemName': 'Item $id',
          'customerName': 'Rahim',
          'quantity': 1,
          'promisedDate': promised?.toIso8601String(),
          'createdAt': _ago(3).toIso8601String(),
        };

    Map<String, Object Function(RequestOptions)> server({List<Map<String, Object?>>? asked}) => {
          ...routes(),
          '/warranty/claims/summary': (_) => {
                'data': {'open': 1, 'inRepair': 1, 'awaitingStock': 1, 'withSupplier': 0, 'readyForHandover': 1},
              },
          '/warranty/stock/summary': (_) => {
                'data': {'pending': 5, 'sent': 7, 'overdue': 1},
              },
          '/warranty/claims': (options) {
            asked?.add({...options.queryParameters});
            return page([
              claim('1', 'ready_for_handover'),
              claim('2', 'in_repair'),
              claim('3', 'awaiting_stock', promised: _ago(2)),
              claim('4', 'open'),
            ]);
          },
          '/warranty/stock': (options) => page([
                if (options.queryParameters['status'] == 'pending')
                  {
                    'id': 'u1',
                    'status': 'pending',
                    'itemName': 'Faulty C6',
                    'serialNo': 'SN-1',
                    'quantity': 1,
                    'claimId': 'wc1',
                    'canSendToSupplier': true,
                    'since': _ago(1).toIso8601String(),
                  }
                else
                  {
                    'id': 'u2',
                    'status': 'sent',
                    'itemName': 'Faulty N301',
                    'supplierName': 'Dhaka Network',
                    'quantity': 1,
                    'purchaseReturnId': 'pr1',
                    'canSettle': true,
                    'supplierPartyId': 'p9',
                    'overdue': true,
                    'daysOverdue': 4,
                    'sentAt': _ago(20).toIso8601String(),
                  },
              ]),
        };

    testWidgets('three piles, and one next step on each row', (tester) async {
      final asked = <Map<String, Object?>>[];
      final overrides = await baseOverrides(server(asked: asked));
      await _pump(tester, overrides, location: '/warranty');

      // Four customers, and what the suppliers' side says.
      for (final count in ['4', '5', '7']) {
        expect(find.text(count), findsOneWidget);
      }
      expect(asked.first, containsPair('sort', 'ready'));
      expect(find.text('Hand it to the customer'), findsOneWidget);
      expect(find.text('Repair done'), findsOneWidget);
      expect(find.text('In repair for 3 days'), findsOneWidget);
      expect(find.text('Decide what to do'), findsOneWidget);
      // Waiting for stock: nothing to press.
      expect(find.textContaining('Not in stock, give it when it comes · promised'), findsOneWidget);

      await tester.tap(find.text('To send to the supplier'));
      await tester.pumpAndSettle();
      expect(find.text('Faulty C6'), findsOneWidget);
      expect(find.text('Send to supplier'), findsOneWidget);

      await tester.tap(find.text('At the supplier'));
      await tester.pumpAndSettle();
      expect(find.text('Faulty N301'), findsOneWidget);
      expect(find.text('Write what came'), findsOneWidget);
    });

    testWidgets('a seller, who cannot see purchases, gets the customers only', (tester) async {
      final overrides = await baseOverrides(server(), store: demoStore(owner: false));
      await _pump(tester, overrides, location: '/warranty');
      expect(find.text('Item 1'), findsOneWidget);
      expect(find.text('To send to the supplier'), findsNothing);
      await tester.tap(find.byIcon(AppIcons.dotsVertical));
      await tester.pumpAndSettle();
      expect(find.text('Warranty claims'), findsOneWidget);
      expect(find.text('Warranty stock'), findsNothing);
    });

    testWidgets('the search box opens the page that searches', (tester) async {
      final overrides = await baseOverrides(server());
      await _pump(tester, overrides, location: '/warranty');
      await tester.tap(find.text('Serial, invoice, phone or name'));
      await tester.pumpAndSettle();
      expect(find.text('Check a warranty'), findsOneWidget);
    });
  });

  test('a sold line reads the days its warranty has left', () {
    SaleLine line(Object? warranty) =>
        SaleLine.fromJson({'id': 'l1', 'itemName': 'C6', 'warrantyLabel': '1 Year', 'warranty': warranty});
    expect(line({'daysRemaining': 213, 'status': 'active'}).warrantyDaysLeft, 213);
    expect(line({'daysRemaining': -3, 'status': 'expired'}).warrantyDaysLeft, -3);
    // A server from before it was sent.
    expect(line(null).warrantyDaysLeft, isNull);
  });
}
