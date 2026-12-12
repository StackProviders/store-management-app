// "Report a problem or idea" (plan round থ, API_CONTRACT §18): More → the
// form → POST /feedback, with the pages the user had been on and the app's
// last failed calls, so the GitHub issue says where to look.
@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/network/http_cache.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Future<void> _openForm(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('Report a problem or idea'), 200, scrollable: find.byType(Scrollable).first);
  await tester.tap(find.text('Report a problem or idea'));
  await settleApp(tester);
  expect(find.text('Screenshots (up to 3)'), findsOneWidget);
}

void main() {
  setUpAll(() async => loadAppFonts());

  test('the failed calls kept for a report: a repeat only moves its time, and at most ten', () async {
    final api = ApiClient(
      tokens: TokenStore(),
      device: device,
      cache: HttpCache(directory: () async => throw UnsupportedError('memory only')),
      adapter: FakeServer({
        '/sync': (_) => (503, {'error': {'code': 'MAINTENANCE', 'message': 'x'}}),
        '/items/*': (_) => (422, {'error': {'code': 'VALIDATION_FAILED', 'message': 'x'}}),
      }),
    );
    Future<void> fail(String path) => api.getJson(path).then((_) {}, onError: (_) {});

    await fail('/sync');
    await fail('/sync');
    await fail('/items/1?q=01799000333');
    await fail('/sync');
    expect([for (final e in api.recentErrors) e['path']], ['/sync', '/items/1', '/sync']);

    for (var i = 0; i < 12; i++) {
      await fail('/items/$i');
    }
    expect(api.recentErrors, hasLength(10));
    expect(api.recentErrors.last['path'], '/items/11');
  });

  testWidgets('a report goes with the pages and failed calls, then says its number', (tester) async {
    FormData? sent;
    final router = await pumpRoutedApp(tester, routes: {
      ...routes(),
      '/feedback': (options) {
        sent = options.data as FormData;
        return (201, {'data': {'number': 12}});
      },
      // A page whose list fails, so the report has a failed call to carry.
      '/parties': (_) => (422, {'error': {'code': 'NOT_ENOUGH_STOCK', 'message': 'Not enough'}}),
    });

    router.go('/parties');
    await settleApp(tester);
    router.go('/more');
    await settleApp(tester);
    await _openForm(tester);

    // A title is needed.
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(find.text('Write at least 5 letters'), findsOneWidget);
    expect(sent, isNull);

    await tester.tap(find.text('Want something new'));
    await tester.enterText(find.byType(TextField).at(0), 'Print the memo in Bangla');
    await tester.enterText(find.byType(TextField).at(1), 'The receipt shows English.');
    await tester.tap(find.text('Send'));
    await settleApp(tester);

    final fields = Map.fromEntries(sent!.fields);
    expect(fields['type'], 'feature');
    expect(fields['title'], 'Print the memo in Bangla');
    expect(fields['description'], 'The receipt shows English.');
    final context = jsonDecode(fields['context']!) as Map<String, dynamic>;
    expect(context['appVersion'], '1.0.0');
    expect(context['device'], 'Pixel');
    expect(context['pages'], containsAllInOrder(['/home', '/parties']));
    expect(context['pages'], isNot(contains('/more')));
    final errors = (context['errors'] as List).cast<Map<String, dynamic>>();
    final failed = errors.lastWhere((e) => e['path'] == '/parties');
    expect(failed, allOf(containsPair('method', 'GET'), containsPair('status', 422), containsPair('code', 'NOT_ENOUGH_STOCK')));
    expect(failed.keys, unorderedEquals(['at', 'method', 'path', 'status', 'code']));
    expect(errors.length, lessThanOrEqualTo(10));
    expect(sent!.files, isEmpty);

    expect(find.text('Sent, thank you. Number #12'), findsOneWidget);
    expect(find.text('Screenshots (up to 3)'), findsNothing);
  });

  testWidgets('offline, nothing is sent and what was written stays', (tester) async {
    var calls = 0;
    final router = await pumpRoutedApp(tester, online: false, routes: {
      ...routes(),
      '/feedback': (_) {
        calls++;
        return (201, {'data': {'number': 1}});
      },
    });
    router.go('/more');
    await settleApp(tester);
    await _openForm(tester);

    await tester.enterText(find.byType(TextField).at(0), 'Sale page is slow');
    await tester.tap(find.text('Send'));
    await settleApp(tester);
    expect(calls, 0);
    expect(find.textContaining('Sending needs the internet'), findsOneWidget);
    expect(find.text('Sale page is slow'), findsOneWidget);
  });

  testWidgets('a server without the GitHub token says reports are off, and the form stays', (tester) async {
    final router = await pumpRoutedApp(tester, routes: {
      ...routes(),
      '/feedback': (_) => (503, {'error': {'code': 'FEEDBACK_OFF', 'message': 'Reports are not set up on this server'}}),
    });
    router.go('/more');
    await settleApp(tester);
    await _openForm(tester);

    await tester.enterText(find.byType(TextField).at(0), 'Sale page is slow');
    await tester.tap(find.text('Send'));
    await settleApp(tester);
    expect(find.textContaining("Reports can't be sent right now"), findsOneWidget);
    expect(find.text('Screenshots (up to 3)'), findsOneWidget);
  });
}
