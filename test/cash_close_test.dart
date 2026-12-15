// Cash close (plan step 4গ): each member counts their own drawer. A seller
// counts blind and sees whether it matched once the count is saved; the owner
// and managers see what should be there up front, everyone's drawer and the
// total. Cancelling a memo with money taken asks whether it was paid back.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/notifications/deep_links.dart';
import 'package:store_management_app/core/sync/outbox.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/cash_close/cash_close_screens.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

typedef Routes = Map<String, Object Function(RequestOptions)>;

Map<String, Object?> _close({num counted = 2400, num expected = 2500, num kept = 500, String id = 'cc1', String user = 'u1', String name = 'Karim'}) => {
      'id': id,
      'userId': user,
      'userName': name,
      'periodStart': '2026-12-08T18:00:00.000Z',
      'closedAt': '2026-12-09T10:00:00.000Z',
      'opening': 500,
      'sales': 2000,
      'received': 0,
      'expenses': 0,
      'refunds': 0,
      'suppliers': 0,
      'expected': expected,
      'counted': counted,
      'difference': counted - expected,
      'kept': kept,
      'handedOver': counted - kept,
      'notes': {'1000': 2, '200': 2},
      'otherMethods': [
        {'method': 'bkash', 'in': 800, 'out': 0},
      ],
      'note': null,
    };

Map<String, Object> _blindFirst() => {
      'data': {'periodStart': '2026-12-08T18:00:00.000Z', 'first': true, 'opening': null, 'blind': true, 'lastClose': null},
    };

Map<String, Object> _ownerNow() => {
      'data': {
        'periodStart': '2026-12-09T04:00:00.000Z',
        'first': false,
        'opening': 1000,
        'blind': false,
        'sales': 5000,
        'received': 700,
        'expenses': 200,
        'refunds': 0,
        'suppliers': 1500,
        'expected': 5000,
        'otherMethods': [
          {'method': 'nogod', 'in': 1200, 'out': 0},
        ],
        'lastClose': _close(counted: 1000, expected: 1000, kept: 1000, id: 'cc0'),
      },
    };

Map<String, Object> _page(List<Map<String, Object?>> rows) => {
      'data': rows,
      'meta': {'total': rows.length, 'limit': 20, 'offset': 0, 'hasMore': false},
    };

Routes _cashRoutes({required Object Function(RequestOptions) current, Routes extra = const {}}) => {
      ...routes(),
      '/cash-close/current': current,
      '/cash-close': (o) => o.method == 'GET' ? _page([]) : (201, {'data': _close()}),
      '/cash-close/cc1': (_) => {'data': _close()},
      ...extra,
    };

/// Opens the memo and its cancel sheet. [cancel] answers the cancel with the
/// memo as it is afterwards, which the page then shows.
Future<void> _openSale(WidgetTester tester, Map<String, Object?> sale, {required Map<String, Object?> Function(Object? body) cancel}) async {
  tester.view.physicalSize = phoneSize * 2.5;
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  var current = sale;
  final overrides = await baseOverrides({
    ...routes(),
    '/sales/sa3': (_) => {'data': current},
    '/sales/sa3/cancel': (o) {
      current = cancel(o.data);
      return {'data': current};
    },
  }, store: demoStore());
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
        home: const SaleDetailScreen(id: 'sa3'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(AppIcons.dotsVertical), warnIfMissed: false);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cancel memo').last);
  await tester.pumpAndSettle();
}

/// The text box of the money field labelled [label] (its label sits above it).
Finder _moneyBox(String label) => find.descendant(of: find.widgetWithText(MoneyField, label), matching: find.byType(TextField));

Map<String, Object?> _sale([Map<String, Object?> extra = const {}]) => {...Map<String, Object?>.from(saleDetail()['data']! as Map), ...extra};

void main() {
  group('cancelling a memo with money taken', () {
    testWidgets('asks whether it was paid back, and sends the answer', (tester) async {
      Object? sent;
      await _openSale(tester, _sale(), cancel: (body) {
        sent = body;
        return _sale({'status': 'cancelled', 'cancelAdvance': 10000});
      });

      expect(find.textContaining('was taken on this memo. Did you pay it back?'), findsOneWidget);
      final cancel = find.widgetWithText(FilledButton, 'Cancel memo');
      // Nothing is assumed: the button waits for the answer.
      expect(tester.widget<FilledButton>(cancel).onPressed, isNull);

      await tester.tap(find.text('No, the customer leaves it with the shop'));
      await tester.pumpAndSettle();
      await tester.tap(cancel);
      await tester.pumpAndSettle();

      expect(sent, {'refunded': false});
      // The memo says what became of the money.
      await tester.scrollUntilVisible(find.text("Kept as the customer's advance"), 200);
      expect(find.text("Kept as the customer's advance"), findsOneWidget);
    });

    testWidgets('a walk-in customer is told it is paid back, and asked nothing', (tester) async {
      Object? sent;
      await _openSale(tester, _sale({'partyName': 'Cash Sale', 'partyId': 'p0'}), cancel: (body) {
        sent = body;
        return _sale({'partyName': 'Cash Sale', 'partyId': 'p0', 'status': 'cancelled', 'cancelRefund': 10000, 'cancelRefundMethod': 'bkash'});
      });

      expect(find.textContaining('A walk-in customer has no account'), findsOneWidget);
      expect(find.text('Yes, paid back'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel memo'));
      await tester.pumpAndSettle();

      expect(sent, {'refunded': true});
      await tester.scrollUntilVisible(find.text('Paid back on cancel'), 200);
      expect(find.text('৳10,000 · bKash'), findsOneWidget);
    });

    // ৳10,000 on the memo: ৳4,000 from what the customer had paid ahead (NEXT_TASKS ২৩).
    testWidgets('what the advance paid goes back there: only the money taken on the memo is asked about', (tester) async {
      Object? sent;
      await _openSale(tester, _sale({'paidFromAdvance': 4000}), cancel: (body) {
        sent = body;
        return _sale({'status': 'cancelled', 'cancelRefund': 6000, 'cancelRefundMethod': 'cash', 'cancelAdvance': 4000});
      });

      expect(find.text('৳4,000 paid from the advance goes back to the advance.'), findsOneWidget);
      expect(find.text('৳6,000 was taken on this memo. Did you pay it back?'), findsOneWidget);
      await tester.tap(find.text('Yes, paid back'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel memo'));
      await tester.pumpAndSettle();
      expect(sent, {'refunded': true});
    });

    testWidgets('a memo paid wholly from the advance asks nothing: it all goes back', (tester) async {
      Object? sent;
      await _openSale(tester, _sale({'paidFromAdvance': 10000}), cancel: (body) {
        sent = body;
        return _sale({'status': 'cancelled', 'cancelAdvance': 10000});
      });

      expect(find.text('৳10,000 paid from the advance goes back to the advance.'), findsOneWidget);
      expect(find.textContaining('Did you pay it back?'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel memo'));
      await tester.pumpAndSettle();
      expect(sent, <String, dynamic>{});
    });

    testWidgets('a memo with nothing taken asks nothing about money', (tester) async {
      Object? sent;
      await _openSale(tester, _sale({'receivedAmount': 0}), cancel: (body) {
        sent = body;
        return _sale({'receivedAmount': 0, 'status': 'cancelled'});
      });

      expect(find.textContaining('Did you pay it back?'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel memo'));
      await tester.pumpAndSettle();
      expect(sent, <String, dynamic>{});
    });
  });

  group('a seller counts blind', () {
    testWidgets('the first count asks for the start, adds up the notes and shows the result once saved', (tester) async {
      Object? posted;
      final router = await pumpRoutedApp(
        tester,
        store: demoStore(owner: false),
        routes: _cashRoutes(
          current: (_) => _blindFirst(),
          extra: {
            '/cash-close': (o) {
              if (o.method == 'GET') return _page([]);
              posted = o.data;
              return (201, {'data': _close()});
            },
          },
        ),
      );
      // Home has the card.
      expect(find.text('Close your cash'), findsOneWidget);

      unawaited(router.push('/cash-close'));
      await settleApp(tester);
      // No figure to match the count to.
      expect(find.textContaining('Whether it matches shows once you save'), findsOneWidget);
      expect(find.text('Should be there'), findsNothing);

      await tester.tap(find.text('Count cash'));
      await settleApp(tester);
      final save = find.widgetWithText(FilledButton, 'Save the count');
      // The start of the day comes first.
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.enterText(_moneyBox('How much was in the drawer when the day started?'), '500');
      await tester.pump();

      Finder countOf(String note) => find.descendant(of: find.ancestor(of: find.text(note), matching: find.byType(Row)).first, matching: find.byType(TextField));
      await tester.enterText(countOf('৳1,000'), '2');
      await tester.enterText(countOf('৳200'), '2');
      await tester.pump();
      expect(find.text('৳2,400'), findsWidgets);

      await tester.enterText(_moneyBox('How much are you leaving in the drawer?'), '500');
      await tester.pump();
      expect(find.text('Giving the owner ৳1,900'), findsOneWidget);

      await tester.ensureVisible(save);
      await tester.tap(save);
      await settleApp(tester);

      expect(posted, {
        'counted': 2400.0,
        'kept': 500.0,
        'opening': 500.0,
        'notes': {'1000': 2, '200': 2},
      });
      // The answer to the count.
      expect(find.byType(CashCloseDetailScreen), findsOneWidget);
      expect(find.text('৳100 short'), findsWidgets);
      expect(find.text('Should be ৳2,500, counted ৳2,400'), findsOneWidget);
      expect(find.text('The owner has been told.'), findsOneWidget);
      expect(find.text('bKash'), findsOneWidget);
    });

    testWidgets('memos still on the phone go first', (tester) async {
      final entry = OutboxEntry.sale(storeId: 's1', body: {'invoiceNumber': 'খ-৩', 'items': <Object>[], 'clientRef': 'phone-memo-9'}).refused('Sold', 'SERIAL_SOLD');
      final router = await pumpRoutedApp(
        tester,
        store: demoStore(owner: false),
        routes: _cashRoutes(current: (_) => _blindFirst()),
        prefs: {'outbox.u1': jsonEncode([entry.toJson()])},
      );
      unawaited(router.push('/cash-close/count'));
      await settleApp(tester);

      expect(find.textContaining('Send them first, so they are in this count'), findsOneWidget);
      await tester.enterText(_moneyBox('How much was in the drawer when the day started?'), '0');
      await tester.pump();
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save the count')).onPressed, isNull);
    });
  });

  group('the owner', () {
    testWidgets('sees what should be there, everyone and the total', (tester) async {
      final router = await pumpRoutedApp(
        tester,
        routes: _cashRoutes(
          current: (_) => _ownerNow(),
          extra: {
            '/cash-close/people': (_) => {
                  'data': {
                    'people': [
                      {'userId': 'u1', 'name': 'Rahim Uddin', 'role': 'owner', 'lastClose': null, 'periodStart': '2026-12-08T18:00:00.000Z', 'first': true, 'expected': 5000, 'otherMethods': <Object>[]},
                      {'userId': 'u2', 'name': 'Karim', 'role': 'seller', 'lastClose': _close(user: 'u2'), 'periodStart': '2026-12-09T10:00:00.000Z', 'first': false, 'expected': 300, 'otherMethods': <Object>[]},
                    ],
                    'expectedNow': 5300,
                  },
                },
            '/cash-close': (_) => _page([_close(user: 'u2')]),
          },
        ),
      );
      expect(find.textContaining('Should be in the drawer: ৳5,000'), findsOneWidget);

      unawaited(router.push('/cash-close'));
      await settleApp(tester);
      expect(find.text('Should be there'), findsOneWidget);
      expect(find.text('৳5,000'), findsWidgets);
      expect(find.text('Nagad'), findsOneWidget);
      expect(find.text("Everyone's cash"), findsOneWidget);
      expect(find.text('Karim'), findsOneWidget);
      expect(find.text('Should be with everyone now'), findsOneWidget);
      expect(find.text('৳5,300'), findsOneWidget);
      // Karim's last count, short, in the list of past counts too.
      expect(find.text('৳100 short'), findsWidgets);
    });
  });

  test('a notice about a count opens it', () {
    expect(appRouteForWebLink('/cash-close/64b0000000000000000000aa'), '/cash-close/64b0000000000000000000aa');
  });

  testWidgets('a viewer has no cash to count', (tester) async {
    await pumpRoutedApp(
      tester,
      store: StoreContext(
        id: 's1',
        name: 'Shakib Electronics',
        role: 'viewer',
        memberId: 'm1',
        permissions: const {
          'sales': ['read'],
        },
        viewPurchasePrice: false,
        manageAllSales: false,
        itemSettings: ItemSettings.fromJson(const {}),
        billing: StoreBilling.unrestricted,
      ),
      routes: _cashRoutes(current: (_) => _blindFirst()),
    );
    expect(find.text('Close your cash'), findsNothing);
  });
}
