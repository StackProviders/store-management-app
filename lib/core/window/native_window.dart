import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app_platform.dart';

/// The Windows window, which has no bar of its own: the app draws it
/// (`app/window_bar.dart`) and this talks to the window underneath
/// (`windows/runner/window_frame.cpp`).
///
/// [hasFrame] is false everywhere else (phones, the browser, tests): there the
/// system's own bar is above the app, and nothing here does anything.
abstract final class NativeWindow {
  static const _channel = MethodChannel('my_store/window');

  /// The app draws the window's bar, with its minimize and close buttons.
  static bool get hasFrame => _hasFrame;
  static bool _hasFrame = false;

  static final maximized = ValueNotifier(false);

  /// The mouse is on the maximize button, which Windows watches itself (its
  /// snap menu opens there), so Flutter never sees the mouse over it.
  static final maximizeHover = ValueNotifier(false);

  /// Before the first frame, so the bar is there from the start.
  static Future<void> attach() async {
    if (!AppPlatform.isWindows) return;
    try {
      maximized.value = await _channel.invokeMethod<bool>('attach') ?? false;
      _hasFrame = true;
    } on MissingPluginException {
      return;
    }
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'maximized':
          maximized.value = call.arguments as bool;
        case 'maximizeHover':
          maximizeHover.value = call.arguments as bool;
      }
    });
  }

  /// Where the bar has nothing to press ([drag], for moving the window and
  /// its double click), and where its maximize button is; physical pixels.
  static void setAreas({required List<Rect> drag, required Rect? maximize}) {
    if (!_hasFrame) return;
    Float64List sides(Rect r) => Float64List.fromList([r.left, r.top, r.right, r.bottom]);
    _channel.invokeMethod<void>('setAreas', {
      'drag': [for (final area in drag) sides(area)],
      if (maximize != null) 'maximize': sides(maximize),
    });
  }

  /// The window's thin edge follows the app's theme, not Windows'.
  static void setDark(bool dark) => _send('setDark', dark);
  static void minimize() => _send('minimize');
  static void toggleMaximize() => _send('toggleMaximize');
  static void close() => _send('close');

  static void _send(String method, [Object? argument]) {
    if (_hasFrame) _channel.invokeMethod<void>(method, argument);
  }

  @visibleForTesting
  static set debugHasFrame(bool value) => _hasFrame = value;
}
