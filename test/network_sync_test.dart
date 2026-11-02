import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/network/api_exception.dart';
import 'package:store_management_app/core/network/http_cache.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/sync/live_sync.dart';

/// Scripted server: each request is answered by [respond].
class _FakeServer implements HttpClientAdapter {
  _FakeServer(this.respond);
  final ResponseBody Function(RequestOptions options) respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200, String? etag}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
        'etag': ?etag == null ? null : [etag],
      },
    );

const _device = DeviceProfile(name: 'Test', platform: 'android', osVersion: '15', appVersion: '1.0.0');

class _ReadySession extends SessionController {
  @override
  SessionState build() => const SessionState(
        status: SessionStatus.ready,
        user: AppUser(id: 'u1', name: 'Rahim', email: 'rahim@example.com'),
        stores: [StoreSummary(id: 's1', name: 'Shop', role: 'owner')],
        activeStoreId: 's1',
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('http_cache_test');
  });

  tearDown(() async {
    // Background cache writes may still hold a file briefly on Windows.
    for (var attempt = 0; attempt < 5 && await dir.exists(); attempt++) {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });

  HttpCache newCache() => HttpCache(directory: () async => dir);

  group('HttpCache', () {
    test('keeps bodies in memory and on disk, and clears both', () async {
      final cache = newCache();
      cache.write('a', CachedBody(etag: 'W/"1"', body: '{"data":1}', storedAt: DateTime(2026)));
      expect((await cache.read('a'))?.etag, 'W/"1"');

      await Future<void>.delayed(const Duration(milliseconds: 50));
      final cold = newCache(); // a new app start reads the file
      expect((await cold.read('a'))?.decode(), {'data': 1});

      await cold.clear();
      expect(await cold.read('a'), isNull);
      expect(await newCache().read('a'), isNull);
    });

    test('evicts the least recently used memory entry', () async {
      final cache = HttpCache(memoryEntries: 2, directory: () async => throw const FileSystemException('memory only'));
      CachedBody body(String tag) => CachedBody(etag: tag, body: '{}', storedAt: DateTime(2026));
      cache.write('a', body('a'));
      cache.write('b', body('b'));
      await cache.read('a');
      cache.write('c', body('c'));
      expect(await cache.read('a'), isNotNull);
      expect(await cache.read('b'), isNull);
    });
  });

  group('ApiClient conditional GETs', () {
    test('sends If-None-Match and turns a 304 into the cached body', () async {
      final server = _FakeServer((options) {
        if (options.headers['If-None-Match'] == 'W/"v1"') return ResponseBody.fromString('', 304);
        return _json({'data': {'name': 'Rahim Store'}}, etag: 'W/"v1"');
      });
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server);

      expect(await api.getJson('/stores/current'), {'name': 'Rahim Store'});
      expect(server.requests.first.headers['If-None-Match'], isNull);

      expect(await api.getJson('/stores/current'), {'name': 'Rahim Store'});
      expect(server.requests.last.headers['If-None-Match'], 'W/"v1"');
    });

    test('a changed resource replaces the cached copy', () async {
      var version = 1;
      final server = _FakeServer((options) {
        final tag = 'W/"v$version"';
        if (options.headers['If-None-Match'] == tag) return ResponseBody.fromString('', 304);
        return _json({'data': {'v': version}}, etag: tag);
      });
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server);
      expect(await api.getJson('/items/1'), {'v': 1});
      version = 2;
      expect(await api.getJson('/items/1'), {'v': 2});
      expect(await api.getJson('/items/1'), {'v': 2});
      expect(server.requests.last.headers['If-None-Match'], 'W/"v2"');
    });

    test('offline: answers from the last copy and reports it', () async {
      var online = true;
      final server = _FakeServer((options) {
        if (!online) throw DioException.connectionError(requestOptions: options, reason: 'offline');
        return _json({'data': [{'id': 1}, {'id': 2}, {'id': 3}]}, etag: 'W/"x"');
      });
      DateTime? offlineSince;
      var reached = 0;
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server)
        ..onOfflineData = ((savedAt) => offlineSince = savedAt)
        ..onServerReached = (() => reached++);

      expect(await api.getList('/sales'), hasLength(3));
      expect(reached, 1);
      online = false;
      expect(await api.getList('/sales'), hasLength(3));
      expect(offlineSince, isNotNull);
    });

    test('validation checks never answer from an old copy', () async {
      var online = true;
      final server = _FakeServer((options) {
        if (!online) throw DioException.connectionError(requestOptions: options, reason: 'offline');
        return _json({'data': {'available': true}}, etag: 'W/"c"');
      });
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server);
      await api.getJson('/items/check-code', query: {'code': 'A1'});
      online = false;
      await expectLater(api.getJson('/items/check-code', query: {'code': 'A1'}), throwsA(isA<Object>()));
    });

    test('pollSync returns null on 304 and the counters on change', () async {
      final server = _FakeServer((options) {
        expect(options.uri.path, endsWith('/sync'));
        if (options.headers['If-None-Match'] == 'W/"t1"') return ResponseBody.fromString('', 304);
        return _json({'data': {'token': 't2', 'versions': {'sales': 3}}});
      });
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server);
      expect(await api.pollSync(token: 'W/"t1"', wait: 20), isNull);
      expect(server.requests.last.uri.queryParameters['wait'], '20');
      final next = await api.pollSync(token: 'W/"t0"', wait: 20);
      expect(next?['token'], 't2');
    });
  });

  group('API client never mistakes a non-API answer for data', () {
    test('a redirect (wrong host, login wall) is an error, not followed', () async {
      final server = _FakeServer((options) => ResponseBody.fromString('', 302, headers: {'location': ['/sign-in']}));
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server);
      await expectLater(api.getJson('/dashboard'), throwsA(isA<ApiException>()));
      expect(server.requests, hasLength(1));
    });

    test('an HTML 200 is BAD_RESPONSE, not an empty success', () async {
      final server = _FakeServer((options) => ResponseBody.fromString('<html>Sign in</html>', 200, headers: {
            Headers.contentTypeHeader: ['text/html'],
          }));
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server);
      await expectLater(
        api.getJson('/dashboard'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'BAD_RESPONSE')),
      );
      await expectLater(api.pollSync(), throwsA(isA<ApiException>()));
    });

    test('a /sync answer without a token is an error', () async {
      final server = _FakeServer((options) => _json({'data': <String, Object>{}}));
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server);
      await expectLater(api.pollSync(), throwsA(isA<ApiException>()));
    });
  });

  group('live sync loop', () {
    Future<(ProviderContainer, _FakeServer)> start(ResponseBody Function(RequestOptions) respond) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final server = _FakeServer(respond);
      final api = ApiClient(tokens: TokenStore(), device: _device, cache: newCache(), adapter: server);
      final container = ProviderContainer(overrides: [
        preferencesProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(TokenStore()),
        deviceProfileProvider.overrideWithValue(_device),
        apiClientProvider.overrideWithValue(api),
        sessionProvider.overrideWith(_ReadySession.new),
      ]);
      container.listen(liveSyncProvider, (_, _) {});
      return (container, server);
    }

    test('an instantly answering server is polled at most every 2 s', () async {
      var n = 0;
      final (container, server) = await start((options) => _json({'data': {'token': 't${n++}', 'epoch': 'e', 'versions': <String, int>{}}}));
      await Future<void>.delayed(const Duration(milliseconds: 4500));
      container.dispose();
      expect(server.requests.length, inInclusiveRange(2, 3));
    });

    test('a server that keeps failing is backed off, not hammered', () async {
      final (container, server) = await start((options) => ResponseBody.fromString('<html></html>', 200, headers: {
            Headers.contentTypeHeader: ['text/html'],
          }));
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      container.dispose();
      expect(server.requests, hasLength(1));
    });

    test('a server without /sync is left alone', () async {
      final (container, server) = await start((options) => _json({'error': {'code': 'NOT_FOUND', 'message': 'Route not found'}}, status: 404));
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      container.dispose();
      expect(server.requests, hasLength(1));
    });
  });

  group('live sync', () {
    test('reports the scopes whose counters moved', () {
      final a = {'epoch': 'e.g', 'versions': {'sales': 1, 'items': 4, 'parties': 2}};
      final b = {'epoch': 'e.g', 'versions': {'sales': 2, 'items': 4, 'parties': 3}};
      expect(changedSyncScopes(a, b), {'sales', 'parties'});
      expect(changedSyncScopes(null, b), isEmpty);
      expect(changedSyncScopes(a, {...b, 'epoch': 'new.g'}), containsAll(['sales', 'items', 'parties']));
    });

    test('every server scope maps to app change resources', () {
      for (final scope in ['items', 'parties', 'sales', 'purchases', 'returns', 'warranty', 'payments', 'expenses', 'loans', 'staff', 'onlineOrders', 'notifications', 'members', 'apiKeys', 'store']) {
        expect(syncScopeResources[scope], isNotEmpty, reason: scope);
      }
    });

    test('changeResources covers every resource a scope maps to', () {
      for (final resource in syncScopeResources.values.expand((r) => r)) {
        expect(changeResources, contains(resource), reason: resource);
      }
    });

    test('bumpAll moves every resource, so each screen reloads', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final tracker = container.read(changesProvider.notifier);
      tracker.bump(['sales']);
      final before = container.read(changesProvider);
      tracker.bumpAll();
      final after = container.read(changesProvider);
      for (final resource in changeResources) {
        expect(after[resource], (before[resource] ?? 0) + 1, reason: resource);
      }
    });
  });
}
