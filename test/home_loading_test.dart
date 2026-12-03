// Home while its figures load: the same header, Overview grid and Recent
// sales it shows once they arrive, with a bar where each figure will be.
//
// The old placeholder was four tiles of a made-up height under a bare
// header, so the page jumped when the real seven tiles (or five, for a role
// that can't see purchase prices) came in. These pin that nothing moves.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// Reports, but no purchase prices: no profit figures, no stock value.
StoreContext _noPurchasePrices() => StoreContext(
      id: 's1',
      name: 'Shakib Electronics',
      role: 'cashier',
      memberId: 'm1',
      permissions: ownerPermissions(),
      viewPurchasePrice: false,
      manageAllSales: true,
      itemSettings: ItemSettings.fromJson(const {}),
    );

/// Pumps Home with the dashboard held back until the returned gate opens.
Future<Completer<void>> _pumpHome(
  WidgetTester tester, {
  StoreContext? store,
  double width = 412,
  double scale = 1.0,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  setMoneyLanguage(locale.languageCode);
  setDateLanguage(locale.languageCode);
  addTearDown(() {
    setMoneyLanguage('en');
    setDateLanguage('en');
  });
  final gate = Completer<void>();
  final overrides = await baseOverrides({...routes(), '/dashboard': (_) => dashboard()}, store: store);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...overrides,
        dashboardProvider.overrideWith((ref) async {
          await gate.future;
          return ref.read(apiClientProvider).getJson('/dashboard');
        }),
      ].cast(),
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
  return gate;
}

/// Where everything around the figures sits: each Overview tile (by its
/// name, which shows while loading too), the header's figures, and the
/// sections under the grid.
Map<String, Rect> _layout(WidgetTester tester, AppLocalizations l10n, {required bool profit}) {
  Rect card(String label) => tester.getRect(find.ancestor(of: find.text(label), matching: find.byType(AppCard)).first);
  Rect text(Finder finder) => tester.getRect(finder.first);
  // A line whose width is the figure's own ("Profit ৳6,200", the text after
  // a "+12.4%" badge): only its height and where it sits down the page.
  Rect line(Finder finder) {
    final at = text(finder);
    return Rect.fromLTWH(0, at.top, 0, at.height);
  }
  return {
    for (final label in [
      l10n.salesMonth,
      if (profit) l10n.profitMonth,
      l10n.cashInHand,
      l10n.customersOwe,
      l10n.expensesMonth,
      l10n.purchasesMonth,
      if (profit) l10n.stockValue,
    ])
      label: card(label),
    // Under the total: its line is the same height loading or not.
    if (profit) 'profit chip': line(find.textContaining(l10n.profitAmount('').trim())),
    'overview title': text(find.text(l10n.homeOverview)),
    'quick actions title': text(find.text(l10n.quickActionsTitle)),
    'recent sales title': text(find.text(l10n.recentSales)),
    'vs last month': line(find.text(l10n.vsLastMonthPlain)),
  };
}

void _expectSame(Map<String, Rect> loading, Map<String, Rect> loaded) {
  expect(loading.keys, loaded.keys);
  for (final key in loaded.keys) {
    final (a, b) = (loading[key]!, loaded[key]!);
    // To a twentieth of a pixel: where the trend line is set smaller to fit,
    // the stand-in "+12.5%" and the real "+12.4%" scale a hair apart (0.01).
    for (final (what, x, y) in [('left', a.left, b.left), ('top', a.top, b.top), ('width', a.width, b.width), ('height', a.height, b.height)]) {
      expect(x, moreOrLessEquals(y, epsilon: 0.05), reason: '$key: $what moved from $x to $y when the figures came in');
    }
  }
}

void main() {
  setUpAll(() async => loadAppFonts());

  group('while the figures load, Home is laid out as it will be', () {
    for (final (name, width, scale, locale) in [
      ('a 412-wide phone', 412.0, 1.0, const Locale('en')),
      ('a 360-wide phone in Bangla', 360.0, 1.0, const Locale('bn')),
      ('a 320-wide phone', 320.0, 1.0, const Locale('en')),
      ('a 360-wide phone at 1.3x text', 360.0, 1.3, const Locale('en')),
      ('a 360-wide phone at 2x text', 360.0, 2.0, const Locale('en')),
    ]) {
      testWidgets('on $name', (tester) async {
        final l10n = lookupAppLocalizations(locale);
        final gate = await _pumpHome(tester, width: width, scale: scale, locale: locale);
        final loading = _layout(tester, l10n, profit: true);
        gate.complete();
        await settleApp(tester);
        // The figures are in.
        expect(find.text(l10n.profitAmount(formatMoney(6200))), findsOneWidget);
        _expectSame(loading, _layout(tester, l10n, profit: true));
      });
    }

    testWidgets('with only the tiles a role without purchase prices sees', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final gate = await _pumpHome(tester, store: _noPurchasePrices());
      expect(find.text(l10n.profitMonth), findsNothing);
      expect(find.text(l10n.stockValue), findsNothing);
      expect(find.textContaining('Profit'), findsNothing);
      final loading = _layout(tester, l10n, profit: false);
      gate.complete();
      await settleApp(tester);
      expect(find.text(l10n.profitMonth), findsNothing);
      _expectSame(loading, _layout(tester, l10n, profit: false));
    });
  });

  testWidgets("Recent sales' rows are a sale's height while they load", (tester) async {
    final gate = await _pumpHome(tester, width: 360);
    final pending = [for (final row in find.byType(AppListRow).evaluate()) tester.getRect(find.byWidget(row.widget))];
    expect(pending, hasLength(5));
    final cardTop = pending.first.top;
    gate.complete();
    await settleApp(tester);
    // A paid sale: its amount over a "Paid" chip.
    final paid = tester.getRect(find.ancestor(of: find.text('Karim Traders'), matching: find.byType(AppListRow)));
    expect(paid.top, moreOrLessEquals(cardTop, epsilon: 0.01));
    for (final row in pending) {
      expect(row.height, moreOrLessEquals(paid.height, epsilon: 0.01));
    }
  });

  testWidgets('a figure that is still loading says nothing to a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpHome(tester);
    // The stand-ins ("৳10,000", "+12.5%") are there for their size only.
    expect(find.bySemanticsLabel(RegExp('10,000')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'\+12\.5%')), findsNothing);
    handle.dispose();
  });
}
