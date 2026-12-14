// Tabs: the bottom bar and the tabs inside screens.
//
// What these pin is how switching feels on a phone: in-screen tabs follow a
// swipe where nothing else on the page swipes, each tab keeps its own search
// and scroll while the other is shown, the bar says which tab is chosen to a
// screen reader as well as to the eye, and tapping the tab you are on brings
// its list back to the top.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/paged_list.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/payments/payment_screens.dart';
import 'package:store_management_app/features/reports/report_breakdown_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Future<void> _pump(WidgetTester tester, Widget screen, {bool catalog = false}) async {
  tester.view.physicalSize = const Size(412, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides(routes());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides, if (catalog) catalogProvider.overrideWith(FakeCatalog.new)].cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: screen,
      ),
    ),
  );
  await settleApp(tester);
}

/// A swipe across the tab pages, the way a thumb does it.
Future<void> _swipe(WidgetTester tester, {required bool toNext}) async {
  await tester.fling(find.byType(TabBarView), Offset(toNext ? -300 : 300, 0), 1200);
  await settleApp(tester);
}

/// Whether the pill tab named [label] is the chosen one, as a screen reader
/// hears it.
bool _selected(WidgetTester tester, String label) {
  final node = tester.getSemantics(find.descendant(of: find.byType(PillTabBar), matching: find.text(label)));
  return isSemantics(isSelected: true).matches(node, <dynamic, dynamic>{});
}

/// The text in the search box of the tab in front.
String _searchText(WidgetTester tester) => tester.widget<TextField>(find.descendant(of: find.byType(SearchField), matching: find.byType(TextField))).controller!.text;

/// The vertical list of the screen in front: the home dashboard, or a tab's list.
ScrollPosition _mainScroll(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down))
    .first
    .position;

void main() {
  setUp(() => demoCatalogItems = [
        ...items(),
        {'id': 'sv1', 'name': 'Screen repair', 'type': 'service', 'salePrice': 1200},
      ]);
  tearDown(() => demoCatalogItems = const []);

  group('in-screen tabs', () {
    testWidgets('Items follow a swipe, and each tab keeps its own search', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const ItemsScreen(), catalog: true);
      expect(_selected(tester, 'Products'), isTrue);

      await tester.enterText(find.byType(TextField), 'Redmi');
      await tester.pump(const Duration(milliseconds: 400));
      await settleApp(tester);
      expect(find.text('Samsung Galaxy A35'), findsNothing);

      await _swipe(tester, toNext: true);
      expect(_selected(tester, 'Services'), isTrue);
      expect(_selected(tester, 'Products'), isFalse);
      expect(find.text('Screen repair'), findsOneWidget);
      // Services' own search box, empty: the products search is not theirs.
      expect(_searchText(tester), isEmpty);
      expect(find.textContaining('1 service'), findsOneWidget);

      await _swipe(tester, toNext: false);
      expect(_selected(tester, 'Products'), isTrue);
      expect(_searchText(tester), 'Redmi');
      expect(find.text('Redmi Note 13 (8/256)'), findsOneWidget);
      expect(find.text('Samsung Galaxy A35'), findsNothing);
      semantics.dispose();
    });

    testWidgets('a tap moves the tab as well, and the thumb lands under it', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const ItemsScreen(), catalog: true);
      await tester.tap(find.text('Services'));
      await settleApp(tester);
      expect(_selected(tester, 'Services'), isTrue);
      expect(find.text('Screen repair'), findsOneWidget);

      // Each segment is a full-size target, not just its label.
      final segment = tester.getSize(find.ancestor(of: find.text('Services'), matching: find.byType(GestureDetector)).first);
      expect(segment.height, greaterThanOrEqualTo(Layout.minTarget));
      semantics.dispose();
    });

    testWidgets('Parties switch on a tap but not on a swipe, which belongs to the rows', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const PartiesScreen());
      await tester.enterText(find.byType(TextField), 'Karim');
      await tester.pump(const Duration(milliseconds: 400));
      await settleApp(tester);

      await _swipe(tester, toNext: true);
      expect(_selected(tester, 'Customers'), isTrue, reason: 'a row swipe calls or collects; it must not also move the page');

      await tester.tap(find.text('Suppliers'));
      await settleApp(tester);
      expect(_selected(tester, 'Suppliers'), isTrue);
      // The shell's "+" now adds a supplier.
      expect(ProviderScope.containerOf(tester.element(find.byType(PartiesScreen))).read(partiesTabTypeProvider), 'supplier');

      await tester.tap(find.text('Customers'));
      await settleApp(tester);
      expect(_searchText(tester), 'Karim', reason: 'the customers tab kept its search');
      semantics.dispose();
    });

    testWidgets('Payments swipe between money in and out, and the add button follows', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const PaymentsScreen());
      expect(find.text('Payment in'), findsOneWidget);

      await _swipe(tester, toNext: true);
      expect(_selected(tester, 'Paid'), isTrue);
      expect(_selected(tester, 'Received'), isFalse);
      expect(find.text('Payment out'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a detailed report clears its search when a swipe changes tab', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const ReportBreakdownScreen(query: 'from=2026-11-01&to=2026-11-18&groupBy=day'));
      await tester.enterText(find.byType(TextField), 'বাল্ব');
      await tester.pump(const Duration(milliseconds: 400));
      await settleApp(tester);
      expect(_searchText(tester), 'বাল্ব');

      // Swiped, not tapped: the search used to stay and hide rows on the
      // new tab without saying so.
      await _swipe(tester, toNext: true);
      expect(_selected(tester, 'Categories'), isTrue);
      expect(_searchText(tester), isEmpty);
      expect(find.text('এলইডি বাল্ব ও লাইটিং সামগ্রী'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('the bottom tab bar', () {
    testWidgets('says which tab is chosen, and where it sits, to a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      expect(tester.getSemantics(find.bySemanticsLabel(RegExp('Tab 1 of 5'))), isSemantics(isSelected: true));
      expect(tester.getSemantics(find.bySemanticsLabel(RegExp('Tab 2 of 5'))), isSemantics(isSelected: false));

      await tester.tap(find.bySemanticsLabel(RegExp('Tab 2 of 5')));
      await settleApp(tester);
      expect(find.byType(ItemsScreen), findsOneWidget);
      expect(tester.getSemantics(find.bySemanticsLabel(RegExp('Tab 2 of 5'))), isSemantics(isSelected: true));
      semantics.dispose();
    });

    testWidgets('holds five tabs, Home, Items, Sales, Parties, More, and no Sell button in the middle', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      // Purchases stays in More.
      expect(find.bySemanticsLabel(RegExp('of 5')), findsNWidgets(5));
      for (final (n, name) in [(1, 'Home'), (2, 'Items'), (3, 'Sales'), (4, 'Parties'), (5, 'More')]) {
        expect(tester.getSemantics(find.bySemanticsLabel(RegExp('Tab $n of 5'))).label, contains(name), reason: 'tab $n');
      }
      expect(find.bySemanticsLabel('Sell'), findsNothing);

      await tester.tap(find.bySemanticsLabel(RegExp('Tab 3 of 5')));
      await settleApp(tester);
      expect(find.byType(SalesListScreen), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(RegExp('Tab 4 of 5')));
      await settleApp(tester);
      expect(find.byType(PartiesScreen), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a tab keeps where it was while another is in front', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      await tester.tap(find.bySemanticsLabel(RegExp('Tab 2 of 5')));
      await settleApp(tester);
      await tester.enterText(find.byType(TextField), 'JBL');
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.bySemanticsLabel(RegExp('Tab 1 of 5')));
      await settleApp(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('Tab 2 of 5')));
      await settleApp(tester);
      expect(_searchText(tester), 'JBL');
      semantics.dispose();
    });

    testWidgets('tapping the tab you are on scrolls it back to the top', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes(), size: const Size(412, 760));
      await tester.drag(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first, const Offset(0, -500));
      await settleApp(tester);
      expect(_mainScroll(tester).pixels, greaterThan(0));

      await tester.tap(find.bySemanticsLabel(RegExp('Tab 1 of 5')));
      await settleApp(tester);
      expect(_mainScroll(tester).pixels, 0);
      semantics.dispose();
    });
  });

  group('the "+" at the bottom right', () {
    String fabLabel(WidgetTester tester) => tester.widget<ContextFab>(find.byType(ContextFab)).label;

    Future<void> openTab(WidgetTester tester, int n) async {
      await tester.tap(find.bySemanticsLabel(RegExp('Tab $n of 5')));
      await settleApp(tester);
    }

    Future<void> tapFab(WidgetTester tester) async {
      await tester.tap(find.byType(ContextFab));
      await settleApp(tester);
    }

    testWidgets('starts a sale on Home', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      expect(fabLabel(tester), 'New sale');
      expect(
        tester.getSemantics(find.byType(ContextFab)),
        isSemantics(label: 'New sale', hint: 'Hold for everything you can add', isButton: true, hasTapAction: true, hasLongPressAction: true),
      );
      await tapFab(tester);
      expect(find.byType(PosScreen), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('on Sales it is a sale too', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      await openTab(tester, 3);
      expect(fabLabel(tester), 'New sale');
      semantics.dispose();
    });

    testWidgets('adds an item on Items', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      await openTab(tester, 2);
      expect(fabLabel(tester), 'Add item');
      await tapFab(tester);
      expect(find.byType(ItemFormScreen), findsOneWidget);
      semantics.dispose();
    });

    // NEXT_TASKS ১৪: the desktop has no "+" at the bottom, so Items keeps one up top.
    testWidgets('on a desktop Items has its own add button', (tester) async {
      final router = await pumpRoutedApp(tester, routes: routes(), size: const Size(1280, 900));
      router.go('/items');
      await settleApp(tester);
      expect(find.byType(ContextFab), findsNothing);
      await tester.tap(find.widgetWithText(HeaderAddButton, 'Add item'));
      await settleApp(tester);
      expect(find.byType(ItemFormScreen), findsOneWidget);
    });

    testWidgets('on Parties adds the kind of party whose list is showing', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      await openTab(tester, 4);
      expect(fabLabel(tester), 'Add customer');
      // No add button in the header on a phone: the "+" is it.
      expect(find.byType(HeaderAddButton), findsNothing);

      await tester.tap(find.text('Suppliers'));
      await settleApp(tester);
      expect(fabLabel(tester), 'Add supplier');
      await tapFab(tester);
      expect(tester.widget<PartyFormScreen>(find.byType(PartyFormScreen)).initialType, 'supplier');
      semantics.dispose();
    });

    testWidgets('Home\'s dues book lands on the Customers list', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      await openTab(tester, 4);
      await tester.tap(find.text('Suppliers'));
      await settleApp(tester);

      await openTab(tester, 1);
      await tester.tap(find.text('Dues book'));
      await settleApp(tester);
      expect(find.byType(PartiesScreen), findsOneWidget);
      expect(_selected(tester, 'Customers'), isTrue);
      expect(fabLabel(tester), 'Add customer');
      semantics.dispose();
    });

    testWidgets('is gone on More', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      await openTab(tester, 5);
      expect(find.byType(ContextFab), findsNothing);
      semantics.dispose();
    });

    testWidgets('a long press opens the whole create sheet', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes());
      await openTab(tester, 2);
      await tester.longPress(find.byType(ContextFab));
      await settleApp(tester);
      expect(find.text('Create'), findsOneWidget);
      expect(find.text('Payment in'), findsWidgets);
      semantics.dispose();
    });

    testWidgets('folds to the "+" while a list goes down, and opens on the way back up', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(tester, routes: routes(), size: const Size(412, 760));
      final label = find.descendant(of: find.byType(ContextFab), matching: find.text('New sale'));
      expect(label, findsOneWidget);

      final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
      await tester.drag(list, const Offset(0, -300));
      await settleApp(tester);
      expect(label, findsNothing);
      expect(find.byType(ContextFab), findsOneWidget);

      await tester.drag(list, const Offset(0, 150));
      await settleApp(tester);
      expect(label, findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a role that may not sell gets the create sheet on Home instead', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpRoutedApp(
        tester,
        routes: routes(),
        store: StoreContext(
          id: 's1',
          name: 'Shakib Electronics',
          role: 'accountant',
          memberId: 'm1',
          permissions: const {
            'sales': ['read'],
            'items': ['read'],
            'payment': ['read', 'create'],
          },
          viewPurchasePrice: false,
          manageAllSales: false,
          itemSettings: ItemSettings.fromJson(const {}),
        ),
      );
      expect(fabLabel(tester), 'Create');
      await tapFab(tester);
      expect(find.text('Payment in'), findsWidgets);
      semantics.dispose();
    });
  });
}
