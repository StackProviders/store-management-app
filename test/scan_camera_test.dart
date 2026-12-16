import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/scan_camera.dart';
import 'package:store_management_app/core/widgets/scanner.dart';
import 'package:store_management_app/l10n/l10n.dart';

/// The barcode scanner's camera: ready early, focusing on the box on screen,
/// and reading what is in it. The scanner package and the phone's side
/// (ScanCamera.kt) are stand-ins.
class _Platform extends MobileScannerPlatform {
  final _codes = StreamController<BarcodeCapture?>.broadcast();
  StartOptions? options;
  Rect? window;

  void see(List<(String, Offset)> codes) => _codes.add(BarcodeCapture(
        size: const Size(1080, 1920),
        barcodes: [
          for (final (code, at) in codes)
            Barcode(
              rawValue: code,
              corners: [at + const Offset(-200, -40), at + const Offset(200, -40), at + const Offset(200, 40), at + const Offset(-200, 40)],
            ),
        ],
      ));

  @override
  Stream<BarcodeCapture?> get barcodesStream => _codes.stream;
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => zoom.stream;
  final zoom = StreamController<double>.broadcast();
  @override
  Widget buildCameraView() => const ColoredBox(color: Colors.black);
  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    options = startOptions;
    return const MobileScannerViewAttributes(cameraDirection: CameraFacing.back, currentTorchMode: TorchState.off, size: Size(1080, 1920));
  }

  @override
  Future<void> stop({bool force = false}) async {}
  @override
  Future<void> dispose() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async => this.window = window;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Platform platform;
  late List<MethodCall> calls;
  Object? Function(MethodCall call) answer = (_) => null;

  setUp(() {
    SharedPreferences.setMockInitialValues({'pref.scanSound': false, 'pref.scanVibrate': false});
    MobileScannerPlatform.instance = platform = _Platform();
    calls = [];
    answer = (call) => call.method == 'warm' ? 1.6 : true;
    ScanCamera.debugEverywhere = true;
    ScanCamera.debugReset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('my_store/scan_camera'), (call) async {
      calls.add(call);
      return answer(call);
    });
  });
  tearDown(() {
    ScanCamera.debugEverywhere = false;
    ScanCamera.debugReset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('my_store/scan_camera'), null);
  });

  Future<List<String>> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final taken = <String>[];
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [preferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        home: Builder(builder: (context) {
          setCurrentL10n(context.l10n);
          return ScannerScreen(onScan: (code) {
            taken.add(code);
            return const ScanOutcome.accepted();
          });
        }),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    return taken;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    // The package says its camera has stopped while the page is taken down.
    tester.takeException();
    await tester.pump(const Duration(seconds: 6));
  }

  /// A point of the 360 × 800 screen in the 1080 × 1920 picture behind it.
  Offset at(double x, double y) => Offset((x + 45) / 450 * 1080, y / 800 * 1920);

  group('the box in the picture', () {
    test('is found under the part the screen cuts off', () {
      final area = areaOfPicture(const Rect.fromLTRB(30, 210, 330, 398), view: const Size(360, 800), picture: const Size(1080, 1920));
      expect(area.left, closeTo(75 / 450, 1e-6));
      expect(area.right, closeTo(375 / 450, 1e-6));
      expect(area.top, closeTo(210 / 800, 1e-6));
      // Said lying or standing, it is the same picture.
      expect(areaOfPicture(const Rect.fromLTRB(30, 210, 330, 398), view: const Size(360, 800), picture: const Size(1920, 1080)), area);
    });
  });

  testWidgets('the camera is made ready once, and opens zoomed as this phone needs', (tester) async {
    await ScanCamera.warm();
    await ScanCamera.warm();
    expect(calls.map((call) => call.method), ['warm']);
    await open(tester);
    expect(platform.options?.initialZoom, 1.6);
    await close(tester);
  });

  testWidgets('focus goes to the box as the camera opens, and is looked for again while nothing is read', (tester) async {
    final taken = await open(tester);
    final focus = calls.where((call) => call.method == 'focus').toList();
    expect(focus, hasLength(1));
    final area = focus.single.arguments as Map;
    expect(area['sweep'], isFalse);
    expect((area['top'] as double) + (area['bottom'] as double), closeTo(2 * 0.38, 0.01));
    expect((area['left'] as double) + (area['right'] as double), closeTo(1, 0.01));

    await tester.pump(const Duration(milliseconds: 700));
    expect(calls.where((call) => call.method == 'focus' && (call.arguments as Map)['sweep'] == true), hasLength(1));

    // Read: the lens is where it should be, and is left there.
    platform.see([('890', at(180, 304))]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(taken, ['890']);
    await tester.pump(const Duration(seconds: 6));
    expect(calls.where((call) => call.method == 'focus'), hasLength(2));
    await close(tester);
  });

  testWidgets('turning the phone moves the focus with the box', (tester) async {
    await open(tester);
    expect(calls.where((call) => call.method == 'focus'), hasLength(1));
    tester.view.physicalSize = const Size(800, 360);
    await tester.pump();
    await tester.pump();
    final area = calls.last.arguments as Map;
    expect(area['sweep'], isFalse);
    // 440 wide in the middle of a picture as wide as the screen.
    expect((area['right'] as double) - (area['left'] as double), closeTo(440 / 800, 0.01));
    await close(tester);
  });

  testWidgets('what is in the box is read, though its ends stick out; what is beside it is not', (tester) async {
    final taken = await open(tester);
    // The package is given more room than the box shows.
    expect(platform.window!.height, greaterThan(188 / 800));
    platform.see([('below', at(180, 520))]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(taken, isEmpty);

    platform.see([('edge', at(300, 380)), ('middle', at(200, 310))]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(taken, ['middle']);
    // The next label half a second later, and the box is free again by then.
    platform.see([('edge', at(300, 380))]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(taken, ['middle', 'edge']);
    await close(tester);
  });

  testWidgets('the zoom it opened with is where the slider starts and goes back to', (tester) async {
    await open(tester);
    double slider() => tester.widget<Slider>(find.byType(Slider)).value;
    // Nothing said yet: not the far end.
    expect(slider(), 0);
    platform.zoom.add(0.22);
    await tester.pump();
    await tester.pump();
    expect(slider(), closeTo(0.22, 1e-9));
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();
    expect(slider(), closeTo(0.32, 1e-9));
    // The phone's own report of that is no new starting point.
    platform.zoom.add(0.32);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(slider(), closeTo(0.32, 1e-9));
    await close(tester);
  });

  testWidgets('a phone that cannot be steered scans as before', (tester) async {
    answer = (_) => throw PlatformException(code: 'no');
    await ScanCamera.warm();
    final taken = await open(tester);
    expect(platform.options?.initialZoom, isNull);
    platform.see([('890', at(180, 304))]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(taken, ['890']);
    await close(tester);
  });
}
