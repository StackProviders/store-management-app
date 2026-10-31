// Layout safety net: every main screen rendered at the text sizes and phone
// widths real customers use, failing on any layout exception (an overflowed
// row, a clipped column).
//
//   flutter test test/screens/layout_test.dart
//
// It runs in the normal suite (unlike the screenshots in this folder, which
// are a review tool and are tagged out). docs/UI_UX.md §7 promises text
// scaling to 200% without clipping, and docs/UI_REDESIGN.md §1.1 lists the
// nine defects this caught the first time it ran. Add a screen here when you
// add one to the app.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/features/more/more_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/payments/payment_screens.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/features/search/search_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'fixtures.dart';
import 'harness.dart';

/// Renders [screen] and fails with every layout exception it threw.
Future<void> expectNoOverflow(
  WidgetTester tester,
  String name,
  Widget screen, {
  required List<Object> overrides,
  double scale = 1.0,
  Size size = const Size(412, 892),
  Locale locale = const Locale('en'),
}) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.toString(minLevel: DiagnosticLevel.debug);
    if (!errors.contains(text)) errors.add(text);
  };
  tester.view.physicalSize = size * 2.5;
  tester.view.devicePixelRatio = 2.5;
  tester.view.padding = const FakeViewPadding(top: 40 * 2.5, bottom: 20 * 2.5);
  tester.view.viewPadding = const FakeViewPadding(top: 40 * 2.5, bottom: 20 * 2.5);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: AppSystemUi(child: child!),
          );
        },
        home: screen,
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
  FlutterError.onError = previous;

  expect(
    errors,
    isEmpty,
    reason: '$name at text ${scale}x on ${size.width.toInt()}x${size.height.toInt()} '
        '(${locale.languageCode}) laid out badly:\n${errors.join('\n')}',
  );
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCatalogItems = items();
    demoCategories = categories();
  });

  /// Every screen under test, by name, with the overrides it needs.
  Future<Map<String, (Widget, List<Object>)>> screens() async => {
        'home': (const HomeScreen(), await baseOverrides(routes())),
        'sales': (const SalesListScreen(), await baseOverrides(routes())),
        'purchases': (const PurchasesListScreen(), await baseOverrides(routes())),
        'payments': (const PaymentsScreen(initialType: 'IN'), await baseOverrides(routes())),
        'more': (const MoreScreen(), await baseOverrides(routes())),
        'settings': (const AppSettingsScreen(), await baseOverrides(routes())),
        'sale detail': (const SaleDetailScreen(id: 'sa3'), await baseOverrides(routes())),
        'party detail': (const PartyDetailScreen(id: 'p3'), await baseOverrides(routes())),
        'items': (const ItemsScreen(), [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]),
        'item detail': (const ItemDetailScreen(id: 'i3'), [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]),
        'item form': (const ItemFormScreen(initialType: 'product'), [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]),
        'search': (const GlobalSearchScreen(), [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]),
        'pos': (
          const PosScreen(),
          [...await baseOverrides(routes(), prefs: posDraftPrefs()), catalogProvider.overrideWith(FakeCatalog.new)],
        ),
      };

  // Text sizes: the default, and the ones the OS offers up to 200%.
  for (final scale in [1.0, 1.3, 1.6, 2.0]) {
    group('text ${scale}x', () {
      for (final name in [
        'home',
        'sales',
        'purchases',
        'payments',
        'more',
        'settings',
        'sale detail',
        'party detail',
        'items',
        'item detail',
        'item form',
        'search',
        'pos',
      ]) {
        testWidgets(name, (tester) async {
          final (screen, overrides) = (await screens())[name]!;
          await expectNoOverflow(tester, name, screen, overrides: overrides, scale: scale);
        });
      }
    });
  }

  // Small phones: a 360x640 Android is still common, and 320 wide is the floor.
  for (final size in [const Size(360, 640), const Size(320, 568)]) {
    group('${size.width.toInt()} wide', () {
      for (final name in ['home', 'sales', 'items', 'sale detail', 'party detail', 'more', 'pos']) {
        testWidgets(name, (tester) async {
          final (screen, overrides) = (await screens())[name]!;
          await expectNoOverflow(tester, name, screen, overrides: overrides, size: size);
        });
      }
    });
  }

  // Bangla is the longer language; check it at the size that hurts most.
  group('bangla, text 1.6x', () {
    for (final name in ['home', 'more', 'pos', 'sales', 'settings']) {
      testWidgets(name, (tester) async {
        final (screen, overrides) = (await screens())[name]!;
        await expectNoOverflow(tester, name, screen, overrides: overrides, scale: 1.6, locale: const Locale('bn'));
      });
    }
  });
}
