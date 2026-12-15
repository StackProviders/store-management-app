// NEXT_TASKS ২১, the owner's seven points: Home starts with its tiles and
// says only what is left to do; Reports opens on four figures; the search
// finds the app's own pages; "What you can do" lists every feature; times
// read the way a shop says them.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/app/features.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/search_text.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/tile_grid.dart';
import 'package:store_management_app/features/more/what_you_can_do_screen.dart';
import 'package:store_management_app/features/reports/reports_screen.dart';
import 'package:store_management_app/features/sales/installments.dart';
import 'package:store_management_app/features/shop/more_features_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

StoreContext _shop({ShopTypeId type = ShopTypeId.electronics, Set<String> modules = const {'emi'}, String? role, StoreBilling? billing}) {
  final base = demoStore(role: role);
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: base.itemSettings,
    billing: billing ?? base.billing,
    shopProfile: ShopProfile(type: type),
    modules: modules,
  );
}

StoreBilling _trial(int days) => StoreBilling.fromJson({...trialSubscription(), 'daysLeft': days});

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await loadAppFonts();
  });
  tearDown(() => setDateLanguage('en'));

  group('Home', () {
    Map<String, Object Function(RequestOptions)> progress({bool staff = false}) => {
          ...routes(),
          '/setup/progress': (_) => {
                'data': {'items': true, 'sale': true, 'staff': staff, 'creditSale': true},
              },
        };

    testWidgets('starts with the tiles; the checklist under them has only what is left', (tester) async {
      await pumpRoutedApp(tester, routes: progress(), store: _shop());
      expect(find.text('Steps left: 2'), findsOneWidget);
      expect(find.text('3 of 5'), findsOneWidget);
      expect(find.text('Add your products'), findsNothing, reason: 'done');
      final tiles = tester.getTopLeft(find.byType(TileGrid).first).dy;
      expect(tiles, lessThan(tester.getTopLeft(find.text('Steps left: 2')).dy));
      expect(tiles, lessThan(tester.getTopLeft(find.text('Close your cash')).dy));
    });

    testWidgets('a trial is one quiet line until its last week', (tester) async {
      const body = 'Choose a plan to keep everything after the trial';
      await pumpRoutedApp(tester, routes: progress(), store: _shop(billing: _trial(20)));
      expect(find.textContaining('trial: '), findsOneWidget);
      // Right under today's sales, where it is seen on opening the app.
      expect(tester.getTopLeft(find.textContaining('trial: ')).dy, lessThan(tester.getTopLeft(find.byType(TileGrid).first).dy));
      expect(find.text(body), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await pumpRoutedApp(tester, routes: progress(), store: _shop(billing: _trial(5)));
      expect(find.text(body), findsOneWidget);
      expect(tester.getTopLeft(find.text(body)).dy, lessThan(tester.getTopLeft(find.byType(TileGrid).first).dy));
    });
  });

  testWidgets('Reports opens on four figures, the rest one tap away', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), store: _shop());
    router.go('/reports');
    await settleApp(tester);
    expect(find.byType(ReportsScreen), findsOneWidget);
    expect(find.text('Still to collect'), findsOneWidget);
    expect(find.textContaining('taka in every 100'), findsOneWidget);
    expect(find.text('Revenue'), findsNothing);
    expect(find.text('Average memo'), findsNothing);
    await tester.tap(find.text('More figures'));
    await tester.pumpAndSettle();
    expect(find.text('Average memo'), findsOneWidget);
    expect(find.text('Sales after returns'), findsOneWidget);
  });

  group('the search', () {
    Future<void> type(WidgetTester tester, String query, {StoreContext? store}) async {
      final router = await pumpRoutedApp(tester, routes: routes(), store: store ?? _shop());
      router.go('/search');
      await settleApp(tester);
      await tester.enterText(find.byType(TextField).first, query);
      await settleApp(tester);
    }

    testWidgets("opens the app's own pages", (tester) async {
      await type(tester, 'installments');
      expect(find.text('PAGES AND FEATURES'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(AppListRow), matching: find.textContaining('Installments', findRichText: true)).first);
      await settleApp(tester);
      expect(find.byType(InstallmentsScreen), findsOneWidget);
    });

    testWidgets('sends the owner to the switch of what is off, and says nothing of it to a seller', (tester) async {
      await type(tester, 'expiry');
      expect(find.text('Off'), findsOneWidget);
      await tester.tap(find.text('Off'));
      await settleApp(tester);
      expect(find.byType(MoreFeaturesScreen), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await type(tester, 'expiry', store: _shop(role: 'seller'));
      expect(find.text('Off'), findsNothing);
    });

    test('every switch is found by its everyday name, in an app of either language', () {
      for (final code in ['en', 'bn']) {
        final features = appFeatures(lookupAppLocalizations(Locale(code)), _shop(modules: {for (final m in ShopCatalog.modules) m.id}));
        for (final (typed, route) in [('kisti', '/installments'), ('কিস্তি', '/installments'), ('secondary unit', '/items/new'), ('দ্বিতীয় একক', '/items/new'), ('loan', '/loans'), ('বেতন', '/staff')]) {
          expect([for (final f in features) if (f.matches(typed)) f.route], contains(route), reason: '$typed in $code');
        }
      }
    });

    test('finds a word by its sound in the other script', () {
      expect(matchesText('kisti', 'কিস্তি'), isTrue);
      expect(matchesText('কিস্তি', 'কিস্তি: বাকি টাকা ভাগ করে নিন'), isTrue);
      expect(matchesText('cash মেলানো', 'ক্যাশ মেলানো'), isTrue);
      expect(matchesText('মেয়াদ', 'মেয়াদ'), isTrue, reason: 'য় as one letter or two');
      expect(matchesText('printer', 'কিস্তি'), isFalse);
      expect(matchesText('', 'anything'), isTrue);
    });
  });

  group('What you can do', () {
    testWidgets('lists features with a button each, and opens one', (tester) async {
      final router = await pumpRoutedApp(tester, routes: routes(), store: _shop(), size: const Size(412, 4200));
      router.go('/what-you-can-do');
      await settleApp(tester);
      expect(find.byType(WhatYouCanDoScreen), findsOneWidget);
      expect(find.text('Open'), findsWidgets);
      expect(find.text('Turn on'), findsWidgets);
      await tester.tap(find.text('How much you sold and made, and what sells most'));
      await settleApp(tester);
      expect(find.byType(ReportsScreen), findsOneWidget);
    });

    testWidgets('every feature of every kind of shop has a page', (tester) async {
      final router = await pumpRoutedApp(tester, routes: routes());
      final l10n = lookupAppLocalizations(const Locale('en'));
      for (final type in ShopTypeId.values) {
        for (final modules in [const <String>{}, {for (final m in ShopCatalog.modules) m.id}]) {
          final features = appFeatures(l10n, _shop(type: type, modules: modules));
          expect(features.length, greaterThan(30));
          for (final feature in features) {
            expect(router.configuration.findMatch(Uri.parse(feature.route)).isError, isFalse, reason: feature.route);
            expect(feature.line, isNotEmpty, reason: feature.title);
          }
          expect(features.where((f) => f.off).length, modules.isEmpty ? ShopCatalog.modules.length : 0);
        }
      }
    });
  });

  test('a time reads the way a shop says it, and paper keeps its look', () {
    final at = DateTime(2026, 12, 15, 15, 30);
    expect(formatTime(at), '3:30 PM');
    setDateLanguage('bn');
    expect(formatTime(at), 'বিকেল ৩:৩০');
    expect(formatDateTime(at), '${formatDate(at)}, বিকেল ৩:৩০');
    for (final (hour, word) in [(0, 'রাত'), (5, 'ভোর'), (9, 'সকাল'), (12, 'দুপুর'), (19, 'সন্ধ্যা'), (21, 'রাত')]) {
      expect(formatTime(DateTime(2026, 12, 15, hour, 5)), startsWith('$word '));
    }
    expect(formatPrintDateTime(at), contains('৩:৩০ PM'));
  });
}
