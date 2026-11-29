import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Which platform the app runs on, safe to ask in the browser build.
///
/// `dart:io`'s [Platform] throws `UnsupportedError` on the web, so every
/// check goes through here: [kIsWeb] first, and only a native build ever
/// touches [Platform]. Native answers are exactly [Platform]'s, so the
/// Android, iOS and Windows builds (and tests on the host) behave as before.
abstract final class AppPlatform {
  static bool get isWeb => kIsWeb;
  static bool get isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get isIOS => !kIsWeb && Platform.isIOS;
  static bool get isWindows => !kIsWeb && Platform.isWindows;
  static bool get isMacOS => !kIsWeb && Platform.isMacOS;
  static bool get isLinux => !kIsWeb && Platform.isLinux;

  /// Android or iOS: the phone builds.
  static bool get isMobile => isAndroid || isIOS;
}
