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
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/premium.dart';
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

  // On a 360-wide phone "Payment out", "Add expense" and "New purchase"
  // wrapped while "Add item" didn't, and the tiles centred what they held,
  // so icons and names sat at different heights along a row.
  group('names', () {
    for (final (name, locale) in const [('English', Locale('en')), ('Bangla', Locale('bn'))]) {
      testWidgets('on a 360-wide phone every name is on one line, all at one size ($name)', (tester) async {
        await _pumpHome(tester, size: const Size(360, 2400), locale: locale);
        final names = _names(tester);
        for (final paragraph in names) {
          expect(_lines(paragraph), 1, reason: '"${paragraph.text.toPlainText()}" wraps');
        }
        expect({for (final p in names) (p.text as TextSpan).style!.fontSize}, hasLength(1));
        // Smaller than the 12.5 they were, not unreadably so.
        expect((names.first.text as TextSpan).style!.fontSize, inInclusiveRange(9.5, 12.5));
        _expectRowsLineUp(tester);
      });
    }

    for (final (what, size, scale) in const [('320 wide', Size(320, 2400), 1.0), ('360 wide at 1.3x text', Size(360, 2400), 1.3)]) {
      testWidgets('$what: where a name wraps, icons and names still line up along each row', (tester) async {
        await _pumpHome(tester, size: size, scale: scale);
        expect(_names(tester).map(_lines), contains(2), reason: 'some name wraps here');
        _expectRowsLineUp(tester);
        // Every tile is the same height, the one-line names' too.
        expect({for (final label in _all) tester.getSize(_tile(label)).height}, hasLength(1));
      });
    }
  });
}

/// Each tile's name as drawn, in reading order.
List<RenderParagraph> _names(WidgetTester tester) => [
      for (final t in tester.widgetList<QuickActionTile>(find.byType(QuickActionTile)))
        tester.renderObject<RenderParagraph>(_name(find.byWidget(t))),
    ];

/// A tile's name (its icon draws as text too, but not as a [Text]).
Finder _name(Finder tile) => find.descendant(of: find.descendant(of: tile, matching: find.byType(Text)), matching: find.byType(RichText));

/// How many lines [paragraph] takes.
int _lines(RenderParagraph paragraph) {
  final one = TextPainter(text: paragraph.text, textScaler: paragraph.textScaler, textDirection: paragraph.textDirection, maxLines: 1)..layout();
  final lines = (paragraph.size.height / one.height).round();
  one.dispose();
  return lines;
}

/// Along every row, the icons start at one height and the names sit level
/// (in the middle of the two-line area each keeps, when some wrap).
void _expectRowsLineUp(WidgetTester tester) {
  final tiles = tester.widgetList<QuickActionTile>(find.byType(QuickActionTile)).map(find.byWidget).toList();
  final rows = <double, List<Finder>>{};
  for (final tile in tiles) {
    rows.putIfAbsent(tester.getTopLeft(tile).dy, () => []).add(tile);
  }
  for (final row in rows.values) {
    expect({for (final t in row) tester.getTopLeft(find.descendant(of: t, matching: find.byType(IconTile))).dy}, hasLength(1), reason: 'icons line up');
    expect({for (final t in row) (tester.getCenter(_name(t)).dy * 10).round()}, hasLength(1), reason: 'names line up');
  }
}
