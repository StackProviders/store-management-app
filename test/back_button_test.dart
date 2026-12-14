// The phone's Back button (NEXT_TASKS ১২): with the keyboard up it only puts
// the keyboard away; at a tab's first page it goes back through the tabs
// seen, then Home; on Home a second Back within 2 s leaves the app.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

String _where(GoRouter router) => router.routerDelegate.currentConfiguration.matches.last.matchedLocation;

/// Where the app sits after the phone's Back, the deepest page counted.
String _deepest(GoRouter router) {
  RouteMatchBase match = router.routerDelegate.currentConfiguration.matches.last;
  while (match is ShellRouteMatch) {
    match = match.matches.last;
  }
  return match.matchedLocation;
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settleApp(tester);
}

void main() {
  late List<String> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

  testWidgets('Back goes through the tabs seen, then Home, and asks once before leaving', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    await settleApp(tester);
    router.go('/parties');
    await settleApp(tester);
    router.go('/items');
    await settleApp(tester);

    await _back(tester);
    expect(_deepest(router), '/parties');
    await _back(tester);
    expect(_deepest(router), '/home');

    await _back(tester);
    expect(_deepest(router), '/home');
    expect(find.text('Press back again to leave'), findsOneWidget);
    expect(calls, isNot(contains('SystemNavigator.pop')));

    await _back(tester);
    expect(calls, contains('SystemNavigator.pop'));
  });

  testWidgets('a tab seen twice comes back once, and Back from another tab with nothing behind goes Home', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    await settleApp(tester);
    router.go('/parties');
    await settleApp(tester);
    router.go('/home');
    await settleApp(tester);
    router.go('/parties');
    await settleApp(tester);

    await _back(tester);
    expect(_deepest(router), '/home');
    await _back(tester);
    expect(find.text('Press back again to leave'), findsOneWidget, reason: 'nothing left behind Home');
  });

  testWidgets('Back closes a page opened in a tab before leaving the tab', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    await settleApp(tester);
    router.go('/items');
    await settleApp(tester);
    unawaited(router.push('/items/new'));
    await settleApp(tester);
    expect(_where(router), '/items/new');

    await _back(tester);
    expect(_deepest(router), '/items');
    await _back(tester);
    expect(_deepest(router), '/home');
  });

  testWidgets('Back with the keyboard up only puts the keyboard away', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    await settleApp(tester);
    router.go('/items');
    await settleApp(tester);
    unawaited(router.push('/items/new'));
    await settleApp(tester);
    await tester.tap(fieldWithLabel('Name'));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();

    await _back(tester);
    expect(_where(router), '/items/new', reason: 'the page stays');
    expect(FocusManager.instance.primaryFocus?.context?.widget, isNot(isA<EditableText>()));

    tester.view.resetViewInsets();
    await tester.pump();
    await _back(tester);
    expect(_deepest(router), '/items');
  });
}
