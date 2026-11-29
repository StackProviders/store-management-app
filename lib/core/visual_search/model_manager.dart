import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_exception.dart';
import '../providers.dart';
import '../utils/version.dart';
import 'model_integrity.dart';
import 'model_manifest.dart';
import 'native_health.dart';

/// Installs the optional visual-search model, and nothing else
/// (docs/VISUAL_SEARCH.md §3.3).
///
/// Nothing in this file runs at startup: the provider is only built when the
/// visual-search sheet is opened, and even then it reads one preference key —
/// no network, no model file, no ONNX session. The download starts only from
/// [VisualModelController.download], which only the user's tap calls.

enum VisualModelPhase {
  /// This build has no manifest configured, so there is no on-device model to
  /// install. Photo search uses the server endpoint, as it always has.
  unavailable,
  notInstalled,
  checking,
  downloading,
  verifying,
  installing,
  ready,

  /// Installed and usable, and the manifest offers a newer version. Still only
  /// the user decides to take it.
  updateAvailable,
  failed,
}

enum ModelFailure {
  network,

  /// The manifest host answered, but not with a usable manifest.
  manifest,
  server,
  storage,

  /// Checksum or size mismatch: the bytes are not the artifact.
  corrupted,

  /// The runtime could not load a file that passed its checksum.
  runtime,
}

class VisualModelState {
  const VisualModelState({
    this.phase = VisualModelPhase.notInstalled,
    this.installed,
    this.available,
    this.received = 0,
    this.failure,
  });

  final VisualModelPhase phase;

  /// The verified model on disk, if any. Kept across a failed update, which is
  /// what makes rollback a no-op.
  final ModelInstallation? installed;

  /// The manifest last fetched — what a download or update would install.
  final ModelManifest? available;
  final int received;
  final ModelFailure? failure;

  /// What the model that is being (or would be) installed weighs.
  int get totalBytes => available?.sizeBytes ?? installed?.manifest.sizeBytes ?? 0;

  double? get progress => totalBytes > 0 ? (received / totalBytes).clamp(0, 1).toDouble() : null;

  bool get busy =>
      phase == VisualModelPhase.checking ||
      phase == VisualModelPhase.downloading ||
      phase == VisualModelPhase.verifying ||
      phase == VisualModelPhase.installing;

  /// Ready to embed images: a verified model is on disk.
  bool get usable => installed != null && (phase == VisualModelPhase.ready || phase == VisualModelPhase.updateAvailable);

  VisualModelState copyWith({
    VisualModelPhase? phase,
    ModelInstallation? installed,
    ModelManifest? available,
    int? received,
    ModelFailure? failure,
    bool clearInstalled = false,
    bool clearAvailable = false,
  }) =>
      VisualModelState(
        phase: phase ?? this.phase,
        installed: clearInstalled ? null : (installed ?? this.installed),
        available: clearAvailable ? null : (available ?? this.available),
        received: received ?? this.received,
        failure: failure,
      );
}

final modelStorageProvider = Provider<ModelStorage>((ref) => const ModelStorage());

/// Overridden in tests with a fake manifest host.
///
/// Off in the browser: the model, its index and ONNX Runtime all live in
/// files, so photo search there goes to the server, as it does in a build
/// with no model.
final visualModelConfigProvider =
    Provider<VisualModelConfig>((ref) => kIsWeb ? VisualModelConfig.disabled : VisualModelConfig.fromEnv());

class VisualModelController extends Notifier<VisualModelState> {
  /// `visualModel.` keys describe the device, not the signed-in user, so
  /// `wipeLocalData` leaves them alone: signing out must not throw away a model
  /// the shop already paid data for.
  static const _installedKey = 'visualModel.installed';
  static const _checkedKey = 'visualModel.checkedAt';

  /// How long an installed model goes before the manifest is looked at again.
  static const _checkInterval = Duration(hours: 24);

  /// Plain client for the manifest and the artifact: no API base URL, no
  /// auth, no store header. Replaced in tests.
  @visibleForTesting
  static Dio Function() dioFactory = () => Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60),
        followRedirects: true,
        maxRedirects: 3,
      ));

  @visibleForTesting
  static Duration Function(int attempt) retryDelay = (attempt) => Duration(seconds: attempt * 2);

  CancelToken? _download;

  /// Set by [cancelDownload]. A tap on Cancel can land before the request is
  /// even open — the token does not exist yet — so the flag is what actually
  /// stops the download, and the token only interrupts a stream in flight.
  bool _cancelRequested = false;
  Dio? _dio;
  VisualModelConfig _config = VisualModelConfig.disabled;

  ModelStorage get _storage => ref.read(modelStorageProvider);
  Dio get _client => _dio ??= dioFactory();

  @override
  VisualModelState build() {
    ref.onDispose(() {
      _download?.cancel();
      _dio?.close(force: true);
    });
    _config = ref.watch(visualModelConfigProvider);
    if (!_config.enabled) return const VisualModelState(phase: VisualModelPhase.unavailable);

    // One synchronous preference read — the whole cost of opening the sheet
    // when nothing is installed.
    final stored = ref.read(preferencesProvider).getString(_installedKey);
    final installation = stored == null ? null : _readInstallation(stored);
    if (installation == null) return const VisualModelState();

    // This model has already taken the process down on this device. Loading it
    // again would do it once more, before the user could reach any control to
    // stop it — the sheet starts indexing by itself the moment a model is
    // usable. Report it as the runtime failure it is and leave the server
    // search working; "Remove AI model", or downloading again, clears this.
    final health = ref.read(nativeModelHealthProvider);
    // Read before reconciling, not after: reconcile() is what turns the mark
    // into a number, and asking it afterwards invites the same race it fixes.
    final givenUp = health.givenUp;
    unawaited(health.reconcile());
    if (givenUp) {
      return VisualModelState(
        phase: VisualModelPhase.failed,
        installed: installation,
        available: installation.manifest,
        failure: ModelFailure.runtime,
      );
    }

    // Confirm the file is still there (and the right size) in the background;
    // the sheet shows "Ready" meanwhile, which is true unless the OS deleted it.
    Future<void>(() => _confirmOnDisk(installation));
    return VisualModelState(phase: VisualModelPhase.ready, installed: installation, available: installation.manifest);
  }

  ModelInstallation? _readInstallation(String stored) {
    try {
      final json = jsonDecode(stored);
      return json is Map ? ModelInstallation.fromJson(Map<String, dynamic>.from(json)) : null;
    } catch (_) {
      return null;
    }
  }

  /// A cheap existence + size check. The full checksum is not re-run on every
  /// open (it would read 44 MiB before the first photo); [verifyInstalled]
  /// does that, and the runtime failing to load a model triggers it.
  Future<void> _confirmOnDisk(ModelInstallation installation) async {
    try {
      final file = File(installation.path);
      if (await file.exists() && await file.length() == installation.manifest.sizeBytes) return;
    } catch (_) {
      // Fall through: an unreadable model is a missing model.
    }
    await _forget(installation, ModelFailure.corrupted);
  }

  /// Re-hashes the installed model. Called when the runtime refuses to load it,
  /// so a model corrupted on disk is cleared instead of failing forever.
  Future<bool> verifyInstalled() async {
    final installation = state.installed;
    if (installation == null) return false;
    bool ok;
    try {
      ok = await ModelIntegrity.matches(File(installation.path), installation.manifest);
    } catch (_) {
      ok = false;
    }
    if (!ok) await _forget(installation, ModelFailure.corrupted);
    return ok;
  }

  /// The runtime could not create a session from a file that is byte-correct:
  /// the artifact does not suit this device, which a re-download cannot fix.
  Future<void> reportRuntimeFailure() async {
    if (await verifyInstalled() && ref.mounted) {
      state = state.copyWith(phase: VisualModelPhase.failed, failure: ModelFailure.runtime);
    }
  }

  Future<void> _forget(ModelInstallation installation, ModelFailure failure) async {
    await ref.read(preferencesProvider).remove(_installedKey);
    try {
      await _storage.deleteModel(installation.manifest.modelId);
    } catch (_) {}
    if (!ref.mounted) return;
    state = VisualModelState(
      phase: VisualModelPhase.notInstalled,
      available: installation.manifest,
      failure: failure,
    );
  }

  /// Fetches the manifest so the UI can say what a download costs, and whether
  /// an update exists. Never starts a download.
  ///
  /// With a model already installed this is throttled to once a day unless
  /// [force] is set, so the feature costs no background data.
  Future<void> check({bool force = false}) async {
    if (state.phase == VisualModelPhase.unavailable || state.busy) return;
    final prefs = ref.read(preferencesProvider);
    final installed = state.installed;
    final health = ref.read(nativeModelHealthProvider);
    // The once-a-day throttle exists so an installed, working model costs no
    // background data. A model this device has died on is neither: checking is
    // the only way a replacement artifact can reach it, so it always checks.
    if (installed != null && !force && !health.givenUp) {
      final last = DateTime.tryParse(prefs.getString(_checkedKey) ?? '');
      if (last != null && DateTime.now().difference(last) < _checkInterval) return;
    }

    state = state.copyWith(phase: VisualModelPhase.checking, failure: null);
    try {
      final manifest = await _fetchManifest();
      await prefs.setString(_checkedKey, DateTime.now().toIso8601String());
      if (!ref.mounted) return;
      final current = state.installed;
      final newer = current != null && compareVersions(manifest.version, current.manifest.version) > 0;
      // A model this device has already died on stays refused — a check must
      // not quietly hand it back as "ready" — but the manifest is recorded
      // anyway. That is how a *different* artifact reaches the retry button,
      // and it is the only way the user is ever offered one that might work.
      final givenUp = health.givenUp;
      state = state.copyWith(
        phase: givenUp
            ? VisualModelPhase.failed
            : (current == null
                ? VisualModelPhase.notInstalled
                : (newer ? VisualModelPhase.updateAvailable : VisualModelPhase.ready)),
        available: manifest,
        failure: givenUp ? ModelFailure.runtime : null,
      );
    } catch (error) {
      if (!ref.mounted) return;
      // A manifest that cannot be read never un-installs a working model.
      state = state.installed != null
          ? state.copyWith(phase: VisualModelPhase.ready, failure: null)
          : state.copyWith(phase: VisualModelPhase.failed, failure: _classify(error));
    }
  }

  Future<ModelManifest> _fetchManifest() async {
    final builtIn = _config.builtIn;
    if (!_config.remote) {
      // Nothing hosted: use the manifest this build carries. Nothing to fetch
      // and nothing to re-validate — it was written here, not received.
      if (builtIn == null) {
        throw const ModelManifestException(ModelRejection.malformed, 'no manifest configured');
      }
      return builtIn;
    }

    try {
      final response = await _client.get<dynamic>(
        _config.manifestUrl,
        options: Options(responseType: ResponseType.json),
      );
      final body = response.data;
      final json = body is Map
          ? Map<String, dynamic>.from(body)
          : (body is String ? Map<String, dynamic>.from(jsonDecode(body) as Map) : null);
      if (json == null) {
        throw const ModelManifestException(ModelRejection.malformed, 'manifest is not a JSON object');
      }
      final device = ref.read(deviceProfileProvider);
      return ModelManifest.parse(
        json,
        allowedHosts: _config.allowedHosts,
        appVersion: device.appVersion,
        platform: device.platform,
      );
    } catch (error) {
      // The hosted manifest only gets to *change* which model is used. It is
      // not something photo search depends on being reachable: no server, a
      // captive portal, or a file nobody has deployed yet all fall back to the
      // manifest compiled into this build. A hosted manifest that is present
      // but refused (wrong host, bad checksum, unsupported preprocessing) is
      // a different thing and is reported, so a mistake there is visible
      // rather than silently ignored.
      if (builtIn != null && error is! ModelManifestException) return builtIn;
      rethrow;
    }
  }

  /// Download → verify → install. The only path that writes a model, and the
  /// only one the UI calls from a button.
  ///
  /// An interrupted download resumes from the bytes already staged, and an
  /// update installs beside the current model: the model in use is replaced
  /// only once the new one is verified on disk.
  Future<void> download() async {
    if (state.phase == VisualModelPhase.unavailable || state.busy) return;
    _cancelRequested = false;
    // Asking for the model again is the user overruling a previous verdict
    // that it kills this device, so the count of deaths starts over.
    final afterRuntimeFailure = state.failure == ModelFailure.runtime;
    await ref.read(nativeModelHealthProvider).forgive();
    // After a runtime failure the manifest is read again rather than reused.
    // That failure means this device could not run the artifact, and the
    // answer to it is a *different* artifact — which arrives as a change to
    // the hosted manifest. Reusing the copy already in hand would download
    // the very file that just brought the app down.
    var manifest = afterRuntimeFailure ? null : state.available;
    if (manifest == null) {
      state = state.copyWith(phase: VisualModelPhase.checking, failure: null);
      try {
        manifest = await _fetchManifest();
        // This *was* the daily check, so it does not need repeating.
        await ref.read(preferencesProvider).setString(_checkedKey, DateTime.now().toIso8601String());
      } catch (error) {
        if (!ref.mounted) return;
        state = state.copyWith(phase: _idlePhase(), failure: _classify(error));
        return;
      }
      if (!ref.mounted) return;
      state = state.copyWith(available: manifest);
    }

    final staged = await _storage.stagingFile(manifest.modelId, manifest.version);
    state = state.copyWith(
      phase: VisualModelPhase.downloading,
      received: await _storage.stagedBytes(manifest),
      failure: null,
    );
    try {
      await _streamTo(staged, manifest);
    } catch (error) {
      if (!ref.mounted) return;
      final cancelled = error is _DownloadCancelled || (error is DioException && CancelToken.isCancel(error));
      state = cancelled
          // The partial file stays; the next tap resumes it.
          ? state.copyWith(phase: _idlePhase(), failure: null)
          : state.copyWith(phase: VisualModelPhase.failed, failure: _classify(error));
      return;
    }

    state = state.copyWith(phase: VisualModelPhase.verifying, received: manifest.sizeBytes);
    bool verified;
    try {
      verified = await ModelIntegrity.matches(staged, manifest);
    } catch (_) {
      verified = false;
    }
    if (!verified) {
      // Not the artifact the manifest describes: throw the bytes away rather
      // than install something unknown.
      await _storage.deleteStaging(manifest.modelId, manifest.version);
      if (!ref.mounted) return;
      state = state.copyWith(phase: _idlePhase(), received: 0, failure: ModelFailure.corrupted);
      return;
    }

    state = state.copyWith(phase: VisualModelPhase.installing);
    try {
      final target = await _storage.installedFile(manifest.modelId, manifest.version);
      final installed = await ModelIntegrity.install(staged, target);
      final installation = ModelInstallation(manifest: manifest, path: installed.path, installedAt: DateTime.now());
      // Written last: until this key exists, the previous model is still the
      // installed one, so a crash mid-install changes nothing.
      await ref.read(preferencesProvider).setString(_installedKey, jsonEncode(installation.toJson()));
      await _storage.pruneVersions(manifest.modelId, keep: manifest.version);
      if (!ref.mounted) return;
      state = VisualModelState(
        phase: VisualModelPhase.ready,
        installed: installation,
        available: manifest,
        received: manifest.sizeBytes,
      );
    } catch (error) {
      if (!ref.mounted) return;
      // The old model (if any) is untouched and still recorded, so this is the
      // rollback: nothing to undo.
      state = state.copyWith(phase: VisualModelPhase.failed, failure: _classify(error));
    }
  }

  /// Stop the download. The partial file is kept and resumed on the next tap.
  void cancelDownload() {
    _cancelRequested = true;
    _download?.cancel();
  }

  /// Give up on this download completely and remove the partial file.
  Future<void> discardDownload() async {
    cancelDownload();
    final manifest = state.available;
    if (manifest != null) await _storage.deleteStaging(manifest.modelId, manifest.version);
    if (!ref.mounted) return;
    state = state.copyWith(phase: _idlePhase(), received: 0, failure: null);
  }

  /// Deletes the installed model and its files. Only the user asks for this.
  Future<void> removeModel() async {
    _download?.cancel();
    await ref.read(nativeModelHealthProvider).forgive();
    final installation = state.installed;
    final prefs = ref.read(preferencesProvider);
    await prefs.remove(_installedKey);
    await prefs.remove(_checkedKey);
    if (installation != null) {
      try {
        await _storage.deleteModel(installation.manifest.modelId);
      } catch (_) {}
    }
    if (!ref.mounted) return;
    state = VisualModelState(
      phase: VisualModelPhase.notInstalled,
      available: installation?.manifest ?? state.available,
    );
  }

  VisualModelPhase _idlePhase() {
    if (state.installed == null) return VisualModelPhase.notInstalled;
    final available = state.available;
    return available != null && compareVersions(available.version, state.installed!.manifest.version) > 0
        ? VisualModelPhase.updateAvailable
        : VisualModelPhase.ready;
  }

  /// Streams the artifact into [staged], resuming with a `Range` request and
  /// retrying a dropped connection from where the file stopped.
  Future<void> _streamTo(File staged, ModelManifest manifest) async {
    await staged.parent.create(recursive: true);
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

    for (var attempt = 1;; attempt++) {
      if (_cancelRequested) throw const _DownloadCancelled();
      final start = await _storage.stagedBytes(manifest);
      if (start == manifest.sizeBytes) return;
      _download = CancelToken();
      try {
        final response = await _client.get<ResponseBody>(
          manifest.downloadUrl,
          cancelToken: _download,
          options: Options(
            responseType: ResponseType.stream,
            headers: {if (start > 0) 'Range': 'bytes=$start-'},
            validateStatus: (status) => status == 200 || status == 206,
          ),
        );
        // A 200 to a range request means the whole file came again.
        final append = start > 0 && response.statusCode == 206;
        var received = append ? start : 0;
        final sink = staged.openWrite(mode: append ? FileMode.append : FileMode.write);
        try {
          await for (final chunk in response.data!.stream) {
            sink.add(chunk);
            received += chunk.length;
            if (received > manifest.sizeBytes) {
              throw const FileSystemException('The download is larger than the manifest says');
            }
            final now = DateTime.now();
            if (now.difference(lastEmit) > const Duration(milliseconds: 200)) {
              lastEmit = now;
              if (ref.mounted) state = state.copyWith(received: received);
            }
          }
        } finally {
          await sink.close();
        }
        if (received != manifest.sizeBytes) {
          throw const FileSystemException('The download ended early');
        }
        return;
      } catch (error) {
        final fatal = error is _DownloadCancelled ||
            (error is DioException && CancelToken.isCancel(error)) ||
            ModelIntegrity.isOutOfSpace(error);
        if (fatal || attempt >= 3) rethrow;
        await Future<void>.delayed(retryDelay(attempt));
      }
    }
  }

  static ModelFailure _classify(Object error) {
    if (error is ModelManifestException) return ModelFailure.manifest;
    if (error is _DownloadCancelled) return ModelFailure.network;
    if (ModelIntegrity.isOutOfSpace(error)) return ModelFailure.storage;
    if (error is FileSystemException) return ModelFailure.storage;
    if (error is DioException) {
      final api = ApiException.from(error);
      return api.isNetwork ? ModelFailure.network : ModelFailure.server;
    }
    if (error is IOException || error is TimeoutException) return ModelFailure.network;
    if (error is FormatException) return ModelFailure.manifest;
    return ModelFailure.server;
  }
}

/// The user cancelled. Not a failure, and never retried.
class _DownloadCancelled implements Exception {
  const _DownloadCancelled();
}

final visualModelProvider =
    NotifierProvider<VisualModelController, VisualModelState>(VisualModelController.new);

/// The installed model, or null when there is nothing to embed with. Watched by
/// the embedder and the index so both react to an install or a removal.
final installedVisualModelProvider = Provider<ModelInstallation?>((ref) {
  final state = ref.watch(visualModelProvider);
  return state.usable ? state.installed : null;
});
