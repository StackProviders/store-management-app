import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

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
    String osVersion = Platform.operatingSystemVersion;
    String appVersion = '1.0.0';
    try {
      final info = await PackageInfo.fromPlatform();
      appVersion = '${info.version}+${info.buildNumber}';
    } catch (_) {}
    try {
      final plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final android = await plugin.androidInfo;
        name = '${android.manufacturer} ${android.model}'.trim();
        osVersion = 'Android ${android.version.release}';
      } else if (Platform.isIOS) {
        final ios = await plugin.iosInfo;
        name = ios.name;
        osVersion = '${ios.systemName} ${ios.systemVersion}';
      } else if (Platform.isWindows) {
        final windows = await plugin.windowsInfo;
        name = windows.computerName;
        osVersion = 'Windows ${windows.displayVersion}';
      } else if (Platform.isMacOS) {
        final mac = await plugin.macOsInfo;
        name = mac.computerName;
        osVersion = 'macOS ${mac.osRelease}';
      }
    } catch (_) {}
    return DeviceProfile(name: name, platform: platformName, osVersion: osVersion, appVersion: appVersion);
  }

  static String get platformName {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isWindows) return 'windows';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isLinux) return 'linux';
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
