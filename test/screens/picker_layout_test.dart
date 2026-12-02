// Layout safety net for the item picker, the sheet New sale, New purchase,
// returns and stock adjustments pick items from. layout_test.dart renders
// screens untouched; the picker's rows only appear once the sheet is open, so
// this opens it and searches the way a cashier does, at the text sizes and
// phone widths layout_test.dart checks screens at, and fails on any layout
// exception (an amount and an "Out of stock" chip clipped by their row).
//
//   flutter test test/screens/picker_layout_test.dart
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'fixtures.dart';
import 'harness.dart';

/// The demo catalog's out-of-stock item: its row carries the price and the
/// "Out of stock" chip, the tallest right-hand column the picker draws.
const _outOfStock = 'Anker 33W Charger';

/// Opens the picker, then searches a word that matches the out-of-stock item
/// and no item name exactly (so "Add … to the cart" is offered above it), and
/// fails with every layout exception either state threw.
Future<void> expectPickerLaysOut(
  WidgetTester tester, {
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

  try {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)].cast(),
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
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                // As New sale opens it: "New" and the searched name offered.
                child: FilledButton(
                  onPressed: () => pickItem(context, allowCreate: true, onAddTyped: (_) {}),
                  child: const Text('Pick'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick'));
    await settleApp(tester);
    // Just opened: the whole catalog, the out-of-stock item first by name.
    expect(find.text(_outOfStock), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'charger');
    await settleApp(tester);
    expect(find.text(_outOfStock), findsOneWidget);
  } finally {
    FlutterError.onError = previous;
  }

  expect(
    errors,
    isEmpty,
    reason: 'The item picker at text ${scale}x on ${size.width.toInt()}x${size.height.toInt()} '
        '(${locale.languageCode}) laid out badly:\n${errors.join('\n')}',
  );
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCatalogItems = items();
    demoCategories = categories();
  });

  // Text sizes: the default, and the ones the OS offers up to 200%.
  for (final scale in [1.0, 1.3, 1.6, 2.0]) {
    testWidgets('text ${scale}x', (tester) async {
      await expectPickerLaysOut(tester, scale: scale);
    });
  }

  // Small phones, at the default text and the largest.
  for (final size in [const Size(360, 640), const Size(320, 568)]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('${size.width.toInt()} wide, text ${scale}x', (tester) async {
        await expectPickerLaysOut(tester, size: size, scale: scale);
      });
    }
  }

  // Bangla is the longer language; check it at the size that hurts most.
  for (final size in [const Size(412, 892), const Size(360, 640)]) {
    testWidgets('bangla, text 1.6x, ${size.width.toInt()} wide', (tester) async {
      await expectPickerLaysOut(tester, size: size, scale: 1.6, locale: const Locale('bn'));
    });
  }
}
