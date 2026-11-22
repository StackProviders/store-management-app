// Parties: who owes what, found fast.
//
// The list is held on the phone (party_directory.dart) because the API only
// filters by type and name; these tests pin the three things that makes
// possible and that a regression would quietly break: the balance filters
// read the server's sign the right way round for suppliers, search reaches
// phone numbers and the other script, and the whole list arrives however
// many pages it takes.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/core/widgets/premium.dart';
import 'package:store_management_app/features/parties/party_directory.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Party _party(String name, String type, num balance, {String? phone, String? address, String? id}) => Party.fromJson({
      'id': id ?? name,
      'name': name,
      'type': type,
      'balance': balance,
      'contactInfo': {'phone': ?phone, 'address': ?address},
    });

/// `GET /parties` as the server answers it: by type, newest first, at most
/// `limit` a page.
Object Function(RequestOptions) _partiesRoute(List<Map<String, Object?>> rows, {List<int>? offsetsAsked}) => (options) {
      final q = options.queryParameters;
      final type = q['type'];
      final limit = int.parse('${q['limit'] ?? 20}');
      final offset = int.parse('${q['offset'] ?? 0}');
      offsetsAsked?.add(offset);
      final matching = rows.where((r) => type == null || r['type'] == type).toList();
      final slice = matching.skip(offset).take(limit).toList();
      return {
        'data': slice,
        'meta': {'total': matching.length, 'limit': limit, 'offset': offset, 'hasMore': offset + slice.length < matching.length},
      };
    };

Future<void> _pumpParties(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
  tester.view.physicalSize = const Size(412, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), '/parties': _partiesRoute(parties())}, prefs: prefs);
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
        home: const PartiesScreen(),
      ),
    ),
  );
  await settleApp(tester);
}

/// A plain tap. Not `ensureVisible` first: it would also scroll the tab
/// pages sideways to line the target up with their left edge, which no
/// finger does.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder.first);
  await settleApp(tester);
}

/// The party names on screen, top to bottom.
List<String> _listed(WidgetTester tester) {
  final names = parties().map((p) => p['name']! as String).where((n) => find.descendant(of: find.byType(PartyTile), matching: find.text(n)).evaluate().isNotEmpty).toList();
  names.sort((a, b) => tester.getTopLeft(find.text(a).first).dy.compareTo(tester.getTopLeft(find.text(b).first).dy));
  return names;
}

/// A filter chip, on the given tab's page (0 customers, 1 suppliers): both
/// pages stay built once visited, so a chip label can be on each.
Finder _chip(String label, {int page = 0}) => find.descendant(
      of: find.byType(KeepAlivePage, skipOffstage: false).at(page),
      matching: find.byWidgetPredicate((w) => w is FilterPill && w.label == label, skipOffstage: false),
      skipOffstage: false,
    );

void main() {
  group('a party balance', () {
    test('reads the shop\'s one sign the usual way round for each kind of party', () {
      // The server keeps one sign for everyone: above zero is owed to the
      // shop. A purchase on credit takes a supplier below zero.
      final owesUs = _party('Nusrat', 'customer', 5800);
      final paidAhead = _party('Rahim', 'customer', -500);
      final weOwe = _party('Smart Tech', 'supplier', -86000);
      final wePaidAhead = _party('Global', 'supplier', 1200);

      expect(owesUs.due, 5800);
      expect(owesUs.hasDue, isTrue);
      expect(paidAhead.inAdvance, isTrue);
      expect(weOwe.due, 86000);
      expect(weOwe.hasDue, isTrue, reason: 'a supplier the shop owes is "to pay", not an advance');
      expect(wePaidAhead.inAdvance, isTrue);
      expect(_party('Karim', 'customer', 0.004).hasDue, isFalse, reason: 'a rounding remainder is settled');
    });
  });

  group('filterParties', () {
    final all = [
      _party('Karim Traders', 'customer', 0, phone: '01711-223344'),
      _party('Nusrat Jahan', 'customer', 5800, phone: '01819-556677', address: 'Nimaidighi'),
      _party('রহিম স্টোর', 'customer', 32000),
      _party('Sumon Ahmed', 'customer', -400, phone: '01612-345678'),
    ];

    test('narrows by where the balance stands', () {
      expect(filterParties(all, filter: PartyBalanceFilter.due).map((p) => p.name), ['Nusrat Jahan', 'রহিম স্টোর']);
      expect(filterParties(all, filter: PartyBalanceFilter.advance).map((p) => p.name), ['Sumon Ahmed']);
      expect(filterParties(all, filter: PartyBalanceFilter.settled).map((p) => p.name), ['Karim Traders']);
    });

    test('orders by name, by the most owed, or keeps the server\'s newest-first', () {
      expect(filterParties(all).map((p) => p.name), all.map((p) => p.name));
      expect(filterParties(all, sort: PartySort.balanceHigh).map((p) => p.name).first, 'রহিম স্টোর');
      expect(filterParties(all, sort: PartySort.balanceHigh).map((p) => p.name).last, 'Sumon Ahmed');
      expect(filterParties(all, sort: PartySort.nameAsc).map((p) => p.name).take(3), ['Karim Traders', 'Nusrat Jahan', 'Sumon Ahmed']);
    });

    test('finds a party by phone, typed with or without the dashes, in either digits', () {
      expect(filterParties(all, query: '01612').map((p) => p.name), ['Sumon Ahmed']);
      expect(filterParties(all, query: '345678').map((p) => p.name), ['Sumon Ahmed']);
      expect(filterParties(all, query: '০১৮১৯').map((p) => p.name), ['Nusrat Jahan']);
      // Two digits are a name fragment, not a phone search.
      expect(filterParties(all, query: '17'), isEmpty);
    });

    test('finds a party by name or area, across scripts and inside words', () {
      expect(filterParties(all, query: 'nus').map((p) => p.name), ['Nusrat Jahan']);
      expect(filterParties(all, query: 'jahan').map((p) => p.name), ['Nusrat Jahan']);
      expect(filterParties(all, query: 'nimaidighi').map((p) => p.name), ['Nusrat Jahan']);
      expect(filterParties(all, query: 'rahim').map((p) => p.name), ['রহিম স্টোর']);
      expect(filterParties(all, query: 'zzz'), isEmpty);
      expect(filterParties(all, query: 'traders karim').map((p) => p.name), ['Karim Traders']);
    });
  });

  group('the party list', () {
    // A plain test: a container driven from a widget test's fake clock never
    // gets its requests answered.
    test('arrives whole however many pages it takes', () async {
      final many = [
        for (var i = 0; i < 250; i++) {'id': 'c$i', 'name': 'Customer $i', 'type': 'customer', 'balance': i.isEven ? 100 : 0},
      ];
      final asked = <int>[];
      final overrides = await baseOverrides({'/parties': _partiesRoute(many, offsetsAsked: asked)});
      final container = ProviderContainer(overrides: overrides.cast());
      addTearDown(container.dispose);
      final sub = container.listen(partyDirectoryProvider('customer'), (_, _) {});
      addTearDown(sub.close);

      final list = await container.read(partyDirectoryProvider('customer').future);
      expect(list, hasLength(250));
      expect(list.map((p) => p.id).toSet(), hasLength(250));
      expect(asked..sort(), [0, 100, 200], reason: 'three pages of the API\'s 100');
    });
  });

  group('the Parties tab', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('says how many of each, and how many owe', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpParties(tester);

      // Four customers and two suppliers in the fixture.
      expect(find.descendant(of: find.byType(PillTabBar), matching: find.text('4')), findsOneWidget);
      expect(find.descendant(of: find.byType(PillTabBar), matching: find.text('2')), findsOneWidget);
      expect(_chip('All · 4'), findsOneWidget);
      expect(_chip('To collect · 3'), findsOneWidget);
      expect(_chip('Settled · 1'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('"To collect" lists who owes, and what it comes to', (tester) async {
      await _pumpParties(tester);
      await _tap(tester, _chip('To collect · 3'));

      expect(_listed(tester), unorderedEquals(['Nusrat Jahan', 'Dhaka Gadget House', 'Sumon Ahmed']));
      expect(find.text('Total to collect'), findsOneWidget);
      expect(find.text('3 customers'), findsOneWidget);
      // 5,800 + 32,000 + 8,900.
      expect(find.byWidgetPredicate((w) => w is SummaryStrip && w.amount == 46700), findsOneWidget);
    });

    testWidgets('suppliers the shop owes are "to pay", not advances', (tester) async {
      await _pumpParties(tester);
      await _tap(tester, find.text('Suppliers'));

      // Both fixture suppliers are below zero: bought on credit.
      expect(_chip('To pay · 2', page: 1), findsOneWidget);
      expect(_chip('Advance · 0', page: 1), findsOneWidget);
      expect(find.text('to pay'), findsNWidgets(2));
      expect(find.text('advance'), findsNothing);
    });

    testWidgets('search reaches the phone number', (tester) async {
      await _pumpParties(tester);
      await tester.enterText(find.byType(TextField), '01612');
      await tester.pump(const Duration(milliseconds: 400));
      await settleApp(tester);

      expect(_listed(tester), ['Sumon Ahmed']);
    });

    testWidgets('sorts by the most owed, and remembers it', (tester) async {
      await _pumpParties(tester);
      await _tap(tester, find.byTooltip('Sort by'));
      await _tap(tester, find.text('Biggest balance first'));

      expect(_listed(tester), ['Dhaka Gadget House', 'Sumon Ahmed', 'Nusrat Jahan', 'Karim Traders']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PartySort.prefKey), 'balanceHigh');
    });
  });
}
