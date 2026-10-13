import 'dart:io';

import 'package:image_picker/image_picker.dart';

/// What the device running the app can do. Phones have everything; the
/// Windows build has no camera barcode scanning (mobile_scanner), Google
/// sign-in, app-icon shortcuts or camera capture, so screens offer what works
/// there instead (a USB / Bluetooth barcode reader, the email code, files).
abstract final class DeviceCaps {
  static bool get isDesktop => Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  /// Live camera scanning and reading codes from photos (mobile_scanner).
  static bool get cameraScanner => Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  /// google_sign_in has no Windows or Linux implementation.
  static bool get googleSignIn => Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  /// App-icon long-press shortcuts (quick_actions).
  static bool get appShortcuts => Platform.isAndroid || Platform.isIOS;

  /// Where a photo can come from: the camera only where the picker can open one.
  static List<ImageSource> get photoSources => [
        if (ImagePicker().supportsImageSource(ImageSource.camera)) ImageSource.camera,
        ImageSource.gallery,
      ];
}
