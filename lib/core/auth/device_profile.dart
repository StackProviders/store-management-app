import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../app_platform.dart';

/// Describes this installation to the server on sign-in (`device` body).
class DeviceProfile {
  const DeviceProfile({
    required this.name,
    required this.platform,
    required this.osVersion,
    required this.appVersion,
  });

  final String name;
  final String platform;
  final String osVersion;
  final String appVersion;

  static Future<DeviceProfile> load() async {
    String name = 'Device';
    String osVersion = AppPlatform.isWeb ? 'Web' : Platform.operatingSystemVersion;
    String appVersion = '1.0.0';
    try {
      final info = await PackageInfo.fromPlatform();
      appVersion = '${info.version}+${info.buildNumber}';
    } catch (_) {}
    try {
      final plugin = DeviceInfoPlugin();
      if (AppPlatform.isWeb) {
        // "Chrome on Windows": what the Devices list shows for a browser.
        final web = await plugin.webBrowserInfo;
        final browser = _browserName(web.browserName);
        final os = web.platform?.trim() ?? '';
        name = os.isEmpty ? browser : '$browser on $os';
        osVersion = os.isEmpty ? 'Web' : os;
      } else if (AppPlatform.isAndroid) {
        final android = await plugin.androidInfo;
        name = '${android.manufacturer} ${android.model}'.trim();
        osVersion = 'Android ${android.version.release}';
      } else if (AppPlatform.isIOS) {
        final ios = await plugin.iosInfo;
        name = ios.name;
        osVersion = '${ios.systemName} ${ios.systemVersion}';
      } else if (AppPlatform.isWindows) {
        final windows = await plugin.windowsInfo;
        name = windows.computerName;
        osVersion = 'Windows ${windows.displayVersion}';
      } else if (AppPlatform.isMacOS) {
        final mac = await plugin.macOsInfo;
        name = mac.computerName;
        osVersion = 'macOS ${mac.osRelease}';
      }
    } catch (_) {}
    return DeviceProfile(name: name, platform: platformName, osVersion: osVersion, appVersion: appVersion);
  }

  static String _browserName(BrowserName browser) => switch (browser) {
        BrowserName.chrome => 'Chrome',
        BrowserName.edge => 'Edge',
        BrowserName.firefox => 'Firefox',
        BrowserName.safari => 'Safari',
        BrowserName.opera => 'Opera',
        BrowserName.samsungInternet => 'Samsung Internet',
        BrowserName.msie => 'Internet Explorer',
        BrowserName.unknown => 'Browser',
      };

  static String get platformName {
    if (AppPlatform.isWeb) return 'web';
    if (AppPlatform.isAndroid) return 'android';
    if (AppPlatform.isIOS) return 'ios';
    if (AppPlatform.isWindows) return 'windows';
    if (AppPlatform.isMacOS) return 'macos';
    if (AppPlatform.isLinux) return 'linux';
    return 'android';
  }

  Map<String, dynamic> toJson(String installationId) => {
        'installationId': installationId,
        'name': name.length > 80 ? name.substring(0, 80) : name,
        'platform': platform,
        'osVersion': osVersion.length > 40 ? osVersion.substring(0, 40) : osVersion,
        'appVersion': appVersion,
      };
}
