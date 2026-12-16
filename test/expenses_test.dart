// Expenses made simple (NEXT_TASKS ৪৯): an expense is an amount and one tap,
// the owner's own spending is kept apart from the shop's, a shop writes its
// own kinds, and the month's account goes from sales down to the real profit.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/features/finance/expense_categories.dart';
import 'package:store_management_app/features/finance/expense_screens.dart';

import 'screens/expense_fixtures.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

List<Map<String, Object?>> _posted() => [
      for (final call in expenseCalls)
        if (call.method == 'POST') (call.data is String ? jsonDecode(call.data as String) as Map : call.data as Map).cast<String, Object?>(),
    ];

Future<void> _open(WidgetTester tester, String location, {StoreContext? store, Map<String, Object> prefs = const {}, Map<String, Object Function(RequestOptions)>? routes}) async {
  final router = await pumpRoutedApp(tester, routes: routes ?? expenseRoutes(), store: store, prefs: prefs);
  if (location != '/home') router.go(location);
  await settleApp(tester);
}

void main() {
  setUp(expenseCalls.clear);

  group('writing an expense', () {
    testWidgets('takes an amount and one tap: today, in cash, the shop\'s', (tester) async {
      await _open(tester, '/expenses/new');
      await tester.enterText(find.byType(TextField).first, '120');
      await tester.tap(find.text('Tea & snacks'));
      await tester.pump();
      await tester.tap(find.text('Save expense'));
      await settleApp(tester);

      final body = _posted().single;
      expect(body, containsPair('amount', 120));
      expect(body, containsPair('category', 'tea_and_cigarette'));
      expect(body, containsPair('paymentMethod', 'cash'));
      expect(body, containsPair('personal', false));
      expect(DateTime.now().difference(DateTime.parse(body['expenseDate']! as String)).inMinutes.abs(), lessThan(2));
    });

    testWidgets('asks for what is missing instead of guessing', (tester) async {
      await _open(tester, '/expenses/new');
      await tester.tap(find.text('Save expense'));
      await settleApp(tester);
      expect(_posted(), isEmpty);

      await tester.enterText(find.byType(TextField).first, '50');
      await tester.tap(find.text('Save expense'));
      await settleApp(tester);
      expect(find.text('Pick what it was for'), findsOneWidget);
      expect(_posted(), isEmpty);
    });

    testWidgets('two the same one after the other are two expenses', (tester) async {
      await _open(tester, '/expenses/new');
      for (var i = 0; i < 2; i++) {
        await tester.enterText(find.byType(TextField).first, '10');
        await tester.tap(find.text('Tea & snacks'));
        await tester.pump();
        await tester.tap(find.text('Save and add another'));
        await settleApp(tester);
      }
      expect(_posted(), hasLength(2));
      final keys = {for (final call in expenseCalls) if (call.method == 'POST') call.headers['Idempotency-Key']};
      expect(keys, hasLength(2), reason: 'the second tea is not the first one sent again');
      // Still on the form, empty for the next.
      expect(find.text('Save and add another'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, isEmpty);
    });

    testWidgets('pressed again after a lost answer, it is the same expense', (tester) async {
      var answers = 0;
      final calls = <RequestOptions>[];
      await _open(tester, '/expenses/new', routes: {
        ...expenseRoutes(),
        '/expenses': (options) {
          if (options.method != 'POST') return {'data': <Object>[], 'meta': {'total': 0, 'limit': 50, 'offset': 0, 'hasMore': false}};
          calls.add(options);
          return answers++ == 0 ? (500, {'error': {'code': 'INTERNAL', 'message': 'Something went wrong'}}) : (201, {'data': {'ok': true}});
        },
      });
      await tester.enterText(find.byType(TextField).first, '75');
      await tester.tap(find.text('Transport'));
      await tester.pump();
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Save expense'));
        await settleApp(tester);
      }
      expect(calls, hasLength(2));
      expect(calls[0].headers['Idempotency-Key'], calls[1].headers['Idempotency-Key']);
      expect(jsonEncode(calls[0].data), jsonEncode(calls[1].data), reason: 'the server refuses a key that comes back with another body');
    });

    testWidgets('the owner\'s own spending has kinds of its own, and says so', (tester) async {
      await _open(tester, '/expenses/new');
      await tester.tap(find.text('Personal'));
      await tester.pumpAndSettle();
      expect(find.text('Shop rent'), findsNothing);
      expect(find.text("Leaves the cash, but does not lower the shop's profit."), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '900');
      await tester.tap(find.text('Education'));
      await tester.pump();
      await tester.tap(find.text('Save expense'));
      await settleApp(tester);
      expect(_posted().single, allOf(containsPair('personal', true), containsPair('category', 'education')));
    });

    testWidgets('staff are never offered it, and never send it', (tester) async {
      await _open(tester, '/expenses/new', store: demoStore(owner: false));
      expect(find.text('Personal'), findsNothing);
      await tester.enterText(find.byType(TextField).first, '40');
      await tester.tap(find.text('Tea & snacks'));
      await tester.pump();
      await tester.tap(find.text('Save expense'));
      await settleApp(tester);
      expect(_posted().single.containsKey('personal'), isFalse);
    });

    testWidgets('a kind the shop writes itself is picked at once', (tester) async {
      await _open(tester, '/expenses/new');
      await tester.enterText(find.byType(TextField).first, '500');
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '  Mosque   donation ');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Mosque donation'), findsOneWidget);
      await tester.tap(find.text('Save expense'));
      await settleApp(tester);
      expect(_posted().single, containsPair('category', 'mosque_donation'));
    });

    testWidgets('an old one opens with what was written there in sight', (tester) async {
      await _open(tester, '/expenses/e4/edit');
      expect(find.text('2900'), findsOneWidget);
      expect(find.text('DESCO'), findsOneWidget);
      expect(find.text('Save and add another'), findsNothing);
    });
  });

  group('the kinds', () {
    test('most used first, the ready-made ones after, each once', () {
      final used = [(category: 'generator_oil', personal: false), (category: 'rent', personal: false), (category: 'installment', personal: false), (category: 'household', personal: true)];
      final shop = expenseChoices(used, personal: false);
      expect(shop.take(3), ['generator_oil', 'rent', 'tea_and_cigarette']);
      expect(shop.toSet().length, shop.length);
      expect(shop, isNot(contains('household')));
      expect(expenseChoices(used, personal: true).first, 'household');
    });

    test('a name typed by hand is stored as the website stores it', () {
      expect(expenseCategoryFor('Generator  Oil', personal: false), 'generator_oil');
      expect(expenseCategoryFor('জেনারেটরের তেল', personal: false), 'জেনারেটরের_তেল');
      expect(expenseCategoryFor('   ', personal: false), isNull);
    });
  });

  group('the month', () {
    testWidgets('says what the shop spent and on what, and keeps the rest apart', (tester) async {
      await _open(tester, '/expenses');
      expect(find.text('৳21,850'), findsOneWidget);
      expect(find.text('Shop rent'), findsOneWidget);
      expect(find.text("Not taken off the shop's profit"), findsOneWidget);
      expect(find.text('৳15,000'), findsOneWidget);
      // Five kinds, the sixth behind a tap.
      expect(find.text('All 6 kinds'), findsOneWidget);
      expect(find.text('Van fare'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Total ৳370'), findsOneWidget);
    });

    testWidgets('a line leaves only its expenses, and a second tap brings all back', (tester) async {
      await _open(tester, '/expenses');
      await tester.tap(find.text('৳2,900').first);
      await settleApp(tester);
      final asked = expenseCalls.lastWhere((c) => c.path == '/expenses').queryParameters;
      expect(asked, allOf(containsPair('category', 'utilities'), containsPair('personal', 'false')));
      expect(find.text('Only Power, water, gas'), findsOneWidget);
      expect(find.text('Van fare'), findsNothing);
      // A day's total is the whole day's, so not over part of it.
      expect(find.text('Total ৳370'), findsNothing);

      await tester.tap(find.text('Only Power, water, gas'));
      await settleApp(tester);
      expect(find.text('Van fare'), findsOneWidget);
    });

    testWidgets('the arrow goes to the month before, whole', (tester) async {
      await _open(tester, '/expenses');
      await tester.tap(find.byTooltip('Previous month'));
      await settleApp(tester);
      final now = DateTime.now();
      final asked = expenseCalls.lastWhere((c) => c.path == '/expenses/summary').queryParameters;
      expect(asked['from'], isoDay(DateTime(now.year, now.month - 1)));
      expect(asked['to'], isoDay(DateTime(now.year, now.month, 0)));
      expect(find.text(formatMonthName(DateTime(now.year, now.month - 1))), findsOneWidget);
    });

    test('a range is a month only when it is all of it', () {
      expect(monthOf(DateRangeValue(from: DateTime(2025, 2), to: DateTime(2025, 2, 28))), DateTime(2025, 2));
      expect(monthOf(DateRangeValue(from: DateTime(2025, 2), to: DateTime(2025, 2, 27))), isNull);
      expect(monthOf(DateRangeValue(from: DateTime(2025, 2, 2), to: DateTime(2025, 2, 28))), isNull);
      expect(monthOf(DateRangeValue.thisMonth()), DateTime(DateTime.now().year, DateTime.now().month));
      expect(monthOf(DateRangeValue.all()), isNull);
    });
  });

  group("the period's account", () {
    Map<String, Object Function(RequestOptions)> withReport(Map<String, Object?>? statement) => {
          ...expenseRoutes(),
          '/reports/sales': (_) => {
                'data': {...(salesReport()['data']! as Map), 'statement': statement},
              },
        };

    testWidgets('goes from sales to the real profit on Reports', (tester) async {
      await _open(tester, '/reports', routes: withReport(profitStatement()));
      for (final text in ['Total sales', 'What the goods cost', 'Profit from sales', 'Shop expenses', 'Real profit', 'Left after all this']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('− ৳21,850'), findsOneWidget);
      expect(find.text('৳42,150'), findsOneWidget);
      // Nothing to take off, so no line for it.
      expect(find.text('Tax'), findsNothing);
      // The cards no longer repeat sales and profit in other words.
      expect(find.text('Profit'), findsNothing);

      await tester.tap(find.text('Shop expenses'));
      await settleApp(tester);
      expect(find.byType(ExpensesScreen), findsOneWidget);
    });

    testWidgets('a month in the red says loss, not a minus', (tester) async {
      await _open(tester, '/reports', routes: withReport(profitStatement(netProfit: -3000)));
      expect(find.text('Loss'), findsOneWidget);
      expect(find.text('Real profit'), findsNothing);
      expect(find.text('৳3,000'), findsOneWidget);
    });

    testWidgets('has no profit on a device that hides cost, nor a trace of it', (tester) async {
      await _open(tester, '/reports', routes: withReport(profitStatement()), prefs: {'pref.hideCost': true});
      expect(find.text('Total sales'), findsOneWidget);
      expect(find.text('Shop expenses'), findsOneWidget);
      for (final text in ['What the goods cost', 'Profit from sales', 'Real profit', 'Left after all this', 'Sold with no cost price']) {
        expect(find.text(text), findsNothing, reason: text);
      }
    });

    testWidgets('a filtered report, or an older server, keeps its cards', (tester) async {
      await _open(tester, '/reports', routes: withReport(null));
      expect(find.text('Real profit'), findsNothing);
      expect(find.text('Profit'), findsOneWidget);
    });

    testWidgets("is three figures on the owner's Home, and opens the account", (tester) async {
      await _open(tester, '/home', routes: withReport(profitStatement()));
      expect(find.text('Real profit'), findsOneWidget);
      expect(find.text('৳42,150'), findsOneWidget);
      expect(find.text('৳320,500').evaluate().length + find.text('৳3,20,500').evaluate().length, 1, reason: 'sales less returns');
      await tester.tap(find.text('Real profit'));
      await settleApp(tester);
      expect(find.text('Profit from sales'), findsOneWidget);
    });

    testWidgets('is not on the Home of staff, or of a server without it', (tester) async {
      await _open(tester, '/home', store: demoStore(owner: false));
      expect(find.text('Real profit'), findsNothing);
      await _open(tester, '/home', routes: {...expenseRoutes()}..remove('/reports/profit'));
      expect(find.text('Real profit'), findsNothing);
    });
  });
}
