// The app's side of the memo rules (plan step 4ক): a sale on credit asks for
// the customer's name and mobile number, the server's refusals read in the
// app's language, a cancelled memo and its history come through, and the
// due-day notice offers the SMS only when the shop may send it.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_exception.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

ApiException _refusal(String code, String message, [Map<String, Object>? details]) => ApiException.fromResponse(
      Response(
        requestOptions: RequestOptions(path: '/sales'),
        statusCode: 422,
        data: {
          'error': {'code': code, 'message': message, 'details': ?details},
        },
      ),
    );

/// The text box under a labelled field (the label sits above the box).
Finder _field(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(LabeledField)).first,
      matching: find.byType(TextField),
    );

Future<void> _complete(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Complete sale'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Complete sale'));
  await tester.pumpAndSettle();
}

void main() {
  group('the server refusing a memo', () {
    test('reads in English', () {
      setCurrentL10n(lookupAppLocalizations(const Locale('en')));
      expect(
        _refusal('BELOW_COST', 'Below cost: Anker 33W Charger cannot be sold at this price', {'items': 'Anker 33W Charger'}).message,
        'Anker 33W Charger: this price is below cost. Give less discount.',
      );
      expect(
        _refusal('CREDIT_NEEDS_CUSTOMER', "A sale on credit needs the customer's name and mobile number").message,
        "A sale on credit needs the customer's name and mobile number.",
      );
      expect(_refusal('SALE_CANCELLED', 'This memo is cancelled').message, 'This memo is cancelled.');
    });

    test('and in Bangla', () {
      setCurrentL10n(lookupAppLocalizations(const Locale('bn')));
      expect(
        _refusal('BELOW_COST', 'Below cost: Anker 33W Charger cannot be sold at this price', {'items': 'Anker 33W Charger'}).message,
        'Anker 33W Charger: এই দাম কেনা দামের চেয়ে কম। ছাড় কম দিন।',
      );
      expect(_refusal('SALE_CANCELLED', 'This memo is cancelled').message, 'এই মেমো বাতিল করা হয়েছে।');
      expect(
        _refusal('SHARED_PARTY_CREDIT', 'This person is from another branch: you may not sell or buy on credit with them').message,
        'এই মানুষটি অন্য শাখার। তাঁর সাথে বাকিতে বিক্রি বা কেনার অনুমতি আপনার নেই।',
      );
    });

    test('anything else keeps the server text', () {
      setCurrentL10n(lookupAppLocalizations(const Locale('en')));
      expect(_refusal('VALIDATION_FAILED', 'Some fields are invalid').message, 'Some fields are invalid');
    });
  });

  group('a memo from the server', () {
    test('a cancelled one says so and carries its history', () {
      final sale = Sale.fromJson({
        ...(saleDetail()['data']! as Map<String, Object?>),
        'status': 'cancelled',
        'history': [
          {'action': 'created', 'userName': 'Karim', 'at': '2026-12-01T04:00:00.000Z'},
          {
            'action': 'cancelled',
            'userName': null,
            'at': '2026-12-01T06:00:00.000Z',
            'reason': 'Wrong customer',
          },
        ],
      });
      expect(sale.isCancelled, isTrue);
      expect(sale.history.map((e) => e.action), ['created', 'cancelled']);
      expect(sale.history.first.userName, 'Karim');
      expect(sale.history.last.userName, isNull);
      expect(sale.history.last.reason, 'Wrong customer');
    });

    test('an ordinary one is not cancelled and may have no history', () {
      final sale = Sale.fromJson(Map<String, Object?>.from(saleDetail()['data']! as Map));
      expect(sale.isCancelled, isFalse);
      expect(sale.history, isEmpty);
    });
  });

  group('the due-day notice', () {
    AppNotification notice(String kind, Map<String, Object?> data) => AppNotification.fromJson({
          'id': 'n1',
          'title': 'Payment due today',
          'message': 'Nusrat Jahan promised to pay today',
          'createdAt': '2026-12-01T06:00:00.000Z',
          'kind': kind,
          'data': data,
        });

    test('offers the SMS when the shop may text that customer', () {
      expect(notice('payment_reminder', {'saleId': 'sa3', 'canText': 'true'}).offersDueSms, isTrue);
    });

    test('not when it may not, nor on any other notice', () {
      expect(notice('payment_reminder', {'saleId': 'sa3', 'canText': 'false'}).offersDueSms, isFalse);
      expect(notice('payment_reminder', {'saleId': 'sa3'}).offersDueSms, isFalse);
      expect(notice('custom', {'canText': 'true'}).offersDueSms, isFalse);
    });

    test('reading it keeps what it offers', () {
      final read = notice('payment_reminder', {'saleId': 'sa3', 'canText': 'true'}).markRead();
      expect(read.isRead, isTrue);
      expect(read.offersDueSms, isTrue);
      expect(read.data['saleId'], 'sa3');
    });
  });

  // A sale on credit needs a customer the shop can find and ring (ঘ৬).
  group('checking out on credit', () {
    Future<CheckoutResult?> checkout(
      WidgetTester tester, {
      required Money received,
      bool needsName = false,
      bool needsPhone = false,
      Future<void> Function(WidgetTester tester)? before,
    }) async {
      tester.view.physicalSize = phoneSize * 2.5;
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      CheckoutResult? result;
      final overrides = await baseOverrides(routes());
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
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () async {
                      result = await showModalBottomSheet<CheckoutResult>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => CheckoutSheet(
                          total: 3000,
                          initialReceived: received,
                          initialMethod: 'cash',
                          initialNotes: '',
                          hasParty: !needsName,
                          smsOffered: false,
                          needsName: needsName,
                          needsPhone: needsPhone,
                        ),
                      );
                    },
                    child: const Text('checkout'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('checkout'));
      await tester.pumpAndSettle();
      if (before != null) await before(tester);
      await _complete(tester);
      return result;
    }

    testWidgets('a walk-in left owing must be named and given a number', (tester) async {
      final result = await checkout(
        tester,
        received: 500,
        needsName: true,
        needsPhone: true,
        before: (tester) async {
          expect(find.text('Who owes this?'), findsOneWidget);
        },
      );
      // Refused without them: the sheet stays, saying what is missing.
      expect(result, isNull);
      expect(find.text("Write the customer's name"), findsOneWidget);
      expect(find.text('Enter a Bangladeshi mobile number (11 digits, starting 01)'), findsOneWidget);

      await tester.enterText(_field('Customer name'), 'Karim Mia');
      await tester.enterText(_field('Mobile number'), '01712-345678');
      await tester.pumpAndSettle();
      await _complete(tester);
      expect(find.text('Who owes this?'), findsNothing, reason: 'the sheet closed');
    });

    testWidgets('a named walk-in with a number goes through', (tester) async {
      final result = await checkout(
        tester,
        received: 500,
        needsName: true,
        needsPhone: true,
        before: (tester) async {
          await tester.enterText(_field('Customer name'), 'Karim Mia');
          await tester.enterText(_field('Mobile number'), '01712345678');
          await tester.pumpAndSettle();
        },
      );
      expect(result, isNotNull);
      expect(result!.creditName, 'Karim Mia');
      expect(result.creditPhone, '01712345678');
    });

    testWidgets('a saved customer with no number is asked only for the number', (tester) async {
      await checkout(
        tester,
        received: 0,
        needsPhone: true,
        before: (tester) async {
          expect(find.text('Customer name'), findsNothing);
          expect(_field('Mobile number'), findsOneWidget);
        },
      );
    });

    testWidgets('a sale paid in full asks for nobody', (tester) async {
      final result = await checkout(tester, received: 3000, needsName: true, needsPhone: true);
      expect(find.text('Who owes this?'), findsNothing);
      expect(result, isNotNull);
      expect(result!.creditName, isNull);
    });
  });
}
