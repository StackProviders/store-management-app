import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_exception.dart';
import '../providers.dart';
import '../utils/json.dart';
import 'embedding_index.dart' show visualIndexSupportDir;
import 'embedding_store.dart';
import 'model_manager.dart';

/// What every product of the store looks like, as the server knows it
/// (docs/VISUAL_SEARCH.md §11): the vectors saved with its photos and the ones
/// people taught the live camera, on any phone of the shop.
///
/// The live camera compares a few frames a second. Asking the server for each
/// would stop with the connection, and reading every product photo again on
/// every phone takes a model run and a download apiece. So the vectors are
/// fetched once, a couple of kilobytes a photo, and after that only what
/// changed (`GET /items/looks?since=`).
class LookIndexState {
  const LookIndexState({this.products = 0, this.vectors = 0, this.syncing = false, this.served = true});

  /// Products there is something to recognise by.
  final int products;

  /// The photos and taught views those come to.
  final int vectors;
  final bool syncing;

  /// False on a server from before this: the phone's own index is then all
  /// there is, as it was.
  final bool served;

  LookIndexState copyWith({int? products, int? vectors, bool? syncing, bool? served}) => LookIndexState(
        products: products ?? this.products,
        vectors: vectors ?? this.vectors,
        syncing: syncing ?? this.syncing,
        served: served ?? this.served,
      );
}

class LookIndexController extends Notifier<LookIndexState> {
  String? _storeId;
  EmbeddingStore? _store;
  Future<EmbeddingStore?>? _opening;
  Future<void>? _pulling;
  DateTime? _pulled;

  @override
  LookIndexState build() {
    _storeId = ref.watch(activeStoreIdProvider);
    // Another model's vectors are another index.
    ref.watch(installedVisualModelProvider);
    _store = null;
    _opening = null;
    _pulling = null;
    _pulled = null;
    ref.onDispose(() => _store?.releaseMemory());
    return const LookIndexState();
  }

  Future<EmbeddingStore?> store() {
    final open = _store;
    if (open != null) return Future.value(open);
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  Future<EmbeddingStore?> _open() async {
    final storeId = _storeId;
    final model = ref.read(installedVisualModelProvider);
    if (storeId == null || model == null) return null;
    // Beside the phone's own index, never in it: that one drops every row
    // whose photo the catalog does not show.
    final id = '$storeId.looks';
    final store = await EmbeddingStore.open(
      support: await visualIndexSupportDir(),
      storeId: id,
      header: EmbeddingIndexHeader.forModel(id, model.manifest, 'server'),
    );
    if (!ref.mounted || _storeId != storeId) return null;
    state = state.copyWith(products: store.itemIds.length, vectors: store.length);
    return _store = store;
  }

  /// Products whose photos the server has all read, so this phone need not.
  Future<Set<String>> complete() async {
    try {
      return {
        for (final row in (await store())?.rows ?? const <EmbeddingRow>[])
          if (row.imageUrl.startsWith(_complete)) row.itemId,
      };
    } catch (_) {
      return const {};
    }
  }

  static const _complete = 'complete:';

  /// Fetches what changed. Never throws: without a connection, or on an older
  /// server, what is here already is what there is. [notWithin] leaves it be
  /// when that was done just now, for callers that ask often.
  Future<void> pull({Duration notWithin = Duration.zero}) {
    if (_pulled case final at? when DateTime.now().difference(at) < notWithin) return Future.value();
    return _pulling ??= _pull().whenComplete(() => _pulling = null);
  }

  /// [pull] after something was changed on the server: one already on its way
  /// may have left before that.
  Future<void> pullAgain() async {
    await _pulling;
    await pull();
  }

  Future<void> _pull() async {
    final storeId = _storeId;
    try {
      final store = await this.store();
      if (store == null || !ref.mounted) return;
      state = state.copyWith(syncing: true);
      final data = await ref.read(apiClientProvider).getJson('/items/looks', query: {'since': ?store.cursor}, cache: false);
      if (!ref.mounted || _storeId != storeId) return;
      // `Xenova/dinov2-small` there is `dinov2-small` in the manifest.
      if (data.str('modelId').split('/').last != store.header.modelId) return;
      final vectors = <String, Map<String, Float32List>>{
        for (final id in (data['cleared'] as List? ?? const []).whereType<String>()) id: const {},
        for (final row in data.objList('items'))
          row.str('id'): {
            for (final (i, packed) in (row['v'] as List? ?? const []).whereType<String>().indexed)
              '${row.boolean('complete') ? _complete : ''}$i': ?_unpack(packed, store.header.dimension),
          },
      };
      await store.replaceItems(vectors, cursor: data.strOrNull('serverTime'));
      if (!ref.mounted || _storeId != storeId) return;
      _pulled = DateTime.now();
      state = state.copyWith(products: store.itemIds.length, vectors: store.length, served: true);
    } on ApiException catch (error) {
      // A server from before this takes `looks` for a product's id.
      if (ref.mounted && const {400, 404, 422}.contains(error.status)) state = state.copyWith(served: false);
    } catch (_) {
      // A full disk, an answer cut short: tried again next time.
    } finally {
      if (ref.mounted && _storeId == storeId) state = state.copyWith(syncing: false);
    }
  }

  static Float32List? _unpack(String packed, int dimension) {
    final Uint8List bytes;
    try {
      bytes = base64Decode(packed);
    } on FormatException {
      return null;
    }
    if (bytes.length != dimension * 4) return null;
    final view = ByteData.sublistView(bytes);
    final vector = Float32List(dimension);
    for (var i = 0; i < dimension; i++) {
      vector[i] = view.getFloat32(i * 4, Endian.little);
    }
    return vector;
  }
}

final lookIndexProvider = NotifierProvider<LookIndexController, LookIndexState>(LookIndexController.new);

/// Tells the server what a product looks like, so every phone of the shop
/// knows it from now on, and takes it in here at once.
Future<void> teachLook(WidgetRef ref, String itemId, List<Float32List> views) async {
  await ref.read(apiClientProvider).create('/items/$itemId/looks', {
    'embeddings': [for (final view in views) view.toList()],
  });
  await ref.read(lookIndexProvider.notifier).pullAgain();
}

/// Takes back what a product was taught, here and on every phone of the shop.
Future<void> forgetLooks(WidgetRef ref, String itemId) async {
  await ref.read(apiClientProvider).delete('/items/$itemId/looks');
  await ref.read(lookIndexProvider.notifier).pullAgain();
}
