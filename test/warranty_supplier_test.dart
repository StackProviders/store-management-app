// The supplier's half of warranty (NEXT_TASKS ৪৪, step 2): faulty units go out
// a supplier at a time, and what the supplier did with each is written down on
// one page. The server moves the stock and the money; these tests check the app
// groups the units, sends one call, and asks only what that answer needs.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/features/warranty/settle_units_screen.dart';
import 'package:store_management_app/features/warranty/supplier_side.dart';
import 'package:store_management_app/features/warranty/warranty_home_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

String _ago(int days) => DateTime.now().subtract(Duration(days: days)).toIso8601String();

const _star = {'id': 'p1', 'name': 'Star Traders'};

Map<String, Object?> _inShop(String id, {String item = 'Archer C6', Map<String, String>? supplier = _star, num quantity = 1}) => {
      'id': 'claim:$id',
      'status': 'pending',
      'claimId': id,
      'claimNumber': 'WC-$id',
      'itemId': 'i3',
      'itemName': item,
      'serialNo': 'SN-$id',
      'issue': 'Does not turn on',
      'quantity': quantity,
      'since': _ago(2),
      'canSendToSupplier': true,
      'suggestedSupplier': supplier,
    };

Map<String, Object?> _away(
  String id, {
  String item = 'Archer C6',
  String? supplierId = 'p1',
  bool claim = true,
  bool tracked = true,
  num quantity = 1,
  String? waiting,
  int late = 0,
}) => {
      'id': 'pr$id:l1',
      'status': 'sent',
      'purchaseReturnId': 'pr$id',
      'claimId': claim ? id : null,
      'supplierPartyId': supplierId,
      'supplierName': supplierId == null ? null : 'Star Traders',
      'itemId': 'i3',
      'itemName': item,
      'serialNo': tracked ? 'SN-$id' : null,
      'serialTracked': tracked,
      'quantity': quantity,
      'sentAt': _ago(9),
      'since': _ago(9),
      'overdue': late > 0,
      'daysOverdue': late,
      'canSettle': true,
      'customerName': waiting,
      'customerWaiting': waiting != null,
    };

Map<String, Object Function(RequestOptions)> _server({
  List<Map<String, Object?>> pending = const [],
  List<Map<String, Object?>> sent = const [],
  List<Map<String, Object?>>? posted,
}) {
  Object post(RequestOptions options, Map<String, Object> answer) {
    posted?.add((options.data as Map).cast<String, Object?>());
    return {'data': answer};
  }

  return {
    ...routes(),
    '/warranty/claims': (_) => page(const []),
    '/warranty/claims/summary': (_) => {'data': <String, Object>{}},
    '/warranty/stock/summary': (_) => {
          'data': {'pending': pending.length, 'sent': sent.length, 'overdue': 0},
        },
    '/warranty/stock': (options) {
      final supplier = options.queryParameters['supplierPartyId'];
      final rows = options.queryParameters['status'] == 'pending' ? pending : sent;
      return page([for (final row in rows) if (supplier == null || row['supplierPartyId'] == supplier) row]);
    },
    '/warranty/stock/send': (options) => post(options, {'sent': 2}),
    '/warranty/stock/keep': (options) => post(options, {'changed': 1}),
    '/warranty/stock/settle': (options) => post(options, {'purchaseIds': ['pu9'], 'promotedClaims': 1, 'credited': 0}),
  };
}

Future<void> _pump(
  WidgetTester tester,
  Map<String, Object Function(RequestOptions)> server, {
  required String location,
  Size size = const Size(412, 1800),
  Locale? locale,
  double textScale = 1,
  bool owner = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/start',
    routes: [
      GoRoute(path: '/start', builder: (_, _) => const Scaffold(body: Text('start'))),
      GoRoute(path: '/warranty', builder: (_, s) => WarrantyHomeScreen(initialPile: s.uri.queryParameters['pile'])),
      GoRoute(
        path: '/warranty/received',
        builder: (_, s) => SettleUnitsScreen(
          supplierId: s.uri.queryParameters['supplier'],
          unitId: s.uri.queryParameters['unit'],
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: (await baseOverrides(server, store: demoStore(owner: owner))).cast(),
      child: MaterialApp.router(
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  router.push(location).ignore();
  await tester.pumpAndSettle();
}

List<Map<String, Object?>> _units(Map<String, Object?> body) => (body['units']! as List).cast<Map<String, Object?>>();

void main() {
  group('to send', () {
    testWidgets('a card per supplier, all ticked, sent in one call without asking who', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pump(
        tester,
        _server(pending: [_inShop('1'), _inShop('2', supplier: null, item: 'Old fan'), _inShop('3'), _inShop('4')], posted: posted),
        location: '/warranty?pile=toSend',
      );

      expect(find.text('Star Traders'), findsOneWidget);
      // Nobody knows who the fan came from: its own card, last.
      expect(tester.getTopLeft(find.text('Supplier not known')).dy, greaterThan(tester.getTopLeft(find.text('Star Traders')).dy));
      expect(find.text('Send 3 together'), findsOneWidget);

      // One stays for another day.
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send 2 together'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel("Supplier's slip number"), 'S-9');
      await tester.tap(find.widgetWithText(FilledButton, 'Send to supplier').last);
      await tester.pumpAndSettle();

      expect(posted.single, {
        'supplierPartyId': 'p1',
        'claimIds': ['1', '4'],
        'supplierClaimRef': 'S-9',
      });
      // The goods travel with a list.
      expect(find.text('2 sent to Star Traders'), findsOneWidget);
      expect(find.text('Print'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
    });

    testWidgets('units that will not go leave the list, but never one a customer waits for', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pump(
        tester,
        _server(
          pending: [_inShop('1'), {..._inShop('2'), 'customerWaiting': true, 'customerName': 'Salma'}, _inShop('3')],
          posted: posted,
        ),
        location: '/warranty?pile=toSend',
      );
      // Unit 3 stays on it.
      await tester.tap(find.byType(Checkbox).at(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Will not send'));
      await tester.pumpAndSettle();
      expect(find.text('Take 1 off this list?'), findsOneWidget);
      expect(posted, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Will not send'));
      await tester.pumpAndSettle();
      expect(posted.single, {'claimIds': ['1'], 'keep': true});
      expect(find.text('Taken off the list'), findsOneWidget);
    });

    testWidgets('only waiting customers\' units: nothing to take off', (tester) async {
      await _pump(
        tester,
        _server(pending: [{..._inShop('2'), 'customerWaiting': true, 'customerName': 'Salma'}]),
        location: '/warranty?pile=toSend',
      );
      expect(find.text('Send to supplier'), findsOneWidget);
      expect(find.text('Will not send'), findsNothing);
    });

    testWidgets('another supplier is for the lot it was chosen for', (tester) async {
      // Two lots nobody knows the supplier of, one after the other.
      var pending = [_inShop('1', supplier: null)];
      await _pump(tester, {
        ..._server(),
        '/warranty/stock': (options) => page(options.queryParameters['status'] == 'pending' ? pending : const []),
        '/warranty/stock/summary': (_) => {'data': {'pending': 1, 'sent': 0, 'overdue': 0}},
        '/parties': (_) => page([
              {'id': 'p1', 'name': 'Star Traders', 'type': 'supplier'},
            ]),
      }, location: '/warranty?pile=toSend');
      await tester.tap(find.text('Pick the supplier').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Star Traders').last);
      await tester.pumpAndSettle();
      expect(find.text('Supplier not known'), findsNothing);
      pending = [_inShop('2', supplier: null)];
      await tester.tap(find.text('Send to supplier').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Send to supplier').last);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Print'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Supplier not known'), findsOneWidget);
    });

    testWidgets('nothing ticked, nothing to send', (tester) async {
      await _pump(tester, _server(pending: [_inShop('1')]), location: '/warranty?pile=toSend');
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Send to supplier')).onPressed, isNull);
    });

    test('a pile keeps the server\'s order and puts the unknown last', () {
      final piles = pilesBySupplier(
        [
          {'id': 'a'},
          {'id': 'b', 's': 'x'},
          {'id': 'c', 's': 'y'},
          {'id': 'd', 's': 'x'},
        ],
        (row) => row['s'] == null ? null : (id: row['s'] as String, name: null),
      );
      expect([for (final pile in piles) pile.rows.map((r) => r['id']).join()], ['bd', 'c', 'a']);
    });
  });

  group('at the supplier', () {
    testWidgets('late ones show, and one button opens the page for that supplier', (tester) async {
      await _pump(
        tester,
        _server(sent: [_away('1', late: 4), _away('2'), _away('9', supplierId: 'p2')]),
        location: '/warranty?pile=atSupplier',
      );
      expect(find.text('2 with them · 1 late'), findsOneWidget);
      await tester.tap(find.text('Write what came').first);
      await tester.pumpAndSettle();
      expect(find.text('What came back'), findsOneWidget);
      // The other supplier's unit is not theirs to answer for.
      expect(find.byType(Checkbox), findsNWidgets(2));
    });
  });

  group('what the supplier did', () {
    Future<void> tick(WidgetTester tester, String serial) async {
      await tester.tap(find.textContaining(serial));
      await tester.pumpAndSettle();
    }

    testWidgets('four answers, saved in one call', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pump(
        tester,
        _server(sent: [_away('1'), _away('2'), _away('3'), _away('4')], posted: posted),
        location: '/warranty/received?supplier=p1',
        size: const Size(412, 3200),
      );
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

      for (final serial in ['SN-1', 'SN-2', 'SN-3', 'SN-4']) {
        await tick(tester, serial);
      }
      // "Gave another" is the usual answer, so it is chosen already.
      await tester.tap(find.text('Repaired it').at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Took it off the account').at(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gave nothing').at(3));
      await tester.pumpAndSettle();

      // Not without the new serial and the amount.
      await tester.tap(find.text('Write down (4)'));
      await tester.pumpAndSettle();
      expect(posted, isEmpty);
      expect(find.text('Write the new serial'), findsWidgets);
      await tester.enterText(fieldWithLabel('Serial of the new one'), 'SN-20');
      await tester.enterText(fieldWithLabel('How much did they take off?'), '2400');
      await tester.enterText(fieldWithLabel("Supplier's memo number"), '460');
      await tester.tap(find.text('Write down (4)'));
      await tester.pumpAndSettle();

      expect(posted.single['referenceNumber'], '460');
      expect(_units(posted.single), [
        {
          'claimId': '1',
          'outcome': 'replaced',
          'items': [
            {'itemId': 'i3', 'quantity': 1, 'serialNo': 'SN-20'},
          ],
        },
        {'claimId': '2', 'outcome': 'repaired'},
        {'claimId': '3', 'outcome': 'credited', 'amount': 2400},
        {'claimId': '4', 'outcome': 'refused'},
      ]);
      // Saved, back where it was opened from, and a customer can be served.
      expect(find.text('start'), findsOneWidget);
      expect(find.textContaining('1 waiting customers'), findsOneWidget);
    });

    testWidgets('a unit with no claim and no serial: how many came, and what was charged', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pump(
        tester,
        _server(sent: [_away('7', item: 'Mouse', claim: false, tracked: false, quantity: 4)], posted: posted),
        location: '/warranty/received?unit=pr7',
      );
      // Opened on this unit, so it is ticked; there is no serial to ask for.
      expect(find.text('Serial of the new one'), findsNothing);
      await tester.tap(find.byIcon(AppIcons.remove));
      await tester.pumpAndSettle();
      expect(find.text('The other 1 will be written as not given.'), findsOneWidget);
      await tester.tap(find.text('They charged extra'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('Charged for each'), '50');
      await tester.tap(find.text('Write down (1)'));
      await tester.pumpAndSettle();
      expect(_units(posted.single).single, {
        'purchaseReturnId': 'pr7',
        'outcome': 'replaced',
        'items': [
          {'itemId': 'i3', 'quantity': 3, 'costPrice': 50},
        ],
      });
    });

    testWidgets('a customer who waits is named where it matters', (tester) async {
      await _pump(
        tester,
        _server(sent: [_away('1', waiting: 'Rahim')]),
        location: '/warranty/received?supplier=p1&unit=1',
      );
      await tester.tap(find.text('Repaired it'));
      await tester.pumpAndSettle();
      expect(find.text('Rahim is waiting for it. It is theirs to collect.'), findsOneWidget);
      await tester.tap(find.text('Gave nothing'));
      await tester.pumpAndSettle();
      expect(find.text('Rahim is still waiting: decide again what to give.'), findsOneWidget);
    });
  });

  // The narrowest phone, Bengali, large text: any overflow fails the test.
  for (final (name, location) in [
    ('to send', '/warranty?pile=toSend'),
    ('at the supplier', '/warranty?pile=atSupplier'),
    ('settling', '/warranty/received?supplier=p1&unit=1'),
  ]) {
    testWidgets('fits a small phone in Bengali at 1.6x: $name', (tester) async {
      await _pump(
        tester,
        _server(
          pending: [_inShop('1', item: 'TP-Link Archer C6 AC1200 Wireless Router', quantity: 12), _inShop('2', supplier: null)],
          sent: [_away('1', item: 'TP-Link Archer C6 AC1200 Wireless Router', waiting: 'মোঃ রহিম উদ্দিন সরকার', late: 12, quantity: 3)],
        ),
        location: location,
        size: const Size(320, 2600),
        locale: const Locale('bn'),
        textScale: 1.6,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
