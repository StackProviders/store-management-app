// Keyboard shortcuts on a computer (app/keyboard_shortcuts.dart, the owner's
// pick 2026-12-15): F2 / Ctrl+N a new sale, Ctrl+K or / search, Ctrl+S the
// page's main button, Esc back from a page but never off a tab, F1 the list.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/keyboard_shortcuts.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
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
}
