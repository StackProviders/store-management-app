// Every page of the app, in light and dark, in English and Bangla, on a phone
// and on a desktop: to compare with the last release before a new one goes out,
// so a page nobody meant to change is noticed. The pages come from the router
// itself, so a new one is in as soon as it has a route.
//
// `tool/golden_check.sh v3.2.0` runs it on that version and on this one, with
// the same answers from the local server, and lists the pages that differ.
@Tags(['goldens'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/icons.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/features/auth/app_lock.dart';

import 'fixtures.dart' show posDraftPrefs;
import 'harness.dart';

final _env = Platform.environment;

/// The local server, whose answers are kept in [_kept] so both versions get
/// the same ones. `GOLDEN_API` is another local one, when port 3000 is busy.
final _api = _env['GOLDEN_API'] ?? 'http://localhost:3000/api/mobile/v1';
final _store = _env['GOLDEN_STORE'] ?? '';
final _kept = File(_env['GOLDEN_ANSWERS'] ?? '');

final _variants = <String, ({bool dark, Locale locale, Size size})>{
  'light_en': (dark: false, locale: const Locale('en'), size: const Size(412, 1800)),
  'light_bn': (dark: false, locale: const Locale('bn'), size: const Size(412, 1800)),
  'dark_en': (dark: true, locale: const Locale('en'), size: const Size(412, 1800)),
  'dark_bn': (dark: true, locale: const Locale('bn'), size: const Size(412, 1800)),
  'desktop_light_en': (dark: false, locale: const Locale('en'), size: const Size(1280, 900)),
  'desktop_dark_bn': (dark: true, locale: const Locale('bn'), size: const Size(1280, 900)),
};

/// Where a page's `:id` comes from: the first row of its list.
const _lists = {
  '/items/': '/items?limit=20',
  '/sales/': '/sales?limit=20',
  '/parties/': '/parties?limit=20&type=customer',
  '/purchases/': '/purchases?limit=20',
  '/payments/': '/payments?limit=20&type=IN',
  '/expenses/': '/expenses?limit=20',
  '/loans/': '/loans?limit=20',
  '/staff/': '/staff?limit=20',
  '/cash-close/': '/cash-close/history?limit=20',
  '/sales-returns/': '/returns/sales?limit=20',
  '/purchase-returns/': '/returns/purchase?limit=20',
  '/notifications/': '/notifications?limit=20',
  '/sites/': '/modules/sites',
};

Finder _named(String widget) => find.byWidgetPredicate((found) => '${found.runtimeType}' == widget);
Future<void> _tapIcon(WidgetTester tester, IconData icon) async {
  await tester.tap(find.byIcon(icon).last);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// The till's main button, not the sidebar's Payments, which has the same icon.
Future<void> _collect(WidgetTester tester) async {
  await tester.tap(find.ancestor(of: find.byIcon(AppIcons.payments), matching: _named('GradientButton')).last);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// What opens over a page where a shop works all day, by the same taps in any
/// language: the page it is on, and how to open it.
final _sheets = <String, ({String page, bool cart, Future<void> Function(WidgetTester) open})>{
  'sheet_checkout': (page: '/pos', cart: true, open: (tester) => _collect(tester)),
  'sheet_checkout_due': (
    page: '/pos',
    cart: true,
    open: (tester) async {
      await _collect(tester);
      await tester.enterText(find.descendant(of: _named('MoneyField'), matching: find.byType(EditableText)).last, '100');
    },
  ),
  'sheet_item_details': (page: '/items/new', cart: false, open: (tester) => tester.tap(_named('_MoreToggle'))),
  'sheet_customer': (page: '/pos', cart: false, open: (tester) => tester.tap(_named('_CustomerCard'))),
  'sheet_search': (page: '/search', cart: false, open: (tester) => tester.enterText(find.byType(EditableText).first, 'kisti')),
  'sheet_memo_menu': (page: '/sales/:id', cart: false, open: (tester) => _tapIcon(tester, AppIcons.dotsVertical)),
  'sheet_memo_cancel': (
    page: '/sales/:id',
    cart: false,
    open: (tester) async {
      await _tapIcon(tester, AppIcons.dotsVertical);
      await _tapIcon(tester, AppIcons.xCircle);
    },
  ),
};

/// Only the pages whose name has this, while working on one.
final _only = RegExp(_env['GOLDEN_ONLY'] ?? '');

/// The answers so far, by `METHOD path?query`.
final Map<String, Object?> _answers = _kept.existsSync() ? jsonDecode(_kept.readAsStringSync()) as Map<String, Object?> : {};

Future<({int status, Object? body})> _answer(String path) async {
  final key = '$_store $path';
  if (!_answers.containsKey(key)) {
    final client = HttpClient();
    final request = await client.getUrl(Uri.parse('$_api$path'));
    request.headers
      ..set('Authorization', 'Bearer ${_env['GOLDEN_TOKEN']}')
      ..set('X-Store-Id', _store)
      ..set('X-App-Version', '99.0.0')
      ..set('X-Platform', 'android');
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    Object? body;
    try {
      body = jsonDecode(text);
    } on FormatException {
      body = {'error': {'code': 'NOT_JSON', 'message': 'not json'}};
    }
    _answers[key] = {'status': response.statusCode, 'body': body};
    _kept.writeAsStringSync(jsonEncode(_answers));
    client.close();
  }
  final kept = _answers[key]! as Map<String, Object?>;
  return (status: kept['status']! as int, body: kept['body']);
}

class _KeptServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final uri = options.uri;
    final path = uri.path.replaceFirst(RegExp(r'^.*/api/mobile/v1'), '') + (uri.hasQuery ? '?${uri.query}' : '');
    // A page that writes as it opens (marks something read, takes memo
    // numbers) writes nothing here.
    final answer = options.method == 'GET' ? await _answer(path) : (status: 404, body: {'error': {'code': 'NOT_FOUND', 'message': 'No writes'}});
    return ResponseBody.fromString(jsonEncode(answer.body), answer.status, headers: {Headers.contentTypeHeader: ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}

Json _data(Object? body) => (body! as Map<String, Object?>)['data']! as Json;

List<Json> _rows(Object? list) => (list as List<Object?>? ?? const []).map((row) => (row! as Map<String, Object?>).cast<String, Object?>()).toList();

/// Every address the router has, with a real id where one is needed.
Future<List<String>> _pages(List<RouteBase> routes, [String parent = '']) async {
  final found = <String>[];
  for (final route in routes) {
    var path = parent;
    if (route is GoRoute) {
      path = route.path.startsWith('/') ? route.path : '$parent/${route.path}';
      found.add(path);
    }
    found.addAll(await _pages(route.routes, path));
  }
  return found;
}

Future<String?> _withId(String path) async {
  if (!path.contains(':')) return path;
  final list = _lists.entries.where((entry) => path.startsWith('${entry.key}:id')).firstOrNull?.value;
  if (list == null) return null;
  final body = (await _answer(list)).body;
  final data = body is Map ? body['data'] : null;
  final rows = data is List ? data : (data is Map ? data.values.whereType<List<Object?>>().firstOrNull : null);
  final row = rows?.firstOrNull;
  return row is Map ? path.replaceFirst(':id', '${row['id']}') : null;
}

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    await loadAppFonts();
  });

  for (final MapEntry(key: variant, value: look) in _variants.entries) {
    testWidgets('every page, $variant', timeout: Timeout.none, (tester) async {
      HttpOverrides.global = null;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('net.nfet.printing'), (_) async => null);
      late StoreContext store;
      late Map<String, Object?> catalog;
      await tester.runAsync(() async {
        store = StoreContext.fromJson(_data((await _answer('/stores/current')).body));
        catalog = _data((await _answer('/catalog/sync')).body);
      });
      demoCatalogItems = _rows(catalog['items']);
      demoCategories = _rows(catalog['categories']);

      final added = <String>[];
      final changed = <String>[];
      final broken = <String>[];
      final router = await pumpRoutedApp(tester, routes: const {});
      late List<String> pages;
      await tester.runAsync(() async => pages = [...await _pages(router.configuration.routes), ..._sheets.keys]);
      pages.removeWhere((page) => !page.contains(_only));
      for (final page in pages) {
        final sheet = _sheets[page];
        String? location;
        await tester.runAsync(() async => location = await _withId(sheet?.page ?? page));
        if (location == null) continue;
        await tester.pumpWidget(const SizedBox());
        final name = 'pages/${page.replaceFirst('/', '').replaceAll('/', '_').replaceAll(':', '')}__$variant';
        // Not in the version compared with, so there is nothing to compare.
        if (!autoUpdateGoldenFiles && !File('test/screens/goldens/$name.png').existsSync()) {
          added.add(page);
          continue;
        }
        try {
          await shootApp(
            tester,
            name,
            location: location!,
            overrides: [
              ...await baseOverrides(const {}, store: store, server: _KeptServer(), prefs: sheet?.cart ?? false ? posDraftPrefs() : const {}),
              catalogProvider.overrideWith(FakeCatalog.new),
              appLockProvider.overrideWith(FakeUnlocked.new),
            ],
            dark: look.dark,
            locale: look.locale,
            size: look.size,
            ratio: 1,
            interact: sheet?.open,
          );
        } on TestFailure catch (error) {
          changed.add('$page: $error');
        } catch (error) {
          // What a sheet's taps look for was not there.
          broken.add('$page: $error');
        }
        for (Object? error = tester.takeException(); error != null; error = tester.takeException()) {
          final words = '$error'.split('\n').first;
          (words.contains('Pixel test failed') || words.contains('image sizes') ? changed : broken).add('$page: $words');
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
      // ignore: avoid_print
      print([
        '$variant: ${pages.length} pages, ${added.length} new, ${changed.length} changed, ${broken.length} broken',
        for (final page in broken) '  BROKEN $page',
        for (final page in changed) '  changed $page',
        for (final page in added) '  new $page',
      ].join('\n'));
      expect(broken, isEmpty);
      expect(changed, isEmpty, reason: 'look at test/screens/failures');
    });
  }
}
