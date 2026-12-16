import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/visual_search/camera_frame.dart';
import 'package:store_management_app/core/visual_search/embedding_index.dart';
import 'package:store_management_app/core/visual_search/live_camera.dart';
import 'package:store_management_app/core/visual_search/live_recognizer.dart';
import 'package:store_management_app/core/visual_search/model_manager.dart';
import 'package:store_management_app/core/visual_search/model_manifest.dart';
import 'package:store_management_app/core/visual_search/onnx_embedder.dart';
import 'package:store_management_app/core/visual_search/visual_search.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/core/widgets/scan_feedback.dart';
import 'package:store_management_app/features/visual_search/live_panel.dart';
import 'package:store_management_app/features/visual_search/live_search_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

/// The live photo search, worked from its camera to the bill
/// (docs/VISUAL_SEARCH.md §11). The camera, the AI model and the server are
/// stand-ins; reading the frames, deciding and the screen are the real thing.

const _device = DeviceProfile(name: 'Test', platform: 'android', osVersion: '15', appVersion: '3.5.1+50');

final _installed = ModelInstallation(
  manifest: ModelManifest.parse(
    {
      'modelId': 'dinov2-small',
      'version': '1.0.0',
      'downloadUrl': 'https://models.test/visual/model.onnx',
      'sha256': 'a' * 64,
      'sizeBytes': 20000,
      'embeddingDimension': 8,
      'inputWidth': 8,
      'inputHeight': 8,
      'preprocessingVersion': '1',
      'minScore': 0.5,
    },
    allowedHosts: const {'models.test'},
    appVersion: '3.5.1+50',
    platform: 'android',
  ),
  path: '/tmp/model.onnx',
  installedAt: DateTime(2026, 12, 16),
);

class _Installed extends VisualModelController {
  @override
  VisualModelState build() => VisualModelState(phase: VisualModelPhase.ready, installed: _installed, available: _installed.manifest);
  @override
  Future<void> check({bool force = false}) async {}
}

Float32List _axis(int i) => Float32List(8)..[i] = 1;

/// The model: sees whatever [sees] says is in front of the camera.
class _Model implements EmbedderRuntime, EmbedderSession {
  Float32List sees = _axis(0);
  @override
  Future<EmbedderSession> createSession(String path, {required String provider}) async => this;
  @override
  Future<List<num>> run({required String inputName, required String outputName, required Float32List tensor, required List<int> shape}) async => sees;
  @override
  Future<void> close() async {}
}

class _Camera implements LiveCamera {
  _Camera(this.refuses);
  final LiveCameraException? refuses;
  void Function(CameraFrame frame, int rotation)? onFrame;
  bool torch = false;
  Rect? kept;
  bool closed = false;

  @override
  Future<void> start(void Function(CameraFrame frame, int rotation) onFrame) async {
    if (refuses case final error?) throw error;
    this.onFrame = onFrame;
  }

  @override
  Widget preview() => const ColoredBox(color: Colors.blueGrey);
  @override
  Size get upright => const Size(72, 128);
  @override
  Future<void> setTorch(bool on) async => torch = on;
  @override
  Future<void> keepOn(Rect area, Size view) async => kept = area;
  @override
  Future<void> focusOn(Offset point, Size view) async {}
  @override
  Future<void> dispose() async {
    closed = true;
    onFrame = null;
  }

  static int _n = 0;

  /// One frame of something sharp, never twice the same.
  void shoot() {
    _n++;
    final bytes = Uint8List(72 * 128 * 4);
    for (var i = 0; i < bytes.length; i += 4) {
      final on = ((i ~/ 4 % 72) ~/ 6 + (i ~/ 288) ~/ 6 + _n).isEven;
      bytes.fillRange(i, i + 3, on ? 230 : 40);
    }
    onFrame?.call(CameraFrame(width: 72, height: 128, planes: [bytes], rowStrides: const [288], pixelStrides: const [4], bgra: true), 0);
  }
}

class _Api implements HttpClientAdapter {
  _Api(this.looks);
  final Map<String, Float32List> looks;
  final taught = <String, int>{};
  int _clock = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    ResponseBody json(int status, Object body) =>
        ResponseBody.fromString(jsonEncode(body), status, headers: {Headers.contentTypeHeader: ['application/json']});
    if (options.path == '/items/looks') {
      return json(200, {
        'data': {
          'serverTime': 'time-${++_clock}',
          'modelId': 'Xenova/dinov2-small',
          'items': [
            for (final MapEntry(:key, :value) in looks.entries)
              {'id': key, 'v': [base64Encode(Uint8List.sublistView(value))], 'complete': true},
          ],
          'cleared': <String>[],
        },
      });
    }
    if (RegExp(r'^/items/(\w+)/looks$').firstMatch(options.path) case final match?) {
      final views = (options.data as Map)['embeddings'] as List;
      taught[match[1]!] = views.length;
      looks[match[1]!] = Float32List.fromList([for (final x in views.first as List) (x as num).toDouble()]);
      return json(201, {'data': {'taughtLooks': views.length}});
    }
    return json(404, {'error': {'code': 'NOT_FOUND', 'message': 'no'}});
  }

  @override
  void close({bool force = false}) {}
}

Item _item(String id, String name, {String? code, bool serials = false}) =>
    Item(id: id, name: name, itemCode: code, salePrice: 1250, currentStock: 4, stockManagement: true, serialNoTracking: serials);

class _Catalog extends CatalogController {
  @override
  CatalogState build() => CatalogState(
        items: [_item('fan', 'Ceiling Fan', code: 'FAN1'), _item('small', 'Soap 75g'), _item('large', 'Soap 150g'), _item('phone', 'Phone', serials: true)],
        loaded: true,
      );
  @override
  Future<void> sync({bool full = false}) async {}
}

class _NoPhotos implements ProductImageLoader {
  @override
  Future<Uint8List> load(String url) async => throw const SocketException('offline');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late List<_Camera> cameras;
  late _Model model;
  late _Api api;
  late List<String> codes;
  late List<String> added;
  Item? returned;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('live_search_test');
    VisualIndexController.supportDirOverride = () async => dir;
    SharedPreferences.setMockInitialValues({'scan_sound': false});
    cameras = [];
    model = _Model();
    api = _Api({'fan': _axis(0), 'small': _axis(2), 'large': _axis(2)});
    codes = [];
    added = [];
    returned = null;
  });

  tearDown(() async {
    VisualIndexController.supportDirOverride = null;
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  final l10n = lookupAppLocalizations(const Locale('en'));

  /// Time for a page or a sheet to come or go. Not `pumpAndSettle`: the
  /// camera getting ready never settles.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, {Future<bool> Function(Item item)? add, bool till = false, bool manager = true, LiveCameraException? refuses}) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        deviceProfileProvider.overrideWithValue(_device),
        activeStoreIdProvider.overrideWithValue('store1'),
        storeProvider.overrideWithValue(StoreContext.fromJson({
          'id': 'store1',
          'name': 'Shop',
          'role': manager ? 'manager' : 'seller',
          'permissions': {
            'items': ['read', if (manager) 'update'],
          },
        })),
        catalogProvider.overrideWith(_Catalog.new),
        visualModelProvider.overrideWith(_Installed.new),
        // Tests run on a computer, which has no live camera.
        liveSearchProvider.overrideWithValue(true),
        embedderRuntimeProvider.overrideWithValue(model),
        productImageLoaderProvider.overrideWithValue(_NoPhotos()),
        apiClientProvider.overrideWithValue(ApiClient(tokens: TokenStore(), device: _device, adapter: api)),
        liveCameraProvider.overrideWithValue(() {
          cameras.add(_Camera(refuses));
          return cameras.last;
        }),
        frameCodeReaderProvider.overrideWithValue((_, _, _) async => codes),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        home: Builder(builder: (context) {
          setCurrentL10n(context.l10n);
          return Scaffold(
            body: TextButton(
              onPressed: () async => returned = await Navigator.of(context).push<Item>(MaterialPageRoute(
                builder: (_) => till
                    ? LiveSearchScreen(
                        onAdd: add ??
                            (item) async {
                              added.add(item.name);
                              return true;
                            },
                        onCode: (match) async {
                          added.add('code ${match.item.name}');
                          return const ScanOutcome.accepted();
                        },
                      )
                    : const LiveSearchScreen(),
              )),
              child: const Text('open'),
            ),
            floatingActionButton: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async => returned = await findItemByPhoto(context, ref),
                child: const Text('find'),
              ),
            ),
          );
        }),
      ),
    ));
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  /// Lets the isolates, the files and the pretend server get on with it.
  /// A step of real time and one of the test's own, in turn: a frame goes
  /// through several of each.
  Future<void> wait(WidgetTester tester, [int ms = 200]) async {
    for (var spent = 0; spent < ms; spent += 20) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Holds [look] in front of the camera for [frames] frames.
  Future<void> show(WidgetTester tester, Float32List look, {int frames = 4}) async {
    model.sees = look;
    for (var i = 0; i < frames; i++) {
      cameras.last.shoot();
      await wait(tester);
    }
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('says what it is, and one tap picks it', (tester) async {
    await open(tester);
    expect(find.text(l10n.liveStarting), findsOneWidget);
    await wait(tester, 400);
    await show(tester, _axis(0));

    expect(find.text('Ceiling Fan'), findsOneWidget);
    expect(find.textContaining('1,250'), findsOneWidget);
    expect(find.textContaining('4'), findsWidgets);
    expect(returned, isNull, reason: 'never by itself');

    await wait(tester, 400);
    await tester.tap(find.text(l10n.liveThisOne));
    await settle(tester);
    expect(returned?.name, 'Ceiling Fan');
    expect(cameras.single.closed, isTrue);
  });

  testWidgets('is what "Find by photo" opens on a phone with the AI model', (tester) async {
    await open(tester);
    Navigator.of(tester.element(find.byType(LiveSearchScreen))).pop();
    await settle(tester);
    await tester.tap(find.text('find'));
    await settle(tester);
    expect(find.byType(LiveSearchScreen), findsOneWidget);
    await wait(tester, 400);
    await show(tester, _axis(0));
    await wait(tester, 400);
    await tester.tap(find.text(l10n.liveThisOne));
    await settle(tester);
    expect(returned?.name, 'Ceiling Fan');
  });

  testWidgets('at the till the camera stays open, one product after another', (tester) async {
    await open(tester, till: true);
    await wait(tester, 400);
    await show(tester, _axis(0));
    await wait(tester, 400);
    expect(added, isEmpty);
    await tester.tap(find.text(l10n.liveAddToBill));
    await tester.pump(const Duration(milliseconds: 300));
    expect(added, ['Ceiling Fan']);
    expect(find.text(l10n.liveAdded('Ceiling Fan')), findsOneWidget);
    expect(find.text(l10n.liveAddedCount(1)), findsOneWidget);

    // Two that look the same: both shown, and the person says which.
    await show(tester, _axis(2));
    expect(find.text(l10n.liveWhich), findsOneWidget);
    expect(find.text('Soap 75g'), findsOneWidget);
    await wait(tester, 400);
    await tester.tap(find.text('Soap 150g'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(added, ['Ceiling Fan', 'Soap 150g']);
    expect(find.text(l10n.liveAddedCount(2)), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.text(l10n.done));
    await settle(tester);
    expect(returned, isNull);
  });

  testWidgets('a product it never saw is picked by name once, and known from then on', (tester) async {
    await open(tester);
    await wait(tester, 400);
    await show(tester, _axis(5));
    expect(find.text(l10n.liveUnknown), findsOneWidget);
    expect(find.text(l10n.liveUnknownTeach), findsOneWidget);
    // Frames keep coming while the finger goes for the button.
    await show(tester, _axis(5), frames: 3);
    await tester.tap(find.text(l10n.livePickByName));
    await wait(tester);
    await settle(tester);
    // The picker has a barcode scanner of its own: the camera is let go.
    expect(cameras.single.closed, isTrue);

    await tester.tap(find.text('Phone'));
    await settle(tester);
    await wait(tester);
    expect(find.text(l10n.liveTeachBody('Phone')), findsOneWidget);
    await tester.tap(find.text(l10n.liveRemember));
    await tester.pump();
    await wait(tester, 1200);
    await settle(tester);
    // The same view four times over is one thing to remember.
    expect(api.taught, {'phone': 1});
    expect(returned?.name, 'Phone');

    await tester.pump(const Duration(seconds: 5));
    await open(tester);
    await wait(tester, 400);
    await show(tester, _axis(5));
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text(l10n.liveThisOne), findsOneWidget);
  });

  testWidgets('"not this" opens the same picker, and picking need not teach', (tester) async {
    await open(tester, till: true);
    await wait(tester, 400);
    await show(tester, _axis(0));
    await wait(tester, 400);
    await tester.tap(find.text(l10n.liveNotThis));
    await wait(tester);
    await settle(tester);
    await tester.tap(find.text('Soap 75g'));
    await settle(tester);
    await wait(tester);
    await tester.tap(find.text(l10n.liveJustPick));
    await settle(tester);
    await wait(tester);
    expect(api.taught, isEmpty);
    expect(added, ['Soap 75g']);
    // And the camera is back.
    expect(cameras, hasLength(2));
    expect(cameras.last.closed, isFalse);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a seller picks by name and is not asked to teach', (tester) async {
    await open(tester, manager: false);
    await wait(tester, 400);
    await show(tester, _axis(5));
    expect(find.text(l10n.liveUnknownPick), findsOneWidget);
    await wait(tester, 400);
    await tester.tap(find.text(l10n.livePickByName));
    await wait(tester);
    await settle(tester);
    await tester.tap(find.text('Phone'));
    await settle(tester);
    await wait(tester);
    expect(find.text(l10n.liveRemember), findsNothing);
    expect(returned?.name, 'Phone');
  });

  testWidgets("a barcode of the shop's is taken at once, the maker's own is left alone", (tester) async {
    await open(tester, till: true);
    await wait(tester, 400);
    codes = ['8901234567890', 'FAN1'];
    await show(tester, _axis(5), frames: 2);
    expect(added, ['code Ceiling Fan']);
    // Still in view: not taken twice, and shown for what it is, whatever it
    // looks like. Another of it is a tap away.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 750)));
    await show(tester, _axis(2), frames: 2);
    expect(added, ['code Ceiling Fan']);
    expect(find.text('Soap 75g'), findsNothing);
    expect(find.text('Ceiling Fan'), findsOneWidget);
    await wait(tester, 400);
    await tester.tap(find.text(l10n.liveAddToBill));
    await tester.pump(const Duration(milliseconds: 300));
    expect(added, ['code Ceiling Fan', 'Ceiling Fan']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a phone on its side is turned upright while it is open', (tester) async {
    final asked = <List<Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') asked.add(call.arguments as List<Object?>);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);
    expect(asked.last, ['DeviceOrientation.portraitUp']);
    await tester.tap(find.byType(CloseButtonIcon).evaluate().isEmpty ? find.byType(BackButton) : find.byType(CloseButton));
    await settle(tester);
    expect(asked.last, hasLength(4));
  });

  for (final (locale, width, scale) in const [('bn', 320.0, 1.6), ('en', 360.0, 2.0), ('bn', 800.0, 1.0)]) {
    testWidgets('every state fits, $width wide in $locale at ${scale}x', (tester) async {
      tester.view.physicalSize = Size(width, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      VisualMatch match(String id, double score) =>
          VisualMatch(item: _item(id, 'Samsung Galaxy A35 8/256 Awesome Navy official $id'), score: score);
      for (final (view, ready, problem, added) in [
        (const LiveLooking(), false, null, null),
        (const LiveLooking(LiveHint.dark), true, null, 0),
        (const LiveUnknown(), true, null, 3),
        (LiveFound(match('a', 0.95)), true, null, null),
        (LiveFound(match('a', 0.72)), true, null, 41),
        (LiveChoices([match('a', 0.7), match('b', 0.69), match('c', 0.68)]), true, null, 12),
        (const LiveLooking(), true, lookupAppLocalizations(Locale(locale)).cameraPermissionDenied, 1),
      ]) {
        await tester.pumpWidget(ProviderScope(
          overrides: [storeProvider.overrideWithValue(null)],
          child: MaterialApp(
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildTheme(Brightness.light),
            home: Builder(builder: (context) {
              setCurrentL10n(context.l10n);
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: Stack(children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LivePanel(
                        view: view,
                        ready: ready,
                        problem: problem,
                        knows: 45,
                        teaches: true,
                        added: added,
                        notice: added == 41 ? const ScanOutcome.accepted(message: 'Samsung Galaxy A35 8/256 Awesome Navy added') : null,
                        onPick: (_) {},
                        onByName: () {},
                        onPhoto: () {},
                        onDone: () {},
                      ),
                    ),
                  ]),
                ),
              );
            }),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: '$view');
        // And leaves the picture some of the screen, notice and all.
        expect(tester.getSize(find.byType(LivePanel)).height, lessThan(780 * 0.85), reason: '$view');
      }
    });
  }

  testWidgets('without the camera it says why, and there are other ways', (tester) async {
    await open(tester, refuses: const LiveCameraException(denied: true));
    expect(find.text(l10n.cameraPermissionDenied), findsOneWidget);
    expect(find.text(l10n.livePickByName), findsOneWidget);
    expect(find.text(l10n.chooseFromGallery), findsOneWidget);
  });

  testWidgets('the camera comes back when the app was left while a product was being added', (tester) async {
    final adding = Completer<bool>();
    await open(tester, till: true, add: (_) => adding.future);
    await wait(tester, 400);
    await show(tester, _axis(0));
    await wait(tester, 400);
    await tester.tap(find.text(l10n.liveAddToBill));
    await tester.pump();
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(cameras.single.closed, isTrue);
    adding.complete(true);
    await settle(tester);
    expect(cameras, hasLength(2));
    expect(cameras.last.closed, isFalse);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the camera is let go while the app is behind another, and the light goes with it', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip(l10n.flash));
    expect(cameras.single.torch, isTrue);
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(cameras.single.closed, isTrue);
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(cameras, hasLength(2));
    expect(cameras.last.closed, isFalse);
  });
}
