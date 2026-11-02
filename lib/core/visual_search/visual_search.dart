import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../catalog.dart';
import '../models/models.dart';
import 'embedding_index.dart';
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

/// Matches a photo against the active store's index (docs/VISUAL_SEARCH.md §3).
///
/// Everything here is local: embedding the photo, scoring it and resolving the
/// products all read on-device data, so it works with no network at all once
/// the model is installed and the index is built.
class VisualSearchService {
  const VisualSearchService(this._ref);

  final Ref _ref;

  /// Candidates returned by default.
  static const int defaultLimit = 10;

  /// Whether a photo can be matched right now: a model is installed and the
  /// index holds at least one vector.
  bool get ready {
    if (!_ref.read(visualModelConfigProvider).enabled) return false;
    return _ref.read(installedVisualModelProvider) != null && _ref.read(visualIndexProvider).searchable;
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
    final store = await _ref.read(visualIndexProvider.notifier).store();
    if (store == null) return const [];

    final scores = await store.bestScoresByItem(query);
    final threshold = embedder.manifest.matchThreshold;
    final catalog = _ref.read(catalogProvider);
    final matches = <VisualMatch>[];
    for (final entry in scores.entries) {
      if (entry.value < threshold) continue;
      final item = catalog.byId(entry.key);
      if (item == null) continue;
      matches.add(VisualMatch(item: item, score: entry.value));
    }
    matches.sort((a, b) => b.score.compareTo(a.score));
    return matches.length > limit ? matches.sublist(0, limit) : matches;
  }
}

final visualSearchProvider = Provider<VisualSearchService>(VisualSearchService.new);

/// Whether this build offers on-device visual search at all. False keeps photo
/// search on the server endpoint, exactly as it behaved before this feature.
final visualSearchConfiguredProvider =
    Provider<bool>((ref) => ref.watch(visualModelConfigProvider).enabled);
