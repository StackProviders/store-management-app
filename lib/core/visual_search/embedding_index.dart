import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../catalog.dart';
import '../models/models.dart';
import '../providers.dart';
import '../widgets/common.dart' show thumbnailUrl;
import 'embedding_store.dart';
import 'look_index.dart';
import 'model_manager.dart';
import 'onnx_embedder.dart';

/// Embeds the active store's product photos, in batches, without getting in
/// the way of selling (docs/VISUAL_SEARCH.md §3.2).
///
/// * Runs only after the user installed the model. Creating a product never
///   starts an install; it only adds to the work list when a model is already
///   there.
/// * **Resume is content-based**: the work list is "catalog images this index
///   does not hold", so a run interrupted by an app kill picks up exactly
///   where it stopped, with no cursor to get out of step.
/// * Images come through `flutter_cache_manager`, the cache the app already
///   fills when it shows a product: a photo the device has seen costs no data
///   and works offline.
/// * Each batch yields, and batches are spaced, so POS, inventory and sales
///   stay responsive.

/// Where the indexes are kept: this one and the shop's looks (look_index.dart).
Future<Directory> visualIndexSupportDir() => (VisualIndexController.supportDirOverride ?? getApplicationSupportDirectory)();

/// The width product images are fetched at. The pipeline needs a shortest edge
/// of 256 before the 224 crop, so 384 leaves room without pulling full-size
/// photos: it is an ImageKit transform (`tr:w-384`), a few tens of KB.
const int indexImageWidth = 384;

enum IndexPhase {
  /// No model, or nothing asked for an index yet.
  idle,
  indexing,

  /// Every catalog image this device could read is embedded.
  ready,

  /// Stopped by the user or by the app going away. Resumable.
  paused,
  failed,
}

class VisualIndexState {
  const VisualIndexState({
    this.phase = IndexPhase.idle,
    this.indexed = 0,
    this.done = 0,
    this.total = 0,
    this.failed = 0,
    this.storeId,
    this.failure,
  });

  final IndexPhase phase;

  /// Images embedded and stored, across every run.
  final int indexed;

  /// Images embedded in this run, out of [total].
  final int done;
  final int total;

  /// Images this run could not read (an unreachable photo, an unsupported
  /// format). Counted, never hidden, and retried on the next run.
  final int failed;
  final String? storeId;
  final EmbedFailure? failure;

  int get remaining => total > done ? total - done : 0;

  double? get progress => total > 0 ? (done / total).clamp(0, 1).toDouble() : null;

  bool get busy => phase == IndexPhase.indexing;

  /// Searching makes sense: there is something to match against.
  bool get searchable => indexed > 0;

  VisualIndexState copyWith({
    IndexPhase? phase,
    int? indexed,
    int? done,
    int? total,
    int? failed,
    String? storeId,
    EmbedFailure? failure,
  }) =>
      VisualIndexState(
        phase: phase ?? this.phase,
        indexed: indexed ?? this.indexed,
        done: done ?? this.done,
        total: total ?? this.total,
        failed: failed ?? this.failed,
        storeId: storeId ?? this.storeId,
        failure: failure,
      );
}

/// Where product image bytes come from. Replaced in tests.
abstract class ProductImageLoader {
  Future<Uint8List> load(String url);
}

class CachedProductImageLoader implements ProductImageLoader {
  CachedProductImageLoader([BaseCacheManager? cache]) : _cache = cache ?? DefaultCacheManager();

  final BaseCacheManager _cache;

  @override
  Future<Uint8List> load(String url) async {
    final file = await _cache.getSingleFile(url);
    return file.readAsBytes();
  }
}

final productImageLoaderProvider = Provider<ProductImageLoader>((ref) => CachedProductImageLoader());

class VisualIndexController extends Notifier<VisualIndexState> {
  /// Images per batch. Small enough that a stop is quick and memory stays flat,
  /// large enough that the per-batch pause is not most of the time.
  @visibleForTesting
  static int batchSize = 6;

  /// Breathing room between batches so the UI thread gets its frames.
  @visibleForTesting
  static Duration batchPause = const Duration(milliseconds: 120);

  /// Overridden in tests so nothing touches the real application directory.
  @visibleForTesting
  static Future<Directory> Function()? supportDirOverride;

  String? _storeId;
  EmbeddingStore? _store;
  Future<EmbeddingStore?>? _opening;
  Future<void>? _run;
  bool _stop = false;

  @override
  VisualIndexState build() {
    final storeId = ref.watch(activeStoreIdProvider);
    // Installing or removing a model rebuilds this: the index it describes is
    // a different index.
    final installation = ref.watch(installedVisualModelProvider);
    _storeId = storeId;
    _store = null;
    _opening = null;
    _stop = true;

    ref.onDispose(() {
      _stop = true;
      _store?.releaseMemory();
    });

    if (storeId == null || installation == null) return const VisualIndexState();

    // A catalog sync is how a new product, a new photo or a deletion reaches
    // this device, so it is also when the index has work to do. `start()`
    // recomputes the work list and returns at once when there is none, and a
    // model is already installed by the time this listener can fire — creating
    // a product never pulls one down.
    ref.listen(catalogProvider, (previous, next) {
      if (next.loaded && !next.syncing) unawaited(start());
    });

    // Report what is already indexed without embedding anything.
    Future<void>(() => _refreshCounts(storeId));
    return VisualIndexState(storeId: storeId);
  }

  Future<Directory> _support() => visualIndexSupportDir();

  /// The index for the active store and installed model, opening it if needed.
  /// Returns null when there is no store or no model.
  Future<EmbeddingStore?> store() {
    final open = _store;
    if (open != null) return Future.value(open);
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  Future<EmbeddingStore?> _open() async {
    final storeId = _storeId;
    final embedder = ref.read(onnxEmbedderProvider);
    if (storeId == null || embedder == null) return null;
    final store = await EmbeddingStore.open(
      support: await _support(),
      storeId: storeId,
      header: EmbeddingIndexHeader.forModel(storeId, embedder.manifest, embedder.provider),
    );
    if (_storeId != storeId || !ref.mounted) return null;
    return _store = store;
  }

  Future<void> _refreshCounts(String storeId) async {
    try {
      final store = await this.store();
      if (store == null || !ref.mounted || _storeId != storeId) return;
      final served = await ref.read(lookIndexProvider.notifier).complete();
      if (!ref.mounted || _storeId != storeId) return;
      final pending = _pendingImages(ref.read(catalogProvider).items, store, served).length;
      final known = _known(store);
      state = state.copyWith(
        indexed: known,
        phase: pending == 0 && known > 0 ? IndexPhase.ready : IndexPhase.idle,
        storeId: storeId,
      );
    } catch (_) {
      if (ref.mounted) state = state.copyWith(phase: IndexPhase.failed);
    }
  }

  /// Embeds everything the index is missing. Safe to call repeatedly:
  /// concurrent calls share one run, and a finished index returns at once.
  Future<void> start() => _run ??= _index().whenComplete(() => _run = null);

  /// Stops after the image in flight. The work already stored stays, so
  /// [start] continues from there.
  void pause() => _stop = true;

  /// Throws the index away and embeds everything again — what "Rebuild index"
  /// does, and what a changed model forces anyway via the header check.
  Future<void> rebuild() async {
    pause();
    try {
      await _run;
    } catch (_) {}
    final store = await this.store();
    await store?.clear();
    if (!ref.mounted) return;
    state = state.copyWith(indexed: 0, done: 0, total: 0, failed: 0, phase: IndexPhase.idle);
    await start();
  }

  /// Releases the ONNX session and the vector cache. What memory pressure
  /// calls; the next search or index reopens both.
  Future<void> releaseResources() async {
    if (state.busy) return;
    _store?.releaseMemory();
    await ref.read(onnxEmbedderProvider)?.releaseSession();
  }

  /// One product's images, newest first, deduplicated. The catalog cache keeps
  /// the primary image; a detail fetch adds the rest, and both are indexed when
  /// present, which is how several angles of one product match it.
  static List<String> imagesOf(Item item) {
    final urls = <String>{};
    final primary = item.image;
    if (primary != null && primary.isNotEmpty) urls.add(primary);
    for (final url in item.images) {
      if (url.isNotEmpty) urls.add(url);
    }
    return urls.toList();
  }

  /// Photos there is something to match against, from here and the server.
  int _known(EmbeddingStore store) => store.length + ref.read(lookIndexProvider).vectors;

  /// Catalog images this index does not hold yet — the work list, and the only
  /// resume state there is. A product whose vectors came from the server
  /// ([served], look_index.dart) has nothing to do here: its photos were read
  /// once already, wherever it was saved.
  List<(Item, String)> _pendingImages(List<Item> items, EmbeddingStore store, Set<String> served) {
    final pending = <(Item, String)>[];
    for (final item in items) {
      if (item.isService || served.contains(item.id)) continue;
      for (final url in imagesOf(item)) {
        final fetchUrl = thumbnailUrl(url, indexImageWidth);
        if (!store.contains(item.id, imageKeyFor(fetchUrl))) pending.add((item, fetchUrl));
      }
    }
    return pending;
  }

  Future<void> _index() async {
    final storeId = _storeId;
    final embedder = ref.read(onnxEmbedderProvider);
    final loader = ref.read(productImageLoaderProvider);
    if (storeId == null || embedder == null) return;
    _stop = false;

    final EmbeddingStore store;
    try {
      final opened = await this.store();
      if (opened == null) return;
      store = opened;
    } catch (_) {
      if (ref.mounted) state = state.copyWith(phase: IndexPhase.failed);
      return;
    }

    // What the server has read already, this phone need not.
    if (!ref.mounted || _storeId != storeId) return;
    final looks = ref.read(lookIndexProvider.notifier);
    await looks.pull(notWithin: const Duration(minutes: 1));
    final served = await looks.complete();
    if (!ref.mounted || _storeId != storeId) return;

    // Drop vectors for products and photos the catalog no longer has, so a
    // deleted item stops matching immediately, and the ones now served.
    final items = ref.read(catalogProvider).items;
    try {
      await store.retain({
        for (final item in items)
          if (!item.isService && !served.contains(item.id))
            item.id: {for (final url in imagesOf(item)) imageKeyFor(thumbnailUrl(url, indexImageWidth))},
      });
    } catch (_) {
      // Keeping stale rows is better than stopping; the next run tries again.
    }

    final pending = _pendingImages(items, store, served);
    if (!ref.mounted || _storeId != storeId) return;
    if (pending.isEmpty) {
      state = state.copyWith(
        phase: _known(store) > 0 ? IndexPhase.ready : IndexPhase.idle,
        indexed: _known(store),
        done: 0,
        total: 0,
      );
      return;
    }

    state = state.copyWith(
      phase: IndexPhase.indexing,
      total: pending.length,
      done: 0,
      failed: 0,
      indexed: _known(store),
      failure: null,
    );

    var done = 0;
    var failed = 0;
    var consecutiveFailures = 0;
    for (var offset = 0; offset < pending.length; offset += batchSize) {
      if (_stop || !ref.mounted || _storeId != storeId) break;
      final batch = pending.skip(offset).take(batchSize).toList();
      final embedded = <(String, String, Float32List)>[];
      for (final (item, url) in batch) {
        if (_stop) break;
        try {
          final bytes = await loader.load(url);
          final vector = await embedder.embedEncodedImage(bytes);
          embedded.add((item.id, url, vector));
          consecutiveFailures = 0;
        } on EmbedException catch (error) {
          failed++;
          consecutiveFailures++;
          if (error.reason == EmbedFailure.session || error.reason == EmbedFailure.contract) {
            // The model itself is the problem: stop and say so instead of
            // failing once per product.
            await _finish(store, done, failed, IndexPhase.failed, error.reason);
            if (error.reason == EmbedFailure.session) {
              await ref.read(visualModelProvider.notifier).reportRuntimeFailure();
            }
            return;
          }
        } catch (_) {
          // An image that will not download or decode. Counted and retried on
          // the next run.
          failed++;
          consecutiveFailures++;
        }
        if (consecutiveFailures >= 5) {
          // Out of memory, or the network is gone: stop rather than grind.
          await _finish(store, done, failed, IndexPhase.paused, null);
          return;
        }
        // Let the UI thread draw between images.
        await Future<void>.delayed(Duration.zero);
      }

      if (embedded.isNotEmpty) {
        try {
          await store.putAll(embedded);
          done += embedded.length;
        } catch (_) {
          await _finish(store, done, failed, IndexPhase.failed, null);
          return;
        }
      }
      if (!ref.mounted) return;
      state = state.copyWith(done: done, failed: failed, indexed: _known(store));
      if (offset + batchSize < pending.length) await Future<void>.delayed(batchPause);
    }

    await _finish(
      store,
      done,
      failed,
      _stop ? IndexPhase.paused : (done + failed >= pending.length ? IndexPhase.ready : IndexPhase.paused),
      null,
    );
  }

  Future<void> _finish(EmbeddingStore store, int done, int failed, IndexPhase phase, EmbedFailure? failure) async {
    try {
      await store.compactIfNeeded();
    } catch (_) {}
    if (!ref.mounted) return;
    state = state.copyWith(phase: phase, done: done, failed: failed, indexed: _known(store), failure: failure);
  }
}

final visualIndexProvider =
    NotifierProvider<VisualIndexController, VisualIndexState>(VisualIndexController.new);
