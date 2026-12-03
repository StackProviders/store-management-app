// Home's "Quick actions": the create sheet's actions, on Home itself, each on
// its own card, under the Overview.
//
// Home used to reach four of them (New sale, Scan & sell, Payment in, Add
// expense) from its header; Payment out, New purchase, Add item and Add party
// were only in the sheet behind the Sell button's long press. The sheet holds
// the same eight, Price checker in Scan & sell's place for a store that tracks
// no serials (test/serial_tracking_switch_test.dart): two full rows. These
// pin that the grid holds the sheet's list in its order for the same roles,
// and that it stays on screen at the sizes that squeeze it: the 320-wide
// floor, 2× text, and Bangla at 1.6×.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _all = ['New sale', 'Scan & sell', 'Payment in', 'Payment out', 'Add expense', 'New purchase', 'Add item', 'Add party'];

/// Home at [size] and [scale], on a router that knows where the tiles go.
Future<void> _pumpHome(
  WidgetTester tester, {
  StoreContext? store,
  Size size = const Size(412, 2400),
  double scale = 1.0,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides(routes(), store: store);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
    for (final action in QuickAction.all)
      GoRoute(path: Uri.parse(action.route).path, builder: (_, state) => Scaffold(body: Text('opened ${state.uri}'))),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp.router(
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: AppSystemUi(child: child!),
          );
        },
      ),
    ),
  );
  await settleApp(tester);
}

/// The grid's tiles, by label, in reading order.
Finder _tile(String label) => find.ancestor(of: find.text(label), matching: find.byType(QuickActionTile));

/// How many tiles share the first tile's row.
int _firstRowLength(WidgetTester tester) {
  final tiles = tester.widgetList<QuickActionTile>(find.byType(QuickActionTile)).toList();
  final top = tester.getTopLeft(find.byWidget(tiles.first)).dy;
  return tiles.where((t) => tester.getTopLeft(find.byWidget(t)).dy == top).length;
}

/// How many rows the tiles take.
int _rows(WidgetTester tester) =>
    {for (final t in tester.widgetList<QuickActionTile>(find.byType(QuickActionTile))) tester.getTopLeft(find.byWidget(t)).dy}.length;

void main() {
  setUpAll(() async {
    // The real typefaces: the test font's square glyphs are far wider, and
    // the sizes below are about what fits.
    await loadAppFonts();
    demoCatalogItems = items();
    demoCategories = categories();
  });

  testWidgets('an owner gets the sheet\'s actions, in its order, in two rows', (tester) async {
    await _pumpHome(tester);
    expect(find.text('Quick actions'), findsOneWidget);
    final shown = [for (final t in tester.widgetList<QuickActionTile>(find.byType(QuickActionTile))) t.action.label];
    expect(shown, _all);
    expect(QuickAction.available(demoStore()).map((a) => a.label), _all);
    // The demo store tracks serials: Scan & sell, and no Price checker.
    expect(find.text('Price checker'), findsNothing);
    for (final label in _all) {
      final at = tester.getRect(_tile(label));
      expect(at.left >= 0 && at.right <= 412, isTrue, reason: '$label is inside the screen');
    }
    // Four to a row on a phone; New sale is a tile like the rest.
    expect(_firstRowLength(tester), 4);
    expect(_rows(tester), 2);
    expect(tester.getSize(_tile('New sale')).width, tester.getSize(_tile('Add party')).width);
  });

  testWidgets('the overview comes first, the actions under it', (tester) async {
    await _pumpHome(tester);
    expect(tester.getTopLeft(find.text('Overview')).dy, lessThan(tester.getTopLeft(find.text('Quick actions')).dy));
    expect(tester.getTopLeft(find.text('Stock value')).dy, lessThan(tester.getTopLeft(find.text('New sale')).dy));
  });

  testWidgets('a seller gets only what a seller may do', (tester) async {
    final seller = demoStore(owner: false);
    await _pumpHome(tester, store: seller);
    final shown = [for (final t in tester.widgetList<QuickActionTile>(find.byType(QuickActionTile))) t.action.id];
    expect(shown, [for (final a in QuickAction.available(seller)) a.id]);
    for (final label in ['Add expense', 'New purchase', 'Add item']) {
      expect(find.text(label), findsNothing, reason: 'a seller may not $label');
    }
    expect(find.text('Payment out'), findsOneWidget);
  });

  testWidgets('a role that may create nothing gets no section at all', (tester) async {
    await _pumpHome(
      tester,
      store: StoreContext(
        id: 's1',
        name: 'Shakib Electronics',
        role: 'viewer',
        memberId: 'm1',
        permissions: const {
          'report': ['read'],
          'sales': ['read'],
        },
        viewPurchasePrice: false,
        manageAllSales: false,
        itemSettings: ItemSettings.fromJson(const {}),
      ),
    );
    expect(find.text('Quick actions'), findsNothing);
    expect(find.byType(QuickActionTile), findsNothing);
  });

  testWidgets('a tile opens its form', (tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('New purchase'));
    await settleApp(tester);
    expect(find.text('opened /purchases/new'), findsOneWidget);
  });

  group('stays on screen', () {
    testWidgets('320 wide: still four to a row, two rows', (tester) async {
      await _pumpHome(tester, size: const Size(320, 2400));
      expect(find.byType(QuickActionTile), findsNWidgets(8));
      expect(_firstRowLength(tester), 4);
      expect(_rows(tester), 2);
    });

    testWidgets('320 wide at 2x text: two to a row', (tester) async {
      await _pumpHome(tester, size: const Size(320, 3600), scale: 2.0);
      expect(find.byType(QuickActionTile), findsNWidgets(8));
      expect(_firstRowLength(tester), 2);
    });

    testWidgets('bangla at 1.6x: three to a row', (tester) async {
      await _pumpHome(tester, size: const Size(360, 3000), scale: 1.6, locale: const Locale('bn'));
      expect(find.text('দ্রুত কাজ'), findsOneWidget);
      expect(find.byType(QuickActionTile), findsNWidgets(8));
      expect(_firstRowLength(tester), 3);
    });

    testWidgets('a seller, 320 wide at 2x text', (tester) async {
      await _pumpHome(tester, store: demoStore(owner: false), size: const Size(320, 3600), scale: 2.0);
      expect(find.byType(QuickActionTile), findsWidgets);
    });

    testWidgets('a tablet balances its rows', (tester) async {
      // Eight at about 96 points each: seven would fit, so 4 + 4 rather than
      // 7 + 1.
      await _pumpHome(tester, size: const Size(800, 2400));
      expect(_firstRowLength(tester), 4);
      expect(_rows(tester), 2);
    });

    testWidgets('a desktop window puts all eight in one row', (tester) async {
      await _pumpHome(tester, size: const Size(1280, 2400));
      expect(_firstRowLength(tester), 8);
    });
  });
}
