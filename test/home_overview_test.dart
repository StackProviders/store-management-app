// Home: today's figures in the header, the month's in a grid, and no
// percentage that misleads on a quiet day.
//
// The header used to show the month's growth beside *today's* sales, so a
// morning with nothing sold read "৳0 ↘ −29.3%"; and a month with no sales yet
// read −100%. These pin what each figure now says when there is nothing to
// measure.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/premium.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// The fixture dashboard with [metrics] laid over its own.
Map<String, Object> _dashboard(Map<String, Object> metrics) {
  final base = dashboard();
  final data = Map<String, Object?>.from(base['data']! as Map);
  data['metrics'] = {...(data['metrics']! as Map<String, Object?>), ...metrics};
  return {'data': data};
}

Future<void> _pumpHome(WidgetTester tester, Map<String, Object> body, {Size size = const Size(412, 2400)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), '/dashboard': (_) => body});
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
        home: const HomeScreen(),
      ),
    ),
  );
  await settleApp(tester);
}

void main() {
  group('percentages', () {
    test('a share of nothing is 0%, never NaN or infinity', () {
      expect(sharePercent(720, 2560), closeTo(28.125, 0.001));
      expect(sharePercent(720, 0), 0);
      expect(sharePercent(0, 0), 0);
      expect(sharePercent(-50, 0), 0);
      expect(sharePercent(double.nan, 100), 0);
      expect(sharePercent(10, double.infinity), 0);
    });

    test('nothing to report reads 0%, not 0.0% or NaN%', () {
      expect(formatPercent(0), '0%');
      expect(formatPercent(0.04), '0%');
      expect(formatPercent(double.nan), '0%');
      expect(formatPercent(12.4), '+12.4%');
      expect(formatPercent(-29.3), '-29.3%');
      expect(formatPercent(28.1, signed: false), '28.1%');
    });
  });

  group('the home header', () {
    testWidgets('shows today\'s profit and margin, and no month figure', (tester) async {
      await _pumpHome(tester, dashboard());
      // 6,200 of 48,500.
      expect(find.text('Profit ৳6,200'), findsOneWidget);
      expect(find.text('12.8% margin'), findsOneWidget);
      // The month's +12.4% belongs to the month, in the grid below.
      expect(find.text('+12.4%'), findsOneWidget);
      expect(find.ancestor(of: find.text('+12.4%'), matching: find.byType(TrendBadge)), findsOneWidget);
    });

    testWidgets('with nothing sold yet today reads a 0% margin', (tester) async {
      await _pumpHome(tester, _dashboard({'todayRevenue': 0, 'todayProfit': 0}));
      expect(find.text('Profit ৳0'), findsOneWidget);
      expect(find.text('0% margin'), findsOneWidget);
    });
  });

  group('the overview', () {
    testWidgets('puts every figure on screen at once, none behind a swipe', (tester) async {
      await _pumpHome(tester, dashboard());
      for (final label in ['Sales (month)', 'Profit (month)', 'Cash in hand', 'Customers owe', 'Expenses (month)', 'Purchases (month)', 'Stock value']) {
        final found = find.text(label);
        expect(found, findsOneWidget, reason: label);
        final at = tester.getRect(found);
        expect(at.left >= 0 && at.right <= 412, isTrue, reason: '$label is inside the screen');
      }
    });

    testWidgets('a month with no sales yet is 0%, not −100%', (tester) async {
      // What the server sends on the 1st: nothing this month, something last.
      await _pumpHome(tester, _dashboard({
        'revenue': {'current': 0, 'growth': -100, 'profit': 0},
      }));
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('-100%'), findsNothing);
      expect(find.text('0% margin'), findsWidgets);
    });

    testWidgets('a figure with paisa reads in whole taka at a glance', (tester) async {
      await _pumpHome(tester, _dashboard({
        'revenue': {'current': 37274, 'growth': -29.3, 'profit': 7198.04},
      }));
      expect(find.text('৳7,198'), findsOneWidget);
      expect(find.text('৳7,198.04'), findsNothing);
      // 7,198.04 of 37,274.
      expect(find.text('19.3% margin'), findsOneWidget);
    });
  });
}
