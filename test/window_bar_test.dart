// The bar across the top of a computer window (app/window_bar.dart, the
// owner's pick 2026-12-17). In the Windows app it is the window's own bar, so
// it must always be there, and Windows must be told where it can be dragged.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/window_bar.dart';
import 'package:store_management_app/core/window/native_window.dart';
import 'package:store_management_app/features/search/search_screen.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _desktop = Size(1366, 900);

void main() {
  tearDown(() => NativeWindow.debugHasFrame = false);

  /// What the app sent the window, by method.
  List<MethodCall> listen(WidgetTester tester) {
    final calls = <MethodCall>[];
    NativeWindow.debugHasFrame = true;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('my_store/window'), (call) async {
      calls.add(call);
      return null;
    });
    return calls;
  }

  testWidgets('in a browser: the tools, without the window\'s buttons', (tester) async {
    await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    expect(find.text('Shakib Electronics'), findsWidgets);
    expect(find.byTooltip('Refresh (F5)'), findsOneWidget);
    expect(find.byTooltip('Switch to dark'), findsOneWidget);

    // In the middle of the window, not of what is left beside the buttons.
    final search = find.ancestor(of: find.text('Search products, bills, customers or settings'), matching: find.byType(InkWell)).first;
    expect(tester.getCenter(search).dx, moreOrLessEquals(_desktop.width / 2, epsilon: 1));
    await tester.tap(search);
    await settleApp(tester);
    expect(find.byType(GlobalSearchScreen), findsOneWidget);
  });

  testWidgets('a phone has no bar', (tester) async {
    await pumpRoutedApp(tester, routes: routes(), size: const Size(412, 900));
    expect(find.byTooltip('Refresh (F5)'), findsNothing);
  });

  testWidgets('the settings menu goes to a settings page', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes(), size: _desktop);
    await tester.tap(find.byTooltip('Settings'));
    await settleApp(tester);
    await tester.tap(find.text('App settings').last);
    await settleApp(tester);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/settings');
  });

  testWidgets('on Windows the window can be moved by the bar, and its buttons work', (tester) async {
    final semantics = tester.ensureSemantics();
    final calls = listen(tester);
    await pumpRoutedApp(tester, routes: routes(), size: _desktop);

    final areas = calls.lastWhere((call) => call.method == 'setAreas').arguments as Map;
    Rect rect(Object? sides) => switch (sides! as List<double>) { [final l, final t, final r, final b] => Rect.fromLTRB(l, t, r, b), _ => Rect.zero };
    final drag = [for (final sides in areas['drag'] as List<Object?>) rect(sides)];
    bool moves(Offset at) => drag.any((area) => area.contains(at));
    Offset at(Finder finder) => tester.getCenter(finder);
    // The logo and the room beside the search move it; nothing to press does.
    expect(moves(const Offset(20, 24)), isTrue);
    final search = tester.getRect(find.text('Search products, bills, customers or settings'));
    expect(moves(Offset(search.left - 60, 24)), isTrue);
    expect(moves(search.center), isFalse);
    expect(moves(at(find.byTooltip('Refresh (F5)'))), isFalse);
    expect(moves(at(find.byTooltip('Notifications'))), isFalse);
    expect(moves(at(find.bySemanticsLabel('Close').last)), isFalse);
    expect(rect(areas['maximize']).contains(at(find.bySemanticsLabel('Maximize'))), isTrue);

    await tester.tap(find.bySemanticsLabel('Minimize'));
    await tester.tap(find.bySemanticsLabel('Close').last);
    expect(calls.map((call) => call.method), containsAll(['minimize', 'close']));
    expect(calls.where((call) => call.method == 'setDark').last.arguments, isFalse);
    semantics.dispose();
  });

  testWidgets('on Windows the buttons are there before sign-in and in a narrow window', (tester) async {
    final semantics = tester.ensureSemantics();
    listen(tester);
    final router = await pumpRoutedApp(tester, routes: routes(), size: const Size(820, 700));
    expect(find.bySemanticsLabel('Minimize'), findsOneWidget);
    expect(find.byTooltip('Refresh (F5)'), findsNothing);

    tester.view.physicalSize = _desktop;
    router.go('/welcome');
    await settleApp(tester);
    expect(find.bySemanticsLabel('Minimize'), findsOneWidget);
    expect(find.byType(WindowBar), findsOneWidget);
    semantics.dispose();
  });
}
