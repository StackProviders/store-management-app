// Selling on installments (কিস্তি; NEXT_TASKS ১৮): the switch on a product,
// the terms at the till and what they send.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/installment_terms.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/sync/outbox.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/sales/unsent_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

typedef Routes = Map<String, Object Function(RequestOptions)>;

/// A shop with installments on or off, on a plan that has them or not.
StoreContext _shop({bool emi = true, StoreBilling billing = StoreBilling.unrestricted}) {
  final store = demoStore();
  return StoreContext(
    id: store.id,
    name: store.name,
    role: store.role,
    memberId: store.memberId,
    permissions: store.permissions,
    viewPurchasePrice: true,
    manageAllSales: true,
    itemSettings: store.itemSettings,
    modules: {if (emi) 'emi', 'serial', 'warranty'},
    billing: billing,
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

    test('changing how often starts the day over, and a count nobody changed', () {
      const monthly = InstallmentTerms();
      expect(monthly.every('daily').count, 30);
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
      expect(find.text('6 installments × ৳1,667 = ৳10,000'), findsOneWidget);
      await tester.enterText(_field('Extra on installments (optional)'), '10');
      await settleApp(tester);
      expect(find.text('6 installments × ৳1,834 = ৳11,000 (৳1,000 more than cash)'), findsOneWidget);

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
      expect(find.text('30 installments × ৳334 = ৳10,000'), findsOneWidget);
      await tester.enterText(_field('How many installments'), '');
      await settleApp(tester);
      expect(find.text('Between 1 and 366 installments'), findsOneWidget);
      await tapText(tester, 'Complete sale');
      expect(posted, isEmpty);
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
}
