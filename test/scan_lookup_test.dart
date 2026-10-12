import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/barcode.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/network/api_exception.dart';
import 'package:store_management_app/core/network/http_cache.dart';
import 'package:store_management_app/core/scan_lookup.dart';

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

ResponseBody _json(Object body, {int status = 200}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );

ResponseBody _notFound(RequestOptions _) => _json({
      'error': {'code': 'NOT_FOUND', 'message': 'Serial number not found'},
    }, status: 404);

const _device = DeviceProfile(name: 'Test', platform: 'android', osVersion: '15', appVersion: '1.0.0');

Item _item(String id, String name, {String? code}) => Item(
      id: id,
      name: name,
      itemCode: code,
      salePrice: 100,
      type: 'product',
      currentStock: 1,
      minStockAlert: 0,
      unit: const Unit(id: 'u1', fullName: 'Piece', shortName: 'pc'),
    );

ApiClient _api(_FakeServer server) =>
    ApiClient(tokens: TokenStore(), device: _device, cache: HttpCache(directory: () async => throw UnsupportedError('memory only')), adapter: server);

void main() {
  group('serial matching', () {
    test('a plain scan matches a verify-link QR or AIM-prefixed serial', () {
      expect(serialMatchesScan('https://ssforce.ssgbd.com/verify/356A1234567890', '356a1234567890'), isTrue);
      expect(serialMatchesScan('356A1234567890', 'https://ssforce.ssgbd.com/verify/356A1234567890'), isTrue);
      expect(serialMatchesScan(']C1356938035643809', '356938035643809'), isTrue);
      expect(serialMatchesScan('SE1700000000053', 'se1700000000053\r\n'), isTrue);
    });

    test('does not match look-alikes', () {
      expect(serialMatchesScan('X356938035643809', '356938035643809'), isFalse);
      expect(serialMatchesScan('https://x.test/verify?sn=123456', 'verify'), isFalse);
      expect(serialMatchesScan('https://x.test/a/12', '12'), isFalse);
    });
  });

  group('resolving a scan', () {
    final catalog = CatalogState(
      loaded: true,
      items: [_item('i1', 'Charger', code: '012345678905'), _item('i2', 'Redmi Note 13')],
    );

    test('an item code resolves on-device without a request', () async {
      final server = _FakeServer(_notFound);
      final match = await lookUpScannedCode('0012345678905', catalog: () => catalog, api: _api(server), syncCatalog: () async {});
      expect(match?.item.id, 'i1');
      expect(match?.serial, isNull);
      expect(server.requests, isEmpty);
    });

    test('a serial number resolves through the server', () async {
      final server = _FakeServer((options) => _json({
            'data': {'serialNo': 'SE1700000000053', 'isSold': false, 'itemId': 'i2'},
          }));
      final match = await lookUpScannedCode(' se1700000000053\u001d', catalog: () => catalog, api: _api(server), syncCatalog: () async {});
      expect(match?.item.id, 'i2');
      expect(match?.serial, 'SE1700000000053');
      expect(match?.sold, isFalse);
      expect(server.requests.single.path, '/serials/lookup');
      expect(server.requests.single.queryParameters['serialNo'], 'se1700000000053');
    });

    test('reports sold serials and unknown codes', () async {
      final sold = _FakeServer((options) => _json({
            'data': {'serialNo': 'SE1', 'isSold': true, 'itemId': 'i2'},
          }));
      expect((await lookUpScannedCode('SE1', catalog: () => catalog, api: _api(sold), syncCatalog: () async {}))?.sold, isTrue);
      expect(await lookUpScannedCode('NOPE', catalog: () => catalog, api: _api(_FakeServer(_notFound)), syncCatalog: () async {}), isNull);
    });

    test('an item newer than the catalog triggers one catalog sync', () async {
      var current = catalog;
      var syncs = 0;
      final server = _FakeServer((options) => _json({
            'data': {'serialNo': 'SE9', 'isSold': false, 'itemId': 'i3'},
          }));
      final match = await lookUpScannedCode(
        'SE9',
        catalog: () => current,
        api: _api(server),
        syncCatalog: () async {
          syncs++;
          current = CatalogState(loaded: true, items: [...catalog.items, _item('i3', 'New phone')]);
        },
      );
      expect(syncs, 1);
      expect(match?.item.id, 'i3');
    });

    test('server errors other than not-found are surfaced', () async {
      final server = _FakeServer((options) => _json({
            'error': {'code': 'FORBIDDEN', 'message': 'No access'},
          }, status: 403));
      await expectLater(
        lookUpScannedCode('SE1', catalog: () => catalog, api: _api(server), syncCatalog: () async {}),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
