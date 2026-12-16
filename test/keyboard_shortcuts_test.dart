// Keyboard shortcuts on a computer (app/keyboard_shortcuts.dart, the owner's
// pick 2026-12-15): F2 / Ctrl+N a new sale, Ctrl+K or / search, Ctrl+S the
// page's main button, Esc back from a page but never off a tab, F1 the list.
import 'dart:async';

import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/keyboard_shortcuts.dart';
import 'package:store_management_app/core/widgets/desktop_table.dart';
import 'package:store_management_app/core/widgets/paged_list.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/search/search_screen.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _desktop = Size(1366, 900);

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key, {bool ctrl = false}) async {
  if (ctrl) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  if (ctrl) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await settleApp(tester);
}

void main() {
  testWidgets('F2 and Ctrl+N start a sale, F1 lists the keys', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    await _press(tester, LogicalKeyboardKey.f2);
    expect(find.byType(PosScreen), findsOneWidget);

    router.go('/home');
    await settleApp(tester);
    await _press(tester, LogicalKeyboardKey.keyN, ctrl: true);
    expect(find.byType(PosScreen), findsOneWidget);

    await _press(tester, LogicalKeyboardKey.f1);
    expect(find.text('Keyboard shortcuts'), findsWidgets);
    expect(find.byType(KeyCap), findsWidgets);
  });

  testWidgets('Ctrl+K and / open search, but / types in a field', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    await _press(tester, LogicalKeyboardKey.slash);
    expect(find.byType(GlobalSearchScreen), findsOneWidget);

    router.go('/home');
    await settleApp(tester);
    await _press(tester, LogicalKeyboardKey.keyK, ctrl: true);
    expect(find.byType(GlobalSearchScreen), findsOneWidget);

    router.go('/items/new');
    await settleApp(tester);
    await tester.tap(find.byType(EditableText).first);
    await _press(tester, LogicalKeyboardKey.slash);
    expect(find.byType(GlobalSearchScreen), findsNothing);
  });

  testWidgets('Ctrl+S presses the form\'s save, Esc goes back, and never off a tab', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    unawaited(router.push('/items/new'));
    await settleApp(tester);
    expect(find.byType(ItemFormScreen), findsOneWidget);

    // Saved empty: the form's own check answers, so the button was pressed.
    await _press(tester, LogicalKeyboardKey.keyS, ctrl: true);
    expect(find.text('Item name is required'), findsOneWidget);

    await _press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(ItemFormScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);

    // On a tab Esc does nothing: no "press back again to leave".
    await _press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Press back again to leave'), findsNothing);
  });

  testWidgets('Ctrl+S never presses a button of a page behind the one in front', (tester) async {
    demoCatalogItems = items();
    // An item stays open beside the list on the Items tab, with Adjust stock
    // as its main button. New sale then covers the tab.
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    router.go('/items');
    await settleApp(tester);
    await tester.tap(find.text('${items()[2]['name']}').first);
    await settleApp(tester);
    expect(find.text('Adjust stock'), findsWidgets);

    unawaited(router.push('/pos'));
    await settleApp(tester);
    await _press(tester, LogicalKeyboardKey.keyS, ctrl: true);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(Dialog), findsNothing);

    // Nor one of another tab, hidden behind the tab in front.
    router.go('/parties');
    await settleApp(tester);
    await _press(tester, LogicalKeyboardKey.keyS, ctrl: true);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('keys still reach the app after a form lets go of its field', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    unawaited(router.push('/expenses/new'));
    await settleApp(tester);
    // As the expense form does once the kind is picked.
    FocusScope.of(tester.element(find.byType(EditableText).first)).unfocus();
    await settleApp(tester);
    await _press(tester, LogicalKeyboardKey.f1);
    expect(find.text('Keyboard shortcuts'), findsWidgets);
  });

  testWidgets('a table on a computer: down from the search, Enter opens, Esc closes', (tester) async {
    demoCatalogItems = items();
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    router.go('/items');
    await settleApp(tester);
    expect(find.byType(ItemTableLine), findsWidgets);
    String openItem() => tester.widget<ItemDetailScreen>(find.byType(ItemDetailScreen)).id;
    String line(int at) => tester.widget<ItemTableLine>(find.byType(ItemTableLine).at(at)).item.id;
    // The first one is open from the start (the owner's pick, 2026-12-17),
    // and once closed the list keeps the whole width.
    expect(openItem(), line(0));
    await tester.tap(find.byType(ItemTableLine).at(1));
    await settleApp(tester);
    expect(openItem(), line(1));
    await _press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(ItemDetailScreen), findsNothing);

    await tester.tap(find.byType(SearchField));
    await settleApp(tester);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(find.byType(ItemDetailScreen), findsOneWidget);
    final first = openItem();

    // The open record follows the keys down the list.
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(openItem(), isNot(first));

    await _press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(ItemDetailScreen), findsNothing);
  });

  testWidgets('the ledger opens with a customer beside it, then with a supplier', (tester) async {
    final every = routes();
    final router = await pumpRoutedApp(
      tester,
      routes: {
        ...every,
        '/parties': (o) => o.queryParameters['type'] == 'supplier'
            ? {
                'data': [
                  {'id': 's9', 'name': 'Dhaka Traders', 'type': 'supplier', 'phone': '01811111111', 'balance': 0},
                ],
                'page': {'limit': 100, 'offset': 0, 'total': 1},
              }
            : every['/parties']!(o),
      },
      size: _desktop,
    );
    router.go('/parties');
    await settleApp(tester);
    String? openParty() => tester.widgetList<PartyDetailScreen>(find.byType(PartyDetailScreen)).lastOrNull?.id;
    final customer = openParty();
    expect(customer, isNotNull);
    expect(find.text('To collect / advance'), findsOneWidget);

    await tester.tap(find.text('Suppliers'));
    await settleApp(tester);
    expect(openParty(), 's9');
    expect(find.text('Add supplier'), findsOneWidget);
  });

  testWidgets('a phone lists its items and opens none by itself', (tester) async {
    demoCatalogItems = items();
    final router = await pumpRoutedApp(tester, routes: routes());
    router.go('/items');
    await settleApp(tester);
    expect(find.byType(ItemTile), findsWidgets);
    expect(find.byType(ItemDetailScreen), findsNothing);
  });

  testWidgets('the Product title opens the order of the list', (tester) async {
    demoCatalogItems = items();
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    router.go('/items');
    await settleApp(tester);
    final before = tester.widget<ItemTableLine>(find.byType(ItemTableLine).first).item.name;
    await tester.tap(find.descendant(of: find.byType(TableHead), matching: find.text('Product')));
    await settleApp(tester);
    await tester.tap(find.textContaining('Z').last);
    await settleApp(tester);
    expect(tester.widget<ItemTableLine>(find.byType(ItemTableLine).first).item.name, isNot(before));
  });

  testWidgets('a right click on a line opens what can be done with it', (tester) async {
    demoCatalogItems = items();
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    router.go('/items');
    await settleApp(tester);
    final line = tester.widget<ItemTableLine>(find.byType(ItemTableLine).first);
    await tester.tap(find.byType(ItemTableLine).first, buttons: kSecondaryMouseButton);
    await settleApp(tester);
    expect(find.text('Sell this'), findsOneWidget);
    // At the mouse, not moved by the sidebar and the bar beside the pages.
    final mouse = tester.getCenter(find.byType(ItemTableLine).first);
    final menu = tester.getRect(find.ancestor(of: find.text('Sell this'), matching: find.byType(IntrinsicWidth)).first);
    expect((menu.topLeft - mouse).distance, lessThan(24));
    expect(find.text('Adjust stock'), findsOneWidget);

    await tester.tap(find.text('Sell this'));
    await settleApp(tester);
    expect(tester.widget<PosScreen>(find.byType(PosScreen)).itemId, line.item.id);
  });
}
