import '../config/env.dart';
import '../utils/json.dart';
import '../utils/version.dart';

/// The remote description of a visual-search model, and what the app refuses
/// to install (docs/VISUAL_SEARCH.md §4).
///
/// Nothing here is a default anyone should ship: the manifest lives on a
/// configured HTTPS host and is generated from the artifact actually hosted
/// (`tool/make_visual_model_manifest.py`), so the checksum and size always
/// describe that file.

/// Why a manifest or a download was turned down. Each maps to one sentence in
/// the UI; none of them is ever swallowed silently.
enum ModelRejection {
  /// Required fields missing, or a number that cannot be one.
  malformed,

  /// `modelId` / `version` that cannot be a path segment.
  unsafeName,

  /// Not https, or a host outside the allow-list.
  untrustedHost,

  /// The app is older than `minimumAppVersion`.
  appTooOld,

  /// The artifact is for another platform.
  wrongPlatform,

  /// The manifest asks for a pixel pipeline this app version does not
  /// implement. Embedding with the wrong pipeline would produce vectors that
  /// look fine and match nothing, so it is refused outright.
  unsupportedPreprocessing,
}

class ModelManifestException implements Exception {
  const ModelManifestException(this.reason, [this.detail]);

  final ModelRejection reason;

  /// Developer-facing context. Never contains a token or a user's data, and is
  /// not shown to the user — the UI maps [reason] to a translated sentence.
  final String? detail;

  @override
  String toString() => 'ModelManifestException(${reason.name}${detail == null ? '' : ': $detail'})';
}

/// Cosine-similarity floor for a confident "same product" match.
///
/// 0.5 is not a guess: it is `MATCH_THRESHOLD` from the server's
/// `lib/embedding-model.ts`, calibrated on this catalog, where different
/// products score ~0.03–0.12. A manifest may override it; the value is clamped
/// so a bad manifest cannot turn matching off or make it accept anything.
const double defaultMatchThreshold = 0.5;

/// Where the manifest comes from and which hosts the artifact may come from.
///
/// Read from [Env] in the running app; a provider so tests (and a future
/// remote switch) can supply their own without a rebuild.
class VisualModelConfig {
  const VisualModelConfig({required this.manifestUrl, required this.allowedHosts, this.builtIn});

  /// On-device search off altogether: photo search stays on the server,
  /// exactly as it behaved before the feature existed. Nothing configures this
  /// any more — it is what tests use to exercise the server-only path.
  static const disabled = VisualModelConfig(manifestUrl: '', allowedHosts: {});

  final String manifestUrl;

  /// Every host a download may come from. The manifest's own host is always
  /// included.
  final Set<String> allowedHosts;

  /// The manifest this build carries, used when no URL is configured.
  final ModelManifest? builtIn;

  factory VisualModelConfig.fromEnv() {
    final url = Env.visualModelManifest;
    return VisualModelConfig(
      manifestUrl: url,
      allowedHosts: {
        ...Env.visualModelHosts,
        ?Uri.tryParse(url)?.host.toLowerCase(),
        // Where the built-in artifact lives, so a hosted manifest may point at
        // the same place without having to name the host again.
        ?Uri.tryParse(builtInVisualModelManifest.downloadUrl)?.host.toLowerCase(),
      }..removeWhere((host) => host.isEmpty),
      builtIn: builtInVisualModelManifest,
    );
  }

  /// A manifest is hosted somewhere and should be fetched. It wins over
  /// [builtIn], which is how a different model reaches apps already installed.
  bool get remote {
    final uri = Uri.tryParse(manifestUrl);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  bool get enabled => remote || builtIn != null;
}

/// The pixel pipeline this app implements (`image_preprocessor.dart`): shortest
/// edge to 8/7 of the crop, centre crop, x 1/255, ImageNet mean/std, NCHW.
/// Bump it whenever that changes — every stored vector then re-indexes itself.
const String visualPreprocessingVersion = '1';

/// Every pipeline version this build can produce vectors with.
const Set<String> supportedPreprocessingVersions = {visualPreprocessingVersion};

/// Execution providers a manifest may ask for. `CPU` is the default because it
/// is deterministic: a device that silently switches provider would produce
/// vectors in a slightly different space, which is why the provider is stored
/// in the index header and a change forces a re-index.
const Set<String> allowedProviders = {'CPU', 'XNNPACK', 'NNAPI', 'CORE_ML'};

/// `modelId` and `version` become directory names, so they may only hold
/// characters that cannot escape the models directory.
final _safeName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$');

bool isSafeModelName(String value) => _safeName.hasMatch(value) && !value.contains('..');

class ModelManifest {
  const ModelManifest({
    required this.modelId,
    required this.version,
    required this.downloadUrl,
    required this.sha256,
    required this.sizeBytes,
    required this.embeddingDimension,
    required this.inputWidth,
    required this.inputHeight,
    required this.preprocessingVersion,
    this.format = 'onnx',
    this.platform = 'any',
    this.inputName = 'pixel_values',
    this.outputName = 'last_hidden_state',
    this.minimumAppVersion,
    this.matchThreshold = defaultMatchThreshold,
    this.provider = 'CPU',
  });

  final String modelId;
  final String version;
  final String downloadUrl;

  /// Lowercase hex, 64 characters. Checked over the downloaded bytes before
  /// anything is installed.
  final String sha256;
  final int sizeBytes;

  /// Length of one embedding. A model whose probe inference returns anything
  /// else is rejected rather than trusted.
  final int embeddingDimension;
  final int inputWidth;
  final int inputHeight;

  /// Bumped whenever the pixel pipeline changes. A stored index built with a
  /// different value is thrown away, because its vectors are not comparable.
  final String preprocessingVersion;

  final String format;

  /// `android`, `ios`, `windows`… or `any`.
  final String platform;
  final String inputName;
  final String outputName;
  final String? minimumAppVersion;
  final double matchThreshold;

  /// ONNX Runtime execution provider, one of [allowedProviders]. Hardware
  /// acceleration is opt-in for the reason given there.
  final String provider;

  /// `dinov2-small/1.0.0` — what the index header stores and compares.
  String get key => '$modelId/$version';

  /// Reads and *validates* a manifest body. Throws [ModelManifestException]
  /// rather than returning something half-trusted.
  ///
  /// [allowedHosts] must already include the manifest's own host;
  /// [ModelManifestService] builds it from [Env.visualModelManifestUrl] and
  /// [Env.visualModelHosts].
  static ModelManifest parse(
    Json json, {
    required Set<String> allowedHosts,
    required String appVersion,
    required String platform,
  }) {
    final modelId = json.str('modelId');
    final version = json.str('version');
    if (modelId.isEmpty || version.isEmpty) {
      throw const ModelManifestException(ModelRejection.malformed, 'modelId/version missing');
    }
    if (!isSafeModelName(modelId) || !isSafeModelName(version)) {
      throw const ModelManifestException(ModelRejection.unsafeName);
    }

    final checksum = json.str('sha256').toLowerCase();
    final size = json.integer('sizeBytes');
    final dimension = json.integer('embeddingDimension');
    final width = json.integer('inputWidth');
    final height = json.integer('inputHeight');
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(checksum)) {
      throw const ModelManifestException(ModelRejection.malformed, 'sha256 is not 64 hex characters');
    }
    if (size <= 0 || dimension <= 0 || width <= 0 || height <= 0) {
      throw const ModelManifestException(ModelRejection.malformed, 'sizeBytes/dimension/input size must be positive');
    }

    final preprocessing = json.str('preprocessingVersion', visualPreprocessingVersion);
    if (!supportedPreprocessingVersions.contains(preprocessing)) {
      throw ModelManifestException(ModelRejection.unsupportedPreprocessing, preprocessing);
    }

    final provider = json.str('provider', 'CPU').toUpperCase();
    if (!allowedProviders.contains(provider)) {
      throw ModelManifestException(ModelRejection.malformed, 'unknown provider $provider');
    }

    final format = json.str('format', 'onnx').toLowerCase();
    if (format != 'onnx') {
      throw ModelManifestException(ModelRejection.malformed, 'unsupported format $format');
    }

    final target = json.str('platform', 'any').toLowerCase();
    if (target != 'any' && target != platform) {
      throw ModelManifestException(ModelRejection.wrongPlatform, target);
    }

    final minimum = json.strOrNull('minimumAppVersion');
    if (minimum != null && compareVersions(appVersion, minimum) < 0) {
      throw ModelManifestException(ModelRejection.appTooOld, minimum);
    }

    final url = Uri.tryParse(json.str('downloadUrl'));
    if (url == null || url.scheme != 'https' || url.host.isEmpty) {
      throw const ModelManifestException(ModelRejection.untrustedHost, 'downloadUrl must be https');
    }
    if (!allowedHosts.contains(url.host.toLowerCase())) {
      throw ModelManifestException(ModelRejection.untrustedHost, url.host);
    }

    return ModelManifest(
      modelId: modelId,
      version: version,
      downloadUrl: url.toString(),
      sha256: checksum,
      sizeBytes: size,
      embeddingDimension: dimension,
      inputWidth: width,
      inputHeight: height,
      preprocessingVersion: preprocessing,
      format: format,
      platform: target,
      inputName: json.str('inputName', 'pixel_values'),
      outputName: json.str('outputName', 'last_hidden_state'),
      minimumAppVersion: minimum,
      matchThreshold: json.dbl('minScore', defaultMatchThreshold).clamp(0.1, 0.99),
      provider: provider,
    );
  }

  Json toJson() => {
        'modelId': modelId,
        'version': version,
        'platform': platform,
        'format': format,
        'downloadUrl': downloadUrl,
        'sha256': sha256,
        'sizeBytes': sizeBytes,
        'embeddingDimension': embeddingDimension,
        'inputWidth': inputWidth,
        'inputHeight': inputHeight,
        'inputName': inputName,
        'outputName': outputName,
        'minimumAppVersion': minimumAppVersion,
        'preprocessingVersion': preprocessingVersion,
        'minScore': matchThreshold,
        'provider': provider,
      };

  /// Reads a manifest the app wrote itself (the installed record). Already
  /// validated when it was installed, so this is a plain read.
  static ModelManifest fromStoredJson(Json json) => ModelManifest(
        modelId: json.str('modelId'),
        version: json.str('version'),
        downloadUrl: json.str('downloadUrl'),
        sha256: json.str('sha256'),
        sizeBytes: json.integer('sizeBytes'),
        embeddingDimension: json.integer('embeddingDimension'),
        inputWidth: json.integer('inputWidth'),
        inputHeight: json.integer('inputHeight'),
        preprocessingVersion: json.str('preprocessingVersion', visualPreprocessingVersion),
        format: json.str('format', 'onnx'),
        platform: json.str('platform', 'any'),
        inputName: json.str('inputName', 'pixel_values'),
        outputName: json.str('outputName', 'last_hidden_state'),
        minimumAppVersion: json.strOrNull('minimumAppVersion'),
        matchThreshold: json.dbl('minScore', defaultMatchThreshold),
        provider: json.str('provider', 'CPU'),
      );
}

/// The model this build offers when nothing is configured.
///
/// fp32, not fp16, and that is the whole point of version 1.1.0. The half
/// precision artifact runs on Windows x64 and on an Android x86_64 emulator
/// and takes the **process** down on arm64 phones — a native crash, below
/// anything Dart can catch (docs/VISUAL_SEARCH.md §10). fp32 needs no fp16
/// kernels from the runtime, which is the one thing that differs between the
/// machines where it works and the ones where it does not. It costs 88 MB
/// instead of 44 MB; a model that crashes the app is not cheaper.
///
/// Not an invented default. These are the artifact measured in
/// docs/VISUAL_SEARCH.md §2.4 — the fp32 *reference* every other variant was
/// scored against — re-confirmed against the host it is fetched from: it
/// reports `X-Linked-Size: 88459888`, and for an LFS object the
/// `X-Linked-ETag` *is* the SHA-256, the one below. The weights are
/// Apache-2.0 and come straight from the model repo, so photo search needs
/// nothing hosted by this project to work.
///
/// Shipping it turns the **offer** on, not a download: nothing is fetched
/// until someone taps "Download AI model", exactly as §1 of that doc requires.
/// `VISUAL_MODEL_MANIFEST_URL` overrides it.
const ModelManifest builtInVisualModelManifest = ModelManifest(
  modelId: 'dinov2-small',
  version: '1.1.0',
  downloadUrl: 'https://huggingface.co/Xenova/dinov2-small/resolve/main/onnx/model.onnx',
  sha256: '83141175ec78b4ff9a2bb58a4c7c264ba0054d1c2e122e5a8114b79a8d4179ea',
  sizeBytes: 88459888,
  embeddingDimension: 384,
  inputWidth: 224,
  inputHeight: 224,
  preprocessingVersion: visualPreprocessingVersion,
);

/// The model this device has on disk, ready to load.
class ModelInstallation {
  const ModelInstallation({required this.manifest, required this.path, required this.installedAt});

  final ModelManifest manifest;

  /// Absolute path of the verified `model.onnx`.
  final String path;
  final DateTime installedAt;

  Json toJson() => {
        'manifest': manifest.toJson(),
        'path': path,
        'installedAt': installedAt.toUtc().toIso8601String(),
      };

  static ModelInstallation? fromJson(Json json) {
    final manifest = json.objOrNull('manifest');
    final path = json.strOrNull('path');
    if (manifest == null || path == null) return null;
    final parsed = ModelManifest.fromStoredJson(manifest);
    if (parsed.modelId.isEmpty || parsed.version.isEmpty || parsed.embeddingDimension <= 0) return null;
    return ModelInstallation(
      manifest: parsed,
      path: path,
      installedAt: json.date('installedAt') ?? DateTime.now(),
    );
  }
}
