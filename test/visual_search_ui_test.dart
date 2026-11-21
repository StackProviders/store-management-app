import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/utils/bytes.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/visual_search/embedding_index.dart';
import 'package:store_management_app/core/visual_search/model_integrity.dart';
import 'package:store_management_app/core/visual_search/model_manager.dart';
import 'package:store_management_app/core/visual_search/model_manifest.dart';
import 'package:store_management_app/core/visual_search/onnx_embedder.dart';
import 'package:store_management_app/core/visual_search/visual_search.dart';
import 'package:store_management_app/features/visual_search/visual_search_sheet.dart';
import 'package:store_management_app/l10n/l10n.dart';

/// Every state the visual-search sheet can be in (docs/VISUAL_SEARCH.md §9),
/// in both languages and at large text sizes.

const _device = DeviceProfile(name: 'Test', platform: 'android', osVersion: '15', appVersion: '2.4.1+17');
const _manifestUrl = 'https://models.test/visual/manifest.json';
const _config = VisualModelConfig(manifestUrl: _manifestUrl, allowedHosts: {'models.test'});

final _modelBytes = Uint8List.fromList(List.generate(20_000, (i) => (i * 7) % 251));
final _modelSha = sha256.convert(_modelBytes).toString();

Map<String, dynamic> _manifestJson({String version = '1.0.0'}) => {
      'modelId': 'dinov2-small',
      'version': version,
      'downloadUrl': 'https://models.test/visual/model.onnx',
      'sha256': _modelSha,
      'sizeBytes': _modelBytes.length,
      'embeddingDimension': 8,
      'inputWidth': 8,
      'inputHeight': 8,
      'preprocessingVersion': '1',
      'minScore': 0.5,
    };

ModelManifest get _manifest => ModelManifest.parse(
      _manifestJson(),
      allowedHosts: const {'models.test'},
      appVersion: '2.4.1+17',
      platform: 'android',
    );

ModelInstallation _installed([String path = '/tmp/model.onnx']) =>
    ModelInstallation(manifest: _manifest, path: path, installedAt: DateTime.now());

class _Host implements HttpClientAdapter {
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options.uri.toString());
    if (options.uri.toString() == _manifestUrl) {
      return ResponseBody.fromString(jsonEncode(_manifestJson()), 200, headers: {
        Headers.contentTypeHeader: ['application/json'],
      });
    }
    return ResponseBody.fromBytes(_modelBytes, 200);
  }

  @override
  void close({bool force = false}) {}
}

/// A model controller frozen in one phase, so every screen state can be
/// rendered without driving a download.
class _FixedModel extends VisualModelController {
  _FixedModel(this._fixed);

  final VisualModelState _fixed;

  @override
  VisualModelState build() => _fixed;

  // Frozen: the panel asks for both on open, and a render test has no host.
  @override
  Future<void> check({bool force = false}) async {}

  @override
  Future<void> download() async {}
}

class _FixedIndex extends VisualIndexController {
  _FixedIndex(this._fixed);

  final VisualIndexState _fixed;

  @override
  VisualIndexState build() => _fixed;

  @override
  Future<void> start() async {}
}

class _StubCatalog extends CatalogController {
  @override
  CatalogState build() => const CatalogState(loaded: true);
}

/// The catalog here is empty, so nothing is ever loaded; this only keeps
/// `flutter_cache_manager` (and with it the path_provider plugin, which a
/// widget test has no implementation for) out of the way.
class _NoImages implements ProductImageLoader {
  @override
  Future<Uint8List> load(String url) async => throw UnimplementedError();
}

/// A runtime that is never reached: no catalog photo means no embedding.
class _NoRuntime implements EmbedderRuntime {
  @override
  Future<EmbedderSession> createSession(String path, {required String provider}) =>
      throw UnimplementedError();
}

Item _item(String id, {Money price = 1250, Qty stock = 4, String? code}) => Item(
      id: id,
      name: 'Item $id',
      itemCode: code ?? 'SKU-$id',
      salePrice: price,
      currentStock: stock,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('visual_search_ui_test');
    ModelStorage.supportDirOverride = () async => dir;
    VisualIndexController.supportDirOverride = () async => dir;
    VisualModelController.retryDelay = (_) => Duration.zero;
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

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    VisualModelState? model,
    VisualIndexState? index,
    _Host? host,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (host != null) VisualModelController.dioFactory = () => Dio()..httpClientAdapter = host;
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        deviceProfileProvider.overrideWithValue(_device),
        visualModelConfigProvider.overrideWithValue(_config),
        activeStoreIdProvider.overrideWithValue('store1'),
        catalogProvider.overrideWith(_StubCatalog.new),
        // The store context needs the network; these screens only read it for
        // the purchase-price gate.
        storeProvider.overrideWithValue(null),
        productImageLoaderProvider.overrideWithValue(_NoImages()),
        embedderRuntimeProvider.overrideWithValue(_NoRuntime()),
        if (model != null) visualModelProvider.overrideWith(() => _FixedModel(model)),
        if (index != null) visualIndexProvider.overrideWith(() => _FixedIndex(index)),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        home: Builder(builder: (context) {
          setCurrentL10n(context.l10n);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: Scaffold(
              body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(Insets.lg), child: child)),
            ),
          );
        }),
      ),
    ));
    // flutter_animate entrance delays: advance past them so what is on screen
    // is what the user would see.
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('model panel', () {
    testWidgets('offers the download, with its size, and nothing else', (tester) async {
      await pump(
        tester,
        const VisualModelPanel(),
        model: VisualModelState(phase: VisualModelPhase.notInstalled, available: _manifest),
        index: const VisualIndexState(),
      );

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.aiVisualSearch), findsOneWidget);
      expect(find.text(l10n.aiVisualSearchBlurb), findsOneWidget);
      expect(find.text(l10n.aiStatusNotInstalled), findsOneWidget);
      expect(find.text(l10n.aiModelDownloadSize(formatBytes(_modelBytes.length))), findsOneWidget);
      expect(find.text(l10n.aiModelNeedsInternet), findsOneWidget);
      expect(find.widgetWithText(FilledButton, l10n.aiDownloadModel), findsOneWidget);
      // No progress bar before a download starts.
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows percentage, bytes and a cancel while downloading', (tester) async {
      await pump(
        tester,
        const VisualModelPanel(),
        model: VisualModelState(
          phase: VisualModelPhase.downloading,
          available: _manifest,
          received: _modelBytes.length ~/ 4,
        ),
        index: const VisualIndexState(),
      );

      final l10n = lookupAppLocalizations(const Locale('en'));
      // The phase is named once, in the header, and not repeated by the bar.
      expect(find.text(l10n.aiStatusDownloading), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(
        find.text(l10n.aiDownloadProgress(formatBytes(_modelBytes.length ~/ 4), formatBytes(_modelBytes.length))),
        findsOneWidget,
      );
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, l10n.cancel), findsOneWidget);
    });

    testWidgets('verifying and installing say so without a cancel', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      for (final (phase, label) in [
        (VisualModelPhase.verifying, l10n.aiStatusVerifying),
        (VisualModelPhase.installing, l10n.aiStatusInstalling),
      ]) {
        await pump(
          tester,
          const VisualModelPanel(),
          model: VisualModelState(phase: phase, available: _manifest, received: _modelBytes.length),
          index: const VisualIndexState(),
        );
        expect(find.text(label), findsOneWidget, reason: phase.name);
        expect(find.widgetWithText(OutlinedButton, l10n.cancel), findsNothing, reason: phase.name);
      }
    });

    testWidgets('a failure explains itself and offers the server search', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final failures = {
        ModelFailure.network: l10n.aiFailedNetwork,
        ModelFailure.storage: l10n.aiFailedStorage,
        ModelFailure.corrupted: l10n.aiFailedCorrupted,
        ModelFailure.manifest: l10n.aiFailedManifest,
        ModelFailure.runtime: l10n.aiFailedRuntime,
        ModelFailure.server: l10n.aiFailedServer,
      };
      for (final entry in failures.entries) {
        await pump(
          tester,
          VisualModelPanel(onSearchOnServer: () async {}),
          model: VisualModelState(phase: VisualModelPhase.failed, available: _manifest, failure: entry.key),
          index: const VisualIndexState(),
        );
        expect(find.text(entry.value), findsOneWidget, reason: entry.key.name);
        expect(find.text(l10n.aiStatusFailed), findsOneWidget, reason: entry.key.name);
        // Photo search still works, just not on the device.
        expect(find.widgetWithText(OutlinedButton, l10n.aiSearchOnline), findsOneWidget, reason: entry.key.name);
        expect(find.widgetWithText(FilledButton, l10n.aiDownloadModel), findsOneWidget, reason: entry.key.name);
      }
    });

    testWidgets('an available update is offered, never taken on its own', (tester) async {
      await pump(
        tester,
        const VisualModelPanel(),
        model: VisualModelState(
          phase: VisualModelPhase.updateAvailable,
          installed: _installed(),
          available: _manifest,
        ),
        index: const VisualIndexState(),
      );

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.aiStatusUpdateAvailable), findsOneWidget);
      expect(find.widgetWithText(FilledButton, l10n.aiUpdateModel), findsOneWidget);
      expect(find.text(l10n.aiModelVersion('1.0.0', formatBytes(_modelBytes.length))), findsOneWidget);
    });

    testWidgets('the management view offers rebuild and remove', (tester) async {
      await pump(
        tester,
        const VisualModelPanel(showManagement: true),
        model: VisualModelState(phase: VisualModelPhase.ready, installed: _installed(), available: _manifest),
        index: const VisualIndexState(phase: IndexPhase.ready, indexed: 42),
      );

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.aiStatusReady), findsOneWidget);
      expect(find.textContaining(l10n.aiIndexedPhotos(42)), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, l10n.aiRebuildIndex), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, l10n.aiRemoveModel), findsOneWidget);
    });

    testWidgets('a build with no model configured says so instead of offering one', (tester) async {
      await pump(
        tester,
        const VisualModelPanel(),
        model: const VisualModelState(phase: VisualModelPhase.unavailable),
        index: const VisualIndexState(),
      );
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.widgetWithText(FilledButton, l10n.aiDownloadModel), findsNothing);
      expect(find.text(l10n.aiFailedManifest), findsOneWidget);
    });

    testWidgets('renders in Bangla', (tester) async {
      await pump(
        tester,
        const VisualModelPanel(),
        model: VisualModelState(phase: VisualModelPhase.notInstalled, available: _manifest),
        index: const VisualIndexState(),
        locale: const Locale('bn'),
      );
      final bn = lookupAppLocalizations(const Locale('bn'));
      expect(find.text(bn.aiVisualSearch), findsOneWidget);
      expect(find.text(bn.aiDownloadModel), findsOneWidget);
    });

    testWidgets('lays out at 2x text without overflowing', (tester) async {
      await pump(
        tester,
        const VisualModelPanel(showManagement: true),
        model: VisualModelState(
          phase: VisualModelPhase.downloading,
          available: _manifest,
          received: _modelBytes.length ~/ 3,
        ),
        index: const VisualIndexState(phase: IndexPhase.indexing, indexed: 12, done: 12, total: 40),
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('search panel', () {
    testWidgets('with no model installed it shows the setup panel', (tester) async {
      final host = _Host();
      await pump(
        tester,
        const VisualSearchPanel(),
        index: const VisualIndexState(),
        host: host,
      );
      await tester.pump(const Duration(milliseconds: 400));

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.widgetWithText(FilledButton, l10n.aiDownloadModel), findsOneWidget);
      expect(find.text(l10n.takePhoto), findsNothing, reason: 'no camera until there is a model');
    });

    testWidgets('a ready model with an empty index still searches, and offers to index for offline', (tester) async {
      await pump(
        tester,
        const VisualSearchPanel(),
        model: VisualModelState(phase: VisualModelPhase.ready, installed: _installed(), available: _manifest),
        index: const VisualIndexState(),
      );

      final l10n = lookupAppLocalizations(const Locale('en'));
      // An empty local index is not a dead end: the vector this device
      // computes is ranked by the server, so taking a photo is offered
      // straight after the model installs, with nothing to wait for.
      expect(find.text(l10n.takePhoto), findsOneWidget);
      // Indexing is what adds offline cover, so it is offered, not demanded.
      expect(find.text(l10n.aiIndexForOffline), findsOneWidget);
      expect(find.widgetWithText(TextButton, l10n.aiIndexNow), findsOneWidget);
    });

    testWidgets('indexing shows progress and says the app stays usable', (tester) async {
      await pump(
        tester,
        const VisualSearchPanel(),
        model: VisualModelState(phase: VisualModelPhase.ready, installed: _installed(), available: _manifest),
        index: const VisualIndexState(phase: IndexPhase.indexing, indexed: 7, done: 7, total: 30, failed: 1),
      );

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.aiStatusIndexing), findsOneWidget);
      expect(find.textContaining(l10n.aiIndexProgress(7, 30)), findsOneWidget);
      expect(find.textContaining(l10n.aiIndexFailedPhotos(1)), findsOneWidget);
      expect(find.text(l10n.aiKeepUsing), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      // Searching is already possible against what is indexed.
      expect(find.widgetWithText(FilledButton, l10n.takePhoto), findsOneWidget);
    });

    testWidgets('a ready index offers the camera and the gallery', (tester) async {
      await pump(
        tester,
        const VisualSearchPanel(),
        model: VisualModelState(phase: VisualModelPhase.ready, installed: _installed(), available: _manifest),
        index: const VisualIndexState(phase: IndexPhase.ready, indexed: 12),
      );

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.widgetWithText(FilledButton, l10n.takePhoto), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, l10n.chooseFromGallery), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });

  group('matches', () {
    testWidgets('shows the score, code, stock and price, and returns the pick', (tester) async {
      Item? picked;
      await pump(
        tester,
        VisualMatchList(
          matches: [
            VisualMatch(item: _item('a', price: 1250, stock: 4, code: 'RTR-900'), score: 0.93),
            VisualMatch(item: _item('b', price: 480, stock: 0), score: 0.61),
          ],
          onPicked: (item) => picked = item,
        ),
        model: VisualModelState(phase: VisualModelPhase.ready, installed: _installed(), available: _manifest),
        index: const VisualIndexState(phase: IndexPhase.ready, indexed: 2),
      );

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text('Item a'), findsOneWidget);
      expect(find.textContaining(l10n.percentMatch(93)), findsOneWidget);
      expect(find.textContaining('RTR-900'), findsOneWidget);
      expect(find.textContaining(l10n.stockQuantity('4')), findsOneWidget);
      expect(find.text('৳1,250'), findsOneWidget);
      // Out of stock is called out rather than hidden.
      expect(find.text(l10n.outOfStock), findsOneWidget);

      await tester.tap(find.text('Item a'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(picked?.id, 'a');
    });

    testWidgets('nothing uncertain is added to a cart on its own', (tester) async {
      var picks = 0;
      await pump(
        tester,
        VisualMatchList(
          matches: [VisualMatch(item: _item('a'), score: 0.99)],
          onPicked: (_) => picks++,
        ),
        model: VisualModelState(phase: VisualModelPhase.ready, installed: _installed(), available: _manifest),
        index: const VisualIndexState(phase: IndexPhase.ready, indexed: 1),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(picks, 0, reason: 'the list only ever offers; choosing happens in certainMatch(), upstream of this widget');
    });
  });

  group('wiring', () {
    // What the button *does* — download, verify, install, resume, roll back —
    // is covered end to end in test/visual_search_test.dart, against the real
    // filesystem. A widget test cannot run that here: the download starts
    // under flutter_test's fake clock but finishes with real file I/O, and the
    // two cannot be advanced together. So this checks the wiring only.
    testWidgets('the download button is enabled and nothing has downloaded yet', (tester) async {
      final host = _Host();
      await pump(tester, const VisualSearchPanel(), host: host);
      await tester.pump(const Duration(milliseconds: 400));

      final l10n = lookupAppLocalizations(const Locale('en'));
      final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, l10n.aiDownloadModel));
      expect(button.onPressed, isNotNull);

      // Opening the sheet reads the manifest and nothing else: the artifact is
      // only fetched once someone taps. (That no model directory appears
      // either is asserted in test/visual_search_test.dart, where real file
      // I/O can be awaited.)
      expect(host.requests, [_manifestUrl]);
    });

    testWidgets('a ready model shows no download button at all', (tester) async {
      await pump(
        tester,
        const VisualSearchPanel(),
        model: VisualModelState(phase: VisualModelPhase.ready, installed: _installed(), available: _manifest),
        index: const VisualIndexState(phase: IndexPhase.ready, indexed: 3),
      );
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.widgetWithText(FilledButton, l10n.aiDownloadModel), findsNothing);
      expect(find.widgetWithText(FilledButton, l10n.takePhoto), findsOneWidget);
    });
  });
}
