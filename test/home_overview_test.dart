// Home: today's figures in the header, the month's in a grid, and no
// percentage that misleads on a quiet day.
//
// The header used to show the month's growth beside *today's* sales, so a
// morning with nothing sold read "৳0 ↘ −29.3%"; and a month with no sales yet
// read −100%. These pin what each figure now says when there is nothing to
// measure.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

Future<void> _pumpHome(
  WidgetTester tester,
  Map<String, Object> body, {
  Size size = const Size(412, 2400),
  double scale = 1.0,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), '/dashboard': (_) => body});
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light, locale: locale),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!);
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

  // On a 360-wide phone "Sales (month)", "Customers owe", "Expenses (month)"
  // and "Purchases (month)" wrapped beside their icons, and "vs last month"
  // dropped under its badge.
  group("the overview's names", () {
    setUpAll(() async => loadAppFonts());

    List<String> names(Locale locale) {
      final l = lookupAppLocalizations(locale);
      return [l.salesMonth, l.profitMonth, l.cashInHand, l.customersOwe, l.expensesMonth, l.purchasesMonth, l.stockValue];
    }

    for (final locale in const [Locale('en'), Locale('bn')]) {
      testWidgets('on a 360-wide phone each is on one line, all at one size, and the trend stays on one line (${locale.languageCode})', (tester) async {
        await _pumpHome(tester, dashboard(), size: const Size(360, 2400), locale: locale);
        final sizes = <double?>{};
        for (final name in names(locale)) {
          final paragraph = tester.renderObject<RenderParagraph>(find.text(name));
          final one = TextPainter(text: paragraph.text, textScaler: paragraph.textScaler, textDirection: paragraph.textDirection, maxLines: 1)..layout();
          expect(paragraph.size.height, lessThan(one.height * 1.5), reason: '"$name" wraps');
          one.dispose();
          sizes.add((paragraph.text as TextSpan).style!.fontSize);
        }
        expect(sizes, hasLength(1));

        final vsLastMonth = find.text(lookupAppLocalizations(locale).vsLastMonthPlain);
        expect(tester.getCenter(vsLastMonth).dy, closeTo(tester.getCenter(find.byType(TrendBadge)).dy, 1));
      });
    }

    testWidgets('where they must wrap (320 wide, 1.3x text), the figures still line up across a row', (tester) async {
      await _pumpHome(tester, dashboard(), size: const Size(320, 2400), scale: 1.3);
      expect(tester.takeException(), isNull);
      // Expenses and Purchases share a row; so do Cash in hand and Customers owe.
      expect(tester.getCenter(find.text('৳38,400')).dy, closeTo(tester.getCenter(find.text('৳6.12L')).dy, 0.5));
      expect(tester.getCenter(find.text('৳32,000')).dy, closeTo(tester.getCenter(find.text('৳1.45L')).dy, 0.5));
      expect(tester.getCenter(find.text('Expenses (month)')).dy, closeTo(tester.getCenter(find.text('Purchases (month)')).dy, 0.1));
    });
  });
}
