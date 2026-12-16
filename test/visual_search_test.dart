import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/visual_search/embedding_index.dart';
import 'package:store_management_app/core/visual_search/embedding_store.dart';
import 'package:store_management_app/core/visual_search/image_preprocessor.dart';
import 'package:store_management_app/core/visual_search/look_index.dart';
import 'package:store_management_app/core/visual_search/model_integrity.dart';
import 'package:store_management_app/core/visual_search/model_manager.dart';
import 'package:store_management_app/core/visual_search/model_manifest.dart';
import 'package:store_management_app/core/visual_search/native_health.dart';
import 'package:store_management_app/core/visual_search/onnx_embedder.dart';
import 'package:store_management_app/core/visual_search/visual_search.dart';

/// On-device visual search (docs/VISUAL_SEARCH.md): the optional model's whole
/// life — manifest, download, verification, install, update, rollback,
/// removal — the pixel pipeline, the vector index, and searching with it.
///
/// Only ONNX Runtime itself is faked. The photos are real PNGs, decoded and
/// preprocessed by the shipping code, so everything between a camera and a
/// ranked product is under test here.

const _device = DeviceProfile(name: 'Test', platform: 'android', osVersion: '15', appVersion: '2.4.1+17');
const _manifestUrl = 'https://models.test/visual/manifest.json';
const _downloadUrl = 'https://models.test/visual/model.onnx';
const _config = VisualModelConfig(manifestUrl: _manifestUrl, allowedHosts: {'models.test'});

const _dimension = 8;
const _input = 8;

/// Stand-in model bytes: big enough to arrive in several chunks.
final _modelBytes = Uint8List.fromList(List.generate(40_000, (i) => (i * 7) % 251));
final _modelSha = sha256.convert(_modelBytes).toString();

final _modelBytesV2 = Uint8List.fromList(List.generate(44_000, (i) => (i * 11) % 241));
final _modelShaV2 = sha256.convert(_modelBytesV2).toString();

Map<String, dynamic> _manifestJson({
  String version = '1.0.0',
  String? sha,
  int? size,
  String url = _downloadUrl,
  String modelId = 'dinov2-small',
  Map<String, dynamic> overrides = const {},
}) =>
    {
      'modelId': modelId,
      'version': version,
      'platform': 'any',
      'format': 'onnx',
      'downloadUrl': url,
      'sha256': sha ?? _modelSha,
      'sizeBytes': size ?? _modelBytes.length,
      'embeddingDimension': _dimension,
      'inputWidth': _input,
      'inputHeight': _input,
      'preprocessingVersion': '1',
      'minimumAppVersion': '2.0.0',
      'minScore': 0.5,
      ...overrides,
    };

ModelManifest _parsed([Map<String, dynamic>? json]) => ModelManifest.parse(
      json ?? _manifestJson(),
      allowedHosts: const {'models.test'},
      appVersion: '2.4.1+17',
      platform: 'android',
    );

/// The manifest host and the artifact host in one adapter, with the knobs a
/// flaky network needs: a dropped connection, a refusal, changed contents.
class _ModelHost implements HttpClientAdapter {
  _ModelHost({Map<String, dynamic>? manifest, Uint8List? bytes})
      : manifest = manifest ?? _manifestJson(),
        bytes = bytes ?? _modelBytes;

  Map<String, dynamic> manifest;
  Uint8List bytes;

  /// Drop the connection once, after this many bytes.
  int? dropAfterBytes;

  /// Fail the manifest request with this status instead of answering.
  int? manifestStatus;

  final requests = <String>[];
  final ranges = <String?>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final url = options.uri.toString();
    requests.add(url);
    if (url == _manifestUrl) {
      final status = manifestStatus;
      if (status != null) return ResponseBody.fromString('nope', status);
      return ResponseBody.fromString(jsonEncode(manifest), 200, headers: {
        Headers.contentTypeHeader: ['application/json'],
      });
    }

    final range = options.headers['Range'] as String?;
    ranges.add(range);
    final start = range == null ? 0 : int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)![1]!);
    final body = bytes.sublist(start);
    final drop = dropAfterBytes;
    dropAfterBytes = null;
    Stream<Uint8List> stream() async* {
      if (drop == null) {
        yield body;
        return;
      }
      yield Uint8List.sublistView(body, 0, math.min(drop, body.length));
      throw const SocketException('Connection reset by peer');
    }

    return ResponseBody(stream(), range == null ? 200 : 206);
  }

  @override
  void close({bool force = false}) {}
}

/// A model that projects a tensor into `dimension` buckets: deterministic, and
/// different images give different vectors — enough to test ranking,
/// thresholds and grouping without a native runtime.
class _FakeRuntime implements EmbedderRuntime {
  _FakeRuntime({this.failWith, this.dimension = _dimension});

  /// Thrown by `createSession`, for a model the runtime cannot load.
  Object? failWith;

  /// Make the model lie about the length of its output.
  int dimension;

  final sessions = <_FakeSession>[];
  final providers = <String>[];
  int created = 0;

  @override
  Future<EmbedderSession> createSession(String path, {required String provider}) async {
    created++;
    providers.add(provider);
    final failure = failWith;
    if (failure != null) throw failure;
    if (!await File(path).exists()) throw const FileSystemException('no such model');
    final session = _FakeSession(dimension);
    sessions.add(session);
    return session;
  }

  _FakeSession get session => sessions.last;
}

class _FakeSession implements EmbedderSession {
  _FakeSession(this.dimension);

  final int dimension;
  int runs = 0;
  int _concurrent = 0;
  int maxConcurrent = 0;
  bool closed = false;
  Object? throwOnRun;

  @override
  Future<List<num>> run({
    required String inputName,
    required String outputName,
    required Float32List tensor,
    required List<int> shape,
  }) async {
    runs++;
    _concurrent++;
    maxConcurrent = math.max(maxConcurrent, _concurrent);
    try {
      // Two awaits, so overlapping calls would interleave if they were not
      // serialised.
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      final failure = throwOnRun;
      if (failure != null) throw failure;
      final out = List<num>.filled(dimension, 0);
      for (var i = 0; i < tensor.length; i++) {
        // Mix the position in so spatial layout, not just average colour,
        // changes the vector.
        final bucket = (i * 7 + i ~/ 5) % dimension;
        out[bucket] = out[bucket] + tensor[i];
      }
      // A zero tensor (the probe) must still produce a usable vector.
      if (out.every((v) => v == 0)) out[0] = 1;
      return out;
    } finally {
      _concurrent--;
    }
  }

  @override
  Future<void> close() async => closed = true;
}

/// Real PNGs, so the shipping decode + preprocess path runs. The block's
/// colour, position and size follow the URL, so two products never look alike.
Future<Uint8List> productPng(String url) async {
  final seed = url.hashCode.abs();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const size = 64.0;
  canvas.drawRect(const Rect.fromLTWH(0, 0, size, size), Paint()..color = Colors.white);
  final left = 4.0 + (seed % 5) * 6;
  final top = 4.0 + (seed ~/ 5 % 5) * 6;
  final width = 16.0 + (seed ~/ 25 % 4) * 8;
  canvas.drawRect(
    Rect.fromLTWH(left, top, width, width),
    Paint()..color = Color(0xFF000000 | (seed & 0xFFFFFF)),
  );
  // A second mark, so even similar blocks differ in layout.
  canvas.drawCircle(const Offset(size - 10, size - 10), 4 + (seed % 3), Paint()..color = Colors.black);
  final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

class _FakeImageLoader implements ProductImageLoader {
  final requested = <String>[];
  final failing = <String>{};

  @override
  Future<Uint8List> load(String url) async {
    requested.add(url);
    if (failing.contains(url)) throw const SocketException('offline');
    return productPng(url);
  }
}

/// Fails the first `createSession` so the CPU fallback can be observed.
class _ProviderPickyRuntime implements EmbedderRuntime {
  _ProviderPickyRuntime(this.inner);

  final _FakeRuntime inner;
  bool _failedOnce = false;

  @override
  Future<EmbedderSession> createSession(String path, {required String provider}) async {
    if (!_failedOnce) {
      _failedOnce = true;
      inner.providers.add(provider);
      throw const FileSystemException('provider cannot run this graph');
    }
    return inner.createSession(path, provider: provider);
  }
}

/// The catalog, fixed, so indexing and search see exactly these products.
class _StubCatalog extends CatalogController {
  _StubCatalog(this._items);

  final List<Item> _items;

  @override
  CatalogState build() => CatalogState(items: _items, loaded: true);

  /// Stands in for a catalog sync: a new photo, a new product, a deletion.
  void replace(List<Item> items) => state = CatalogState(items: items, loaded: true);
}

Item _item(String id, {String? image, List<String> images = const [], String type = 'product', String status = 'active'}) => Item(
      id: id,
      status: status,
      name: 'Item $id',
      itemCode: 'C$id',
      type: type,
      salePrice: 100,
      image: image,
      images: images,
    );


/// The mobile API answering `POST /items/visual-search` with a ranked list,
/// the way the server does once it has the device's vector.
class _SearchApi implements HttpClientAdapter {
  _SearchApi(this.scores);

  /// item id → score the server reports.
  final Map<String, double> scores;
  final requests = <String>[];
  int calls = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls++;
    // The shop's looks (look_index.dart): this server has none to give.
    if (options.path == '/items/looks') return ResponseBody.fromString('{"error":{"code":"NOT_FOUND"}}', 404, headers: {Headers.contentTypeHeader: ['application/json']});
    requests.add('${options.method} ${options.path}');
    final rows = [
      for (final entry in scores.entries)
        {
          'item': {'id': entry.key, 'name': 'Item ${entry.key}', 'type': 'product', 'salePrice': 100},
          'score': entry.value,
        },
    ];
    return ResponseBody.fromString(jsonEncode({'data': rows}), 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

/// `GET /items/looks`: what the server knows each product looks like.
class _LooksApi implements HttpClientAdapter {
  _LooksApi(this.items, {this.modelId = 'Xenova/dinov2-small'});

  /// What the next answer holds: product, its vectors, and whether they cover
  /// every photo it has.
  List<(String, List<Float32List>, bool)> items;
  List<String> cleared = [];
  String modelId;
  int _clock = 0;
  final since = <String?>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (options.path != '/items/looks') {
      return ResponseBody.fromString(jsonEncode({'data': <Object>[]}), 200, headers: {Headers.contentTypeHeader: ['application/json']});
    }
    since.add(options.queryParameters['since'] as String?);
    return ResponseBody.fromString(
      jsonEncode({
        'data': {
          'serverTime': 'time-${++_clock}',
          'modelId': modelId,
          'items': [
            for (final (id, vectors, complete) in items)
              {'id': id, 'v': [for (final vector in vectors) base64Encode(Uint8List.sublistView(vector))], 'complete': complete},
          ],
          'cleared': cleared,
        },
      }),
      200,
      headers: {Headers.contentTypeHeader: ['application/json']},
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A server that is simply not reachable.
class _FailingApi implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    throw const SocketException('offline');
  }

  @override
  void close({bool force = false}) {}
}

String _indexUrl(String name) => 'https://ik.imagekit.io/shop/tr:w-$indexImageWidth/$name';

Float32List _unit(List<double> values) {
  final vector = Float32List.fromList(values);
  var sum = 0.0;
  for (final v in vector) {
    sum += v * v;
  }
  final norm = math.sqrt(sum);
  for (var i = 0; i < vector.length; i++) {
    vector[i] = vector[i] / norm;
  }
  return vector;
}

/// A unit vector perpendicular to [vector]: scores exactly 0 against it, so a
/// threshold test needs no guesswork about what the model produces.
Float32List _orthogonalTo(Float32List vector) {
  for (var basis = 0; basis < vector.length; basis++) {
    final candidate = Float32List(vector.length);
    candidate[basis] = 1;
    var dot = vector[basis];
    for (var i = 0; i < vector.length; i++) {
      candidate[i] -= dot * vector[i];
    }
    var sum = 0.0;
    for (final v in candidate) {
      sum += v * v;
    }
    if (sum > 1e-6) {
      final norm = math.sqrt(sum);
      for (var i = 0; i < candidate.length; i++) {
        candidate[i] = candidate[i] / norm;
      }
      dot = 0;
      return candidate;
    }
  }
  throw StateError('no orthogonal vector');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('visual_search_test');
    ModelStorage.supportDirOverride = () async => dir;
    VisualIndexController.supportDirOverride = () async => dir;
    VisualModelController.retryDelay = (_) => Duration.zero;
    VisualIndexController.batchSize = 2;
    VisualIndexController.batchPause = Duration.zero;
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    ModelStorage.supportDirOverride = null;
    VisualIndexController.supportDirOverride = null;
    VisualModelController.dioFactory = () => Dio();
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  Future<ProviderContainer> container({
    _ModelHost? host,
    EmbedderRuntime? runtime,
    ProductImageLoader? loader,
    List<Item> items = const [],
    VisualModelConfig config = _config,
    HttpClientAdapter? api,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (host != null) VisualModelController.dioFactory = () => Dio()..httpClientAdapter = host;
    return ProviderContainer(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        deviceProfileProvider.overrideWithValue(_device),
        visualModelConfigProvider.overrideWithValue(config),
        activeStoreIdProvider.overrideWithValue('store1'),
        catalogProvider.overrideWith(() => _StubCatalog(items)),
        if (runtime != null) embedderRuntimeProvider.overrideWithValue(runtime),
        if (loader != null) productImageLoaderProvider.overrideWithValue(loader),
        if (api != null)
          apiClientProvider.overrideWithValue(ApiClient(tokens: TokenStore(), device: _device, adapter: api)),
      ],
    );
  }

  test('the release build keeps the classes the AI runtime looks up by name', () {
    // Without this rule R8 strips them, and the first run of the model closes
    // the app: every Android release up to 3.5.1 did. No test on this computer
    // runs the shrinker, so the rule itself is what is checked.
    expect(File('android/app/proguard-rules.pro').readAsLinesSync(), contains('-keep class ai.onnxruntime.** { *; }'));
  });

  // ── 1. The manifest: what the app refuses to install ───────────────────

  group('manifest', () {
    test('reads a good manifest', () {
      final manifest = _parsed();
      expect(manifest.modelId, 'dinov2-small');
      expect(manifest.key, 'dinov2-small/1.0.0');
      expect(manifest.embeddingDimension, _dimension);
      expect(manifest.matchThreshold, 0.5);
      // Defaults match the DINOv2 export the server already uses.
      expect(manifest.inputName, 'pixel_values');
      expect(manifest.outputName, 'last_hidden_state');
      expect(manifest.provider, 'CPU');
    });

    test('defaults the threshold to the value the server calibrated, and clamps it', () {
      expect(_parsed(_manifestJson(overrides: {'minScore': null})).matchThreshold, defaultMatchThreshold);
      expect(_parsed(_manifestJson(overrides: {'minScore': 0.0})).matchThreshold, 0.1);
      expect(_parsed(_manifestJson(overrides: {'minScore': 5})).matchThreshold, 0.99);
    });

    test('refuses plain http, and any host outside the allow-list', () {
      for (final url in ['http://models.test/m.onnx', 'https://evil.test/m.onnx', 'ftp://models.test/m.onnx']) {
        expect(
          () => _parsed(_manifestJson(url: url)),
          throwsA(isA<ModelManifestException>().having((e) => e.reason, 'reason', ModelRejection.untrustedHost)),
          reason: url,
        );
      }
    });

    test('refuses an id or version that would escape the models directory', () {
      for (final bad in ['../../etc', 'a/b', '..', 'with space', '']) {
        expect(() => _parsed(_manifestJson(modelId: bad)), throwsA(isA<ModelManifestException>()), reason: bad);
      }
      expect(isSafeModelName('dinov2-small'), isTrue);
      expect(isSafeModelName('1.0.0'), isTrue);
      expect(isSafeModelName('../x'), isFalse);
    });

    test('refuses a malformed checksum, size or dimension', () {
      expect(() => _parsed(_manifestJson(sha: 'abc')), throwsA(isA<ModelManifestException>()));
      expect(() => _parsed(_manifestJson(sha: 'Z' * 64)), throwsA(isA<ModelManifestException>()));
      expect(() => _parsed(_manifestJson(size: 0)), throwsA(isA<ModelManifestException>()));
      expect(() => _parsed(_manifestJson(overrides: {'embeddingDimension': 0})), throwsA(isA<ModelManifestException>()));
      expect(() => _parsed(_manifestJson(overrides: {'inputWidth': -1})), throwsA(isA<ModelManifestException>()));
    });

    test('refuses an app that is too old, another platform, an unknown pipeline or provider', () {
      expect(
        () => ModelManifest.parse(_manifestJson(), allowedHosts: const {'models.test'}, appVersion: '1.9.0', platform: 'android'),
        throwsA(isA<ModelManifestException>().having((e) => e.reason, 'reason', ModelRejection.appTooOld)),
      );
      expect(
        () => _parsed(_manifestJson(overrides: {'platform': 'ios'})),
        throwsA(isA<ModelManifestException>().having((e) => e.reason, 'reason', ModelRejection.wrongPlatform)),
      );
      expect(
        () => _parsed(_manifestJson(overrides: {'preprocessingVersion': '99'})),
        throwsA(isA<ModelManifestException>().having((e) => e.reason, 'reason', ModelRejection.unsupportedPreprocessing)),
      );
      expect(() => _parsed(_manifestJson(overrides: {'provider': 'MAGIC'})), throwsA(isA<ModelManifestException>()));
      expect(() => _parsed(_manifestJson(overrides: {'format': 'tflite'})), throwsA(isA<ModelManifestException>()));
    });

    test('survives a round trip through the installed record', () {
      final manifest = _parsed();
      final stored = ModelInstallation(manifest: manifest, path: '/x/model.onnx', installedAt: DateTime.now());
      final back = ModelInstallation.fromJson(jsonDecode(jsonEncode(stored.toJson())) as Map<String, dynamic>);
      expect(back, isNotNull);
      expect(back!.manifest.sha256, manifest.sha256);
      expect(back.manifest.embeddingDimension, _dimension);
      expect(back.path, '/x/model.onnx');
    });

    test('a hosted manifest wins, and the build carries one when none is set', () {
      // Nothing hosted and nothing built in: the server search is all there is.
      expect(VisualModelConfig.disabled.enabled, isFalse);
      expect(const VisualModelConfig(manifestUrl: 'http://x/m.json', allowedHosts: {}).enabled, isFalse);
      // A real https manifest is fetched.
      expect(_config.enabled, isTrue);
      expect(_config.remote, isTrue);
      // The shipping config needs nothing hosted: it falls back to the model
      // this build carries, whose values are the measured ones.
      const shipped = VisualModelConfig(manifestUrl: '', allowedHosts: {}, builtIn: builtInVisualModelManifest);
      expect(shipped.enabled, isTrue);
      expect(shipped.remote, isFalse);
      expect(builtInVisualModelManifest.sizeBytes, 88459888);
      expect(builtInVisualModelManifest.embeddingDimension, 384);
      expect(builtInVisualModelManifest.sha256, hasLength(64));
      expect(Uri.parse(builtInVisualModelManifest.downloadUrl).scheme, 'https');
      // Not the fp16 export. It runs on Windows x64 and an Android x86_64
      // emulator and takes the process down on arm64 phones, so the shipped
      // default is the full-precision reference (docs/VISUAL_SEARCH.md 10).
      expect(builtInVisualModelManifest.downloadUrl, isNot(contains('fp16')));
    });
  });

  // ── 2. Installing, updating and removing the model ─────────────────────

  group('model manager', () {
    test('a build with nothing configured offers no on-device search', () async {
      final ref = await container(config: VisualModelConfig.disabled);
      addTearDown(ref.dispose);
      expect(ref.read(visualModelProvider).phase, VisualModelPhase.unavailable);
      expect(ref.read(visualSearchConfiguredProvider), isFalse);
      expect(ref.read(installedVisualModelProvider), isNull);
    });

    test('with nothing hosted, the built-in manifest is offered without a request', () async {
      final host = _ModelHost();
      final ref = await container(
        host: host,
        config: const VisualModelConfig(manifestUrl: '', allowedHosts: {}, builtIn: builtInVisualModelManifest),
      );
      addTearDown(ref.dispose);

      await ref.read(visualModelProvider.notifier).check();

      expect(ref.read(visualModelProvider).phase, VisualModelPhase.notInstalled);
      expect(ref.read(visualModelProvider).available?.modelId, 'dinov2-small');
      // There is no manifest to fetch, so checking costs no network at all.
      expect(host.requests, isEmpty);
    });

    test('nothing is downloaded until the user asks', () async {
      final host = _ModelHost();
      final ref = await container(host: host);
      addTearDown(ref.dispose);

      // Building the provider is the whole cost of opening the sheet.
      expect(ref.read(visualModelProvider).phase, VisualModelPhase.notInstalled);
      await Future<void>.delayed(Duration.zero);
      expect(host.requests, isEmpty, reason: 'no network at build time');

      // Checking reads the manifest and nothing else.
      await ref.read(visualModelProvider.notifier).check();
      expect(host.requests, [_manifestUrl]);
      expect(ref.read(visualModelProvider).phase, VisualModelPhase.notInstalled);
      expect(ref.read(visualModelProvider).totalBytes, _modelBytes.length);
      expect(await Directory('${dir.path}/ai_models').exists(), isFalse);
    });

    test('an explicit download verifies and installs the model', () async {
      final host = _ModelHost();
      final ref = await container(host: host);
      addTearDown(ref.dispose);

      await ref.read(visualModelProvider.notifier).download();

      final state = ref.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.ready);
      expect(state.failure, isNull);
      expect(state.installed, isNotNull);
      final installed = File(state.installed!.path);
      expect(await installed.exists(), isTrue);
      expect(await installed.length(), _modelBytes.length);
      expect(installed.path, endsWith('ai_models/dinov2-small/1.0.0/model.onnx'));
      // Nothing is left staged.
      expect(await File('${dir.path}/ai_models/dinov2-small/.staging/1.0.0.part').exists(), isFalse);

      // And it is remembered, so a later launch does not download again.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('visualModel.installed'), isNotNull);
    });

    test('a restart finds the installed model without any network', () async {
      final first = await container(host: _ModelHost());
      await first.read(visualModelProvider.notifier).download();
      final path = first.read(visualModelProvider).installed!.path;
      first.dispose();

      final offline = _ModelHost()..manifestStatus = 503;
      final second = await container(host: offline);
      addTearDown(second.dispose);
      final state = second.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.ready);
      expect(state.installed!.path, path);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(offline.requests, isEmpty);
      expect(second.read(visualModelProvider).phase, VisualModelPhase.ready);
    });

    test('a cancelled download keeps its bytes and resumes', () async {
      final host = _ModelHost();
      final ref = await container(host: host);
      addTearDown(ref.dispose);
      final notifier = ref.read(visualModelProvider.notifier);
      await notifier.check();

      final downloading = notifier.download();
      notifier.cancelDownload();
      await downloading;

      expect(ref.read(visualModelProvider).phase, VisualModelPhase.notInstalled);
      expect(ref.read(visualModelProvider).installed, isNull);
      expect(ref.read(visualModelProvider).failure, isNull, reason: 'a cancel is not a failure');

      await notifier.download();
      expect(ref.read(visualModelProvider).phase, VisualModelPhase.ready);
      expect(await File(ref.read(visualModelProvider).installed!.path).length(), _modelBytes.length);
    });

    test('discarding a download removes the partial file', () async {
      final host = _ModelHost()..dropAfterBytes = 9000;
      final ref = await container(host: host);
      addTearDown(ref.dispose);
      final notifier = ref.read(visualModelProvider.notifier);
      await notifier.check();
      final downloading = notifier.download();
      notifier.cancelDownload();
      await downloading;

      await notifier.discardDownload();
      expect(await File('${dir.path}/ai_models/dinov2-small/.staging/1.0.0.part').exists(), isFalse);
      expect(ref.read(visualModelProvider).received, 0);
    });

    test('an interrupted download continues from where it stopped', () async {
      final host = _ModelHost()..dropAfterBytes = 12_000;
      final ref = await container(host: host);
      addTearDown(ref.dispose);

      await ref.read(visualModelProvider.notifier).download();

      expect(ref.read(visualModelProvider).phase, VisualModelPhase.ready);
      expect(host.ranges, [null, 'bytes=12000-'], reason: 'the retry asks only for the rest');
      expect(await File(ref.read(visualModelProvider).installed!.path).length(), _modelBytes.length);
    });

    test('a checksum mismatch installs nothing and says so', () async {
      final ref = await container(host: _ModelHost(manifest: _manifestJson(sha: 'f' * 64)));
      addTearDown(ref.dispose);

      await ref.read(visualModelProvider.notifier).download();

      final state = ref.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.notInstalled);
      expect(state.failure, ModelFailure.corrupted);
      expect(state.installed, isNull);
      expect(await Directory('${dir.path}/ai_models/dinov2-small/1.0.0').exists(), isFalse);
      // The bad bytes are gone, so a retry starts clean instead of resuming.
      expect(await File('${dir.path}/ai_models/dinov2-small/.staging/1.0.0.part').exists(), isFalse);
    });

    test('a download longer than the manifest says is refused', () async {
      final ref = await container(host: _ModelHost(manifest: _manifestJson(size: _modelBytes.length - 500)));
      addTearDown(ref.dispose);

      await ref.read(visualModelProvider.notifier).download();

      expect(ref.read(visualModelProvider).installed, isNull);
      expect(ref.read(visualModelProvider).phase, isNot(VisualModelPhase.ready));
    });

    test('a manifest the host will not serve never un-installs a working model', () async {
      final host = _ModelHost();
      final ref = await container(host: host);
      addTearDown(ref.dispose);
      await ref.read(visualModelProvider.notifier).download();

      host.manifestStatus = 500;
      await ref.read(visualModelProvider.notifier).check(force: true);

      final state = ref.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.ready);
      expect(await File(state.installed!.path).exists(), isTrue);
    });

    test('a manifest the app rejects never un-installs a working model', () async {
      final host = _ModelHost();
      final ref = await container(host: host);
      addTearDown(ref.dispose);
      await ref.read(visualModelProvider.notifier).download();
      final before = ref.read(visualModelProvider).installed!;

      host.manifest = _manifestJson(version: '2.0.0', url: 'https://evil.test/model.onnx');
      await ref.read(visualModelProvider.notifier).check(force: true);

      expect(ref.read(visualModelProvider).phase, VisualModelPhase.ready);
      expect(ref.read(visualModelProvider).installed!.manifest.version, before.manifest.version);
    });

    test('a model deleted behind the app is forgotten, not served', () async {
      final ref = await container(host: _ModelHost());
      await ref.read(visualModelProvider.notifier).download();
      final path = ref.read(visualModelProvider).installed!.path;
      ref.dispose();

      // The OS, or a cleaner, truncates it.
      await File(path).writeAsBytes(const [1, 2, 3]);

      final second = await container(host: _ModelHost());
      addTearDown(second.dispose);
      second.read(visualModelProvider);
      // The file is looked at in the background: wait for the answer, not for a
      // fixed time that a busy machine can miss.
      for (var i = 0; i < 500 && second.read(visualModelProvider).phase != VisualModelPhase.notInstalled; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(second.read(visualModelProvider).phase, VisualModelPhase.notInstalled);
      expect(second.read(visualModelProvider).failure, ModelFailure.corrupted);
    });

    test('a corrupt model that still has the right size is caught by a deep verify', () async {
      final ref = await container(host: _ModelHost());
      addTearDown(ref.dispose);
      await ref.read(visualModelProvider.notifier).download();
      final path = ref.read(visualModelProvider).installed!.path;

      // Same length, different bytes: only the checksum can tell.
      await File(path).writeAsBytes(Uint8List(_modelBytes.length));
      expect(await ref.read(visualModelProvider.notifier).verifyInstalled(), isFalse);
      expect(ref.read(visualModelProvider).phase, VisualModelPhase.notInstalled);
      expect(await File(path).exists(), isFalse);
    });

    test('an update offers itself, installs beside the old model, then prunes it', () async {
      final host = _ModelHost();
      final ref = await container(host: host);
      addTearDown(ref.dispose);
      await ref.read(visualModelProvider.notifier).download();
      expect(ref.read(visualModelProvider).installed!.manifest.version, '1.0.0');

      host
        ..manifest = _manifestJson(version: '1.1.0', sha: _modelShaV2, size: _modelBytesV2.length)
        ..bytes = _modelBytesV2;
      await ref.read(visualModelProvider.notifier).check(force: true);
      expect(ref.read(visualModelProvider).phase, VisualModelPhase.updateAvailable);
      // Still usable while the update waits for the user.
      expect(ref.read(installedVisualModelProvider), isNotNull);

      await ref.read(visualModelProvider.notifier).download();
      final state = ref.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.ready);
      expect(state.installed!.manifest.version, '1.1.0');
      expect(await File(state.installed!.path).length(), _modelBytesV2.length);
      expect(
        await Directory('${dir.path}/ai_models/dinov2-small/1.0.0').exists(),
        isFalse,
        reason: 'the old version goes only once the new one is installed',
      );
    });

    test('a failed update leaves the installed model in charge (rollback)', () async {
      final host = _ModelHost();
      final ref = await container(host: host);
      addTearDown(ref.dispose);
      await ref.read(visualModelProvider.notifier).download();
      final before = ref.read(visualModelProvider).installed!;

      // A newer version whose bytes do not match its checksum.
      host
        ..manifest = _manifestJson(version: '2.0.0', sha: 'a' * 64, size: _modelBytesV2.length)
        ..bytes = _modelBytesV2;
      await ref.read(visualModelProvider.notifier).check(force: true);
      await ref.read(visualModelProvider.notifier).download();

      final state = ref.read(visualModelProvider);
      expect(state.failure, ModelFailure.corrupted);
      expect(state.installed!.manifest.version, before.manifest.version);
      expect(await File(before.path).exists(), isTrue, reason: 'the working model is untouched');
      expect(await ModelIntegrity.matches(File(before.path), before.manifest), isTrue);
      expect(await Directory('${dir.path}/ai_models/dinov2-small/2.0.0').exists(), isFalse);
    });

    test('removing the model deletes its files and forgets it', () async {
      final ref = await container(host: _ModelHost());
      addTearDown(ref.dispose);
      await ref.read(visualModelProvider.notifier).download();
      final path = ref.read(visualModelProvider).installed!.path;

      await ref.read(visualModelProvider.notifier).removeModel();

      expect(ref.read(visualModelProvider).phase, VisualModelPhase.notInstalled);
      expect(await File(path).exists(), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('visualModel.installed'), isNull);
    });

    test('the manifest is not re-fetched for an installed model until forced', () async {
      final host = _ModelHost();
      final ref = await container(host: host);
      addTearDown(ref.dispose);
      await ref.read(visualModelProvider.notifier).download();
      final after = host.requests.length;

      await ref.read(visualModelProvider.notifier).check();
      expect(host.requests.length, after, reason: 'throttled to once a day');
      await ref.read(visualModelProvider.notifier).check(force: true);
      expect(host.requests.length, after + 1);
    });
  });

  // ── 3. Integrity helpers ───────────────────────────────────────────────

  group('integrity', () {
    test('hashes a file in chunks, matching the digest of the whole', () async {
      final file = File('${dir.path}/blob.bin');
      await file.writeAsBytes(_modelBytes);
      expect(await ModelIntegrity.sha256OfFile(file), _modelSha);
    });

    test('a size match with the wrong bytes still fails', () async {
      final file = File('${dir.path}/blob.bin');
      await file.writeAsBytes(Uint8List(_modelBytes.length));
      expect(await ModelIntegrity.matches(file, _parsed()), isFalse);
      expect(await ModelIntegrity.matches(File('${dir.path}/missing.bin'), _parsed()), isFalse);
    });

    test('installing is atomic and replaces an existing file', () async {
      final staged = File('${dir.path}/staged.part')..writeAsBytesSync(const [1, 2, 3]);
      final target = File('${dir.path}/models/model.onnx');
      await ModelIntegrity.install(staged, target);
      expect(await target.readAsBytes(), const [1, 2, 3]);
      expect(await staged.exists(), isFalse);

      final again = File('${dir.path}/staged2.part')..writeAsBytesSync(const [4, 5]);
      await ModelIntegrity.install(again, target);
      expect(await target.readAsBytes(), const [4, 5]);
    });
  });

  // ── 4. The pixel pipeline ──────────────────────────────────────────────

  group('preprocessing', () {
    test('matches the reference implementation value for value', () {
      // test/visual_preprocess_fixture.json comes from an independent Python
      // implementation of the same spec (docs/VISUAL_SEARCH.md §2.3).
      final fixture = jsonDecode(File('test/visual_preprocess_fixture.json').readAsStringSync()) as Map<String, dynamic>;
      final crop = fixture['crop'] as int;
      final expected = (fixture['expected'] as List).cast<num>();

      final actual = ImagePreprocessor.runPreprocess(PreprocessRequest(
        image: RgbaImage(
          pixels: Uint8List.fromList((fixture['rgba'] as List).cast<num>().map((v) => v.toInt()).toList()),
          width: fixture['width'] as int,
          height: fixture['height'] as int,
        ),
        cropWidth: crop,
        cropHeight: crop,
      ));

      expect(actual.length, 3 * crop * crop);
      expect(actual.length, expected.length);
      for (var i = 0; i < expected.length; i++) {
        expect(actual[i], closeTo(expected[i].toDouble(), 1e-5), reason: 'value $i');
      }
    });

    test('normalises a mid-grey image to the ImageNet offsets', () {
      final pixels = Uint8List(32 * 32 * 4);
      for (var i = 0; i < 32 * 32; i++) {
        pixels[i * 4] = 128;
        pixels[i * 4 + 1] = 128;
        pixels[i * 4 + 2] = 128;
        pixels[i * 4 + 3] = 255;
      }
      final tensor = ImagePreprocessor.runPreprocess(
        PreprocessRequest(image: RgbaImage(pixels: pixels, width: 32, height: 32), cropWidth: 8, cropHeight: 8),
      );
      const grey = 128 / 255.0;
      expect(tensor[0], closeTo((grey - 0.485) / 0.229, 1e-4));
      expect(tensor[64], closeTo((grey - 0.456) / 0.224, 1e-4));
      expect(tensor[128], closeTo((grey - 0.406) / 0.225, 1e-4));
    });

    test('composites transparent pixels over white instead of black', () {
      Float32List run(int alpha) {
        final pixels = Uint8List(16 * 16 * 4);
        for (var i = 0; i < 16 * 16; i++) {
          pixels[i * 4 + 3] = alpha; // premultiplied, so rgb stays 0
        }
        return ImagePreprocessor.runPreprocess(
          PreprocessRequest(image: RgbaImage(pixels: pixels, width: 16, height: 16), cropWidth: 8, cropHeight: 8),
        );
      }

      expect(run(0)[0], closeTo((1.0 - 0.485) / 0.229, 1e-4), reason: 'white, not black');
      expect(run(255)[0], closeTo((0.0 - 0.485) / 0.229, 1e-4));
    });

    test('crops the centre of a wide photo', () {
      final wide = Uint8List(64 * 32 * 4);
      for (var y = 0; y < 32; y++) {
        for (var x = 0; x < 64; x++) {
          final at = (y * 64 + x) * 4;
          // Dark on the left, bright on the right: the crop must straddle both.
          final value = x < 32 ? 0 : 255;
          wide[at] = wide[at + 1] = wide[at + 2] = value;
          wide[at + 3] = 255;
        }
      }
      final tensor = ImagePreprocessor.runPreprocess(
        PreprocessRequest(image: RgbaImage(pixels: wide, width: 64, height: 32), cropWidth: 8, cropHeight: 8),
      );
      expect(tensor[0], lessThan(tensor[7]));
    });

    test('a photo smaller than the model input is stretched up', () {
      final tiny = Uint8List(4 * 4 * 4);
      for (var i = 0; i < 16; i++) {
        tiny[i * 4] = 200;
        tiny[i * 4 + 1] = 100;
        tiny[i * 4 + 2] = 50;
        tiny[i * 4 + 3] = 255;
      }
      final tensor = ImagePreprocessor.runPreprocess(
        PreprocessRequest(image: RgbaImage(pixels: tiny, width: 4, height: 4), cropWidth: 8, cropHeight: 8),
      );
      expect(tensor.length, 3 * 64);
      expect(tensor[0], closeTo((200 / 255 - 0.485) / 0.229, 1e-4));
    });

    test('an empty pixel buffer is an error, not a silent zero tensor', () {
      expect(
        () => ImagePreprocessor.runPreprocess(
          PreprocessRequest(image: RgbaImage(pixels: Uint8List(0), width: 4, height: 4), cropWidth: 8, cropHeight: 8),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('decodes a real PNG into the model input size', () async {
      final tensor = await ImagePreprocessor.fromEncodedImage(
        await productPng('https://x/a.png'),
        cropWidth: _input,
        cropHeight: _input,
      );
      expect(tensor.length, 3 * _input * _input);
      expect(tensor.every((v) => v.isFinite), isTrue);
    });

    test('bytes that are not an image fail loudly', () async {
      await expectLater(
        ImagePreprocessor.fromEncodedImage(Uint8List.fromList(const [1, 2, 3, 4]), cropWidth: _input, cropHeight: _input),
        throwsA(anything),
      );
    });
  });

  // ── 5. The vector index ────────────────────────────────────────────────

  group('embedding store', () {
    EmbeddingIndexHeader header({String storeId = 'store1', String version = '1'}) => EmbeddingIndexHeader(
          storeId: storeId,
          modelId: 'm1',
          modelVersion: version,
          dimension: 4,
          preprocessingVersion: '1',
          provider: 'CPU',
        );

    Future<EmbeddingStore> open({String storeId = 'store1', EmbeddingIndexHeader? head}) =>
        EmbeddingStore.open(support: dir, storeId: storeId, header: head ?? header(storeId: storeId));

    test('stores and scores vectors, keeping the best image per product', () async {
      final store = await open();
      await store.putAll([
        ('a', 'https://img/a1.jpg', _unit([1, 0, 0, 0])),
        ('a', 'https://img/a2.jpg', _unit([0, 1, 0, 0])),
        ('b', 'https://img/b1.jpg', _unit([0, 0, 1, 0])),
      ]);
      expect(store.length, 3);

      final scores = await store.bestScoresByItem(_unit([0, 1, 0, 0]));
      // Item a matches on its *second* photo, which is the point of indexing
      // every angle of a product.
      expect(scores['a'], closeTo(1.0, 1e-6));
      expect(scores['b'], closeTo(0.0, 1e-6));
    });

    test('is reopened from disk with its rows intact', () async {
      final store = await open();
      await store.putAll([('a', 'https://img/a1.jpg', _unit([1, 1, 0, 0]))]);

      final reopened = await open();
      expect(reopened.length, 1);
      expect(reopened.rows.single.itemId, 'a');
      expect((await reopened.bestScoresByItem(_unit([1, 1, 0, 0])))['a'], closeTo(1.0, 1e-6));
    });

    test('one store never sees another store vectors', () async {
      final mine = await open(storeId: 'store1');
      await mine.putAll([('a', 'https://img/a.jpg', _unit([1, 0, 0, 0]))]);
      final other = await open(storeId: 'store2', head: header(storeId: 'store2'));
      await other.putAll([('x', 'https://img/x.jpg', _unit([1, 0, 0, 0]))]);

      expect((await mine.bestScoresByItem(_unit([1, 0, 0, 0]))).keys, ['a']);
      expect((await other.bestScoresByItem(_unit([1, 0, 0, 0]))).keys, ['x']);
      expect(await Directory('${dir.path}/visual_search/store2').exists(), isTrue);
    });

    test('a store opened with another store header is rebuilt, not read', () async {
      final mine = await open(storeId: 'store1');
      await mine.putAll([('a', 'https://img/a.jpg', _unit([1, 0, 0, 0]))]);
      // The same directory, claimed for a different store id.
      final confused = await EmbeddingStore.open(support: dir, storeId: 'store1', header: header(storeId: 'other'));
      expect(confused.length, 0);
    });

    test('a store id that is not a plain name is refused', () {
      expect(() => EmbeddingStore.directoryFor(dir, '../escape'), throwsArgumentError);
      expect(() => EmbeddingStore.directoryFor(dir, 'a/b'), throwsArgumentError);
      expect(() => EmbeddingStore.directoryFor(dir, ''), throwsArgumentError);
      expect(EmbeddingStore.directoryFor(dir, 'store1').path, endsWith('store1'));
    });

    test('vectors from another model version are discarded on open', () async {
      final store = await open();
      await store.putAll([('a', 'https://img/a.jpg', _unit([1, 0, 0, 0]))]);
      expect(store.length, 1);

      final afterUpdate = await open(head: header(version: '2'));
      expect(afterUpdate.length, 0, reason: 'a different vector space must be rebuilt');
    });

    test('indexing the same image twice does not duplicate it', () async {
      final store = await open();
      await store.putAll([('a', 'https://img/a.jpg', _unit([1, 0, 0, 0]))]);
      await store.putAll([('a', 'https://img/a.jpg', _unit([0, 1, 0, 0]))]);
      expect(store.length, 1);
      // The newer vector wins.
      expect((await store.bestScoresByItem(_unit([0, 1, 0, 0])))['a'], closeTo(1.0, 1e-6));
    });

    test('a deleted product and a replaced photo lose their vectors', () async {
      final store = await open();
      await store.putAll([
        ('a', 'https://img/a-old.jpg', _unit([1, 0, 0, 0])),
        ('b', 'https://img/b.jpg', _unit([0, 1, 0, 0])),
      ]);

      // `a` has a new photo; `b` has left the catalog.
      final removed = await store.retain({
        'a': {imageKeyFor('https://img/a-new.jpg')},
      });
      expect(removed, 2);
      expect(store.length, 0);
      expect(await store.bestScoresByItem(_unit([0, 1, 0, 0])), isEmpty);

      await store.putAll([('c', 'https://img/c.jpg', _unit([0, 0, 1, 0]))]);
      expect(await store.removeItem('c'), 1);
      expect(store.length, 0);
    });

    test('dropping most of the index compacts it, and the vectors survive', () async {
      final store = await open();
      await store.putAll([
        for (var i = 0; i < 10; i++) ('item$i', 'https://img/$i.jpg', _unit([i + 1, 1, 0, 0])),
      ]);
      // Nine of ten rows go, which is past the compaction threshold, so
      // `retain` reclaims them on the spot.
      await store.retain({
        'item7': {imageKeyFor('https://img/7.jpg')},
      });

      expect(store.length, 1);
      expect(store.garbageSlots, 0);
      expect((await store.bestScoresByItem(_unit([8, 1, 0, 0])))['item7'], closeTo(1.0, 1e-6));
      // The file really shrank to one vector.
      expect(await File('${dir.path}/visual_search/store1/index.bin').length(), 4 * 4);
      // And it reopens as one row.
      expect((await open()).length, 1);
    });

    test('a few dead slots are left alone until they are worth reclaiming', () async {
      final store = await open();
      await store.putAll([
        for (var i = 0; i < 10; i++) ('item$i', 'https://img/$i.jpg', _unit([i + 1, 1, 0, 0])),
      ]);
      await store.removeItem('item3');
      expect(store.garbageSlots, 1, reason: '1 in 10 is not worth a rewrite');

      await store.compact();
      expect(store.garbageSlots, 0);
      expect(store.length, 9);
      expect((await store.bestScoresByItem(_unit([1, 1, 0, 0])))['item0'], closeTo(1.0, 1e-6));
      expect((await store.bestScoresByItem(_unit([4, 1, 0, 0]))).containsKey('item3'), isFalse);
    });

    test('a truncated index file drops the rows it cannot back', () async {
      final store = await open();
      await store.putAll([
        ('a', 'https://img/a.jpg', _unit([1, 0, 0, 0])),
        ('b', 'https://img/b.jpg', _unit([0, 1, 0, 0])),
      ]);
      // Lose the second vector's bytes (an interrupted write, a partial restore).
      final bin = File('${dir.path}/visual_search/store1/index.bin');
      await bin.writeAsBytes((await bin.readAsBytes()).sublist(0, 16));

      final reopened = await open();
      expect(reopened.length, 1);
      expect(reopened.rows.single.itemId, 'a');
    });

    test('an unreadable index is rebuilt rather than served', () async {
      final store = await open();
      await store.putAll([('a', 'https://img/a.jpg', _unit([1, 0, 0, 0]))]);
      await File('${dir.path}/visual_search/store1/index.json').writeAsString('{ not json');

      final reopened = await open();
      expect(reopened.length, 0);
    });

    test('a vector of the wrong length is refused', () async {
      final store = await open();
      expect(() => store.putAll([('a', 'https://img/a.jpg', Float32List(3))]), throwsArgumentError);
      expect(() => store.bestScoresByItem(Float32List(9)), throwsArgumentError);
    });

    test('releasing memory does not lose anything', () async {
      final store = await open();
      await store.putAll([('a', 'https://img/a.jpg', _unit([1, 0, 0, 0]))]);
      store.releaseMemory();
      expect((await store.bestScoresByItem(_unit([1, 0, 0, 0])))['a'], closeTo(1.0, 1e-6));
    });

    test('the same url always gives the same image key', () {
      expect(imageKeyFor('https://img/a.jpg'), imageKeyFor('https://img/a.jpg'));
      expect(imageKeyFor('https://img/a.jpg'), isNot(imageKeyFor('https://img/b.jpg')));
      expect(imageKeyFor('https://img/a.jpg').length, 16);
    });
  });

  // ── 6. The embedder ────────────────────────────────────────────────────

  group('embedder', () {
    ModelInstallation installation({Map<String, dynamic> overrides = const {}}) => ModelInstallation(
          manifest: _parsed(_manifestJson(overrides: overrides)),
          path: '${dir.path}/model.onnx',
          installedAt: DateTime.now(),
        );

    Future<void> writeModel() => File('${dir.path}/model.onnx').writeAsBytes(_modelBytes);

    Float32List tensor([int hot = 0]) => Float32List(3 * _input * _input)..[hot] = 1;

    test('loads the model once, lazily, and returns a unit vector', () async {
      await writeModel();
      final runtime = _FakeRuntime();
      final embedder = OnnxEmbedder(installation: installation(), runtime: runtime);
      addTearDown(embedder.dispose);

      expect(runtime.created, 0, reason: 'nothing loads until an embedding is asked for');
      expect(embedder.loaded, isFalse);

      final vector = await embedder.embedTensor(tensor());
      expect(vector.length, _dimension);
      var sum = 0.0;
      for (final v in vector) {
        sum += v * v;
      }
      expect(math.sqrt(sum), closeTo(1.0, 1e-5));

      await embedder.embedTensor(tensor(1));
      expect(runtime.created, 1, reason: 'the session is reused');
      expect(runtime.session.runs, 3, reason: 'one probe plus two embeddings');
    });

    test('a model whose output is shorter than the manifest claims is rejected', () async {
      await writeModel();
      final runtime = _FakeRuntime(dimension: 4);
      final embedder = OnnxEmbedder(installation: installation(), runtime: runtime);
      addTearDown(embedder.dispose);

      await expectLater(
        embedder.embedTensor(tensor()),
        throwsA(isA<EmbedException>().having((e) => e.reason, 'reason', EmbedFailure.contract)),
      );
      // The probe caught it, so the session was closed again.
      expect(runtime.sessions.single.closed, isTrue);
      expect(embedder.loaded, isFalse);
    });

    test('a tensor of the wrong size never reaches the model', () async {
      await writeModel();
      final embedder = OnnxEmbedder(installation: installation(), runtime: _FakeRuntime());
      addTearDown(embedder.dispose);
      await expectLater(
        embedder.embedTensor(Float32List(10)),
        throwsA(isA<EmbedException>().having((e) => e.reason, 'reason', EmbedFailure.contract)),
      );
    });

    test('a runtime that cannot load the file reports a session failure', () async {
      await writeModel();
      final embedder = OnnxEmbedder(
        installation: installation(),
        runtime: _FakeRuntime(failWith: const FileSystemException('bad protobuf')),
      );
      addTearDown(embedder.dispose);

      await expectLater(
        embedder.embedTensor(tensor()),
        throwsA(isA<EmbedException>().having((e) => e.reason, 'reason', EmbedFailure.session)),
      );
    });

    test('a missing model file reports a session failure', () async {
      final embedder = OnnxEmbedder(installation: installation(), runtime: _FakeRuntime());
      addTearDown(embedder.dispose);
      await expectLater(embedder.embedTensor(tensor()), throwsA(isA<EmbedException>()));
    });

    test('falls back to CPU when the chosen provider will not start', () async {
      await writeModel();
      final inner = _FakeRuntime();
      final embedder = OnnxEmbedder(
        installation: installation(overrides: {'provider': 'NNAPI'}),
        runtime: _ProviderPickyRuntime(inner),
      );
      addTearDown(embedder.dispose);

      await embedder.embedTensor(tensor());
      expect(inner.providers, ['NNAPI', 'CPU']);
      expect(embedder.loaded, isTrue);
    });

    test('concurrent searches never share the session', () async {
      await writeModel();
      final runtime = _FakeRuntime();
      final embedder = OnnxEmbedder(installation: installation(), runtime: runtime);
      addTearDown(embedder.dispose);
      await embedder.embedTensor(tensor());

      await Future.wait([for (var i = 0; i < 5; i++) embedder.embedTensor(tensor(i))]);
      expect(runtime.session.maxConcurrent, 1, reason: 'inference is serialised');
    });

    test('a failing inference does not wedge the queue', () async {
      await writeModel();
      final runtime = _FakeRuntime();
      final embedder = OnnxEmbedder(installation: installation(), runtime: runtime);
      addTearDown(embedder.dispose);
      await embedder.embedTensor(tensor());

      runtime.session.throwOnRun = StateError('out of memory');
      await expectLater(
        embedder.embedTensor(tensor()),
        throwsA(isA<EmbedException>().having((e) => e.reason, 'reason', EmbedFailure.inference)),
      );

      runtime.session.throwOnRun = null;
      expect((await embedder.embedTensor(tensor(1))).length, _dimension);
    });

    test('releasing the session under memory pressure, then embedding again', () async {
      await writeModel();
      final runtime = _FakeRuntime();
      final embedder = OnnxEmbedder(installation: installation(), runtime: runtime);
      addTearDown(embedder.dispose);
      await embedder.embedTensor(tensor());
      expect(embedder.loaded, isTrue);

      await embedder.releaseSession();
      expect(embedder.loaded, isFalse);
      expect(runtime.sessions.first.closed, isTrue);

      await embedder.embedTensor(tensor(1));
      expect(runtime.created, 2, reason: 'a fresh session, transparently');
      expect(embedder.loaded, isTrue);
    });

    test('a disposed embedder refuses further work', () async {
      await writeModel();
      final embedder = OnnxEmbedder(installation: installation(), runtime: _FakeRuntime());
      await embedder.dispose();
      await expectLater(embedder.embedTensor(tensor()), throwsA(isA<EmbedException>()));
    });

    test('the same photo always gives the same vector', () async {
      await writeModel();
      final embedder = OnnxEmbedder(installation: installation(), runtime: _FakeRuntime());
      addTearDown(embedder.dispose);
      final photo = await productPng('https://x/a.png');
      final first = await embedder.embedEncodedImage(photo);
      final second = await embedder.embedEncodedImage(photo);
      expect(first, second);
    });
  });

  // ── 7. Indexing the catalog ────────────────────────────────────────────

  group('indexing', () {
    Future<ProviderContainer> ready({
      required List<Item> items,
      _FakeImageLoader? loader,
      _FakeRuntime? runtime,
    }) async {
      final ref = await container(
        host: _ModelHost(),
        runtime: runtime ?? _FakeRuntime(),
        loader: loader ?? _FakeImageLoader(),
        items: items,
      );
      await ref.read(visualModelProvider.notifier).download();
      return ref;
    }

    test('embeds every product photo, once', () async {
      final loader = _FakeImageLoader();
      final ref = await ready(
        items: [
          _item('a', image: 'https://ik.imagekit.io/shop/a.jpg'),
          _item('b', image: 'https://ik.imagekit.io/shop/b.jpg', images: ['https://ik.imagekit.io/shop/b2.jpg']),
          _item('s', type: 'service'),
          _item('n'),
        ],
        loader: loader,
      );
      addTearDown(ref.dispose);

      await ref.read(visualIndexProvider.notifier).start();

      final state = ref.read(visualIndexProvider);
      expect(state.phase, IndexPhase.ready);
      expect(state.indexed, 3, reason: 'a, b and b2; a service and a photo-less product are skipped');
      expect(state.failed, 0);
      expect(state.searchable, isTrue);
      // Fetched at the indexing width, so a full-size photo is never pulled.
      expect(loader.requested.every((url) => url.contains('tr:w-$indexImageWidth')), isTrue);

      // Running again does nothing: the index is the resume state.
      loader.requested.clear();
      await ref.read(visualIndexProvider.notifier).start();
      expect(loader.requested, isEmpty);
      expect(ref.read(visualIndexProvider).indexed, 3);
    });

    test('resumes after an interruption instead of starting over', () async {
      final items = [for (var i = 0; i < 6; i++) _item('i$i', image: 'https://ik.imagekit.io/shop/$i.jpg')];
      final first = await ready(items: items);
      final notifier = first.read(visualIndexProvider.notifier);

      // Stop once the first batch has landed (batchSize is 2 here).
      final running = notifier.start();
      for (var i = 0; i < 5000 && first.read(visualIndexProvider).done < 2; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      notifier.pause();
      await running;
      expect(first.read(visualIndexProvider).phase, IndexPhase.paused);
      final done = first.read(visualIndexProvider).indexed;
      expect(done, greaterThan(0));
      expect(done, lessThan(6));
      first.dispose();

      // A new app run picks up the rest.
      final loader = _FakeImageLoader();
      final second = await ready(items: items, loader: loader);
      addTearDown(second.dispose);
      await second.read(visualIndexProvider.notifier).start();

      expect(second.read(visualIndexProvider).indexed, 6);
      expect(loader.requested.length, 6 - done, reason: 'only the missing photos are fetched');
    });

    test('a changed photo is re-embedded and the old vector dropped', () async {
      final ref = await ready(items: [_item('a', image: 'https://ik.imagekit.io/shop/old.jpg')]);
      addTearDown(ref.dispose);
      await ref.read(visualIndexProvider.notifier).start();
      expect((await ref.read(visualIndexProvider.notifier).store())!.rows.single.imageUrl, contains('old.jpg'));

      (ref.read(catalogProvider.notifier) as _StubCatalog).replace([
        _item('a', image: 'https://ik.imagekit.io/shop/new.jpg'),
      ]);
      await ref.read(visualIndexProvider.notifier).start();

      final rows = (await ref.read(visualIndexProvider.notifier).store())!.rows.toList();
      expect(rows.length, 1);
      expect(rows.single.imageUrl, contains('new.jpg'));
    });

    test('a deleted product stops matching', () async {
      final ref = await ready(items: [
        _item('a', image: 'https://ik.imagekit.io/shop/a.jpg'),
        _item('b', image: 'https://ik.imagekit.io/shop/b.jpg'),
      ]);
      addTearDown(ref.dispose);
      await ref.read(visualIndexProvider.notifier).start();
      expect(ref.read(visualIndexProvider).indexed, 2);

      (ref.read(catalogProvider.notifier) as _StubCatalog).replace([
        _item('a', image: 'https://ik.imagekit.io/shop/a.jpg'),
      ]);
      await ref.read(visualIndexProvider.notifier).start();

      expect((await ref.read(visualIndexProvider.notifier).store())!.itemIds, {'a'});
    });

    test('an unreadable photo is counted, not fatal', () async {
      final loader = _FakeImageLoader()..failing.add(_indexUrl('bad.jpg'));
      final ref = await ready(
        items: [
          _item('a', image: 'https://ik.imagekit.io/shop/a.jpg'),
          _item('bad', image: 'https://ik.imagekit.io/shop/bad.jpg'),
        ],
        loader: loader,
      );
      addTearDown(ref.dispose);

      await ref.read(visualIndexProvider.notifier).start();

      final state = ref.read(visualIndexProvider);
      expect(state.indexed, 1);
      expect(state.failed, 1);
      expect(state.phase, IndexPhase.ready, reason: 'the rest of the catalog still indexed');
    });

    test('rebuilding throws the index away and embeds everything again', () async {
      final loader = _FakeImageLoader();
      final ref = await ready(items: [_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')], loader: loader);
      addTearDown(ref.dispose);
      await ref.read(visualIndexProvider.notifier).start();
      loader.requested.clear();

      await ref.read(visualIndexProvider.notifier).rebuild();

      expect(loader.requested.length, 1);
      expect(ref.read(visualIndexProvider).indexed, 1);
    });

    test('indexing stops and reports when the model itself is broken', () async {
      final ref = await ready(
        items: [_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')],
        runtime: _FakeRuntime(dimension: 2), // lies about its output length
      );
      addTearDown(ref.dispose);

      await ref.read(visualIndexProvider.notifier).start();

      final state = ref.read(visualIndexProvider);
      expect(state.phase, IndexPhase.failed);
      expect(state.failure, EmbedFailure.contract);
      expect(state.indexed, 0);
    });

    test('with no model installed, nothing indexes and no photo is fetched', () async {
      final loader = _FakeImageLoader();
      final ref = await container(
        host: _ModelHost(),
        runtime: _FakeRuntime(),
        loader: loader,
        items: [_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')],
      );
      addTearDown(ref.dispose);

      await ref.read(visualIndexProvider.notifier).start();

      expect(ref.read(visualIndexProvider).phase, IndexPhase.idle);
      expect(ref.read(visualIndexProvider).indexed, 0);
      expect(loader.requested, isEmpty);
      expect(await ref.read(visualIndexProvider.notifier).store(), isNull);
    });

    test('releasing resources while idle, then indexing again', () async {
      final ref = await ready(items: [_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')]);
      addTearDown(ref.dispose);
      await ref.read(visualIndexProvider.notifier).start();

      await ref.read(visualIndexProvider.notifier).releaseResources();
      expect(ref.read(onnxEmbedderProvider)!.loaded, isFalse);

      (ref.read(catalogProvider.notifier) as _StubCatalog).replace([
        _item('a', image: 'https://ik.imagekit.io/shop/a.jpg'),
        _item('b', image: 'https://ik.imagekit.io/shop/b.jpg'),
      ]);
      await ref.read(visualIndexProvider.notifier).start();
      expect(ref.read(visualIndexProvider).indexed, 2);
    });
  });

  // ── 8. Searching ───────────────────────────────────────────────────────

  // ── Surviving a native crash ───────────────────────────────────

  group('recovering from a device that cannot run the model', () {
    /// Installs the model, then leaves behind what a native crash leaves:
    /// a mark nobody cleared, because the process never came back.
    Future<ProviderContainer> afterACrash(_ModelHost host) async {
      final first = await container(host: host);
      await first.read(visualModelProvider.notifier).download();
      expect(first.read(visualModelProvider).phase, VisualModelPhase.ready);
      first.dispose();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('visual_model_in_flight_2', true);
      return container(host: host);
    }

    test('a model that killed the app is refused on the next launch', () async {
      SharedPreferences.setMockInitialValues({});
      final ref = await afterACrash(_ModelHost());
      addTearDown(ref.dispose);

      final state = ref.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.failed);
      expect(state.failure, ModelFailure.runtime);
      // Nothing may drive it: that is what stopped the app crashing on a loop.
      expect(ref.read(installedVisualModelProvider), isNull);
      expect(ref.read(onnxEmbedderProvider), isNull);
    });

    test('checking again records a replacement artifact without un-refusing the old one', () async {
      SharedPreferences.setMockInitialValues({});
      final host = _ModelHost();
      final ref = await afterACrash(host);
      addTearDown(ref.dispose);

      // What switching fp16 for fp32 on the server looks like from here.
      host.manifest = _manifestJson(version: '1.1.0');
      await ref.read(visualModelProvider.notifier).check();

      final state = ref.read(visualModelProvider);
      expect(state.available?.version, '1.1.0', reason: 'the new artifact is what a retry would fetch');
      expect(state.phase, VisualModelPhase.failed, reason: 'the installed one is still the one that crashed');
      expect(state.failure, ModelFailure.runtime);
      expect(ref.read(installedVisualModelProvider), isNull);
    });

    test('retrying fetches the manifest again rather than re-downloading what crashed', () async {
      SharedPreferences.setMockInitialValues({});
      final host = _ModelHost();
      final ref = await afterACrash(host);
      addTearDown(ref.dispose);

      host.manifest = _manifestJson(version: '1.1.0');
      host.requests.clear();
      await ref.read(visualModelProvider.notifier).download();

      expect(host.requests, contains(_manifestUrl), reason: 'the hand-me-down manifest is the one that failed');
      final state = ref.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.ready);
      expect(state.installed?.manifest.version, '1.1.0');
      // Asking for it again overrules the verdict, so the model works now.
      expect(ref.read(installedVisualModelProvider), isNotNull);
    });
  });

  group('hosted manifest', () {
    test('a server that cannot be reached falls back to the built-in model', () async {
      // Exactly the shape of a manifest nobody has deployed yet: the host
      // answers, but not with a manifest.
      final host = _ModelHost()..manifestStatus = 404;
      final ref = await container(
        host: host,
        config: const VisualModelConfig(
          manifestUrl: _manifestUrl,
          allowedHosts: {'models.test'},
          builtIn: builtInVisualModelManifest,
        ),
      );
      addTearDown(ref.dispose);

      await ref.read(visualModelProvider.notifier).check();

      final state = ref.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.notInstalled);
      expect(state.failure, isNull, reason: 'photo search does not depend on the host being up');
      expect(state.available?.modelId, builtInVisualModelManifest.modelId);
      expect(host.requests, contains(_manifestUrl), reason: 'it did try the server first');
    });

    test('a hosted manifest that is refused is reported, not quietly replaced', () async {
      // Deployed, readable, and pointing somewhere the app will not download
      // from. That is a mistake someone needs to see.
      final host = _ModelHost(
        manifest: {..._manifestJson(), 'downloadUrl': 'https://elsewhere.test/model.onnx'},
      );
      final ref = await container(
        host: host,
        config: const VisualModelConfig(
          manifestUrl: _manifestUrl,
          allowedHosts: {'models.test'},
          builtIn: builtInVisualModelManifest,
        ),
      );
      addTearDown(ref.dispose);

      await ref.read(visualModelProvider.notifier).check();

      final state = ref.read(visualModelProvider);
      expect(state.phase, VisualModelPhase.failed);
      expect(state.failure, ModelFailure.manifest);
    });
  });

  group('native health', () {
    test('a mark left by a process that never came back blocks the model', () async {
      SharedPreferences.setMockInitialValues({'visual_model_in_flight_2': true});
      final prefs = await SharedPreferences.getInstance();
      final health = NativeModelHealth(prefs);

      // The decision has to be available synchronously, before reconcile runs:
      // waiting would mean loading the model and dying again.
      expect(health.pending, isTrue);
      expect(health.givenUp, isTrue);

      expect(await health.reconcile(), 1);
      expect(health.pending, isFalse, reason: 'the mark is spent');
      expect(health.givenUp, isTrue, reason: 'now recorded as a death');
    });

    test('the verdict never blinks while it is being written down', () async {
      // reconcile() spends the mark and raises the count. Done in the wrong
      // order there is a moment where the mark is gone and the count has not
      // risen, and a synchronous reader — which is what decides whether to
      // load the model at launch — sees a healthy device and loads it again.
      SharedPreferences.setMockInitialValues({'visual_model_in_flight_2': true});
      final health = NativeModelHealth(await SharedPreferences.getInstance());

      final running = health.reconcile();
      expect(health.givenUp, isTrue, reason: 'still given up part-way through');
      await running;
      expect(health.givenUp, isTrue);
    });

    test('a run that comes back leaves nothing behind', () async {
      SharedPreferences.setMockInitialValues({});
      final health = NativeModelHealth(await SharedPreferences.getInstance());

      expect(await health.guard(() async => 'done'), 'done');
      expect(health.pending, isFalse);
      expect(health.givenUp, isFalse);
    });

    test('the mark is on disk while the native call is in flight', () async {
      SharedPreferences.setMockInitialValues({});
      final health = NativeModelHealth(await SharedPreferences.getInstance());

      await health.guard(() async {
        // This is what a crash here would leave behind.
        expect(health.pending, isTrue);
      });
      expect(health.pending, isFalse);
    });

    test('a failure that still returns is not a death', () async {
      SharedPreferences.setMockInitialValues({});
      final health = NativeModelHealth(await SharedPreferences.getInstance());

      await expectLater(health.guard(() async => throw StateError('refused')), throwsStateError);
      expect(health.pending, isFalse, reason: 'the process came back, so Dart handled it');
      expect(health.givenUp, isFalse);
    });

    test('asking again forgives', () async {
      SharedPreferences.setMockInitialValues({'visual_model_deaths_2': 3});
      final health = NativeModelHealth(await SharedPreferences.getInstance());
      expect(health.givenUp, isTrue);

      await health.forgive();
      expect(health.deaths, 0);
      expect(health.givenUp, isFalse);
    });
  });

  // ── Choosing for someone ────────────────────────────────────────

  group('certain match', () {
    VisualMatch match(String id, double score) => VisualMatch(item: _item(id), score: score);

    test('a photo of the product itself picks it', () {
      expect(certainMatch([match('a', 0.99), match('b', 0.40)])?.id, 'a');
    });

    test('a good match that is not certain is still offered, not chosen', () {
      expect(certainMatch([match('a', 0.93), match('b', 0.20)]), isNull);
    });

    test('two products this close are not settled by a coin toss', () {
      // Exactly the shape a shelf of similar handsets produces.
      expect(certainMatch([match('a', 0.97), match('b', 0.96)]), isNull);
    });

    test('a single certain match needs no runner-up to beat', () {
      expect(certainMatch([match('a', 0.98)])?.id, 'a');
    });

    test('nothing at all picks nothing', () {
      expect(certainMatch(const []), isNull);
    });
  });

  group('search', () {
    Future<ProviderContainer> searchable(List<Item> items, {_FakeImageLoader? loader, HttpClientAdapter? api}) async {
      final ref = await container(
        host: _ModelHost(),
        runtime: _FakeRuntime(),
        loader: loader ?? _FakeImageLoader(),
        items: items,
        api: api,
      );
      await ref.read(visualModelProvider.notifier).download();
      await ref.read(visualIndexProvider.notifier).start();
      return ref;
    }

    test('finds a product the server has indexed but this device has not', () async {
      // 'b' has no photo, so nothing about it can be indexed on this device.
      // The server has a vector for it anyway (someone added it from the web),
      // and that is the gap a local-only search can never close.
      final server = _SearchApi({'b': 0.91});
      final ref = await searchable(
        [_item('a', image: 'https://ik.imagekit.io/shop/a.jpg'), _item('b')],
        api: server,
      );
      addTearDown(ref.dispose);
      expect(ref.read(visualIndexProvider).indexed, 1);

      final matches = await ref.read(visualSearchProvider).search(await productPng(_indexUrl('a.jpg')));

      expect(server.requests.single, 'POST /items/visual-search');
      expect(matches.map((m) => m.item.id), contains('b'));
      expect(matches.firstWhere((m) => m.item.id == 'b').score, closeTo(0.91, 1e-6));
    });

    test('keeps the better of the two scores for the same product', () async {
      // The local index holds the exact photo (1.0). The server reports the
      // same product far less confidently; the stronger evidence must win.
      final server = _SearchApi({'a': 0.62});
      final ref = await searchable([_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')], api: server);
      addTearDown(ref.dispose);

      final matches = await ref.read(visualSearchProvider).search(await productPng(_indexUrl('a.jpg')));

      expect(matches.single.item.id, 'a');
      expect(matches.single.score, closeTo(1.0, 1e-4));
    });

    test('a server that cannot answer leaves the local index in charge', () async {
      // Offline, or a 500: photo search must still work against what is here.
      final ref = await searchable([_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')], api: _FailingApi());
      addTearDown(ref.dispose);

      final matches = await ref.read(visualSearchProvider).search(await productPng(_indexUrl('a.jpg')));
      expect(matches.single.item.id, 'a');
    });

    test('ranks the photographed product first', () async {
      final loader = _FakeImageLoader();
      final ref = await searchable([
        _item('a', image: 'https://ik.imagekit.io/shop/a.jpg'),
        _item('b', image: 'https://ik.imagekit.io/shop/b.jpg'),
        _item('c', image: 'https://ik.imagekit.io/shop/c.jpg'),
      ], loader: loader);
      addTearDown(ref.dispose);
      expect(ref.read(visualIndexProvider).indexed, 3);

      // The same photo that was indexed for b.
      final matches = await ref.read(visualSearchProvider).search(await productPng(_indexUrl('b.jpg')));

      expect(matches, isNotEmpty);
      expect(matches.first.item.id, 'b');
      expect(matches.first.score, closeTo(1.0, 1e-4));
      for (var i = 1; i < matches.length; i++) {
        expect(matches[i - 1].score, greaterThanOrEqualTo(matches[i].score));
      }
    });

    test('a model makes it ready, and the local index answers on its own', () async {
      final ref = await searchable([_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')]);
      addTearDown(ref.dispose);
      expect(ref.read(visualSearchProvider).ready, isTrue);

      final matches = await ref.read(visualSearchProvider).search(await productPng(_indexUrl('a.jpg')));
      expect(matches.single.item.id, 'a');
    });

    test('nothing close enough comes back empty rather than with a bad guess', () async {
      final ref = await searchable([_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')]);
      addTearDown(ref.dispose);

      final photo = await productPng(_indexUrl('a.jpg'));
      final query = await ref.read(onnxEmbedderProvider)!.embedEncodedImage(photo);
      // Leave the index holding one vector perpendicular to the query: it
      // scores 0, well under the threshold.
      final store = (await ref.read(visualIndexProvider.notifier).store())!;
      await store.clear();
      await store.putAll([('a', 'https://img/a.jpg', _orthogonalTo(query))]);

      expect(await ref.read(visualSearchProvider).search(photo), isEmpty);
    });

    group('the looks the server sends', () {
      final north = _unit([1, 0, 0, 0, 0, 0, 0, 0]);
      final east = _unit([0, 1, 0, 0, 0, 0, 0, 0]);

      Future<List<String>> ranked(ProviderContainer ref, Float32List query) async =>
          [for (final match in await ref.read(visualSearchProvider).rankOnDevice(query)) if (match.score > 0.5) match.item.id];

      test('find a product with no photo, and spare this phone reading the photos they cover', () async {
        final loader = _FakeImageLoader();
        final server = _LooksApi([('taught', [north], true), ('read', [east], true), ('partly', [east], false)]);
        final ref = await searchable([
          _item('taught'),
          _item('read', image: 'https://ik.imagekit.io/shop/read.jpg'),
          _item('partly', image: 'https://ik.imagekit.io/shop/partly.jpg'),
          _item('unread', image: 'https://ik.imagekit.io/shop/unread.jpg'),
        ], loader: loader, api: server);
        addTearDown(ref.dispose);

        expect(loader.requested, [_indexUrl('partly.jpg'), _indexUrl('unread.jpg')]);
        // Both kinds count as ready: two read here, three sent.
        expect(ref.read(visualIndexProvider).indexed, 5);
        expect(ref.read(lookIndexProvider).products, 3);
        expect(await ranked(ref, north), contains('taught'));
        expect(await ranked(ref, east), containsAll(['read', 'partly']));
      });

      test('are asked for once, then only what changed, and outlive a restart', () async {
        final server = _LooksApi([('a', [north], true), ('b', [east], true)]);
        final ref = await searchable([_item('a'), _item('b')], api: server);
        addTearDown(ref.dispose);
        expect(server.since, [null]);

        // `a` was taught anew, `b` was told to be forgotten.
        server
          ..items = [('a', [east], true)]
          ..cleared = ['b'];
        await ref.read(lookIndexProvider.notifier).pull();
        expect(server.since, [null, 'time-1']);
        expect(await ranked(ref, north), isEmpty);
        expect(await ranked(ref, east), ['a']);

        // Another run of the app, with no connection: what was sent is here.
        final later = await container(host: _ModelHost(), runtime: _FakeRuntime(), loader: _FakeImageLoader(), items: [_item('a'), _item('b')], api: _FailingApi());
        addTearDown(later.dispose);
        await later.read(lookIndexProvider.notifier).pull();
        expect(await ranked(later, east), ['a']);
        // And it goes on from where it was.
        expect((await later.read(lookIndexProvider.notifier).store())!.cursor, 'time-2');
      });

      test('of another model are left alone', () async {
        final server = _LooksApi([('a', [north], true)], modelId: 'Xenova/dinov2-base');
        final ref = await searchable([_item('a')], api: server);
        addTearDown(ref.dispose);
        expect(ref.read(lookIndexProvider).products, 0);
        expect(await ranked(ref, north), isEmpty);
      });

      test('never offer a service, or a product no longer sold', () async {
        final server = _LooksApi([('repair', [north], true), ('old', [north], true), ('a', [north], true), ('gone', [north], true)]);
        final ref = await searchable([_item('repair', type: 'service'), _item('old', status: 'inactive'), _item('a')], api: server);
        addTearDown(ref.dispose);
        expect(await ranked(ref, north), ['a']);
      });

      test('an older server has none, and the phone reads the photos itself', () async {
        final loader = _FakeImageLoader();
        final ref = await searchable([_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')], loader: loader, api: _SearchApi({}));
        addTearDown(ref.dispose);
        expect(ref.read(lookIndexProvider).served, isFalse);
        expect(loader.requested, hasLength(1));
        expect(ref.read(visualIndexProvider).indexed, 1);
      });
    });

    test('a product deleted after indexing is never offered', () async {
      final ref = await searchable([_item('a', image: 'https://ik.imagekit.io/shop/a.jpg')]);
      addTearDown(ref.dispose);

      // The catalog loses it, but its vector is still in the index file.
      (ref.read(catalogProvider.notifier) as _StubCatalog).replace([]);
      expect(await ref.read(visualSearchProvider).search(await productPng(_indexUrl('a.jpg'))), isEmpty);
    });

    test('searching with no model installed fails loudly', () async {
      final ref = await container(host: _ModelHost(), runtime: _FakeRuntime(), items: [_item('a')]);
      addTearDown(ref.dispose);
      expect(ref.read(visualSearchProvider).ready, isFalse);
      await expectLater(
        ref.read(visualSearchProvider).search(Uint8List(8)),
        throwsA(isA<EmbedException>().having((e) => e.reason, 'reason', EmbedFailure.session)),
      );
    });

    test('two searches at once both answer', () async {
      final ref = await searchable([
        _item('a', image: 'https://ik.imagekit.io/shop/a.jpg'),
        _item('b', image: 'https://ik.imagekit.io/shop/b.jpg'),
      ]);
      addTearDown(ref.dispose);

      final results = await Future.wait([
        ref.read(visualSearchProvider).search(await productPng(_indexUrl('a.jpg'))),
        ref.read(visualSearchProvider).search(await productPng(_indexUrl('b.jpg'))),
      ]);
      expect(results[0].first.item.id, 'a');
      expect(results[1].first.item.id, 'b');
    });

    test('at most ten candidates come back', () async {
      final items = [for (var i = 0; i < 14; i++) _item('i$i', image: 'https://ik.imagekit.io/shop/$i.jpg')];
      final ref = await searchable(items);
      addTearDown(ref.dispose);

      final photo = await productPng(_indexUrl('0.jpg'));
      final query = await ref.read(onnxEmbedderProvider)!.embedEncodedImage(photo);
      // Every product a perfect match, so the limit is the only thing cutting
      // the list.
      final store = (await ref.read(visualIndexProvider.notifier).store())!;
      await store.clear();
      await store.putAll([for (final item in items) (item.id, 'https://same/${item.id}.jpg', query)]);

      final matches = await ref.read(visualSearchProvider).search(photo);
      expect(matches.length, VisualSearchService.defaultLimit);
      expect(matches.length, lessThan(items.length));
    });
  });
}
