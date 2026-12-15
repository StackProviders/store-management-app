// Selling on installments (কিস্তি; NEXT_TASKS ১৮): the switch on a product,
// the terms at the till and what they send, the list with its one-tap
// collecting, and the card of who paid when.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/installment_terms.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/notifications/deep_links.dart';
import 'package:store_management_app/core/sync/outbox.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/sales/unsent_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

typedef Routes = Map<String, Object Function(RequestOptions)>;

/// A shop with installments on or off, on a plan that has them or not.
StoreContext _shop({bool emi = true, StoreBilling billing = StoreBilling.unrestricted, Map<String, List<String>>? permissions, Json? installments}) {
  final store = demoStore();
  return StoreContext(
    id: store.id,
    name: store.name,
    role: store.role,
    memberId: store.memberId,
    permissions: permissions ?? store.permissions,
    viewPurchasePrice: true,
    manageAllSales: true,
    itemSettings: store.itemSettings,
    modules: {if (emi) 'emi', 'serial', 'warranty'},
    billing: billing,
    installmentSettings: installments == null ? null : InstallmentSettings.fromJson(installments),
  );
}

/// The till with a ৳12,000 fridge on the bill, for a saved customer or a walk-in.
Map<String, Object> _cart({bool emiAllowed = true, bool customer = true}) => {
      'draft.pos.s1': jsonEncode({
        'v': 1,
        'party': customer ? {'id': 'p3', 'type': 'customer', 'name': 'Dhaka Gadget House', 'contactInfo': {'phone': '01911889900'}} : null,
        'walkIn': {'name': '', 'phone': '', 'address': ''},
        'discount': 0,
        'lines': [
          {
            'item': {'id': 'i90', 'name': 'Walton Fridge', 'type': 'product', 'salePrice': 12000, 'currentStock': 4, 'emiAllowed': emiAllowed},
            'quantity': 1,
            'unitPrice': 12000,
            'useSecondaryUnit': false,
            'serials': <String>[],
          },
        ],
      }),
    };

/// A plan as the server lists it: ৳11,000 in six of ৳1,834, one paid.
Json _plan(String id, {double paid = 1834, double late = 0, double dueToday = 0, String frequency = 'monthly', String status = 'active'}) => {
      'id': id,
      'saleId': 'sa-$id',
      'invoiceNumber': 'INV-$id',
      'partyId': 'p3',
      'partyName': 'Customer $id',
      'frequency': frequency,
      'monthly': 1834,
      'months': 6,
      'financed': 11000,
      'paid': paid,
      'status': status,
      'late': late,
      'left': 11000 - paid,
      'paidCount': paid ~/ 1834,
      'next': '2027-01-15T06:00:00.000Z',
      'nextAmount': status == 'active' ? 1834 : 0,
      'dueToday': dueToday,
      'isLate': late > 0,
    };

/// The plan's card: one paid, one late with a part of it paid, the rest to come.
List<Json> _rows(int count) => [
      {'no': 1, 'date': '2026-10-15T06:00:00.000Z', 'amount': 1834, 'paid': 1834, 'paidOn': '2026-10-14T06:00:00.000Z', 'state': 'paid'},
      {'no': 2, 'date': '2026-11-15T06:00:00.000Z', 'amount': 1834, 'paid': 500, 'paidOn': null, 'state': 'late'},
      for (var i = 3; i <= count; i++)
        {'no': i, 'date': DateTime.utc(2026, 9 + i, 15, 6).toIso8601String(), 'amount': 1834, 'paid': 0, 'paidOn': null, 'state': 'upcoming'},
    ];

/// The box named [label].
Finder _field(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(LabeledField)),
      matching: find.byType(TextField),
    );

void main() {
  setUpAll(() => setCurrentL10n(lookupAppLocalizations(const Locale('en'))));

  group('the terms', () {
    test('what they come to is worked out as the server does', () {
      final plan = previewPlan(10000, 6, 10, true);
      expect((plan.count, plan.monthly, plan.financed, plan.charge), (6, 1834, 11000, 1000));
      // Whole takas can finish early: ৳100 over 30 days is 25 of ৳4.
      expect(previewPlan(100, 30, 0, true).count, 25);
    });

    test('a time to pay in gives how many installments, whatever their days', () {
      // Months, weeks and days, and a shop's own every 10 and 15 days.
      expect([for (final m in [1, 3, 6, 12]) installmentsIn(m, 'monthly')], [1, 3, 6, 12]);
      expect([for (final m in [1, 3, 6, 12]) installmentsIn(m, 'weekly')], [4, 13, 26, 52]);
      expect([for (final m in [1, 3, 12]) installmentsIn(m, 'daily')], [30, 90, 365]);
      expect([for (final m in [1, 3, 12]) installmentsIn(m, 'every-10')], [3, 9, 36]);
      expect([for (final m in [1, 6, 12]) installmentsIn(m, 'every-15')], [2, 12, 24]);
      expect((installmentDays('every-15'), installmentDays('monthly')), (15, null));
    });

    test('the last day is counted as the server counts it', () {
      final monthly = const InstallmentTerms().copyWith(firstDay: DateTime(2027, 1, 31));
      expect(monthly.last(2), DateTime(2027, 2, 28, 12));
      expect(monthly.every('every-10').copyWith(firstDay: DateTime(2027, 1, 1)).last(4), DateTime(2027, 1, 31, 12));
    });

    test('the next sale starts from what the shop offers', () {
      final settings = InstallmentSettings.fromJson({
        'kinds': [{'id': 'every-15', 'on': true}, {'id': 'daily', 'on': false}, {'id': 'weekly', 'on': true}],
        'months': [3, 12],
      });
      expect(settings.offered, ['every-15', 'weekly']);
      InstallmentTerms next(Json? last) => InstallmentTerms.next(settings, last);
      expect((next(null).frequency, next(null).over, next(null).count), ('every-15', 3, 6));
      // As last time, months and all.
      expect((next({'frequency': 'weekly', 'months': 52, 'over': 12}).over, next({'frequency': 'weekly', 'months': 52, 'over': 12}).count), (12, 52));
      // Kept by a phone from before the months: 13 weekly ones were three.
      expect((next({'frequency': 'weekly', 'months': 13}).over, next({'frequency': 'weekly', 'months': 13}).count), (3, 13));
      expect(next({'frequency': 'weekly', 'months': 10}).over, isNull);
      // Monthly was switched off since: start over, with the same extra.
      final off = next({'frequency': 'monthly', 'months': 6, 'serviceCharge': 10});
      expect((off.frequency, off.count, off.extra), ('every-15', 6, 10.0));
      // Six months is no longer offered: the count stays, as if typed.
      expect((next({'frequency': 'weekly', 'months': 26, 'over': 6}).over, next({'frequency': 'weekly', 'months': 26, 'over': 6}).count), (null, 26));
    });

    test('changing how often starts the day over, and a count nobody typed', () {
      final monthly = const InstallmentTerms().within(6);
      expect(monthly.every('daily').count, 180);
      expect(monthly.every('daily').every('monthly').count, 6);
      expect(monthly.copyWith(count: 4).every('weekly').count, 4);
      expect(monthly.copyWith(firstDay: DateTime(2027, 1, 5)).every('weekly').firstDay, isNull);
      expect(monthly.copyWith(count: 0).valid, isFalse);
      expect(monthly.copyWith(count: 367).valid, isFalse);
    });

    test('the first day is sent as that day, whatever the hour', () {
      final json = const InstallmentTerms().copyWith(firstDay: DateTime(2027, 1, 31)).toJson(chargeLabel: 'Extra');
      expect(DateTime.parse(json['startDate'] as String).toLocal(), DateTime(2027, 1, 31, 12));
    });

    test('the next sale starts from the last one, with a new first day', () {
      final last = const InstallmentTerms(frequency: 'weekly', count: 12, extra: 500, percent: false).toJson(chargeLabel: '');
      final next = InstallmentTerms.fromJson(Json.from(jsonDecode(jsonEncode(last)) as Map));
      expect((next.frequency, next.count, next.extra, next.percent, next.firstDay), ('weekly', 12, 500.0, false, null));
    });
  });

  group('a memo still on the phone', () {
    Json body([Map<String, Object?> extra = const {}]) => {
          'invoiceNumber': 'INV-A-1',
          'items': [
            {'itemId': 'i90', 'itemName': 'Walton Fridge', 'quantity': 1, 'unitPrice': 12000},
          ],
          'discount': 0,
          'receivedAmount': 2000,
          'status': 'completed',
          ...extra,
        };

    test('counts and prints the extra the server will put on it', () {
      final terms = const InstallmentTerms(extra: 10).toJson(chargeLabel: 'Installment service charge');
      final entry = OutboxEntry.sale(storeId: 's1', body: body({'installment': terms}));
      expect((entry.subtotal, entry.total, entry.received, entry.due), (13000, 13000, 2000, 11000));
      final lines = localInvoice(entry)['items'] as List;
      expect(lines.last, containsPair('name', 'Installment service charge'));
      expect(lines.last, containsPair('total', 1000));
      // It goes as it was agreed, to be booked once.
      expect(entry.body['installment'], terms);
    });

    test('is what it always was without installments', () {
      final entry = OutboxEntry.sale(storeId: 's1', body: body());
      expect(entry.total, 12000);
      expect(entry.lines, hasLength(1));
    });
  });

  group('at the till', () {
    late List<Json> posted;

    Future<void> openCheckout(WidgetTester tester, {StoreContext? store, Map<String, Object>? cart, bool reachable = true}) async {
      posted = [];
      final base = routes();
      final list = base['/sales']!;
      final router = await pumpRoutedApp(
        tester,
        store: store ?? _shop(),
        prefs: cart ?? _cart(),
        routes: {
          ...base,
          '/sales': (o) {
            if (o.method != 'POST') return list(o);
            if (!reachable) {
              // The network is back by the next try.
              reachable = true;
              throw DioException(requestOptions: o, type: DioExceptionType.connectionError);
            }
            posted.add(Json.from(jsonDecode(jsonEncode(o.data)) as Map));
            return (201, {'data': {'id': 'sa9', 'invoiceNumber': 'INV-A-1'}});
          },
        },
      );
      unawaited(router.push('/pos'));
      await settleApp(tester);
      await tester.tap(find.text('Collect'));
      await settleApp(tester);
    }

    Future<void> receive(WidgetTester tester, String amount) async {
      await tester.enterText(_field('Amount received'), amount);
      await settleApp(tester);
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pump();
      await tester.tap(find.text(text));
      await settleApp(tester);
    }

    testWidgets('a customer, something left to pay and a product sold that way: the terms go with the sale', (tester) async {
      await openCheckout(tester);
      // Paid in full there is nothing to put on installments.
      expect(find.text('On installments'), findsNothing);
      await receive(tester, '2000');
      expect(find.text('Payment date'), findsOneWidget);

      await tapText(tester, 'On installments');
      // Its own dates take the place of one promised date.
      expect(find.text('Payment date'), findsNothing);
      expect(find.text('6 installments × ৳1,667'), findsOneWidget);
      expect(find.textContaining('the last one ৳1,665'), findsOneWidget);
      expect(find.text('৳10,000 in all'), findsOneWidget);
      await tester.enterText(_field('Extra on installments (optional)'), '10');
      await settleApp(tester);
      expect(find.text('6 installments × ৳1,834'), findsOneWidget);
      expect(find.text('৳11,000 in all, ৳1,000 more than cash'), findsOneWidget);

      await tapText(tester, 'Complete sale');
      expect(posted, hasLength(1));
      final terms = Json.from(posted.single['installment'] as Map);
      expect(terms, containsPair('frequency', 'monthly'));
      expect(terms, containsPair('months', 6));
      expect(terms, containsPair('serviceCharge', 10));
      expect(terms, containsPair('serviceChargeType', 'percent'));
      expect(posted.single['receivedAmount'], 2000);
      expect(posted.single.containsKey('dueDate'), isFalse);
      // What the customer now owes for, extra and all.
      expect(find.text('৳13,000'), findsOneWidget);
    });

    testWidgets('a count that cannot be does not go', (tester) async {
      await openCheckout(tester);
      await receive(tester, '2000');
      await tapText(tester, 'On installments');
      await tapText(tester, 'Daily');
      await tapText(tester, '1 month');
      expect(find.text('30 installments × ৳334'), findsOneWidget);
      // The number is asked only when none of the times fits.
      expect(_field('How many installments'), findsNothing);
      await tapText(tester, 'Other');
      await tester.enterText(_field('How many installments'), '');
      await settleApp(tester);
      expect(find.text('Between 1 and 366 installments'), findsOneWidget);
      await tapText(tester, 'Complete sale');
      expect(posted, isEmpty);
    });

    testWidgets('the shop\'s own kinds and times are the ones offered, and the count follows', (tester) async {
      await openCheckout(tester, store: _shop(installments: {
        'kinds': [{'id': 'every-15', 'on': true}, {'id': 'monthly', 'on': true}, {'id': 'daily', 'on': false}, {'id': 'weekly', 'on': false}],
        'months': [3, 12],
      }));
      await receive(tester, '2000');
      await tapText(tester, 'On installments');
      expect(find.text('Daily'), findsNothing);
      expect(find.text('3 installments × ৳3,334'), findsOneWidget);
      await tapText(tester, 'Every 15 days');
      expect(find.text('6 installments × ৳1,667'), findsOneWidget);
      await tapText(tester, '1 year');
      expect(find.text('24 installments × ৳417'), findsOneWidget);
      await tapText(tester, 'Complete sale');
      expect(posted.single['installment'], allOf(containsPair('frequency', 'every-15'), containsPair('months', 24), isNot(contains('over'))));
    });

    testWidgets('a memo made without the internet carries its terms when it goes', (tester) async {
      await openCheckout(tester, reachable: false);
      await receive(tester, '0');
      await tapText(tester, 'On installments');
      await tapText(tester, 'Complete sale');
      expect(find.text('Saved on this phone'), findsOneWidget);
      expect(posted.single['soldOfflineAt'], isNotNull);
      expect(posted.single['installment'], containsPair('months', 6));
    });

    testWidgets('not offered: a walk-in, a product not sold that way, or a shop with it off', (tester) async {
      for (final (store, cart) in [
        (_shop(), _cart(customer: false)),
        (_shop(), _cart(emiAllowed: false)),
        (_shop(emi: false), _cart()),
      ]) {
        await openCheckout(tester, store: store, cart: cart);
        await receive(tester, '2000');
        expect(find.text('Payment date'), findsOneWidget);
        expect(find.text('On installments'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a plan without installments says so instead of switching on', (tester) async {
      final basic = StoreBilling.fromJson(const {
        'enforced': true,
        'plan': 'basic',
        'effectivePlan': 'basic',
        'status': 'active',
        'features': ['returns', 'sms'],
      });
      await openCheckout(tester, store: _shop(billing: basic));
      await receive(tester, '2000');
      await tapText(tester, 'On installments');
      expect(find.textContaining('installments ×'), findsNothing);
      expect(find.textContaining('Business'), findsWidgets);
    });
  });

  group('the list', () {
    late List<Json> plans;
    late List<(String path, Object? body, Object? key)> taken;

    /// The shop's list; taking an installment answers as [answer] says.
    Routes listRoutes({Object Function(RequestOptions)? answer}) => {
          ...routes(),
          '/modules/installments': (o) => {
                'data': {'count': plans.length, 'plans': plans},
              },
          '/modules/installments/*': (o) {
            taken.add((o.path, o.data, o.headers['Idempotency-Key']));
            return answer?.call(o) ?? {'data': {'plan': plans.first}};
          },
        };

    setUp(() {
      taken = [];
      plans = [
        _plan('late', late: 1834),
        _plan('today', dueToday: 1834, frequency: 'weekly'),
        _plan('later', frequency: 'daily'),
      ];
    });

    testWidgets('opens from More, on today; late and all are one tap away', (tester) async {
      final router = await pumpRoutedApp(tester, store: _shop(), routes: listRoutes());
      router.go('/more');
      await settleApp(tester);
      await tester.tap(find.text('Installments'));
      await settleApp(tester);

      expect(find.text('Customer today'), findsOneWidget);
      expect(find.text('Customer late'), findsNothing);
      expect(find.textContaining('৳1,834 a week'), findsOneWidget);

      await tester.tap(find.text('Late'));
      await settleApp(tester);
      expect(find.text('Customer late'), findsOneWidget);
      expect(find.text('Customer today'), findsNothing);
      expect(find.text('৳1,834 late'), findsOneWidget);

      await tester.tap(find.text('All'));
      await settleApp(tester);
      for (final id in ['late', 'today', 'later']) {
        expect(find.text('Customer $id'), findsOneWidget);
      }
    });

    testWidgets('one tap takes the installment in cash', (tester) async {
      final router = await pumpRoutedApp(tester, store: _shop(), routes: listRoutes());
      unawaited(router.push('/installments'));
      await settleApp(tester);
      await tester.tap(find.text('Took ৳1,834'));
      await settleApp(tester);
      expect(taken.single.$1, endsWith('/modules/installments/today/pay'));
      expect(taken.single.$2, {'amount': 1834, 'paymentMethod': 'cash'});
    });

    testWidgets('tapped again after a lost answer it is the same one; the next installment is not', (tester) async {
      var fail = true;
      final router = await pumpRoutedApp(
        tester,
        store: _shop(),
        routes: listRoutes(answer: (o) {
          if (fail) throw DioException(requestOptions: o, type: DioExceptionType.receiveTimeout);
          plans = [_plan('today', paid: 3668, dueToday: 1834)];
          return {'data': {'plan': plans.first}};
        }),
      );
      unawaited(router.push('/installments'));
      await settleApp(tester);
      await tester.tap(find.text('Took ৳1,834'));
      await settleApp(tester);
      fail = false;
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Took ৳1,834'));
        await settleApp(tester);
      }
      final keys = [for (final call in taken) call.$3];
      expect(keys, hasLength(3));
      expect(keys[1], keys[0]);
      expect(keys[2], isNot(keys[1]));
    });

    testWidgets('another amount, another way: behind the second button', (tester) async {
      final router = await pumpRoutedApp(tester, store: _shop(), routes: listRoutes());
      unawaited(router.push('/installments'));
      await settleApp(tester);
      await tester.tap(find.text('Other amount'));
      await settleApp(tester);
      await tester.enterText(_field('Amount'), '500');
      await tester.tap(find.text('bKash'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await settleApp(tester);
      expect(taken.single.$2, {'amount': 500, 'paymentMethod': 'bkash'});
    });

    testWidgets('who may not take money sees the list without the buttons', (tester) async {
      final viewer = _shop(permissions: const {'sales': ['read']});
      final router = await pumpRoutedApp(tester, store: viewer, routes: listRoutes());
      unawaited(router.push('/installments'));
      await settleApp(tester);
      expect(find.text('Customer today'), findsOneWidget);
      expect(find.textContaining('Took'), findsNothing);
    });

    test('the morning and evening notices open it', () {
      expect(appRouteForWebLink('/installments'), '/installments');
    });
  });

  group('the card', () {
    Future<List<String>> openAt(WidgetTester tester, String route, List<Json> plans, {StoreContext? store}) async {
      final asked = <String>[];
      final router = await pumpRoutedApp(
        tester,
        store: store ?? _shop(),
        size: const Size(412, 3000),
        routes: {
          ...routes(),
          '/sales/sa3': (_) => saleDetail(),
          '/parties/p3': (_) => partyDetail(),
          '/parties/p3/transactions': (_) => partyActivity(),
          '/modules/installments': (o) {
            asked.add(o.uri.query);
            return {'data': {'count': plans.length, 'plans': plans}};
          },
        },
      );
      unawaited(router.push(route));
      await settleApp(tester);
      return asked;
    }

    testWidgets('is on the memo: who paid what, on which day, and what is late', (tester) async {
      final asked = await openAt(tester, '/sales/sa3', [{..._plan('a', late: 1334), 'rows': _rows(6)}]);
      expect(asked.single, startsWith('saleId='));
      expect(find.text('Installment card'), findsOneWidget);
      expect(find.text('Paid 14 Oct'), findsOneWidget);
      expect(find.text('Late · ৳500 paid'), findsOneWidget);
      expect(find.text('Took ৳1,834'), findsOneWidget);
    });

    testWidgets('says how often and how much for a kind of the shop\'s own', (tester) async {
      await openAt(tester, '/sales/sa3', [{..._plan('a', frequency: 'every-15'), 'rows': _rows(6)}]);
      expect(find.textContaining('৳1,834 every 15 days'), findsOneWidget);
    });

    testWidgets('is on the customer page for each of their memos, finished ones too', (tester) async {
      final asked = await openAt(tester, '/parties/p3', [
        {..._plan('a'), 'rows': _rows(6)},
        {..._plan('b', paid: 11000, status: 'done'), 'rows': _rows(2)},
        {..._plan('c', late: 1334, status: 'cancelled'), 'rows': _rows(2)},
      ]);
      expect(asked.single, 'partyId=p3');
      expect(find.text('Installment card'), findsNWidgets(3));
      expect(find.text('INV-b'), findsOneWidget);
      expect(find.text('Paid off'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);
      expect(find.text('Took ৳1,834'), findsOneWidget);
    });

    testWidgets('a closed one comes after the running one and asks for nothing more', (tester) async {
      await openAt(tester, '/parties/p3', [
        {..._plan('old', status: 'cancelled'), 'rows': _rows(2)},
        {..._plan('now'), 'rows': _rows(2)},
      ]);
      expect(tester.getTopLeft(find.text('INV-now')).dy, lessThan(tester.getTopLeft(find.text('INV-old')).dy));
      expect(find.textContaining('৳9,166'), findsOneWidget);
    });

    testWidgets('a long daily one opens on where it stands', (tester) async {
      await openAt(tester, '/sales/sa3', [{..._plan('a', frequency: 'daily'), 'months': 30, 'rows': _rows(30)}]);
      expect(find.text('Paid 14 Oct'), findsOneWidget);
      expect(find.text('30'), findsNothing);
      await tester.tap(find.text('See all'));
      await settleApp(tester);
      expect(find.text('30'), findsOneWidget);
    });

    testWidgets('a shop that does not sell that way asks for nothing and sees nothing', (tester) async {
      final asked = await openAt(tester, '/sales/sa3', [{..._plan('a'), 'rows': _rows(6)}], store: _shop(emi: false));
      expect(asked, isEmpty);
      expect(find.text('Installment card'), findsNothing);
    });
  });

  group('the SMS about it', () {
    Json settings({bool known = true}) => {
          'enabled': true,
          'configured': true,
          'events': {'dueReminder': true, if (known) 'installmentDue': false},
          'templates': {if (known) 'installmentDueBn': 'কিস্তি {due}'},
          'kinds': SmsSettings.smsKinds,
          'placeholders': {
            'due_reminder': ['due'],
            if (known) 'installment_due': ['due', 'payDate'],
          },
        };

    test('has its own switch and words, once the server has it', () {
      final sms = SmsSettings.fromJson(settings());
      expect(sms.kinds.last, 'installment_due');
      expect(sms.eventGroups.last.$1, 'installmentDue');
      expect(sms.eventOn('installment_due'), isFalse);
      expect(sms.template('installment_due', 'bn'), 'কিস্তি {due}');
      expect(sms.withEvent('installment_due', true).toJson()['events'], containsPair('installmentDue', true));
      expect(SmsSettings.fromJson(settings(known: false)).kinds, SmsSettings.smsKinds);
    });

    testWidgets('is in SMS settings only where the shop sells on installments', (tester) async {
      for (final emi in [true, false]) {
        final router = await pumpRoutedApp(tester, store: _shop(emi: emi), size: const Size(412, 4000), routes: {...routes(), '/sms/settings': (_) => {'data': settings()}});
        unawaited(router.push('/sms-settings'));
        await settleApp(tester);
        expect(find.text('Installment reminder'), emi ? findsOneWidget : findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('on a product', () {
    Future<Json?> save(WidgetTester tester, StoreContext store) async {
      Json? sent;
      final base = routes();
      final router = await pumpRoutedApp(
        tester,
        store: store,
        size: const Size(412, 4000),
        routes: {
          ...base,
          '/items/i3': (o) {
            if (o.method == 'PATCH') sent = Json.from(o.data as Map);
            return itemDetail();
          },
        },
      );
      unawaited(router.push('/items/i3/edit'));
      await settleApp(tester);
      if (find.text('Can be sold on installments').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text('Can be sold on installments'));
        await tester.tap(find.text('Can be sold on installments'));
        await settleApp(tester);
      }
      await tester.tap(find.text('Save changes').last);
      await settleApp(tester);
      return sent;
    }

    testWidgets('the switch is kept, only where the shop sells on installments', (tester) async {
      final on = await save(tester, _shop());
      expect(on, containsPair('emiAllowed', true));
      await tester.pumpWidget(const SizedBox());
      final off = await save(tester, _shop(emi: false));
      expect(find.text('Can be sold on installments'), findsNothing);
      expect(off?.containsKey('emiAllowed') ?? false, isFalse);
    });

    test('is kept in the phone\'s own copy of the list', () {
      final item = Item.fromJson(const {'id': 'i1', 'name': 'TV', 'emiAllowed': true});
      expect(Item.fromJson(item.toCacheJson()).emiAllowed, isTrue);
      expect(Item.fromJson(const {'id': 'i2', 'name': 'Fan'}).emiAllowed, isFalse);
    });
  });

  group('installment settings', () {
    late List<Json> saved;
    Future<void> open(WidgetTester tester) async {
      saved = [];
      final store = _shop(installments: InstallmentSettings.defaults.toJson());
      final router = await pumpRoutedApp(tester, store: store, routes: {
        ...routes(),
        '/stores/current/installment-settings': (o) {
          saved.add(Json.from(jsonDecode(jsonEncode(o.data)) as Map));
          return (200, {'data': o.data});
        },
        '/stores/current': (_) => (200, {'data': {'store': {'id': 's1', 'name': 'Shop'}, 'role': 'owner', 'permissions': {'organization': ['update']}, 'modules': ['emi'], 'installmentSettings': saved.last}}),
      });
      unawaited(router.push('/installment-settings'));
      await settleApp(tester);
    }

    testWidgets('a kind of the shop\'s own is added by its days', (tester) async {
      await open(tester);
      await tester.tap(find.text('Add your own'));
      await settleApp(tester);
      await tester.enterText(_field('Days between installments'), '7');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await settleApp(tester);
      expect(find.text('That one is already in the list'), findsOneWidget);
      expect(saved, isEmpty);
      await tester.enterText(_field('Days between installments'), '10');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await settleApp(tester);
      expect((saved.single['kinds'] as List).last, {'id': 'every-10', 'on': true});
    });

    testWidgets('a kind goes off, and a time is added, each kept at once', (tester) async {
      await open(tester);
      await tester.tap(find.text('Daily'));
      await settleApp(tester);
      expect((saved.single['kinds'] as List).first, {'id': 'daily', 'on': false});
      await tester.tap(find.text('9 months'));
      await settleApp(tester);
      expect(saved.last['months'], [1, 3, 6, 9, 12]);
    });
  });
}
