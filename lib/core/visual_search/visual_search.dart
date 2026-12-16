import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../catalog.dart';
import '../models/models.dart';
import '../providers.dart';
import '../utils/json.dart';
import '../widgets/common.dart' show thumbnailUrl;
import 'embedding_index.dart';
import 'embedding_store.dart';
import 'look_index.dart';
import 'model_manager.dart';
import 'onnx_embedder.dart';

/// One ranked candidate: the product, and how close the photo was to its
/// best-matching image.
class VisualMatch {
  const VisualMatch({required this.item, required this.score});

  final Item item;

  /// Cosine similarity in [-1, 1] against the item's best image; ~1 is the
  /// same photo. Shown as a percentage, never used to decide anything on its
  /// own — an uncertain match is offered, not added to the cart.
  final double score;
}

/// Matches a photo against the catalog (docs/VISUAL_SEARCH.md §3 and §6).
///
/// The photo is always embedded **here**, on the device — that is the whole
/// point of the on-device model, and it is why the server never has to run one
/// on a request. The resulting vector is then scored two ways and the better
/// score for a product wins, because the two cover different gaps:
///
/// - **The server index** holds every item the catalog has indexed, including
///   products this phone has never displayed, and is ready the moment the
///   model finishes installing — no local indexing to wait for.
/// - **The local index** holds whatever was indexed here and answers with no
///   network at all, so photo search keeps working on a dead connection.
///
/// Both score the same vector against vectors from the same model, so the
/// numbers are directly comparable and taking the max is meaningful.
class VisualSearchService {
  const VisualSearchService(this._ref);

  final Ref _ref;

  /// Candidates returned by default.
  static const int defaultLimit = 10;

  /// Whether a photo can be matched right now.
  ///
  /// An installed model is enough: with one, the vector can always be ranked
  /// by the server, so searching no longer waits for the local index to be
  /// built. The local index only adds offline cover.
  bool get ready {
    if (!_ref.read(visualModelConfigProvider).enabled) return false;
    return _ref.read(installedVisualModelProvider) != null;
  }

  /// Embeds [photo] and returns the best products, strongest first.
  ///
  /// Scores below the model's threshold are dropped: a photo of something this
  /// shop does not stock should come back empty rather than with the least bad
  /// row in the catalog. Products that have left the catalog since they were
  /// indexed are skipped, so a deleted item can never be offered.
  Future<List<VisualMatch>> search(Uint8List photo, {int limit = defaultLimit}) async {
    final embedder = _ref.read(onnxEmbedderProvider);
    if (embedder == null) throw const EmbedException(EmbedFailure.session, 'no model installed');

    final query = await embedder.embedEncodedImage(photo);

    // Asked together: the server call is a few kilobytes and the local scan is
    // arithmetic, so neither waits on the other. Either may come back empty —
    // no network, or nothing indexed here yet — and the other still answers.
    final sides = await Future.wait([_serverMatches(query), _localMatches(query)]);

    final best = <String, VisualMatch>{};
    for (final side in sides) {
      for (final entry in side.entries) {
        final current = best[entry.key];
        if (current == null || entry.value.score > current.score) best[entry.key] = entry.value;
      }
    }

    final threshold = embedder.manifest.matchThreshold;
    final matches = [
      for (final match in best.values)
        if (match.score >= threshold) match,
    ];
    matches.sort((a, b) => b.score.compareTo(a.score));
    return matches.length > limit ? matches.sublist(0, limit) : matches;
  }

  /// Vectors for an item's photos, to send with a create or update so the
  /// item can be found by photo (API_CONTRACT `/items`, "Visual search").
  ///
  /// An item saved without these has no vector at all and photo search can
  /// never return it — which is why the web item form computes them in the
  /// browser and why the app computes them here. The server deliberately does
  /// not do it: it has no model on the request path.
  ///
  /// Best-effort on purpose. A photo that cannot be fetched or embedded is
  /// left out instead of failing the save, and [sources] lines up with
  /// [vectors] so a partial result is still correct. With no model installed
  /// this returns nothing and the item saves exactly as it always did.
  Future<({List<List<double>> vectors, List<String> sources})> embedItemImages(List<String> urls) async {
    const empty = (vectors: <List<double>>[], sources: <String>[]);
    final embedder = _ref.read(onnxEmbedderProvider);
    if (embedder == null || urls.isEmpty) return empty;

    final loader = _ref.read(productImageLoaderProvider);
    final vectors = <List<double>>[];
    final sources = <String>[];
    for (final url in urls) {
      try {
        // The same size the indexer reads, so a photo already fetched for one
        // is already cached for the other.
        final bytes = await loader.load(thumbnailUrl(url, indexImageWidth));
        vectors.add((await embedder.embedEncodedImage(bytes)).toList());
        sources.add(url);
      } catch (_) {
        continue;
      }
    }
    return (vectors: vectors, sources: sources);
  }

  /// Ranked by the server, against every indexed item in the store.
  ///
  /// A failure here is not an error the user should see: it means offline, or
  /// a server that could not rank, and the local index is still about to be
  /// consulted. Returning nothing lets the search carry on with what is here.
  Future<Map<String, VisualMatch>> _serverMatches(Float32List query) async {
    try {
      final rows = await _ref.read(apiClientProvider).visualSearchByEmbedding(query);
      final catalog = _ref.read(catalogProvider);
      final out = <String, VisualMatch>{};
      for (final row in rows) {
        if (row.objOrNull('item') case final Json itemJson) {
          final id = itemJson.str('id');
          if (id.isEmpty) continue;
          // Prefer the cached row (it carries this store's full detail); fall
          // back to the server's copy for a product this device has not cached.
          out[id] = VisualMatch(item: catalog.byId(id) ?? Item.fromJson(itemJson), score: row.dbl('score'));
        }
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// Ranked against the index built on this device. Products that have left
  /// the catalog since they were indexed are skipped, so a deleted item can
  /// never be offered.
  ///
  /// Two indexes: what the server knows of every product, what people taught
  /// the camera included (look_index.dart), and what this phone read itself.
  Future<Map<String, VisualMatch>> _localMatches(Float32List query) async {
    final out = <String, VisualMatch>{};
    final catalog = _ref.read(catalogProvider);
    for (final open in <Future<EmbeddingStore?> Function()>[
      _ref.read(lookIndexProvider.notifier).store,
      _ref.read(visualIndexProvider.notifier).store,
    ]) {
      try {
        final store = await open();
        if (store == null) continue;
        for (final MapEntry(key: id, value: score) in (await store.bestScoresByItem(query)).entries) {
          final item = catalog.byId(id);
          if (item == null || (out[id]?.score ?? -2) >= score) continue;
          out[id] = VisualMatch(item: item, score: score);
        }
      } catch (_) {
        // The other index still answers.
      }
    }
    return out;
  }

  /// The closest products on this phone, strongest first and with no
  /// threshold: what the live camera asks a few times a second
  /// (live_recognizer.dart). Services, and products no longer sold, are left
  /// out: the counter can't put one on a bill.
  Future<List<VisualMatch>> rankOnDevice(Float32List query, {int limit = 5}) async {
    final matches = [
      for (final match in (await _localMatches(query)).values)
        if (!match.item.isService && match.item.status == 'active') match,
    ]..sort((a, b) => b.score.compareTo(a.score));
    return matches.length > limit ? matches.sublist(0, limit) : matches;
  }
}

/// Cosine at or above which a photo is taken to be of that exact product.
const double certainMatchScore = 0.95;

/// How far ahead of the runner-up the best match has to be before the app
/// chooses for someone instead of showing them the candidates.
const double certainMatchLead = 0.05;

/// The one product a photo can only be, or null when a person should look.
///
/// Choosing on a similarity score is how the wrong product ends up on a bill,
/// so this is deliberately hard to satisfy: the photo has to be all but the
/// product's own picture, **and** the next candidate has to be a clear step
/// behind. Real catalogs make that second condition earn its place — a shelf
/// of similar handsets scores 0.70–0.87 against each other, and without a
/// required lead two near-identical products would be settled by a coin toss
/// nobody sees.
Item? certainMatch(List<VisualMatch> matches) {
  if (matches.isEmpty) return null;
  final best = matches.first;
  if (best.score < certainMatchScore) return null;
  final runnerUp = matches.length > 1 ? matches[1].score : 0.0;
  return best.score - runnerUp >= certainMatchLead ? best.item : null;
}

final visualSearchProvider = Provider<VisualSearchService>(VisualSearchService.new);

/// Whether this build offers on-device visual search at all. False keeps photo
/// search on the server endpoint, exactly as it behaved before this feature.
final visualSearchConfiguredProvider =
    Provider<bool>((ref) => ref.watch(visualModelConfigProvider).enabled);
