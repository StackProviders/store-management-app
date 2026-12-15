// The day a customer promised to pay (NEXT_TASKS ১০): the server texts them
// by itself and asks the shop whether the money came. The notice answers with
// three buttons: got it, got part of it, or a new date.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

typedef Routes = Map<String, Object Function(RequestOptions)>;

const _saleId = '64b0000000000000000000a3';

Map<String, Object?> _sale([Map<String, Object?> extra = const {}]) =>
    {...Map<String, Object?>.from(saleDetail()['data']! as Map), 'id': _saleId, ...extra};

Map<String, Object> _smsOn() => {
      'data': {
        'enabled': true,
        'configured': true,
        'defaultLanguage': 'bn',
        'events': {'dueReminder': true, 'saleDue': true, 'salePaid': true, 'dueToday': true, 'paymentReceived': true},
        'templates': <String, Object>{},
      },
    };

/// The notice open, with [data] as the server sent it.
Future<void> _openNotice(
  WidgetTester tester, {
  required Map<String, String> data,
  Map<String, Object?> sale = const {},
  Routes extra = const {},
  StoreContext? store,
}) async {
  final router = await pumpRoutedApp(
    tester,
    store: store,
    routes: {
      ...routes(),
      '/notifications': (_) => {
            'data': {
              'metadata': {'total': 1, 'limit': 50, 'offset': 0, 'hasMore': false},
              'data': [
                {
                  'id': 'n1',
                  'title': 'Did Nusrat Jahan pay?',
                  'message': '৳5,800 is still due on invoice INV-1043.',
                  'type': 'info',
                  'isRead': true,
                  'kind': 'payment_reminder',
                  'link': '/sales/$_saleId',
                  'data': {'saleId': _saleId, ...data},
                  'createdAt': DateTime.now().toIso8601String(),
                },
              ],
            },
          },
      '/sales/$_saleId': (_) => {'data': _sale(sale)},
      '/parties/p2': (_) => {'data': parties().firstWhere((p) => p['id'] == 'p2')},
      '/parties/p2/due-invoices': (_) => {
            'data': [
              {'id': _saleId, 'invoiceNumber': 'INV-1043', 'date': '2026-11-10T06:00:00.000Z', 'total': 15800, 'receivedAmount': 10000, 'due': 5800, 'allocated': 0},
            ],
          },
      '/sms/settings': (_) => _smsOn(),
      ...extra,
    },
  );
  unawaited(router.push('/notifications/n1'));
  await settleApp(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await settleApp(tester);
  await tester.tap(finder.first);
  await settleApp(tester);
}

/// The amount box on the payment form.
String _amount(WidgetTester tester) => tester
    .widget<TextField>(find.descendant(of: find.widgetWithText(MoneyField, 'Amount'), matching: find.byType(TextField)))
    .controller!
    .text;

void main() {
  // The real fonts: the stand-in one is wide enough to overflow the till.
  setUpAll(loadAppFonts);

  group('did they pay?', () {
    testWidgets('the notice offers the three answers in place of Collect payment', (tester) async {
      await _openNotice(tester, data: {'ask': 'true', 'canText': 'false'});
      expect(find.text('Did the money come?'), findsOneWidget);
      expect(find.text('Got ৳5,800'), findsOneWidget);
      expect(find.text('Got part of it'), findsOneWidget);
      expect(find.text('No, a new date'), findsOneWidget);
      expect(find.text('Collect payment'), findsNothing);
      expect(find.text('Buy SMS'), findsNothing);
    });

    testWidgets('a notice from an older server keeps Collect payment', (tester) async {
      await _openNotice(tester, data: {'canText': 'true'});
      expect(find.text('Did the money come?'), findsNothing);
      expect(find.text('Collect payment'), findsOneWidget);
    });

    testWidgets('a bill paid meanwhile asks nothing', (tester) async {
      await _openNotice(tester, data: {'ask': 'true', 'canText': 'false'}, sale: {'receivedAmount': 15800, 'due': 0, 'paymentStatus': 'paid'});
      expect(find.text('Did the money come?'), findsNothing);
    });

    testWidgets('got it opens the payment with the whole due filled in', (tester) async {
      await _openNotice(tester, data: {'ask': 'true', 'canText': 'false'});
      await _tap(tester, find.text('Got ৳5,800'));
      expect(_amount(tester), '5800');
    });

    testWidgets('got part opens it with the amount left to type, and it lands on this bill', (tester) async {
      Map<String, Object?>? sent;
      await _openNotice(tester, data: {'ask': 'true', 'canText': 'false'}, extra: {
        '/payments': (o) {
          if (o.method == 'POST') {
            sent = (o.data as Map).cast<String, Object?>();
            return (201, {'data': {'id': 'pay9'}});
          }
          return page(const []);
        },
      });
      await _tap(tester, find.text('Got part of it'));
      expect(_amount(tester), isEmpty);

      await tester.enterText(find.descendant(of: find.widgetWithText(MoneyField, 'Amount'), matching: find.byType(TextField)), '1500');
      await settleApp(tester);
      await _tap(tester, find.descendant(of: find.byType(BottomActionBar), matching: find.byType(FilledButton)));
      expect(sent!['amount'], 1500);
      expect(sent!['allocations'], [
        {'id': _saleId, 'amount': 1500},
      ]);
    });

    testWidgets('a new date is saved on the memo, and the customer texted on it unless switched off', (tester) async {
      Map<String, Object?>? sent;
      await _openNotice(tester, data: {'ask': 'true', 'canText': 'false'}, extra: {
        '/sales/$_saleId/promise': (o) {
          sent = (o.data as Map).cast<String, Object?>();
          return {'data': _sale({'dueDate': sent!['dueDate']})};
        },
      });
      await _tap(tester, find.text('No, a new date'));
      expect(find.text('New payment date'), findsOneWidget);
      expect(find.text('Text the customer on that day'), findsOneWidget);
      await _tap(tester, find.text('Save'));

      expect(DateTime.parse(sent!['dueDate']! as String).isAfter(DateTime.now()), isTrue);
      expect(sent!['notifyCustomerOnDue'], isTrue);
    });

    testWidgets('a customer with no number is not promised a text', (tester) async {
      Map<String, Object?>? sent;
      await _openNotice(tester, data: {'ask': 'true', 'canText': 'false'}, sale: {'customerPhone': null}, extra: {
        '/sales/$_saleId/promise': (o) {
          sent = (o.data as Map).cast<String, Object?>();
          return {'data': _sale()};
        },
      });
      await _tap(tester, find.text('No, a new date'));
      expect(find.text('Text the customer on that day'), findsNothing);
      await _tap(tester, find.text('Save'));
      expect(sent!.containsKey('notifyCustomerOnDue'), isFalse);
    });

    testWidgets('out of SMS, the notice offers more', (tester) async {
      await _openNotice(tester, data: {'ask': 'true', 'canText': 'false', 'buySms': 'true'});
      expect(find.text('Buy SMS'), findsOneWidget);
    });
  });

  // The till: "Text the customer" with a date also asks the server to text
  // them on that day, by itself.
  group('a promise taken at the till', () {
    Future<Map<String, Object?>> sell(WidgetTester tester, {required bool date, required bool text}) async {
      Map<String, Object?>? sent;
      final draft = jsonDecode(posDraftPrefs()['draft.pos.s1']! as String) as Map<String, Object?>;
      final party = parties().firstWhere((p) => p['id'] == 'p2');
      final base = routes();
      final router = await pumpRoutedApp(
        tester,
        prefs: {
          'draft.pos.s1': jsonEncode({...draft, 'party': party}),
        },
        routes: {
          ...base,
          '/sms/settings': (_) => _smsOn(),
          '/sales/memo-numbers': (_) => (201, {'data': {'numbers': <String>[]}}),
          '/sales': (o) {
            if (o.method != 'POST') return base['/sales']!(o);
            sent = (o.data as Map).cast<String, Object?>();
            return (201, {'data': {'id': _saleId, 'invoiceNumber': 'INV-A-9'}});
          },
          '/sales/$_saleId': (_) => {'data': _sale()},
        },
      );
      unawaited(router.push('/pos'));
      await settleApp(tester);
      await _tap(tester, find.text('Collect'));
      // Nothing taken now: the whole bill is owed.
      await tester.enterText(find.descendant(of: find.widgetWithText(MoneyField, 'Amount received'), matching: find.byType(TextField)), '0');
      await settleApp(tester);
      if (date) await _tap(tester, find.text('Payment date'));
      if (text) await _tap(tester, find.text('Text the customer'));
      await _tap(tester, find.text('Complete sale'));
      return sent!;
    }

    testWidgets('with a date and the text on, the server is asked to text on the day', (tester) async {
      final body = await sell(tester, date: true, text: true);
      expect(body['dueDate'], isNotNull);
      expect(body['notifyCustomerOnDue'], isTrue);
    });

    testWidgets('a date without the text asks for none', (tester) async {
      final body = await sell(tester, date: true, text: false);
      expect(body['dueDate'], isNotNull);
      expect(body.containsKey('notifyCustomerOnDue'), isFalse);
    });

    testWidgets('a text without a date is only the one sent now', (tester) async {
      final body = await sell(tester, date: false, text: true);
      expect(body.containsKey('dueDate'), isFalse);
      expect(body.containsKey('notifyCustomerOnDue'), isFalse);
    });
  });
}
