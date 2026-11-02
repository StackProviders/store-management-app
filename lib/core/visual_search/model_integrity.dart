import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

import 'model_manifest.dart';

/// Where a downloaded model lives, how it is checked, and how it is put into
/// place without ever being half-installed (docs/VISUAL_SEARCH.md §3.3).
///
/// ```
/// <appSupport>/ai_models/<modelId>/
///   <version>/model.onnx      verified, immutable
///   .staging/<version>.part   resumable download — never the cache directory,
///                             which the OS may clear mid-download
/// ```
class ModelStorage {
  const ModelStorage();

  static const modelFileName = 'model.onnx';

  /// Overridden in tests so nothing touches the real application directory.
  @visibleForTesting
  static Future<Directory> Function()? supportDirOverride;

  Future<Directory> _support() async => (supportDirOverride ?? getApplicationSupportDirectory)();

  Future<Directory> modelsDir() async => Directory('${(await _support()).path}/ai_models');

  /// The directory for one model id. Both segments are validated by
  /// [isSafeModelName] before a manifest is accepted, so neither can escape.
  Future<Directory> modelDir(String modelId) async => Directory('${(await modelsDir()).path}/$modelId');

  Future<Directory> versionDir(String modelId, String version) async =>
      Directory('${(await modelDir(modelId)).path}/$version');

  Future<File> installedFile(String modelId, String version) async =>
      File('${(await versionDir(modelId, version)).path}/$modelFileName');

  Future<File> stagingFile(String modelId, String version) async =>
      File('${(await modelDir(modelId)).path}/.staging/$version.part');

  /// Bytes of a partial download already on disk, after discarding one that is
  /// longer than the artifact (a changed manifest, or a corrupted resume).
  Future<int> stagedBytes(ModelManifest manifest) async {
    final part = await stagingFile(manifest.modelId, manifest.version);
    if (!await part.exists()) return 0;
    final length = await part.length();
    if (length > manifest.sizeBytes) {
      await part.delete();
      return 0;
    }
    return length;
  }

  /// Deletes every version of [modelId] except [keep].
  Future<void> pruneVersions(String modelId, {required String keep}) async {
    try {
      final dir = await modelDir(modelId);
      if (!await dir.exists()) return;
      await for (final entity in dir.list()) {
        final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (entity is Directory && name != keep) await entity.delete(recursive: true);
      }
    } catch (_) {
      // Leftovers cost disk, not correctness; the next prune tries again.
    }
  }

  Future<void> deleteModel(String modelId) async {
    final dir = await modelDir(modelId);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<void> deleteStaging(String modelId, String version) async {
    final part = await stagingFile(modelId, version);
    try {
      if (await part.exists()) await part.delete();
    } catch (_) {}
  }
}

/// SHA-256 verification and atomic installation.
abstract final class ModelIntegrity {
  /// Hashes a file in 64 KiB chunks, so an 84 MiB model never becomes an 84 MiB
  /// allocation.
  static Future<String> sha256OfFile(File file) async {
    Digest? digest;
    final hasher = sha256.startChunkedConversion(
      ChunkedConversionSink<Digest>.withCallback((digests) => digest = digests.single),
    );
    await for (final chunk in file.openRead()) {
      hasher.add(chunk);
    }
    hasher.close();
    final result = digest;
    if (result == null) throw const FileSystemException('Could not hash the model file');
    return result.toString();
  }

  /// True when [file] is exactly the artifact [manifest] describes.
  static Future<bool> matches(File file, ModelManifest manifest) async {
    if (!await file.exists()) return false;
    if (await file.length() != manifest.sizeBytes) return false;
    return await sha256OfFile(file) == manifest.sha256;
  }

  /// Moves a verified [staged] file to its final path, creating the version
  /// directory. The rename is atomic on one filesystem, so no reader can ever
  /// observe a partial `model.onnx`.
  ///
  /// Windows cannot rename onto an existing file, so an existing target is
  /// removed first — it has already been replaced by a freshly verified
  /// download at that point.
  static Future<File> install(File staged, File target) async {
    await target.parent.create(recursive: true);
    try {
      return await staged.rename(target.path);
    } on FileSystemException {
      if (await target.exists()) await target.delete();
      return await staged.rename(target.path);
    }
  }

  /// ENOSPC: the disk filled up mid-download. There is no cross-platform API
  /// for free space without another plugin, so — exactly as
  /// `core/update/app_updater.dart` does for APKs — a full disk is detected by
  /// the write that fails and reported as a storage failure.
  static bool isOutOfSpace(Object error) =>
      error is FileSystemException && error.osError?.errorCode == 28;
}
