import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/core/widgets/highlight_text.dart';
import 'package:store_management_app/features/search/search_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Future<void> _pumpSearch(WidgetTester tester, List<Object> overrides) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides.cast(), catalogProvider.overrideWith(FakeCatalog.new)],
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: const GlobalSearchScreen(),
      ),
    ),
  );
  await _settle(tester);
}

/// Lets the debounce fire and the fake server answer.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// A search tag, found by its label (the count sits beside it).
Finder _tag(String label) => find.ancestor(of: find.text(label), matching: find.byType(AnimatedContainer)).first;

void main() {
  setUpAll(() => demoCatalogItems = items());

  group('search words and highlights', () {
    test('words are lowercased, split on spaces and not repeated', () {
      expect(searchWords('  Smart  smart TECH '), ['smart', 'tech']);
      expect(searchWords(''), isEmpty);
    });

    test('overlapping and repeated matches merge into ranges', () {
      expect(matchRanges('Smart Tech Smart', ['sma', 'art', 'tech']), [(0, 5), (6, 10), (11, 16)]);
      expect(matchRanges('Karim Traders', ['zzz']), isEmpty);
      expect(matchRanges('Karim', const []), isEmpty);
    });
  });

  group('payment filter query', () {
    test('Due asks the server for partial + unpaid, completed only', () {
      expect(paymentFilterQuery('due', settledStatus: 'completed'), {'paymentStatus': 'partial,unpaid', 'status': 'completed'});
    });

    test('a status the user picked wins; no filter sends nothing', () {
      expect(paymentFilterQuery('paid', status: 'draft', settledStatus: 'completed'), {'paymentStatus': 'paid', 'status': 'draft'});
      expect(paymentFilterQuery(null, settledStatus: 'received'), {'paymentStatus': null, 'status': null});
    });
  });

  group('search response', () {
    test('kinds the role can\'t read stay null; complete when every match came', () {
      final result = RemoteSearch.fromJson({
        'sales': {'items': <Object>[], 'total': 0},
        'parties': {
          'items': [
            {'id': 'p1', 'name': 'Karim', 'type': 'customer'},
          ],
          'total': 7,
        },
        'purchases': null,
      });
      expect(result.purchases, isNull);
      expect(result.sales!.complete, isTrue);
      expect(result.parties!.items.single.name, 'Karim');
      expect(result.of(SearchKind.parties)!.complete, isFalse);
    });
  });

  group('search screen', () {
    testWidgets('results show while typing, with a count on every tag', (tester) async {
      await _pumpSearch(tester, await baseOverrides(routes()));
      await tester.enterText(find.byType(TextField), 'smart');
      await _settle(tester);

      expect(find.text('Xiaomi Smart Band 8'), findsOneWidget); // item, on-device
      expect(find.text('Smart Tech Distribution'), findsNWidgets(3)); // the party and two purchases
      // Items 1, Sales 0, Parties 1, Purchases 2.
      expect(find.descendant(of: _tag('Purchases'), matching: find.text('2')), findsOneWidget);
      expect(find.descendant(of: _tag('Sales'), matching: find.text('0')), findsOneWidget);
    });

    testWidgets('a tag shows only that kind', (tester) async {
      await _pumpSearch(tester, await baseOverrides(routes()));
      await tester.enterText(find.byType(TextField), 'smart');
      await _settle(tester);
      await tester.tap(_tag('Purchases'));
      await _settle(tester);

      expect(find.text('Smart Tech Distribution'), findsNWidgets(2));
      expect(find.text('Xiaomi Smart Band 8'), findsNothing);

      await tester.tap(_tag('Items'));
      await _settle(tester);
      expect(find.text('Xiaomi Smart Band 8'), findsOneWidget);
      expect(find.text('Smart Tech Distribution'), findsNothing);
    });

    testWidgets('words match in any order', (tester) async {
      await _pumpSearch(tester, await baseOverrides(routes()));
      await tester.enterText(find.byType(TextField), 'band xiaomi');
      await _settle(tester);
      expect(find.text('Xiaomi Smart Band 8'), findsOneWidget);
    });

    testWidgets('sellers get no Purchases tag', (tester) async {
      await _pumpSearch(tester, await baseOverrides(routes(), store: demoStore(owner: false)));
      expect(find.text('Purchases'), findsNothing);
      expect(find.text('Sales'), findsOneWidget);
    });
  });
}
