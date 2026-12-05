import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitType;

import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../app_platform.dart';
import '../network/api_exception.dart';
import '../providers.dart';
import '../utils/json.dart';
import '../utils/version.dart';

/// In-app updates from GitHub Releases, served through the API so the repo
/// can stay private (store-management: docs/mobile-api/RELEASES.md).
///
/// check → download (resumable, through a short-lived link) → verify
/// (GitHub's SHA-256, package name, signing key) → hand to the system
/// installer. A copy installed from Google Play updates there.
///
/// Windows takes the same path with the release's setup.exe: GitHub's SHA-256
/// is the check (the installer isn't code-signed), and the installer runs
/// silently, closes My Store and opens it again.

/// `candidate` ("1.0.2+5") is newer than `installed` ("1.0.1+4"): by version,
/// then by build number when both have one.
bool isNewerBuild(String candidate, String installed) {
  final byVersion = compareVersions(candidate, installed);
  if (byVersion != 0) return byVersion > 0;
  int? build(String v) => v.contains('+') ? int.tryParse(v.split('+')[1]) : null;
  final a = build(candidate);
  final b = build(installed);
  return a != null && b != null && a > b;
}

/// One file of a release: an APK, or the Windows installer.
class ReleaseApk {
  const ReleaseApk({required this.id, required this.abi, required this.fileName, required this.size, this.sha256});

  factory ReleaseApk.fromJson(Json json) => ReleaseApk(
        id: json.integer('id'),
        abi: json.str('abi'),
        fileName: json.str('fileName'),
        size: json.integer('size'),
        sha256: json.strOrNull('sha256')?.toLowerCase(),
      );

  /// What [abi] says for the Windows download (the API sends it without one).
  static const windowsAbi = 'windows-x64';

  final int id;
  final String abi;
  final String fileName;
  final int size;
  final String? sha256;

  bool get isWindows => abi == windowsAbi;
}

/// `GET /app/releases/latest`.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.title,
    required this.notes,
    required this.apks,
    this.buildNumber,
    this.publishedAt,
    this.minSupportedVersion,
    this.windows,
  });

  factory AppRelease.fromJson(Json json) {
    final windows = json.objOrNull('windows');
    return AppRelease(
      version: json.str('version'),
      buildNumber: json.intOrNull('buildNumber'),
      title: json.str('title'),
      notes: json.str('notes'),
      publishedAt: json.date('publishedAt'),
      minSupportedVersion: json.strOrNull('minSupportedVersion'),
      apks: json.objList('apks').map(ReleaseApk.fromJson).toList(),
      windows: windows == null ? null : ReleaseApk.fromJson({...windows, 'abi': ReleaseApk.windowsAbi}),
    );
  }

  final String version;
  final int? buildNumber;
  final String title;
  final String notes;
  final DateTime? publishedAt;
  final String? minSupportedVersion;
  final List<ReleaseApk> apks;

  /// The Windows download: the setup.exe (`…-windows-x64-setup.exe`), or the
  /// zip for releases before the installer existed.
  final ReleaseApk? windows;

  /// [windows] when it is the installer, the only kind the app can run.
  ReleaseApk? get windowsInstaller => windows != null && windows!.fileName.toLowerCase().endsWith('.exe') ? windows : null;

  String get label => buildNumber == null ? version : '$version+$buildNumber';

  /// Newer than the installed `version+build`? A higher build of the same
  /// version counts too.
  bool isNewerThan(String installed) => isNewerBuild(label, installed);

  /// Whether the installed version is below this release's floor.
  bool requires(String installed) => minSupportedVersion != null && compareVersions(installed, minSupportedVersion!) < 0;

  /// The APK for a device's ABIs (most preferred first), else the universal one.
  ReleaseApk? apkFor(List<String> abis) {
    for (final abi in abis) {
      for (final apk in apks) {
        if (apk.abi == abi) return apk;
      }
    }
    for (final apk in apks) {
      if (apk.abi == 'universal') return apk;
    }
    return null;
  }
}

/// What Android read from a downloaded APK.
class ApkInspection {
  const ApkInspection({this.sha256, this.packageName, this.versionCode, this.sameSigner});

  factory ApkInspection.fromMap(Map<String, dynamic> map) => ApkInspection(
        sha256: map['sha256'] as String?,
        packageName: map['packageName'] as String?,
        versionCode: (map['versionCode'] as num?)?.toInt(),
        sameSigner: map['sameSigner'] as bool?,
      );

  final String? sha256;
  final String? packageName;
  final int? versionCode;

  /// null = Android couldn't read the certificates (the installer still checks).
  final bool? sameSigner;
}

/// Platform side: android/.../AppUpdater.kt on Android, the release's
/// Inno Setup installer on Windows. Replaced by a fake in tests.
class ApkInstaller {
  static const _channel = MethodChannel('my_store/app_updater');

  /// How the in-app updater runs setup.exe (windows/installer/my_store.iss):
  /// only its progress window, no cancel and no reboot, closing My Store if it
  /// still runs, and `/RELAUNCH=1` to open My Store again once it is done.
  static const windowsInstallerArgs = ['/SP-', '/SILENT', '/NOCANCEL', '/NORESTART', '/CLOSEAPPLICATIONS', '/RELAUNCH=1'];

  /// The Windows build: updates with the release's setup.exe instead of an APK.
  bool get isWindows => AppPlatform.isWindows;

  bool get supported => AppPlatform.isAndroid || isWindows;

  /// Who installed the app (Android: `com.android.vending` for Google Play).
  Future<String?> installSource() async => isWindows ? null : _channel.invokeMethod<String>('installSource');

  Future<bool> canInstallPackages() async => isWindows || (await _channel.invokeMethod<bool>('canInstallPackages') ?? false);

  Future<bool> openInstallSettings() async => await _channel.invokeMethod<bool>('openInstallSettings') ?? false;

  Future<ApkInspection> inspect(String path) async =>
      ApkInspection.fromMap(await _channel.invokeMapMethod<String, dynamic>('inspectApk', {'path': path}) ?? const {});

  /// Android: open the system installer. Windows: start setup.exe, then quit
  /// so it can replace my_store.exe, which Windows keeps locked while it runs.
  Future<bool> install(String path) async {
    if (!isWindows) return await _channel.invokeMethod<bool>('install', {'path': path}) ?? false;
    try {
      await Process.start(path, windowsInstallerArgs, mode: ProcessStartMode.detached);
    } catch (_) {
      return false;
    }
    // A moment on the "Installing" screen while setup starts, then close.
    unawaited(Future<void>.delayed(const Duration(seconds: 2), () => ServicesBinding.instance.exitApplication(AppExitType.required)));
    return true;
  }

  Future<List<String>> supportedAbis() async => (await DeviceInfoPlugin().androidInfo).supportedAbis;

  Future<String> packageName() async => (await PackageInfo.fromPlatform()).packageName;

  Future<Directory> downloadDir() async => Directory('${(await getApplicationCacheDirectory()).path}/updates');
}

final apkInstallerProvider = Provider<ApkInstaller>((ref) => ApkInstaller());

enum UpdatePhase {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  verifying,
  readyToInstall,

  /// Android 8+: the user must allow "Install unknown apps" for My Store.
  needsPermission,

  /// The system installer is showing.
  installing,
  failed,

  /// Installed from Google Play (or not Android): updates come from the store.
  managedByStore,
}

enum UpdateFailure { network, server, storage, corrupted, untrusted, installer }

class UpdateState {
  const UpdateState({this.phase = UpdatePhase.idle, this.release, this.apk, this.received = 0, this.failure, this.apkPath});

  final UpdatePhase phase;
  final AppRelease? release;

  /// The APK chosen for this device.
  final ReleaseApk? apk;
  final int received;
  final UpdateFailure? failure;
  final String? apkPath;

  double? get progress {
    final total = apk?.size ?? 0;
    return total > 0 ? (received / total).clamp(0, 1).toDouble() : null;
  }

  bool get busy => phase == UpdatePhase.checking || phase == UpdatePhase.downloading || phase == UpdatePhase.verifying;

  UpdateState copyWith({UpdatePhase? phase, int? received, UpdateFailure? failure, String? apkPath}) => UpdateState(
        phase: phase ?? this.phase,
        release: release,
        apk: apk,
        received: received ?? this.received,
        failure: failure,
        apkPath: apkPath ?? this.apkPath,
      );
}

class AppUpdateController extends Notifier<UpdateState> {
  CancelToken? _download;
  Dio? _downloadDio;

  ApkInstaller get _installer => ref.read(apkInstallerProvider);
  String get _installed => ref.read(deviceProfileProvider).appVersion;

  /// Plain client for the storage download: no API headers or auth.
  @visibleForTesting
  static Dio Function() dioFactory = () => Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60),
      ));

  @visibleForTesting
  static Duration Function(int attempt) retryDelay = (attempt) => Duration(seconds: attempt * 2);

  @override
  UpdateState build() {
    ref.onDispose(() => _download?.cancel());
    return const UpdateState();
  }

  /// Ask the server for the latest release. Downloads already on disk for it
  /// are picked up, so an interrupted update resumes where it stopped.
  Future<void> check() async {
    if (state.busy || state.phase == UpdatePhase.installing) return;
    if (!_installer.supported || await _installer.installSource() == 'com.android.vending') {
      state = const UpdateState(phase: UpdatePhase.managedByStore);
      return;
    }
    state = UpdateState(phase: UpdatePhase.checking, release: state.release, apk: state.apk);
    try {
      // `data: null` (nothing published, or updates off on the server) reads as {}.
      final data = await ref.read(apiClientProvider).getJson('/app/releases/latest', public: true);
      final release = data.isEmpty ? null : AppRelease.fromJson(data);
      if (release == null || !release.isNewerThan(_installed)) {
        state = UpdateState(phase: UpdatePhase.upToDate, release: release);
        return;
      }
      final apk = _installer.isWindows ? release.windowsInstaller : release.apkFor(await _installer.supportedAbis());
      if (apk == null) {
        state = UpdateState(phase: UpdatePhase.upToDate, release: release);
        return;
      }
      final path = await _apkPath(release, apk);
      state = UpdateState(phase: UpdatePhase.available, release: release, apk: apk, received: await _bytesOnDisk(path, apk), apkPath: path);
    } catch (error) {
      state = UpdateState(phase: UpdatePhase.failed, release: state.release, apk: state.apk, failure: _classify(error));
    }
  }

  /// Download (or resume) the APK, verify it, then start the install.
  Future<void> downloadAndInstall() async {
    final release = state.release;
    final apk = state.apk;
    if (release == null || apk == null || state.busy) return;
    final path = state.apkPath ?? await _apkPath(release, apk);
    // Only a file verified in this session is installed as is; one found on
    // disk (an earlier session, or a failed install) is checked again first.
    if (state.phase != UpdatePhase.readyToInstall) {
      final received = await _bytesOnDisk(path, apk);
      if (received < apk.size) {
        state = UpdateState(phase: UpdatePhase.downloading, release: release, apk: apk, received: received, apkPath: path);
        try {
          await _downloadTo(path, apk);
        } catch (error) {
          final cancelled = error is DioException && CancelToken.isCancel(error);
          state = cancelled ? state.copyWith(phase: UpdatePhase.available) : state.copyWith(phase: UpdatePhase.failed, failure: _classify(error));
          return;
        }
      }
      state = UpdateState(phase: UpdatePhase.verifying, release: release, apk: apk, received: apk.size, apkPath: path);
      final failure = await _verify(path, apk);
      if (failure != null) {
        await _delete(path);
        state = UpdateState(phase: UpdatePhase.failed, release: release, apk: apk, failure: failure);
        return;
      }
      state = state.copyWith(phase: UpdatePhase.readyToInstall);
    }
    await install();
  }

  /// Hand the verified APK to Android's installer.
  Future<void> install() async {
    final path = state.apkPath;
    if (path == null || !await File(path).exists()) {
      state = state.copyWith(phase: UpdatePhase.available, received: 0);
      return;
    }
    if (!await _installer.canInstallPackages()) {
      state = state.copyWith(phase: UpdatePhase.needsPermission);
      return;
    }
    final started = await _installer.install(path);
    state = started ? state.copyWith(phase: UpdatePhase.installing) : state.copyWith(phase: UpdatePhase.failed, failure: UpdateFailure.installer);
  }

  Future<void> openInstallSettings() async {
    if (!await _installer.openInstallSettings()) state = state.copyWith(phase: UpdatePhase.failed, failure: UpdateFailure.installer);
  }

  /// Back from Android settings or the installer.
  Future<void> onResumed() async {
    switch (state.phase) {
      case UpdatePhase.needsPermission:
        if (await _installer.canInstallPackages()) await install();
      case UpdatePhase.installing:
        // Still running the old version: the user backed out of the installer.
        state = state.copyWith(phase: UpdatePhase.readyToInstall);
      default:
        break;
    }
  }

  /// Stop the download; the partial file is kept and resumed next time.
  void cancelDownload() => _download?.cancel();

  Future<void> _downloadTo(String path, ReleaseApk apk) async {
    final part = File('$path.part');
    await part.parent.create(recursive: true);
    final dio = _downloadDio ??= dioFactory();
    final api = ref.read(apiClientProvider);
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

    // A link lives ~5 minutes; a slow or interrupted download gets a fresh one
    // and continues from the bytes already on disk.
    for (var attempt = 1;; attempt++) {
      var start = await part.exists() ? await part.length() : 0;
      if (start > apk.size) {
        await part.delete();
        start = 0;
      }
      if (start == apk.size) break;
      _download = CancelToken();
      try {
        // The Windows installer has no link endpoint of its own: the browser
        // download redirects to a fresh link, which is read without following.
        final url = apk.isWindows
            ? await api.redirectLocation('/app/releases/latest/download', query: {'platform': 'windows'})
            : Json.from(await api.post('/app/releases/latest/apks/${apk.id}/download-url', public: true) as Map).str('url');
        final response = await dio.get<ResponseBody>(
          url,
          cancelToken: _download,
          options: Options(
            responseType: ResponseType.stream,
            headers: {if (start > 0) 'Range': 'bytes=$start-'},
            validateStatus: (status) => status == 200 || status == 206,
          ),
        );
        // A 200 to a range request means the server sent the whole file again.
        final append = start > 0 && response.statusCode == 206;
        var received = append ? start : 0;
        final sink = part.openWrite(mode: append ? FileMode.append : FileMode.write);
        try {
          await for (final chunk in response.data!.stream) {
            sink.add(chunk);
            received += chunk.length;
            final now = DateTime.now();
            if (now.difference(lastEmit) > const Duration(milliseconds: 200)) {
              lastEmit = now;
              state = state.copyWith(received: received);
            }
          }
        } finally {
          await sink.close();
        }
        if (received != apk.size) throw const FileSystemException('Download ended early');
        break;
      } catch (error) {
        // Dropped connections and expired links are retried from where the
        // file stopped; a cancel, a server refusal or a full disk is not.
        final fatal = (error is DioException && CancelToken.isCancel(error)) ||
            error is ApiException ||
            (error is FileSystemException && _isOutOfSpace(error));
        if (fatal || attempt >= 3) rethrow;
        await Future<void>.delayed(retryDelay(attempt));
      }
    }
    await part.rename(path);
  }

  Future<UpdateFailure?> _verify(String path, ReleaseApk apk) async {
    if (apk.isWindows) return _verifyWindowsInstaller(path, apk);
    final ApkInspection inspection;
    try {
      inspection = await _installer.inspect(path);
    } catch (_) {
      return UpdateFailure.corrupted;
    }
    if (apk.sha256 != null && inspection.sha256 != apk.sha256) return UpdateFailure.corrupted;
    // Android couldn't parse it as an APK.
    if (inspection.packageName == null) return UpdateFailure.corrupted;
    if (inspection.packageName != await _installer.packageName()) return UpdateFailure.untrusted;
    if (inspection.sameSigner == false) return UpdateFailure.untrusted;
    return null;
  }

  /// The installer isn't code-signed, so GitHub's SHA-256 (from the API, over
  /// HTTPS) is what vouches for it: without one it is never run.
  Future<UpdateFailure?> _verifyWindowsInstaller(String path, ReleaseApk apk) async {
    final expected = apk.sha256;
    if (expected == null) return UpdateFailure.untrusted;
    try {
      final file = File(path);
      final digest = await sha256.bind(file.openRead()).first;
      if (digest.toString() != expected) return UpdateFailure.corrupted;
      // A Windows executable starts with "MZ".
      final head = await file.openRead(0, 2).expand((bytes) => bytes).toList();
      return head.length == 2 && head[0] == 0x4D && head[1] == 0x5A ? null : UpdateFailure.corrupted;
    } catch (_) {
      return UpdateFailure.corrupted;
    }
  }

  /// Bytes already downloaded: the whole file, or a partial `.part`.
  Future<int> _bytesOnDisk(String path, ReleaseApk apk) async {
    final done = File(path);
    if (await done.exists()) {
      if (await done.length() == apk.size) return apk.size;
      await done.delete();
    }
    final part = File('$path.part');
    return await part.exists() ? await part.length() : 0;
  }

  Future<String> _apkPath(AppRelease release, ReleaseApk apk) async {
    final dir = await _installer.downloadDir();
    // No "setup" in the Windows name: Windows asks for administrator rights
    // before running an exe called that, unless its manifest says otherwise.
    return '${dir.path}/my-store-${release.label}-${apk.abi}.${apk.isWindows ? 'exe' : 'apk'}';
  }

  Future<void> _delete(String path) async {
    for (final file in [File(path), File('$path.part')]) {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  /// ENOSPC; on Windows ERROR_DISK_FULL or ERROR_HANDLE_DISK_FULL.
  static bool _isOutOfSpace(FileSystemException error) {
    final code = error.osError?.errorCode;
    return AppPlatform.isWindows ? code == 112 || code == 39 : code == 28;
  }

  static UpdateFailure _classify(Object error) {
    if (error is FileSystemException) return _isOutOfSpace(error) ? UpdateFailure.storage : UpdateFailure.network;
    if (error is DioException || error is IOException || error is TimeoutException) return UpdateFailure.network;
    if (error is ApiException) return error.isNetwork ? UpdateFailure.network : UpdateFailure.server;
    return UpdateFailure.server;
  }

  /// Delete downloads for versions that are installed already (or older).
  /// Run once at startup; a finished update leaves its APK behind otherwise.
  static Future<void> cleanUpDownloads(ApkInstaller installer, String installedVersion) async {
    if (!installer.supported) return;
    try {
      final dir = await installer.downloadDir();
      if (!await dir.exists()) return;
      await for (final entity in dir.list()) {
        final version = RegExp(r'my-store-([\d.]+(?:\+\d+)?)-').firstMatch(entity.uri.pathSegments.last)?.group(1);
        if (version == null || !isNewerBuild(version, installedVersion)) await entity.delete();
      }
    } catch (_) {}
  }
}

final appUpdateProvider = NotifierProvider<AppUpdateController, UpdateState>(AppUpdateController.new);
