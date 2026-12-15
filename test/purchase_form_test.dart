// New purchase reads like New sale: search and scan at the top, one compact
// card per item with its total and quantity, the bill's date and number and
// the discount and notes folded away, and the bar at the bottom saying what
// still holds the bill back before the button is tapped.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/features/purchases/purchase_payment_sheet.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _cable = 'Type-C to Lightning cable';
const _phone = 'Redmi Note 13 (8/256)';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// The new-purchase form, with every saved body collected in [posted].
Future<void> _pumpForm(
  WidgetTester tester,
  List<Map<String, Object?>> posted, {
  Size size = const Size(412, 1400),
  double textScale = 1,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(body: TextButton(onPressed: () => context.push('/new'), child: const Text('open'))),
      ),
      GoRoute(path: '/new', builder: (_, _) => const PurchaseFormScreen()),
    ],
  );
  addTearDown(router.dispose);
  final overrides = await baseOverrides({
    ...routes(),
    '/purchases': (RequestOptions options) {
      if (options.method == 'POST') {
        posted.add((options.data as Map).cast<String, Object?>());
        return {'data': {'id': 'pu1'}};
      }
      return {'data': <Object>[], 'meta': {'total': 0}};
    },
  });
  await tester.pumpWidget(ProviderScope(
    overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
    child: MaterialApp.router(
      theme: buildTheme(Brightness.light),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        setCurrentL10n(context.l10n);
        // The app's own text-size ceiling and app-bar growth, as on a phone.
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: AppSystemUi(child: child!),
        );
      },
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
  await _tap(tester, find.text('open'));
}

/// Searches for [query] and picks [name] from the results. Goes by the
/// search icon rather than its words, so it works in Bangla too.
Future<void> _addFromSearch(WidgetTester tester, String query, String name) async {
  await _tap(tester, find.byIcon(AppIcons.search));
  await tester.enterText(find.descendant(of: find.byType(ItemPickerPanel), matching: find.byType(TextField)), query);
  await tester.pumpAndSettle();
  await _tap(tester, find.descendant(of: find.byType(ItemPickerPanel), matching: find.text(name)));
}

Finder get _receive => find.widgetWithText(GradientButton, 'Receive stock');

/// The note above the button, not the same words in a snackbar.
Finder _note(String text) => find.descendant(of: find.byType(CheckoutNote), matching: find.text(text));

void main() {
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  testWidgets('starts empty, with nothing to save and the bill details folded', (tester) async {
    await _pumpForm(tester, []);

    expect(find.text('No items yet'), findsOneWidget);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Save draft')).onPressed, isNull);
    expect(tester.widget<GradientButton>(_receive).onPressed, isNull);

    // The bill number and date sit in one line until it is opened.
    expect(find.text('Bill / reference no.'), findsNothing);
    await _tap(tester, find.text('Add bill no.'));
    await tester.enterText(fieldWithLabel('Bill / reference no.'), '4471');
    await tester.pumpAndSettle();
    expect(find.text('Bill 4471'), findsOneWidget);
  });

  testWidgets('the same item twice is one line of two, and the total follows the stepper', (tester) async {
    await _pumpForm(tester, []);
    await _addFromSearch(tester, 'Type-C', _cable);
    await _addFromSearch(tester, 'Type-C', _cable);

    expect(find.text(_cable), findsOneWidget);
    expect(find.text('৳369 / pcs'), findsOneWidget, reason: 'at its purchase price');
    expect(find.text('Total · 1 item'), findsOneWidget);
    expect(find.text('৳738'), findsWidgets);

    await _tap(tester, find.byIcon(AppIcons.add));
    expect(find.text('৳1,107'), findsWidgets);
  });

  testWidgets('tapping a line edits its cost, and Remove takes it off with Undo', (tester) async {
    final posted = <Map<String, Object?>>[];
    await _pumpForm(tester, posted);
    await _addFromSearch(tester, 'Type-C', _cable);

    await _tap(tester, find.text(_cable));
    await tester.enterText(fieldWithLabel('Cost / pcs'), '400');
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(FilledButton, 'Done'));
    expect(find.text('৳400 / pcs'), findsOneWidget);

    await _tap(tester, find.text(_cable));
    await _tap(tester, find.text('Remove'));
    expect(find.text('No items yet'), findsOneWidget);
    expect(find.text('Removed $_cable'), findsOneWidget);

    await _tap(tester, find.text('Undo'));
    expect(find.text(_cable), findsOneWidget);

    await _tap(tester, find.text('Save draft'));
    final line = (posted.single['items'] as List).single as Map;
    expect(line['unitPrice'], 400);
  });

  testWidgets('a serial-tracked line holds the bill back until its serials are in', (tester) async {
    demoCatalogItems = [
      for (final item in items()) item['name'] == _phone ? {...item, 'serialNoTracking': true} : item,
    ];
    final posted = <Map<String, Object?>>[];
    await _pumpForm(tester, posted);

    // Picking it goes straight to receiving its serials; close that for now.
    await _addFromSearch(tester, 'Redmi', _phone);
    expect(find.text('Receive serials · $_phone'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Scan serials'), findsOneWidget);
    expect(_note('1 item still needs serial numbers'), findsOneWidget, reason: 'said before the button is tapped');

    await _tap(tester, _receive);
    expect(find.byType(PurchasePaymentSheet), findsNothing);

    await _tap(tester, find.text('Type'));
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'SN-0001');
    await _tap(tester, find.widgetWithText(FilledButton, 'Add'));

    expect(find.text('1 serial'), findsOneWidget);
    expect(_note('1 item still needs serial numbers'), findsNothing);

    await _tap(tester, _receive);
    expect(find.byType(PurchasePaymentSheet), findsOneWidget);
    await _tap(tester, find.descendant(of: find.byType(PurchasePaymentSheet), matching: find.text('Receive stock')));
    final line = (posted.single['items'] as List).single as Map;
    expect(line['serialNo'], 'SN-0001');
    expect(line['quantity'], 1);
  });

  testWidgets('scanning an item barcode puts the item on the bill', (tester) async {
    await _pumpForm(tester, []);

    await _tap(tester, find.byTooltip('Scan items'));
    await tester.enterText(find.byKey(const ValueKey('reader-code')), 'TC-LT');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text(_cable), findsOneWidget);
    expect(find.text('Total · 1 item'), findsOneWidget);
  });

  testWidgets('switching to the smaller unit splits the cost, and switching back restores it', (tester) async {
    demoCatalogItems = purchaseItems();
    final posted = <Map<String, Object?>>[];
    await _pumpForm(tester, posted);
    await _addFromSearch(tester, 'Copper', 'Copper wire 1.5mm');
    expect(find.text('৳2,400 / coil'), findsOneWidget);

    // A coil is 100 m: ৳2,400 a coil is ৳24 a metre, as the web form has it.
    await _tap(tester, find.widgetWithText(ActionChip, 'm'));
    expect(find.text('৳24 / m'), findsOneWidget);
    await _tap(tester, find.widgetWithText(ActionChip, 'coil'));
    expect(find.text('৳2,400 / coil'), findsOneWidget);

    await _tap(tester, find.widgetWithText(ActionChip, 'm'));
    await _tap(tester, find.text('Save draft'));
    final line = (posted.single['items'] as List).single as Map;
    expect(line['unitPrice'], 24);
    expect(line['useSecondaryUnit'], true);
    expect(line['conversionRate'], 100);
  });

  testWidgets('an item bought by option asks which one, and the chip switches it', (tester) async {
    demoCatalogItems = purchaseItems();
    final posted = <Map<String, Object?>>[];
    await _pumpForm(tester, posted);
    await _addFromSearch(tester, 'Galaxy', 'Samsung Galaxy A35');
    await _tap(tester, find.text('Black'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Use Black'));
    expect(find.widgetWithText(ActionChip, 'Black'), findsOneWidget, reason: 'the line says which colour it buys');

    await _tap(tester, find.widgetWithText(ActionChip, 'Black'));
    await _tap(tester, find.text('Green'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Use Green'));
    expect(find.widgetWithText(ActionChip, 'Green'), findsOneWidget);
    await _tap(tester, find.text('Save draft'));
    final line = (posted.single['items'] as List).single as Map;
    expect(line['variantId'], 'v-green');
  });

  // A line puts a stepper or chips beside the item's name. A layout error
  // (an overflowing row) fails the test on its own, so filling the bill at
  // the sizes that hurt most is the whole check.
  for (final (label, size, scale, locale) in [
    ('320 wide', const Size(320, 568), 1.0, const Locale('en')),
    ('text 2x', const Size(412, 892), 2.0, const Locale('en')),
    ('bangla at text 1.6x', const Size(360, 640), 1.6, const Locale('bn')),
  ]) {
    testWidgets('a filled bill lays out at $label', (tester) async {
      demoCatalogItems = [
        for (final item in items()) item['name'] == _phone ? {...item, 'serialNoTracking': true} : item,
      ];
      await _pumpForm(tester, [], size: size, textScale: scale, locale: locale);
      // By item code through the scanner, not the item picker: this is about
      // the bill's own cards, and the picker is checked on its own.
      await _tap(tester, find.byIcon(AppIcons.scan));
      for (final code in ['RN13-8256', 'TC-LT', 'JBL-510']) {
        await tester.enterText(find.byKey(const ValueKey('reader-code')), code);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text(_phone), findsOneWidget);
      // Down past the last line to the folded discount and notes, so every
      // card has been laid out.
      await tester.scrollUntilVisible(find.byIcon(AppIcons.note), 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('JBL Tune 510BT'), findsOneWidget);
    });
  }
}
