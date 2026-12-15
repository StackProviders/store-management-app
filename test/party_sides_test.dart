// A shop buys from its customers and sells to its suppliers (NEXT_TASKS ৩২):
// the switch in the party list, which list opens first, and one balance read
// by who is to pay. And the party form's email, asked only when the owner
// wants it (৩৩).
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/party_balance.dart';
import 'package:store_management_app/features/parties/party_directory.dart';
import 'package:store_management_app/l10n/app_localizations_bn.dart';
import 'package:store_management_app/l10n/app_localizations_en.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _karim = {'id': 'c1', 'type': 'customer', 'name': 'Karim', 'balance': -2000, 'bothWays': true, 'contactInfo': {'phone': '01711000001'}};
const _mill = {'id': 's1', 'type': 'supplier', 'name': 'Green Mill', 'balance': 0, 'contactInfo': {'phone': '01711000002'}};

StoreContext _shop({Json? billParties, Json? email, String type = 'grocery'}) => StoreContext.fromJson({
      'store': {'id': 's1', 'name': 'Rahim Store'},
      'role': 'owner',
      'permissions': {
        for (final r in ['sales', 'purchase', 'parties', 'items', 'payment', 'organization']) r: ['create', 'read', 'update', 'delete'],
      },
      'shopProfile': {'type': type},
      'modules': <String>[],
      'billParties': billParties,
      'partySettings': {'customer': <Object>[], 'supplier': <Object>[], 'email': email},
    });

void main() {
  late List<String> asked;
  late List<Json> saved;

  Future<GoRouter> open(WidgetTester tester, StoreContext store, String route) async {
    asked = [];
    saved = [];
    final base = routes();
    final router = await pumpRoutedApp(tester, store: store, routes: {
      ...base,
      '/parties': (RequestOptions o) {
        asked.add('${o.queryParameters['type']}');
        return {
          'data': [o.queryParameters['type'] == 'supplier' ? _mill : _karim],
          'meta': {'total': 1},
        };
      },
      '/parties/c1': (_) => {'data': {..._karim, 'contactInfo': {'phone': '01711000001', 'email': 'karim@example.com'}}},
      '/parties/c1/due-invoices': (_) => {'data': <Object>[]},
      '/stores/current/bill-parties': (o) {
        saved.add(Json.from(o.data as Map));
        return {'data': o.data};
      },
    });
    unawaited(router.push(route));
    await settleApp(tester);
    return router;
  }

  Finder other(String label) => find.descendant(of: find.byType(InfoPill), matching: find.text(label));
  Finder side(String label) => find.descendant(of: find.byType(PillSegments<String>), matching: find.text(label));

  testWidgets('a purchase opens on suppliers, and one tap shows the customers', (tester) async {
    await open(tester, _shop(), '/purchases/new');
    await tester.tap(find.text('Choose supplier'));
    await settleApp(tester);
    expect(asked.last, 'supplier');
    expect(find.text('Green Mill'), findsOneWidget);

    await tester.tap(other('Customer'));
    await settleApp(tester);
    expect(asked.last, 'customer');
    // The title says whose list it is now, and the button offers the other.
    expect(other('Supplier'), findsOneWidget);
    expect(find.text('Green Mill'), findsNothing);
    await tester.tap(find.text('Karim'));
    await settleApp(tester);
    // On the bill, as any supplier would be.
    expect(find.text('Karim'), findsOneWidget);
    expect(other('Supplier'), findsNothing);
  });

  testWidgets('a paddy shop, set the other way round, buys from customers first', (tester) async {
    await open(tester, _shop(type: 'paddy', billParties: {'sale': 'supplier', 'purchase': 'customer'}), '/purchases/new');
    await tester.tap(find.text('Choose customer'));
    await settleApp(tester);
    expect(asked.last, 'customer');
  });

  testWidgets('a sale can go to a supplier', (tester) async {
    await open(tester, _shop(), '/pos');
    await tester.tap(find.text('Tap to choose a customer'));
    await settleApp(tester);
    expect(asked.last, 'customer');
    await tester.tap(other('Supplier'));
    await settleApp(tester);
    expect(find.text('Green Mill'), findsOneWidget);
  });

  testWidgets('the owner sets whose list opens first', (tester) async {
    await open(tester, _shop(billParties: {'sale': 'customer', 'purchase': 'supplier'}), '/store-settings');
    await tester.scrollUntilVisible(find.text('On a new purchase'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(side('Customer').last);
    await settleApp(tester);
    await tester.tap(side('Customer').last);
    await settleApp(tester);
    expect(saved.single, {'sale': 'customer', 'purchase': 'customer'});
  });

  group('one balance, read by who is to pay', () {
    Party party(String type, num balance, {bool bothWays = true}) =>
        Party.fromJson({'id': 'x', 'type': type, 'name': 'X', 'balance': balance, 'bothWays': bothWays});

    test('someone on both sides is never in advance', () {
      final owed = party('customer', -2000);
      expect((owed.paysShop, owed.inAdvance), (false, true));
      expect(party('customer', 500).paysShop, isTrue);
      expect(party('supplier', 900).paysShop, isTrue);
      expect(party('supplier', -900).paysShop, isFalse);
      // Settled: the usual way round for their kind.
      expect(party('customer', 0).paysShop, isTrue);
      // And nothing changes for anyone else.
      expect(party('customer', -2000, bothWays: false).paysShop, isTrue);
    });

    test('the list names its filter for them', () {
      final en = AppLocalizationsEn();
      expect(PartyBalanceFilter.advance.label(en, customers: true), en.partyFilterAdvance);
      expect(PartyBalanceFilter.advance.label(en, customers: true, bothWays: true), en.partyFilterToPay);
      expect(PartyBalanceFilter.advance.label(en, customers: false, bothWays: true), en.partyFilterToCollect);
    });

    testWidgets('their page says the shop is to pay, and pays', (tester) async {
      await open(tester, _shop(), '/parties/c1');
      expect(find.text('You will pay'), findsOneWidget);
      await tester.tap(find.text('Make payment'));
      await settleApp(tester);
      expect(find.textContaining('৳2,000'), findsWidgets);
    });

    testWidgets('the till shows "to pay" beside their name', (tester) async {
      await open(tester, _shop(), '/pos');
      await tester.tap(find.text('Tap to choose a customer'));
      await settleApp(tester);
      expect(find.descendant(of: find.byType(PartyBalance), matching: find.text('to pay')), findsOneWidget);
    });
  });

  group('the email on the form', () {
    Future<void> more(WidgetTester tester) async {
      await tester.tap(find.text('More details'));
      await settleApp(tester);
    }

    testWidgets('is not asked until the owner switches it on', (tester) async {
      await open(tester, _shop(email: {'customer': false, 'supplier': false}), '/parties/new');
      await more(tester);
      expect(find.text('Address'), findsOneWidget);
      expect(find.text('Email'), findsNothing);
    });

    testWidgets('is asked where it is on', (tester) async {
      await open(tester, _shop(email: {'customer': true, 'supplier': false}), '/parties/new');
      await more(tester);
      expect(find.text('Email'), findsOneWidget);
    });

    testWidgets('one saved earlier is still there to see', (tester) async {
      await open(tester, _shop(email: {'customer': false, 'supplier': false}), '/parties/c1/edit');
      expect(find.text('karim@example.com'), findsOneWidget);
    });

    test('the father is পিতা', () => expect(AppLocalizationsBn().partyFieldFatherName, 'পিতার নাম'));
  });
}
