import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_platform.dart';
import 'config/env.dart';
import 'network/api_exception.dart';
import 'providers.dart';
import 'utils/json.dart';
import 'utils/version.dart';

/// Why the whole app is blocked (docs/ARCHITECTURE.md §11, AUTH.md §6).
enum GateReason { upgradeRequired, maintenance, banned }

class AppGateState {
  const AppGateState({this.reason, this.message, this.storeUrl, this.latestVersion, this.updateAvailable = false});

  /// Set → the router shows the blocking screen instead of the app.
  final GateReason? reason;
  final String? message;

  /// Play Store / App Store link from `GET /config` (may be null in dev); on
  /// Windows the latest installer ([AppGateController.storeUrlFor]).
  final String? storeUrl;
  final String? latestVersion;

  /// A newer (but not required) version exists: the tabs show the update
  /// banner (UpdateBanner), which the shop can put off.
  final bool updateAvailable;

  bool get blocked => reason != null;
}

/// Reads `GET /config` at startup and listens for blocking API errors
/// (`426 UPGRADE_REQUIRED`, `503 MAINTENANCE`, `403 ACCOUNT_BANNED`).
class AppGateController extends Notifier<AppGateState> {
  String? _storeUrl;
  String? _latest;

  @override
  AppGateState build() {
    ref.read(apiClientProvider).onBlocked = _onBlocked;
    Future<void>(check);
    return const AppGateState();
  }

  /// Re-reads the config; clears maintenance / upgrade blocks that no longer apply.
  Future<void> check() async {
    try {
      final config = await ref.read(apiClientProvider).getConfig();
      if (ref.mounted) {
        state = gateFromConfig(config, ref.read(deviceProfileProvider).appVersion,
            isIOS: AppPlatform.isIOS, isWeb: AppPlatform.isWeb, isWindows: AppPlatform.isWindows, current: state);
      }
    } catch (_) {
      // Offline: keep whatever we know; requests will report problems themselves.
    }
  }

  /// Pure mapping from `/config` to the gate state (unit tested).
  ///
  /// [isWeb]: the browser build has no store listing to send anyone to, and
  /// `latestVersion` describes the app releases, not what the web server
  /// serves; a reload is its update. So no store link and no update prompt.
  static AppGateState gateFromConfig(
    Json config,
    String appVersion, {
    required bool isIOS,
    bool isWeb = false,
    bool isWindows = false,
    AppGateState current = const AppGateState(),
  }) {
    final storeUrl = storeUrlFor(config, isIOS: isIOS, isWeb: isWeb, isWindows: isWindows);
    final latest = config.strOrNull('latestVersion');
    final minimum = config.strOrNull('minSupportedVersion');
    if (config.boolean('maintenance')) {
      return AppGateState(reason: GateReason.maintenance, storeUrl: storeUrl, latestVersion: latest);
    }
    if (minimum != null && compareVersions(appVersion, minimum) < 0) {
      return AppGateState(reason: GateReason.upgradeRequired, storeUrl: storeUrl, latestVersion: latest ?? minimum);
    }
    // A ban outlives a config refresh until the user acknowledges it.
    if (current.reason == GateReason.banned) return current;
    return AppGateState(
      storeUrl: storeUrl,
      latestVersion: latest,
      updateAvailable: !isWeb && latest != null && compareVersions(appVersion, latest) < 0,
    );
  }

  /// Where "Update now" sends someone when the in-app updater can't help: the
  /// store listing, or on Windows the latest installer (the web Download
  /// page's link: `GET /app/releases/latest/download?platform=windows`).
  static String? storeUrlFor(Json config, {required bool isIOS, bool isWeb = false, bool isWindows = false}) {
    if (isWeb) return null;
    final urls = config.obj('storeUrls');
    if (isWindows) return urls.strOrNull('windows') ?? '${Env.apiBaseUrl}/app/releases/latest/download?platform=windows';
    return urls.strOrNull(isIOS ? 'ios' : 'android');
  }

  void _onBlocked(ApiException error) {
    if (!ref.mounted) return;
    switch (error.code) {
      case 'UPGRADE_REQUIRED':
        state = AppGateState(
          reason: GateReason.upgradeRequired,
          message: error.message,
          storeUrl: state.storeUrl ?? _storeUrl,
          latestVersion: error.details['minSupportedVersion']?.toString() ?? state.latestVersion ?? _latest,
        );
        unawaited(_loadStoreLink());
      case 'MAINTENANCE':
        state = AppGateState(reason: GateReason.maintenance, message: error.message, storeUrl: state.storeUrl);
      case 'ACCOUNT_BANNED':
        final reason = error.details['reason']?.toString();
        state = AppGateState(
          reason: GateReason.banned,
          message: reason == null || reason.isEmpty ? error.message : reason,
          storeUrl: state.storeUrl,
        );
    }
  }

  /// The upgrade screen needs the store link even when the 426 came first.
  Future<void> _loadStoreLink() async {
    try {
      final config = await ref.read(apiClientProvider).getConfig();
      _storeUrl = storeUrlFor(config, isIOS: AppPlatform.isIOS, isWeb: AppPlatform.isWeb, isWindows: AppPlatform.isWindows);
      _latest = config.strOrNull('latestVersion');
      if (ref.mounted && state.reason == GateReason.upgradeRequired) {
        state = AppGateState(reason: state.reason, message: state.message, storeUrl: _storeUrl, latestVersion: state.latestVersion ?? _latest);
      }
    } catch (_) {}
  }

  /// The user read the ban notice; go back to sign-in.
  void acknowledgeBan() {
    if (state.reason == GateReason.banned) state = AppGateState(storeUrl: state.storeUrl, latestVersion: state.latestVersion);
  }

  /// How long "Later" puts off the update banner for one version: long enough
  /// to finish the day at the counter, short enough that a shop doesn't run
  /// months behind. An important update is never put off: the release raises
  /// `minSupportedVersion` and the app is blocked until it updates.
  static const updateSnooze = Duration(hours: 24);
  static const _snoozeKey = 'gate.updateSnooze';

  /// "Later" on the update banner: hidden for this version for [updateSnooze].
  Future<void> snoozeUpdate({DateTime? now}) async {
    final latest = state.latestVersion;
    if (latest != null) {
      await ref.read(preferencesProvider).setString(_snoozeKey, '$latest|${(now ?? DateTime.now()).millisecondsSinceEpoch}');
    }
    // A new state, so the banner rebuilds and reads the snooze.
    state = AppGateState(
      reason: state.reason,
      message: state.message,
      storeUrl: state.storeUrl,
      latestVersion: latest,
      updateAvailable: state.updateAvailable,
    );
  }

  /// A newer, optional version exists and the banner hasn't been put off.
  bool get showUpdatePrompt {
    final latest = state.latestVersion;
    if (!state.updateAvailable || latest == null) return false;
    return !isSnoozed(ref.read(preferencesProvider).getString(_snoozeKey), latest, DateTime.now());
  }

  /// Whether the stored "Later" (`version|epoch-ms`) still covers [version].
  /// A newer version, a clock moved backwards or anything unreadable shows
  /// the banner again.
  static bool isSnoozed(String? stored, String version, DateTime now) {
    final parts = stored?.split('|');
    if (parts == null || parts.length != 2 || parts[0] != version) return false;
    final at = int.tryParse(parts[1]);
    if (at == null) return false;
    final elapsed = now.difference(DateTime.fromMillisecondsSinceEpoch(at));
    return !elapsed.isNegative && elapsed < updateSnooze;
  }
}

final appGateProvider = NotifierProvider<AppGateController, AppGateState>(AppGateController.new);

/// True while the device has a network connection (not a guarantee the
/// server is reachable). Drives the offline banner.
final onlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  bool online(List<ConnectivityResult> results) => results.any((r) => r != ConnectivityResult.none);
  try {
    yield online(await connectivity.checkConnectivity());
  } catch (_) {
    yield true;
  }
  yield* connectivity.onConnectivityChanged.map(online);
});
