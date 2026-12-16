import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:image_picker/image_picker.dart';

import 'app_platform.dart';

/// What the device running the app can do. Phones have everything; the
/// Windows build has no camera barcode scanning (mobile_scanner), Google
/// sign-in, app-icon shortcuts or camera capture, so screens offer what works
/// there instead (a USB / Bluetooth barcode reader, the email code, files).
abstract final class DeviceCaps {
  static bool get isDesktop => AppPlatform.isWindows || AppPlatform.isLinux || AppPlatform.isMacOS;

  /// Live camera scanning and reading codes from photos (mobile_scanner).
  static bool get cameraScanner => AppPlatform.isAndroid || AppPlatform.isIOS || AppPlatform.isMacOS;

  /// A camera that hands over its frames, for the live photo search (the
  /// `camera` package; its Windows side takes photos only).
  static bool get liveCamera => AppPlatform.isAndroid || AppPlatform.isIOS;

  /// Every way the app may be turned; a screen that keeps to one puts these back.
  static const orientations = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  /// google_sign_in has no Windows or Linux implementation.
  static bool get googleSignIn => AppPlatform.isAndroid || AppPlatform.isIOS || AppPlatform.isMacOS;

  /// App-icon long-press shortcuts (quick_actions).
  static bool get appShortcuts => AppPlatform.isAndroid || AppPlatform.isIOS;

  /// Where a photo can come from: the camera only where the picker can open one.
  static List<ImageSource> get photoSources => [
        if (ImagePicker().supportsImageSource(ImageSource.camera)) ImageSource.camera,
        ImageSource.gallery,
      ];
}
