import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'app_platform.dart';

/// Makes the camera quick and sharp for codes: ready before it is asked for,
/// zoomed so a label can be held where the lens focuses, and focusing on the
/// box on screen (ScanCamera.kt). The scanner package gives none of these.
///
/// Android only. Elsewhere every call does nothing and the camera behaves as
/// it did.
abstract final class ScanCamera {
  static const _channel = MethodChannel('my_store/scan_camera');

  static Future<void>? _warming;
  static double? _startZoom;

  /// The zoom to open with, as a ratio. Null until [warm] has answered, and
  /// where 1x is right.
  static double? get startZoom => _startZoom;

  /// Gets the phone's camera service going, without opening a camera or
  /// asking for one. The first scan after the app starts waits for it
  /// otherwise. Once for each run of the app.
  static Future<void> warm() => _warming ??= _warm();

  static Future<void> _warm() async {
    final zoom = await _call<double>('warm');
    if (zoom != null && zoom > 1) _startZoom = zoom;
  }

  /// Keeps focus and light on [area] of a view that [picture] covers. [sweep] also makes the lens look for focus there
  /// now. False when this phone can't be steered so.
  static Future<bool> focus(Rect area, {required Size view, required Size picture, bool sweep = false}) async {
    if (picture.isEmpty || view.isEmpty) return false;
    final part = areaOfPicture(area, view: view, picture: picture);
    return await _call<bool>('focus', {
          'left': part.left,
          'top': part.top,
          'right': part.right,
          'bottom': part.bottom,
          // The sensor is not this shape; the picture is cut from its middle.
          'shape': picture.longestSide / picture.shortestSide,
          'sweep': sweep,
        }) ??
        false;
  }

  static Future<T?> _call<T>(String method, [Map<String, Object>? arguments]) async {
    if (!AppPlatform.isAndroid && !debugEverywhere) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Tests run on a computer.
  static bool debugEverywhere = false;

  static void debugReset() {
    _warming = null;
    _startZoom = null;
  }
}

/// [area] of a view as fractions of the [picture] that covers it, cut off at
/// the sides where the two differ in shape. [picture] may be given lying or
/// standing: it is turned the way the view is, as the camera's picture is.
Rect areaOfPicture(Rect area, {required Size view, required Size picture}) {
  if ((view.width > view.height) != (picture.width > picture.height)) picture = picture.flipped;
  final scale = math.max(view.width / picture.width, view.height / picture.height);
  final width = picture.width * scale;
  final height = picture.height * scale;
  double x(double at) => ((at + (width - view.width) / 2) / width).clamp(0.0, 1.0);
  double y(double at) => ((at + (height - view.height) / 2) / height).clamp(0.0, 1.0);
  return Rect.fromLTRB(x(area.left), y(area.top), x(area.right), y(area.bottom));
}
