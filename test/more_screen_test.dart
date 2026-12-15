// More and the settings hubs.
//
// More used to be 27 rows in six groups, about three phone screens long,
// with settings spread over five places (two rows both called
// "Notifications", Sign out twice, Payments in and out as two rows of one
// page). It is now one screen: the pages as tiles under Business and Tools
// and team, then Settings as three rows (Store, App, Account) that each hold
// the pages they name. These pin that structure for the roles that see it,
// and that every tile shows its whole name ("Purchase returns", a long
// Bangla word) without splitting a word, at the sizes that squeeze it: the
// 320-wide floor, 2x text, Bangla at 1.6x, and a tablet.
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/premium.dart';
import 'package:store_management_app/core/widgets/tile_grid.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/more/more_screen.dart';
import 'package:store_management_app/features/store/store_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _business = ['Purchases', 'Payments', 'Installments', 'Expenses', 'Cash close', 'Loans', 'Sales returns', 'Purchase returns', 'Online orders', 'Reports'];
const _tools = ['Price checker', 'Warranty checker', 'Warranty service', 'Warranty stock', 'Staff', 'Leaves'];

/// [screen] at [size] and [scale], on a router that says where a tap went.
Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  StoreContext? store,
  Size size = const Size(412, 2000),
  double scale = 1.0,
  Locale locale = const Locale('en'),
  Map<String, Object Function(RequestOptions)> extra = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), ...extra}, store: store);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => screen),
    GoRoute(path: '/:a', builder: (_, state) => Scaffold(body: Text('opened ${state.uri}'))),
    GoRoute(path: '/:a/:b', builder: (_, state) => Scaffold(body: Text('opened ${state.uri}'))),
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

List<String> _tileLabels(WidgetTester tester) => [for (final tile in tester.widgetList<MenuTile>(find.byType(MenuTile))) tile.label];

/// How many tiles share the first tile's row.
int _firstRowLength(WidgetTester tester) {
  final tiles = find.byType(MenuTile);
  final top = tester.getTopLeft(tiles.first).dy;
  return [for (var i = 0; i < tiles.evaluate().length; i++) tester.getTopLeft(tiles.at(i)).dy].where((y) => y == top).length;
}

/// Every tile's name is drawn whole: no word wider than its line (so none
/// is split), and nothing cut off by the two-line limit.
void _expectWholeLabels(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  final tiles = find.byType(MenuTile);
  expect(tiles, findsWidgets);
  for (var i = 0; i < tiles.evaluate().length; i++) {
    final label = tester.widget<MenuTile>(tiles.at(i)).label;
    final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: tiles.at(i), matching: find.text(label)));
    expect(paragraph.didExceedMaxLines, isFalse, reason: '"$label" is cut off');
    final style = (paragraph.text as TextSpan).style!;
    final widest = WordFitText.widestWord(label, style, paragraph.textScaler, paragraph.textDirection);
    expect(widest, lessThanOrEqualTo(paragraph.size.width + 0.5), reason: 'a word of "$label" is split across lines');
  }
}

/// The name [tile] shows, as drawn.
RenderParagraph _name(WidgetTester tester, Finder tile) =>
    tester.renderObject<RenderParagraph>(find.descendant(of: tile, matching: find.text(tester.widget<MenuTile>(tile).label)));

/// How many lines [paragraph] takes.
int _lines(RenderParagraph paragraph) {
  final one = TextPainter(text: paragraph.text, textScaler: paragraph.textScaler, textDirection: paragraph.textDirection, maxLines: 1)..layout();
  final lines = (paragraph.size.height / one.height).round();
  one.dispose();
  return lines;
}

StoreContext _seller() => demoStore(owner: false);

void main() {
  setUpAll(() async => loadAppFonts());

  group('More', () {
    testWidgets('an owner gets the pages as tiles, in two groups, then three settings rows', (tester) async {
      await _pump(tester, const MoreScreen());
      expect(_tileLabels(tester), [..._business, ..._tools]);
      // Section labels are set in capitals.
      expect(find.text('BUSINESS'), findsOneWidget);
      expect(find.text('TOOLS AND TEAM'), findsOneWidget);

      for (final hub in ['Store settings', 'App settings', 'Account']) {
        expect(find.text(hub), findsOneWidget);
      }
      expect(find.text('Profile, members, invoice, SMS'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);

      // What moved into a hub, or was there twice, is not on More itself.
      for (final gone in ['Members', 'Categories', 'Units', 'Invoice settings', 'Customer SMS', 'Signed-in devices', 'Notifications', 'Payments in', 'Payments out']) {
        expect(find.text(gone), findsNothing, reason: '$gone is not a row of More any more');
      }
    });

    testWidgets('pending online orders show as a count on their tile', (tester) async {
      await _pump(tester, const MoreScreen());
      expect(find.descendant(of: find.widgetWithText(MenuTile, 'Online orders'), matching: find.text('2')), findsOneWidget);
    });

    testWidgets('a seller gets only the pages a seller may open', (tester) async {
      await _pump(tester, const MoreScreen(), store: _seller());
      // Writes expenses, but loans are the owner's (plan answer ঘ৫).
      expect(_tileLabels(tester), ['Payments', 'Installments', 'Expenses', 'Cash close', 'Sales returns', 'Price checker', 'Warranty checker', 'Warranty service']);
      expect(find.text('Store settings'), findsOneWidget);
    });

    testWidgets('a tile opens its page', (tester) async {
      await _pump(tester, const MoreScreen());
      await tester.tap(find.text('Purchase returns'));
      await settleApp(tester);
      expect(find.text('opened /purchase-returns'), findsOneWidget);
    });

    testWidgets('a settings row opens its hub', (tester) async {
      await _pump(tester, const MoreScreen());
      await tester.tap(find.text('Store settings'));
      await settleApp(tester);
      expect(find.text('opened /store-settings'), findsOneWidget);
    });

    group('every name shown whole', () {
      testWidgets('on a 320-wide phone, four to a row', (tester) async {
        await _pump(tester, const MoreScreen(), size: const Size(320, 2000));
        expect(_firstRowLength(tester), 4);
        _expectWholeLabels(tester);
      });

      testWidgets('at 2x text, two to a row', (tester) async {
        await _pump(tester, const MoreScreen(), size: const Size(320, 4000), scale: 2.0);
        expect(_firstRowLength(tester), 2);
        _expectWholeLabels(tester);
      });

      testWidgets('in Bangla at 1.6x, three to a row', (tester) async {
        await _pump(tester, const MoreScreen(), size: const Size(360, 3200), scale: 1.6, locale: const Locale('bn'));
        expect(_firstRowLength(tester), 3);
        _expectWholeLabels(tester);
      });

      testWidgets('on a tablet, one row of eight', (tester) async {
        await _pump(tester, const MoreScreen(), size: const Size(900, 1400));
        expect(_firstRowLength(tester), 8);
        _expectWholeLabels(tester);
      });
    });

    // At 12pt the names filled the tiles, and "Purchase returns" wrapped
    // beside a one-line "Sales returns", so the rows looked uneven.
    group('every tile alike', () {
      for (final (width, scale) in const [(360.0, 1.0), (411.0, 1.0), (360.0, 1.3), (411.0, 1.3), (320.0, 1.0), (320.0, 2.0)]) {
        testWidgets('${width.round()} wide at ${scale}x: one size, one height, icons and names level', (tester) async {
          await _pump(tester, const MoreScreen(), size: Size(width, 4000), scale: scale);
          _expectWholeLabels(tester);
          final tiles = find.byType(MenuTile);
          final count = tiles.evaluate().length;
          final names = [for (var i = 0; i < count; i++) _name(tester, tiles.at(i))];
          expect({for (final p in names) (p.text as TextSpan).style!.fontSize}, hasLength(1), reason: 'one size');
          expect({for (var i = 0; i < count; i++) tester.getSize(tiles.at(i)).height}, hasLength(1), reason: 'one height');
          final rows = <double, List<int>>{};
          for (var i = 0; i < count; i++) {
            rows.putIfAbsent(tester.getTopLeft(tiles.at(i)).dy, () => []).add(i);
          }
          for (final row in rows.values) {
            expect({for (final i in row) tester.getTopLeft(find.descendant(of: tiles.at(i), matching: find.byType(IconTile))).dy}, hasLength(1));
            expect({for (final i in row) (tester.getCenter(find.text(tester.widget<MenuTile>(tiles.at(i)).label)).dy * 10).round()}, hasLength(1));
          }
        });
      }

      testWidgets('on a 411-wide phone the circled names fit on one line, smaller than before', (tester) async {
        await _pump(tester, const MoreScreen(), size: const Size(411, 2000));
        for (final label in ['Purchases', 'Payments', 'Expenses', 'Sales returns', 'Purchase returns', 'Online orders', 'Price checker', 'Warranty service', 'Warranty stock']) {
          expect(_lines(_name(tester, find.widgetWithText(MenuTile, label))), 1, reason: '"$label" wraps');
        }
        expect((_name(tester, find.widgetWithText(MenuTile, 'Purchases')).text as TextSpan).style!.fontSize, lessThan(12));
      });
    });
  });

  group('Store settings', () {
    testWidgets("an owner gets every store setting, grouped, and can edit the store's profile", (tester) async {
      await _pump(tester, const StoreSettingsScreen());
      for (final row in ['Members & invitations', 'Categories', 'Units', 'Item settings', 'Invoice settings', 'Customer SMS', 'API keys', 'Delete this store']) {
        expect(find.text(row), findsOneWidget, reason: row);
      }
      expect(find.text('Leave this store'), findsNothing, reason: 'an owner does not leave their own store');

      await tester.tap(find.byTooltip('Edit store profile'));
      await settleApp(tester);
      expect(find.text('Store name'), findsOneWidget);
      expect(find.text('Store URL name'), findsOneWidget);
    });

    // NEXT_TASKS ১৩: a store without a logo sent `logo: null` with every
    // rename, which the server's better-auth call refused.
    testWidgets('renaming a store without a logo sends no logo', (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final sent = <Object?>[];
      await _pump(tester, const StoreSettingsScreen(), extra: {
        '/stores/current': (o) {
          if (o.method == 'PATCH') sent.add(o.data);
          return {'data': {'id': 's1', 'name': 'New name', 'slug': 'shakib', 'logo': null}};
        },
        '/me': (_) => {
              'data': {'user': demoUser.toJson(), 'stores': demoStores.map((store) => store.toJson()).toList(), 'activeStoreId': 's1'},
            },
      });
      await tester.tap(find.byTooltip('Edit store profile'));
      await settleApp(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Shakib Electronics'), 'New name');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await settleApp(tester);
      expect(sent, hasLength(1));
      expect((sent.single as Map).containsKey('logo'), isFalse);
      expect((sent.single as Map)['name'], 'New name');
    });

    testWidgets('a seller sees only what a seller may open, and may leave', (tester) async {
      await _pump(tester, const StoreSettingsScreen(), store: _seller());
      expect(find.text('Members & invitations'), findsOneWidget);
      expect(find.text('Invoice settings'), findsOneWidget);
      expect(find.text('Leave this store'), findsOneWidget);
      for (final hidden in ['Categories', 'Units', 'Item settings', 'Customer SMS', 'API keys', 'Delete this store']) {
        expect(find.text(hidden), findsNothing, reason: hidden);
      }
      expect(find.byTooltip('Edit store profile'), findsNothing);
    });
  });

  group('App settings and Account', () {
    testWidgets('App settings holds notification settings, and the theme choice fits', (tester) async {
      await _pump(tester, const AppSettingsScreen(), size: const Size(320, 1600));
      await tester.tap(find.text('Notifications'));
      await settleApp(tester);
      expect(find.text('opened /notification-settings'), findsOneWidget);
    });

    testWidgets('the theme choice reads "System" and is not cut off', (tester) async {
      await _pump(tester, const AppSettingsScreen(), size: const Size(320, 1600));
      final paragraph = tester.renderObject<RenderParagraph>(find.text('System'));
      expect(paragraph.didExceedMaxLines, isFalse);
    });

    testWidgets('Account no longer repeats App settings or Sign out', (tester) async {
      await _pump(tester, const AccountScreen());
      expect(find.text('Signed-in devices'), findsOneWidget);
      expect(find.text('App settings'), findsNothing);
      expect(find.text('Sign out'), findsNothing);
      expect(find.text('Delete account'), findsOneWidget);
    });
  });
}
