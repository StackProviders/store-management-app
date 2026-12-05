import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/update/app_updater.dart';
import 'package:store_management_app/features/auth/welcome_screen.dart';

const _package = 'com.stackprovider.store_management_app';
const _device = DeviceProfile(name: 'Test', platform: 'android', osVersion: '15', appVersion: '1.0.0+1');

final _apkBytes = Uint8List.fromList(List.generate(50_000, (i) => i % 251));
final _apkSha = sha256.convert(_apkBytes).toString();

/// A Windows executable starts with "MZ".
final _exeBytes = Uint8List.fromList([0x4D, 0x5A, ...List.generate(30_000, (i) => i % 241)]);
final _exeSha = sha256.convert(_exeBytes).toString();

Json _windowsFile({String fileName = 'my-store-1.0.1+2-windows-x64-setup.exe', String? sha = '', int? size}) => {
      'id': 99,
      'fileName': fileName,
      'size': size ?? _exeBytes.length,
      'sha256': sha == '' ? _exeSha : sha,
    };

Json _release({
  String version = '1.0.1',
  int build = 2,
  String? sha,
  List<String> abis = const ['arm64-v8a', 'armeabi-v7a', 'universal'],
  Json? windows,
}) =>
    {
      'version': version,
      'buildNumber': build,
      'tag': 'v$version',
      'title': 'My Store $version',
      'notes': '- Faster sync',
      'publishedAt': '2026-10-12T10:00:00Z',
      'minSupportedVersion': null,
      'apks': [
        for (final (i, abi) in abis.indexed)
          {'id': 10 + i, 'abi': abi, 'fileName': 'my-store-$version+$build-$abi.apk', 'size': _apkBytes.length, 'sha256': sha ?? _apkSha},
      ],
      'windows': ?windows,
    };

typedef Json = Map<String, dynamic>;

/// The API (`/app/releases/...`).
class _Api implements HttpClientAdapter {
  _Api(this.release);
  Json? release;
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add('${options.method} ${options.path}${options.queryParameters.isEmpty ? '' : '?${Uri(queryParameters: options.queryParameters).query}'}');
    // The browser download (the Windows installer): a redirect to storage.
    if (options.path.endsWith('/download')) {
      return ResponseBody.fromString('', 302, headers: {
        'location': ['https://storage.test/setup'],
      });
    }
    final body = options.path.endsWith('/download-url') ? {'url': 'https://storage.test/apk', 'expiresAt': '2026-10-12T10:05:00Z'} : release;
    return ResponseBody.fromString(jsonEncode({'data': body}), 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

/// GitHub's asset storage: honours Range, and can drop the connection once.
class _Storage implements HttpClientAdapter {
  int? dropAfterBytes;
  Uint8List file = _apkBytes;
  final ranges = <String?>[];
  final urls = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final range = options.headers['Range'] as String?;
    ranges.add(range);
    urls.add(options.uri.toString());
    final start = range == null ? 0 : int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)![1]!);
    final bytes = file.sublist(start);
    final drop = dropAfterBytes;
    dropAfterBytes = null;
    Stream<Uint8List> stream() async* {
      if (drop == null) {
        yield bytes;
        return;
      }
      yield bytes.sublist(0, drop);
      throw const SocketException('Connection reset by peer');
    }

    return ResponseBody(stream(), range == null ? 200 : 206);
  }

  @override
  void close({bool force = false}) {}
}

class _Installer extends ApkInstaller {
  _Installer(this.dir);
  final Directory dir;
  String? source;
  bool canInstall = true;
  String packageNameInApk = _package;
  bool? sameSigner = true;
  final installed = <String>[];
  int settingsOpened = 0;

  /// The tests run on any host: Android unless a test says Windows.
  bool windows = false;

  @override
  bool get isWindows => windows;
  @override
  bool get supported => true;
  @override
  Future<String?> installSource() async => source;
  @override
  Future<bool> canInstallPackages() async => canInstall;
  @override
  Future<bool> openInstallSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<ApkInspection> inspect(String path) async {
    final bytes = await File(path).readAsBytes();
    return ApkInspection(sha256: sha256.convert(bytes).toString(), packageName: packageNameInApk, versionCode: 2, sameSigner: sameSigner);
  }

  @override
  Future<bool> install(String path) async {
    installed.add(path);
    return true;
  }

  @override
  Future<List<String>> supportedAbis() async => ['arm64-v8a', 'armeabi-v7a', 'armeabi'];
  @override
  Future<String> packageName() async => _package;
  @override
  Future<Directory> downloadDir() async => Directory('${dir.path}/updates');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('release helpers', () {
    test('isNewerBuild compares versions, then builds', () {
      expect(isNewerBuild('1.0.1+2', '1.0.0+1'), isTrue);
      expect(isNewerBuild('1.0.0+3', '1.0.0+2'), isTrue);
      expect(isNewerBuild('1.0.0+2', '1.0.0+2'), isFalse);
      expect(isNewerBuild('1.0.0', '1.0.0+2'), isFalse);
      expect(isNewerBuild('0.9.9+50', '1.0.0+1'), isFalse);
      expect(isNewerBuild('1.10.0+1', '1.9.9+9'), isTrue);
    });

    test('picks the APK for the preferred ABI, else universal', () {
      final release = AppRelease.fromJson(_release());
      expect(release.apkFor(['arm64-v8a', 'armeabi-v7a'])?.abi, 'arm64-v8a');
      expect(release.apkFor(['x86_64'])?.abi, 'universal');
      expect(AppRelease.fromJson(_release(abis: ['arm64-v8a'])).apkFor(['x86_64']), isNull);
      expect(release.label, '1.0.1+2');
    });
  });

  group('Google sign-in errors', () {
    test('a "[16] Account reauth failed" cancellation is a setup problem, a plain cancel is not', () {
      expect(isGoogleMisconfigured(const GoogleSignInException(code: GoogleSignInExceptionCode.canceled, description: '[16] Account reauth failed.')), isTrue);
      expect(isGoogleMisconfigured(const GoogleSignInException(code: GoogleSignInExceptionCode.clientConfigurationError)), isTrue);
      expect(isGoogleMisconfigured(const GoogleSignInException(code: GoogleSignInExceptionCode.canceled)), isFalse);
      expect(isGoogleMisconfigured(const GoogleSignInException(code: GoogleSignInExceptionCode.canceled, description: 'User cancelled the selector')), isFalse);
    });

    test('"[28444] Developer console is not set up correctly" (wrong server client ID) is a setup problem', () {
      expect(isGoogleMisconfigured(const GoogleSignInException(code: GoogleSignInExceptionCode.unknownError, description: '[28444] Developer console is not set up correctly.')), isTrue);
      expect(isGoogleMisconfigured(const GoogleSignInException(code: GoogleSignInExceptionCode.unknownError, description: 'Network error')), isFalse);
    });

    test('details name the code and Android\'s message for a screenshot', () {
      expect(googleErrorDetails(const GoogleSignInException(code: GoogleSignInExceptionCode.canceled, description: '[16] Account reauth failed. ')),
          'canceled · [16] Account reauth failed.');
      expect(googleErrorDetails(const GoogleSignInException(code: GoogleSignInExceptionCode.providerConfigurationError)), 'providerConfigurationError');
    });
  });

  group('AppUpdateController', () {
    late Directory dir;
    late _Api api;
    late _Storage storage;
    late _Installer installer;
    late ProviderContainer container;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('app_update_test');
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      api = _Api(_release());
      storage = _Storage();
      installer = _Installer(dir);
      AppUpdateController.dioFactory = () => Dio()..httpClientAdapter = storage;
      AppUpdateController.retryDelay = (_) => Duration.zero;
      container = ProviderContainer(overrides: [
        preferencesProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(TokenStore()),
        deviceProfileProvider.overrideWithValue(_device),
        apiClientProvider.overrideWithValue(ApiClient(tokens: TokenStore(), device: _device, adapter: api)),
        apkInstallerProvider.overrideWithValue(installer),
      ]);
    });

    tearDown(() async {
      container.dispose();
      await dir.delete(recursive: true);
    });

    UpdateState state() => container.read(appUpdateProvider);
    AppUpdateController updater() => container.read(appUpdateProvider.notifier);

    test('finds a newer release and the APK for this phone', () async {
      await updater().check();
      expect(state().phase, UpdatePhase.available);
      expect(state().apk?.abi, 'arm64-v8a');
      expect(state().received, 0);
    });

    test('up to date when nothing newer is published, or nothing at all', () async {
      api.release = _release(version: '1.0.0', build: 1);
      await updater().check();
      expect(state().phase, UpdatePhase.upToDate);

      api.release = null;
      await updater().check();
      expect(state().phase, UpdatePhase.upToDate);
    });

    test('Play installs update through the store', () async {
      installer.source = 'com.android.vending';
      await updater().check();
      expect(state().phase, UpdatePhase.managedByStore);
      expect(api.requests, isEmpty);
    });

    test('downloads, verifies and opens the installer', () async {
      await updater().check();
      await updater().downloadAndInstall();

      expect(state().phase, UpdatePhase.installing);
      expect(installer.installed, hasLength(1));
      expect(await File(installer.installed.single).readAsBytes(), _apkBytes);
      expect(api.requests, contains('POST /app/releases/latest/apks/10/download-url'));
    });

    test('resumes a dropped download from the bytes on disk with a fresh link', () async {
      storage.dropAfterBytes = 20_000;
      await updater().check();
      await updater().downloadAndInstall();

      expect(state().phase, UpdatePhase.installing);
      expect(storage.ranges, [null, 'bytes=20000-']);
      expect(api.requests.where((r) => r.endsWith('/download-url')), hasLength(2));
      expect(await File(installer.installed.single).readAsBytes(), _apkBytes);
    });

    test('deletes a download whose checksum does not match', () async {
      api.release = _release(sha: 'f' * 64);
      await updater().check();
      await updater().downloadAndInstall();

      expect(state().phase, UpdatePhase.failed);
      expect(state().failure, UpdateFailure.corrupted);
      expect(installer.installed, isEmpty);
      expect(await Directory('${dir.path}/updates').list().toList(), isEmpty);
    });

    test('refuses an APK signed with another key or for another app', () async {
      installer.sameSigner = false;
      await updater().check();
      await updater().downloadAndInstall();
      expect(state().failure, UpdateFailure.untrusted);

      installer
        ..sameSigner = true
        ..packageNameInApk = 'com.example.other';
      await updater().check();
      await updater().downloadAndInstall();
      expect(state().failure, UpdateFailure.untrusted);
      expect(installer.installed, isEmpty);
    });

    test('asks for the install permission, then installs on return', () async {
      installer.canInstall = false;
      await updater().check();
      await updater().downloadAndInstall();
      expect(state().phase, UpdatePhase.needsPermission);

      await updater().openInstallSettings();
      expect(installer.settingsOpened, 1);
      await updater().onResumed();
      expect(state().phase, UpdatePhase.needsPermission);

      installer.canInstall = true;
      await updater().onResumed();
      expect(state().phase, UpdatePhase.installing);
      expect(installer.installed, hasLength(1));

      // Backed out of the system installer: offer the install again.
      await updater().onResumed();
      expect(state().phase, UpdatePhase.readyToInstall);
    });

    test('re-verifies a finished download from an earlier session instead of downloading again', () async {
      await updater().check();
      await updater().downloadAndInstall();
      final requestsBefore = storage.ranges.length;

      container.invalidate(appUpdateProvider);
      await updater().check();
      expect(state().phase, UpdatePhase.available);
      expect(state().received, _apkBytes.length);
      await updater().downloadAndInstall();

      expect(storage.ranges.length, requestsBefore);
      expect(state().phase, UpdatePhase.installing);
    });

    test('startup clean-up removes downloads that are no longer newer', () async {
      final updates = await Directory('${dir.path}/updates').create();
      final old = await File('${updates.path}/my-store-1.0.0+1-arm64-v8a.apk').create();
      final next = await File('${updates.path}/my-store-1.0.1+2-arm64-v8a.apk.part').create();
      await AppUpdateController.cleanUpDownloads(installer, '1.0.0+1');
      expect(await old.exists(), isFalse);
      expect(await next.exists(), isTrue);
    });

    group('on Windows', () {
      setUp(() {
        installer.windows = true;
        storage.file = _exeBytes;
        api.release = _release(windows: _windowsFile());
      });

      test('downloads the installer through the download redirect, checks it and runs it', () async {
        await updater().check();
        expect(state().phase, UpdatePhase.available);
        expect(state().apk?.isWindows, isTrue);
        expect(state().apk?.size, _exeBytes.length);

        await updater().downloadAndInstall();
        expect(state().phase, UpdatePhase.installing);
        final path = installer.installed.single;
        expect(path, endsWith('my-store-1.0.1+2-windows-x64.exe'));
        expect(await File(path).readAsBytes(), _exeBytes);
        expect(api.requests, contains('GET /app/releases/latest/download?platform=windows'));
        expect(api.requests.where((r) => r.endsWith('/download-url')), isEmpty);
        expect(storage.urls, ['https://storage.test/setup']);
      });

      test('never runs an installer without a checksum, with a wrong one, or that is not a program', () async {
        api.release = _release(windows: _windowsFile(sha: null));
        await updater().check();
        await updater().downloadAndInstall();
        expect(state().failure, UpdateFailure.untrusted);

        api.release = _release(windows: _windowsFile(sha: 'f' * 64));
        await updater().check();
        await updater().downloadAndInstall();
        expect(state().failure, UpdateFailure.corrupted);

        final notExe = Uint8List.fromList(List.generate(30_000, (i) => i % 13));
        storage.file = notExe;
        api.release = _release(windows: _windowsFile(sha: sha256.convert(notExe).toString(), size: notExe.length));
        await updater().check();
        await updater().downloadAndInstall();
        expect(state().failure, UpdateFailure.corrupted);

        expect(installer.installed, isEmpty);
        expect(await Directory('${dir.path}/updates').list().toList(), isEmpty);
      });

      test('a release with only the zip, or no Windows file, has nothing to install', () async {
        api.release = _release(windows: _windowsFile(fileName: 'my-store-1.0.1+2-windows-x64.zip'));
        await updater().check();
        expect(state().phase, UpdatePhase.upToDate);

        api.release = _release();
        await updater().check();
        expect(state().phase, UpdatePhase.upToDate);
      });

      test('runs setup silently and asks it to reopen My Store', () {
        expect(ApkInstaller.windowsInstallerArgs, containsAll(['/SILENT', '/RELAUNCH=1']));
      });
    });
  });
}
