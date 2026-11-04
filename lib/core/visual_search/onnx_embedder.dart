import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'image_preprocessor.dart';
import 'model_manager.dart';
import 'model_manifest.dart';
import 'native_health.dart';

/// Runs the installed model, and only when something asks it to
/// (docs/VISUAL_SEARCH.md §3.4).
///
/// * The ONNX session is created on the first embedding, never at startup.
/// * One probe inference proves the model really produces
///   `embeddingDimension` floats before a single vector is written, so a
///   mis-declared manifest fails here instead of poisoning the index.
/// * Every `run()` goes through one future chain. ONNX Runtime sessions are not
///   safe to drive concurrently, and the index and a user's photo search can
///   easily overlap.
/// * The session closes itself after [OnnxEmbedder.idleTimeout] without an
///   embedding, and [releaseSession] closes it at once under memory pressure.
///   Either way the next embedding opens a fresh one, so "visual search is no
///   longer active" needs no widget to remember to clean up.

/// Why an embedding could not be produced. Never swallowed: the index records
/// the failure per image and the sheet shows it for a query.
enum EmbedFailure {
  /// The runtime could not create a session from the installed file.
  session,

  /// The model's output does not match the manifest.
  contract,

  /// The bytes are not a readable image.
  image,

  /// Inference itself failed (out of memory, native error).
  inference,
}

class EmbedException implements Exception {
  const EmbedException(this.reason, [this.detail]);

  final EmbedFailure reason;

  /// Developer context only — never an image, a URL or user data.
  final String? detail;

  @override
  String toString() => 'EmbedException(${reason.name}${detail == null ? '' : ': $detail'})';
}

/// One loaded model, reduced to what embedding actually needs. Everything
/// ONNX-specific lives in [_OnnxSession] below, so the logic above this line —
/// probing, serialising, normalising, failure handling — is tested without a
/// native runtime.
abstract class EmbedderSession {
  /// Runs the graph and returns the output tensor, flattened.
  Future<List<num>> run({
    required String inputName,
    required String outputName,
    required Float32List tensor,
    required List<int> shape,
  });

  Future<void> close();
}

/// Creates sessions. Replaced by a fake in tests.
abstract class EmbedderRuntime {
  Future<EmbedderSession> createSession(String path, {required String provider});
}

class _OnnxRuntimeAdapter implements EmbedderRuntime {
  @override
  Future<EmbedderSession> createSession(String path, {required String provider}) async {
    final session = await OnnxRuntime().createSession(
      path,
      options: OrtSessionOptions(
        // Two threads: enough for one image, little enough that indexing a
        // catalog in the background leaves the phone usable.
        intraOpNumThreads: 2,
        interOpNumThreads: 1,
        providers: [OrtProvider.values.asNameMap()[provider.toUpperCase()] ?? OrtProvider.CPU],
      ),
    );
    return _OnnxSession(session);
  }
}

class _OnnxSession implements EmbedderSession {
  _OnnxSession(this._session);

  final OrtSession _session;

  @override
  Future<List<num>> run({
    required String inputName,
    required String outputName,
    required Float32List tensor,
    required List<int> shape,
  }) async {
    final input = await OrtValue.fromList(tensor, shape);
    Map<String, OrtValue>? outputs;
    try {
      outputs = await _session.run({inputName: input});
      final output = outputs[outputName] ?? (outputs.length == 1 ? outputs.values.first : null);
      if (output == null) {
        throw EmbedException(EmbedFailure.contract, 'no output named $outputName');
      }
      return (await output.asFlattenedList()).whereType<num>().toList();
    } finally {
      await input.dispose();
      if (outputs != null) {
        for (final value in outputs.values) {
          await value.dispose();
        }
      }
    }
  }

  @override
  Future<void> close() => _session.close();
}

class OnnxEmbedder {
  OnnxEmbedder({required this.installation, EmbedderRuntime? runtime, this.health})
      : _runtime = runtime ?? _OnnxRuntimeAdapter();

  final ModelInstallation installation;
  final EmbedderRuntime _runtime;

  /// Records that native code is being driven, so a crash inside it is still
  /// known about after the process dies (`native_health.dart`). Null in tests
  /// that drive a fake runtime, which cannot crash the process.
  final NativeModelHealth? health;

  /// How long the native session is kept alive after the last embedding.
  /// Long enough that a photo search followed by a second one does not reload
  /// the model; short enough that the memory goes back when the shop moves on.
  @visibleForTesting
  static Duration idleTimeout = const Duration(seconds: 60);

  EmbedderSession? _session;
  Future<EmbedderSession>? _opening;
  Future<void> _queue = Future<void>.value();
  Timer? _idle;
  bool _disposed = false;

  ModelManifest get manifest => installation.manifest;

  bool get loaded => _session != null;

  /// Which execution provider the vectors were produced with. Stored in the
  /// index header: changing it changes the numbers, so it must force a
  /// re-index rather than quietly mix two spaces.
  String get provider => manifest.provider;

  /// Embeds an encoded photo into a unit-length vector, comparable with
  /// everything else this device indexed with the same model.
  Future<Float32List> embedEncodedImage(Uint8List encoded) async {
    final Float32List tensor;
    try {
      tensor = await ImagePreprocessor.fromEncodedImage(
        encoded,
        cropWidth: manifest.inputWidth,
        cropHeight: manifest.inputHeight,
      );
    } on EmbedException {
      rethrow;
    } catch (error) {
      throw EmbedException(EmbedFailure.image, error.runtimeType.toString());
    }
    return embedTensor(tensor);
  }

  /// Embeds an already-preprocessed NCHW tensor. Serialised against every other
  /// caller.
  Future<Float32List> embedTensor(Float32List tensor) => _serial(() async {
        final session = await _open();
        try {
          return await _run(session, tensor);
        } finally {
          _restartIdleTimer();
        }
      });

  void _restartIdleTimer() {
    _idle?.cancel();
    if (_disposed) return;
    _idle = Timer(idleTimeout, releaseSession);
  }

  Future<Float32List> _run(EmbedderSession session, Float32List tensor) async {
    final expected = 3 * manifest.inputWidth * manifest.inputHeight;
    if (tensor.length != expected) {
      throw EmbedException(EmbedFailure.contract, 'tensor has ${tensor.length} values, expected $expected');
    }
    try {
      final values = await session.run(
        inputName: manifest.inputName,
        outputName: manifest.outputName,
        tensor: tensor,
        shape: [1, 3, manifest.inputHeight, manifest.inputWidth],
      );
      return _normalisedHead(values);
    } on EmbedException {
      rethrow;
    } catch (error) {
      throw EmbedException(EmbedFailure.inference, error.runtimeType.toString());
    }
  }

  /// The global descriptor is the first `embeddingDimension` floats of the
  /// output: for DINOv2 that is the CLS token of `last_hidden_state`
  /// (`[1, 257, 384]`, token 0 first), and for a slimmed export whose output is
  /// already `[1, 384]` it is the whole thing. L2-normalised, so comparing two
  /// vectors is a plain dot product.
  Float32List _normalisedHead(List<num> values) {
    final dimension = manifest.embeddingDimension;
    if (values.length < dimension) {
      throw EmbedException(EmbedFailure.contract, 'model returned ${values.length} values, need $dimension');
    }
    final vector = Float32List(dimension);
    var sumSquares = 0.0;
    for (var i = 0; i < dimension; i++) {
      final number = values[i].toDouble();
      if (!number.isFinite) {
        throw const EmbedException(EmbedFailure.contract, 'model returned a non-finite value');
      }
      vector[i] = number;
      sumSquares += number * number;
    }
    final norm = sumSquares > 0 ? 1.0 / math.sqrt(sumSquares) : 0.0;
    if (norm == 0) {
      throw const EmbedException(EmbedFailure.contract, 'model returned a zero vector');
    }
    for (var i = 0; i < dimension; i++) {
      vector[i] = vector[i] * norm;
    }
    return vector;
  }

  /// Creates the session once, probing the model before anyone trusts it.
  Future<EmbedderSession> _open() {
    final open = _session;
    if (open != null) return Future.value(open);
    if (_disposed) throw const EmbedException(EmbedFailure.session, 'embedder disposed');
    return _opening ??= _create().whenComplete(() => _opening = null);
  }

  Future<EmbedderSession> _create() async {
    final recorder = health;
    return recorder == null ? _createSession() : recorder.guard(_createSession);
  }

  /// Creating the session and probing it: the one place an artifact this
  /// device's runtime cannot execute brings the whole process down, which is
  /// why the caller above writes a mark to disk around it.
  Future<EmbedderSession> _createSession() async {
    EmbedderSession session;
    try {
      session = await _runtime.createSession(installation.path, provider: manifest.provider);
    } catch (error) {
      if (manifest.provider == 'CPU') {
        throw EmbedException(EmbedFailure.session, error.runtimeType.toString());
      }
      // A provider the device advertises but cannot really run the graph with:
      // CPU is the fallback that always works.
      try {
        session = await _runtime.createSession(installation.path, provider: 'CPU');
      } catch (cpuError) {
        throw EmbedException(EmbedFailure.session, cpuError.runtimeType.toString());
      }
    }

    try {
      await _probe(session);
    } catch (error) {
      await session.close();
      rethrow;
    }
    if (_disposed) {
      await session.close();
      throw const EmbedException(EmbedFailure.session, 'embedder disposed');
    }
    _session = session;
    return session;
  }

  /// One inference on a mid-grey image. Proves the graph loads, the input name
  /// is right and the output really carries `embeddingDimension` floats.
  Future<void> _probe(EmbedderSession session) async {
    final tensor = Float32List(3 * manifest.inputWidth * manifest.inputHeight);
    await _run(session, tensor);
  }

  /// Runs [task] after every task already queued, so the native session only
  /// ever has one inference in flight.
  Future<T> _serial<T>(Future<T> Function() task) {
    final result = _queue.then((_) => task());
    // Keep the chain alive whatever happened, without swallowing the error the
    // caller is about to receive.
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  /// Closes the native session but keeps this embedder usable: the next
  /// embedding opens a new one. What memory pressure and the idle timer call.
  Future<void> releaseSession() async {
    _idle?.cancel();
    _idle = null;
    final session = _session;
    _session = null;
    if (session == null) return;
    // Wait for an inference in flight, which holds this very session.
    try {
      await _queue;
    } catch (_) {}
    try {
      await session.close();
    } catch (_) {
      // Already gone, or the platform channel is down; nothing to recover.
    }
  }

  /// Releases the session for good. The embedder refuses further work, which
  /// is what a removed or replaced model should do.
  Future<void> dispose() async {
    _disposed = true;
    await releaseSession();
  }
}

/// The runtime used to create sessions. Overridden in tests.
final embedderRuntimeProvider = Provider<EmbedderRuntime?>((ref) => null);

/// The embedder for the installed model, or null when none is installed.
///
/// Built only when something watches it (the index or a search) — watching
/// `installedVisualModelProvider` means installing or removing a model
/// rebuilds the embedder, and the old session is always closed.
final onnxEmbedderProvider = Provider<OnnxEmbedder?>((ref) {
  final installation = ref.watch(installedVisualModelProvider);
  if (installation == null) return null;
  final embedder = OnnxEmbedder(
    installation: installation,
    runtime: ref.watch(embedderRuntimeProvider),
    health: ref.read(nativeModelHealthProvider),
  );
  ref.onDispose(() => unawaited(embedder.dispose()));
  return embedder;
});
