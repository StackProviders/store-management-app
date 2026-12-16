import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart' show Barcode, BarcodeFormat, MobileScannerPlatform;
import 'package:path_provider/path_provider.dart';

import '../barcode.dart';
import '../scan_camera.dart';
import 'camera_frame.dart';

/// The phone's camera as the live search uses it: a picture on screen and the
/// frames behind it. An interface, so the screen can be tested without one.
abstract class LiveCamera {
  /// Opens it and starts handing over frames, each with the degrees clockwise
  /// that stand it upright. Throws [LiveCameraException].
  Future<void> start(void Function(CameraFrame frame, int rotation) onFrame);

  /// The picture, as wide and tall as [upright] says.
  Widget preview();

  /// The size of the picture as it is seen.
  Size get upright;

  Future<void> setTorch(bool on);

  /// Keeps focus and light on [area] of the [view] the picture covers.
  Future<void> keepOn(Rect area, Size view);

  /// Focuses on a point of that view now.
  Future<void> focusOn(Offset point, Size view);

  Future<void> dispose();
}

class LiveCameraException implements Exception {
  const LiveCameraException({required this.denied});

  /// The person has not let the app use the camera.
  final bool denied;
}

final liveCameraProvider = Provider<LiveCamera Function()>((ref) => PhoneCamera.new);

class PhoneCamera implements LiveCamera {
  CameraController? _controller;
  int _sensor = 0;

  static bool get _android => defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> start(void Function(CameraFrame frame, int rotation) onFrame) async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw const LiveCameraException(denied: false);
      final back = cameras.firstWhere((camera) => camera.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
      _sensor = back.sensorOrientation;
      final controller = _controller = CameraController(
        back,
        // 1280 × 720: enough for a barcode on the product, and a frame still
        // reads in a few milliseconds.
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: _android ? ImageFormatGroup.yuv420 : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      await controller.startImageStream((image) {
        onFrame(
          CameraFrame(
            width: image.width,
            height: image.height,
            planes: [for (final plane in image.planes) plane.bytes],
            rowStrides: [for (final plane in image.planes) plane.bytesPerRow],
            pixelStrides: [for (final plane in image.planes) plane.bytesPerPixel ?? 1],
            bgra: !_android,
          ),
          _rotation,
        );
      });
    } on CameraException catch (error) {
      throw LiveCameraException(denied: error.code.startsWith('CameraAccess'));
    }
  }

  /// An iPhone turns its frames upright itself. Android hands them over as the
  /// sensor lies, so the way the phone is held comes off that.
  int get _rotation {
    final controller = _controller;
    if (!_android || controller == null) return 0;
    final held = switch (controller.value.deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    return (_sensor - held + 360) % 360;
  }

  @override
  Size get upright {
    final controller = _controller;
    final size = controller?.value.previewSize;
    if (controller == null || size == null) return const Size(720, 1280);
    final lying = switch (controller.value.deviceOrientation) {
      DeviceOrientation.landscapeLeft || DeviceOrientation.landscapeRight => true,
      _ => false,
    };
    return lying ? Size(size.longestSide, size.shortestSide) : Size(size.shortestSide, size.longestSide);
  }

  @override
  Widget preview() {
    final controller = _controller;
    return controller == null ? const SizedBox.shrink() : CameraPreview(controller);
  }

  @override
  Future<void> setTorch(bool on) async {
    try {
      await _controller?.setFlashMode(on ? FlashMode.torch : FlashMode.off);
    } on CameraException {
      // No lamp on this phone.
    }
  }

  @override
  Future<void> keepOn(Rect area, Size view) => ScanCamera.focus(area, view: view, picture: upright);

  @override
  Future<void> focusOn(Offset point, Size view) async {
    final patch = Rect.fromCenter(center: point, width: view.width * 0.3, height: view.width * 0.3);
    if (await ScanCamera.focus(patch, view: view, picture: upright, sweep: true)) return;
    final at = areaOfPicture(point & Size.zero, view: view, picture: upright).topLeft;
    try {
      await _controller?.setFocusPoint(at);
      await _controller?.setExposurePoint(at);
    } on CameraException {
      // A fixed lens.
    }
  }

  @override
  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    try {
      await controller?.dispose();
    } on CameraException {
      // It was never open.
    }
  }
}

/// The barcodes in one square of a frame.
typedef FrameCodeReader = Future<List<String>> Function(CameraFrame frame, int rotation, FrameSquare square);

/// The scanner package reads its own camera or a picture file, and this camera
/// is in use. So the square goes to a small grey picture in the app's cache,
/// always the same file, and that is read.
Future<List<String>> readFrameCodes(CameraFrame frame, int rotation, FrameSquare square, List<BarcodeFormat> formats) async {
  final path = '${(await getTemporaryDirectory()).path}/live-search-code.bmp';
  await compute(_writeGrey, (frame, rotation, square, path));
  final capture = await MobileScannerPlatform.instance.analyzeImage(path, formats: formats);
  return {
    for (final barcode in capture?.barcodes ?? const <Barcode>[])
      if (normalizeScannedCode(barcode.rawValue ?? '') case final code when code.isNotEmpty) code,
  }.toList();
}

Future<void> _writeGrey((CameraFrame, int, FrameSquare, String) task) async {
  final (frame, rotation, square, path) = task;
  await File(path).writeAsBytes(greyPicture(frame, rotation, square));
}

/// [square] of the frame as a grey BMP, at full size and the way the sensor
/// lies: a barcode reads at any angle, and BMP is the one format that needs no
/// encoder.
Uint8List greyPicture(CameraFrame frame, int rotation, FrameSquare square) {
  final side = square.side.floor();
  // The square's corner where the sensor has it: the inverse of cutSquare's turn.
  final (left, top) = switch (rotation) {
    90 => (square.top, frame.height - square.left - side),
    180 => (frame.width - square.left - side, frame.height - square.top - side),
    270 => (frame.width - square.top - side, square.left),
    _ => (square.left, square.top),
  };
  final x0 = left.floor().clamp(0, frame.width - side);
  final y0 = top.floor().clamp(0, frame.height - side);
  final row = (side + 3) & ~3;
  const head = 14 + 40 + 256 * 4;
  final out = Uint8List(head + row * side);
  final data = ByteData.sublistView(out)
    ..setUint16(0, 0x424D)
    ..setUint32(2, out.length, Endian.little)
    ..setUint32(10, head, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, side, Endian.little)
    ..setInt32(22, side, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 8, Endian.little)
    ..setUint32(34, row * side, Endian.little)
    ..setUint32(46, 256, Endian.little);
  for (var i = 0; i < 256; i++) {
    data.setUint32(54 + i * 4, i | i << 8 | i << 16, Endian.little);
  }
  final plane = frame.planes[0];
  final stride = frame.rowStrides[0];
  // Green stands in for brightness where the frame is in colour.
  final step = frame.bgra ? 4 : frame.pixelStrides[0];
  final shift = frame.bgra ? 1 : 0;
  for (var y = 0; y < side; y++) {
    // A BMP starts at the bottom.
    final to = head + (side - 1 - y) * row;
    final from = (y0 + y) * stride + x0 * step + shift;
    for (var x = 0; x < side; x++) {
      out[to + x] = plane[from + x * step];
    }
  }
  return out;
}
