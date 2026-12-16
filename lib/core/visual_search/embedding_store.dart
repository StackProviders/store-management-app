import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../utils/json.dart';
import 'model_manifest.dart';

/// The on-device vector index for one store (docs/VISUAL_SEARCH.md §3.2).
///
/// Vectors live packed as little-endian float32 in `index.bin`; the rows that
/// describe them live in `index.json`. Both sit in
/// `<appSupport>/visual_search/<storeId>/`, so **the directory is the store
/// partition**: a search cannot reach another shop's vectors because it never
/// opens another shop's directory, and the header's store id is checked again
/// on load.
///
/// Why not a SQLite table: the app has no SQLite dependency (ARCHITECTURE §0
/// dropped Drift on purpose), `sqflite` has no Windows implementation and this
/// app ships a Windows build, and a brute-force cosine search reads every
/// vector anyway — so a database would buy nothing on the read path. See
/// docs/VISUAL_SEARCH.md §3.1.
///
/// Write order is the durability story: vector bytes go into `index.bin`
/// first, and `index.json` — which is what makes them visible — is written
/// atomically afterwards. A crash mid-batch leaves bytes nothing points at,
/// which the next run reuses as free space.

/// A short, stable identity for an image URL. The image's URL *is* its
/// identity: this backend uploads to a new URL whenever a product photo
/// changes, so a changed URL is a changed image.
String imageKeyFor(String url) => sha256.convert(utf8.encode(url)).toString().substring(0, 16);

/// One embedded product image.
class EmbeddingRow {
  const EmbeddingRow({
    required this.itemId,
    required this.imageUrl,
    required this.imageKey,
    required this.slot,
    required this.updatedAt,
  });

  final String itemId;
  final String imageUrl;
  final String imageKey;

  /// Which vector in `index.bin` this row owns.
  final int slot;
  final DateTime updatedAt;

  /// Unique per row: one product may have many images, each embedded once.
  String get id => '$itemId/$imageKey';

  Json toJson() => {
        'itemId': itemId,
        'imageUrl': imageUrl,
        'imageKey': imageKey,
        'slot': slot,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static EmbeddingRow? fromJson(Json json) {
    final itemId = json.strOrNull('itemId');
    final imageUrl = json.strOrNull('imageUrl');
    final slot = json.intOrNull('slot');
    if (itemId == null || imageUrl == null || slot == null || slot < 0) return null;
    return EmbeddingRow(
      itemId: itemId,
      imageUrl: imageUrl,
      imageKey: json.str('imageKey', imageKeyFor(imageUrl)),
      slot: slot,
      updatedAt: json.date('updatedAt') ?? DateTime.now(),
    );
  }
}

/// What the stored vectors were produced with. Any difference and the index is
/// thrown away, because vectors from two models — or two pixel pipelines, or
/// two execution providers — are not comparable.
class EmbeddingIndexHeader {
  const EmbeddingIndexHeader({
    required this.storeId,
    required this.modelId,
    required this.modelVersion,
    required this.dimension,
    required this.preprocessingVersion,
    required this.provider,
  });

  final String storeId;
  final String modelId;
  final String modelVersion;
  final int dimension;
  final String preprocessingVersion;
  final String provider;

  bool matches(EmbeddingIndexHeader other) =>
      storeId == other.storeId &&
      modelId == other.modelId &&
      modelVersion == other.modelVersion &&
      dimension == other.dimension &&
      preprocessingVersion == other.preprocessingVersion &&
      provider == other.provider;

  Json toJson() => {
        'storeId': storeId,
        'modelId': modelId,
        'modelVersion': modelVersion,
        'dimension': dimension,
        'preprocessingVersion': preprocessingVersion,
        'provider': provider,
      };

  static EmbeddingIndexHeader fromJson(Json json) => EmbeddingIndexHeader(
        storeId: json.str('storeId'),
        modelId: json.str('modelId'),
        modelVersion: json.str('modelVersion'),
        dimension: json.integer('dimension'),
        preprocessingVersion: json.str('preprocessingVersion'),
        provider: json.str('provider', 'CPU'),
      );

  static EmbeddingIndexHeader forModel(String storeId, ModelManifest manifest, String provider) =>
      EmbeddingIndexHeader(
        storeId: storeId,
        modelId: manifest.modelId,
        modelVersion: manifest.version,
        dimension: manifest.embeddingDimension,
        preprocessingVersion: manifest.preprocessingVersion,
        provider: provider,
      );
}

class EmbeddingStore {
  EmbeddingStore._(this._directory, this.header);

  final Directory _directory;
  final EmbeddingIndexHeader header;

  final Map<String, EmbeddingRow> _rows = {};

  /// How far this index has read from wherever it is filled, written with it:
  /// the server's clock for the store's looks (look_index.dart). Null when it
  /// keeps no such place.
  String? cursor;

  /// Slots written so far. Every write is an append — a deleted or replaced
  /// row leaves its slot behind as garbage that [compact] reclaims, because
  /// seeking back to reuse a slot is not portable: POSIX opens an appendable
  /// file with `O_APPEND`, which makes `setPosition` a no-op.
  int _nextSlot = 0;

  /// Vectors, loaded on the first search and dropped under memory pressure.
  Float32List? _vectors;

  File get _binFile => File('${_directory.path}/index.bin');
  File get _jsonFile => File('${_directory.path}/index.json');

  /// Where one store's index lives. The store id is a path segment, so it is
  /// validated before use: an id that is not a plain identifier would be a
  /// traversal, and the only safe answer is to refuse.
  static Directory directoryFor(Directory support, String storeId) {
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$').hasMatch(storeId) || storeId.contains('..')) {
      throw ArgumentError.value(storeId, 'storeId', 'not a safe directory name');
    }
    return Directory('${support.path}/visual_search/$storeId');
  }

  /// Opens (or starts) the index for one store and model.
  ///
  /// An index built with anything else — another store, model, version, pixel
  /// pipeline or execution provider — is discarded here, which is how a model
  /// update triggers a full re-index.
  static Future<EmbeddingStore> open({
    required Directory support,
    required String storeId,
    required EmbeddingIndexHeader header,
  }) async {
    final directory = directoryFor(support, storeId);
    final store = EmbeddingStore._(directory, header);
    await store._load();
    return store;
  }

  Future<void> _load() async {
    try {
      if (!await _jsonFile.exists()) {
        await _directory.create(recursive: true);
        return;
      }
      final json = jsonDecode(await _jsonFile.readAsString());
      if (json is! Map) {
        await _reset();
        return;
      }
      final body = Map<String, dynamic>.from(json);
      final stored = EmbeddingIndexHeader.fromJson(body.obj('header'));
      if (!stored.matches(header)) {
        // Vectors from a different space: starting over is the only correct
        // thing to do with them.
        await _reset();
        return;
      }

      for (final rowJson in body.objList('rows')) {
        final row = EmbeddingRow.fromJson(rowJson);
        if (row == null) continue;
        _rows[row.id] = row;
      }
      cursor = body.strOrNull('cursor');

      // The file is the truth about how many slots exist. A truncated
      // `index.bin` (killed mid-write, a partial restore) would hand out
      // garbage vectors, so rows it cannot back are dropped.
      _nextSlot = await _binFile.exists() ? (await _binFile.length()) ~/ (header.dimension * 4) : 0;
      _rows.removeWhere((_, row) => row.slot >= _nextSlot);
    } catch (_) {
      // Unreadable index: rebuild it rather than serve nonsense.
      await _reset();
    }
  }

  Future<void> _reset() async {
    _rows.clear();
    _nextSlot = 0;
    _vectors = null;
    cursor = null;
    try {
      if (await _directory.exists()) await _directory.delete(recursive: true);
    } catch (_) {}
    await _directory.create(recursive: true);
  }

  int get length => _rows.length;

  /// Slots no row points at any more — what [compact] would reclaim.
  int get garbageSlots => _nextSlot - _rows.length;

  Iterable<EmbeddingRow> get rows => _rows.values;

  /// Image keys already embedded for an item, so indexing can skip them.
  Set<String> keysFor(String itemId) => {
        for (final row in _rows.values)
          if (row.itemId == itemId) row.imageKey,
      };

  bool contains(String itemId, String imageKey) => _rows.containsKey('$itemId/$imageKey');

  Set<String> get itemIds => {for (final row in _rows.values) row.itemId};

  /// Writes a batch of vectors and makes them visible.
  ///
  /// Bytes first, `index.json` last: if this is interrupted, the rows that did
  /// not make it into the JSON simply were never indexed.
  Future<void> putAll(List<(String itemId, String imageUrl, Float32List vector)> entries) async {
    if (entries.isEmpty) return;
    await _directory.create(recursive: true);
    for (final (_, _, vector) in entries) {
      if (vector.length != header.dimension) {
        throw ArgumentError('vector has ${vector.length} values, index holds ${header.dimension}');
      }
    }
    final handle = await _binFile.open(mode: FileMode.writeOnlyAppend);
    try {
      for (final (itemId, imageUrl, vector) in entries) {
        final key = imageKeyFor(imageUrl);
        // Appended, so a row that replaces an earlier one leaves the old slot
        // as garbage rather than overwriting bytes a reader may hold.
        final slot = _nextSlot++;
        await handle.writeFrom(_toBytes(vector));
        _rows['$itemId/$key'] = EmbeddingRow(
          itemId: itemId,
          imageUrl: imageUrl,
          imageKey: key,
          slot: slot,
          updatedAt: DateTime.now(),
        );
      }
      await handle.flush();
    } finally {
      await handle.close();
    }
    _vectors = null;
    await _writeIndex();
  }

  /// Drops every row for items that are no longer in the catalog, and every row
  /// whose image the item no longer has. Returns how many rows went.
  Future<int> retain(Map<String, Set<String>> liveKeysByItem) async {
    final doomed = <String>[];
    for (final entry in _rows.entries) {
      final live = liveKeysByItem[entry.value.itemId];
      if (live == null || !live.contains(entry.value.imageKey)) doomed.add(entry.key);
    }
    if (doomed.isEmpty) return 0;
    for (final id in doomed) {
      _rows.remove(id);
    }
    await _writeIndex();
    await compactIfNeeded();
    return doomed.length;
  }

  /// Makes [vectors], by item and then by name, all there is of each item
  /// named, none for one with an empty map, and moves [cursor] along in the
  /// same write.
  Future<void> replaceItems(Map<String, Map<String, Float32List>> vectors, {String? cursor}) async {
    this.cursor = cursor ?? this.cursor;
    _rows.removeWhere((_, row) => vectors.containsKey(row.itemId));
    final entries = [
      for (final MapEntry(key: itemId, value: named) in vectors.entries)
        for (final MapEntry(key: name, value: vector) in named.entries) (itemId, name, vector),
    ];
    if (entries.isEmpty) {
      await _writeIndex();
    } else {
      await putAll(entries);
    }
    await compactIfNeeded();
  }

  /// Removes one item's vectors — what a product deletion calls.
  Future<int> removeItem(String itemId) async {
    final doomed = _rows.entries.where((e) => e.value.itemId == itemId).map((e) => e.key).toList();
    for (final id in doomed) {
      _rows.remove(id);
    }
    if (doomed.isNotEmpty) {
      await _writeIndex();
      await compactIfNeeded();
    }
    return doomed.length;
  }

  /// Rewrites both files without the dead slots once they are more than 30% of
  /// the file, so a shop that churns its catalog does not grow the index for
  /// ever.
  Future<void> compactIfNeeded({double threshold = 0.3}) async {
    if (_nextSlot == 0 || garbageSlots / _nextSlot < threshold) return;
    await compact();
  }

  Future<void> compact() async {
    final vectors = await _loadVectors();
    final ordered = _rows.values.toList()..sort((a, b) => a.slot.compareTo(b.slot));
    final packed = Float32List(ordered.length * header.dimension);
    final rebuilt = <String, EmbeddingRow>{};
    for (var i = 0; i < ordered.length; i++) {
      final row = ordered[i];
      packed.setRange(
        i * header.dimension,
        (i + 1) * header.dimension,
        vectors.sublist(row.slot * header.dimension, (row.slot + 1) * header.dimension),
      );
      rebuilt[row.id] = EmbeddingRow(
        itemId: row.itemId,
        imageUrl: row.imageUrl,
        imageKey: row.imageKey,
        slot: i,
        updatedAt: row.updatedAt,
      );
    }
    final temp = File('${_binFile.path}.tmp');
    await temp.writeAsBytes(_toBytes(packed), flush: true);
    await _replace(temp, _binFile);
    _rows
      ..clear()
      ..addAll(rebuilt);
    _nextSlot = ordered.length;
    _vectors = packed;
    await _writeIndex();
  }

  /// Every vector, in slot order. Loaded from disk once, then reused.
  Future<Float32List> _loadVectors() async {
    final cached = _vectors;
    if (cached != null) return cached;
    if (!await _binFile.exists()) return _vectors = Float32List(0);
    final bytes = await _binFile.readAsBytes();
    final floats = bytes.lengthInBytes ~/ 4;
    // A copy, not a view: `readAsBytes` gives no alignment guarantee, and a
    // misaligned Float32List view throws on some platforms.
    final vectors = Float32List(floats);
    final view = ByteData.sublistView(bytes);
    for (var i = 0; i < floats; i++) {
      vectors[i] = view.getFloat32(i * 4, Endian.little);
    }
    return _vectors = vectors;
  }

  /// Scores every stored vector against [query] (a dot product, because both
  /// sides are unit length) and returns the best score per item.
  Future<Map<String, double>> bestScoresByItem(Float32List query) async {
    if (query.length != header.dimension) {
      throw ArgumentError('query has ${query.length} values, index holds ${header.dimension}');
    }
    final vectors = await _loadVectors();
    final dimension = header.dimension;
    final best = <String, double>{};
    for (final row in _rows.values) {
      final at = row.slot * dimension;
      if (at + dimension > vectors.length) continue;
      var dot = 0.0;
      for (var i = 0; i < dimension; i++) {
        dot += query[i] * vectors[at + i];
      }
      final current = best[row.itemId];
      if (current == null || dot > current) best[row.itemId] = dot;
    }
    return best;
  }

  /// Frees the vector cache. The next search reads it back from disk.
  void releaseMemory() => _vectors = null;

  /// Deletes this store's index entirely.
  Future<void> clear() => _reset();

  Future<void> _writeIndex() async {
    await _directory.create(recursive: true);
    final body = jsonEncode({
      'header': header.toJson(),
      'cursor': ?cursor,
      'rows': _rows.values.map((row) => row.toJson()).toList(),
      'savedAt': DateTime.now().toIso8601String(),
    });
    final temp = File('${_jsonFile.path}.tmp');
    await temp.writeAsString(body, flush: true);
    await _replace(temp, _jsonFile);
  }

  /// Atomic on one filesystem. Windows cannot rename onto an existing file, so
  /// the target is removed first; the data being replaced is already on disk in
  /// the temporary file at that point.
  static Future<void> _replace(File temp, File target) async {
    try {
      await temp.rename(target.path);
    } on FileSystemException {
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
    }
  }

  static Uint8List _toBytes(Float32List vector) {
    final bytes = Uint8List(vector.length * 4);
    final view = ByteData.sublistView(bytes);
    for (var i = 0; i < vector.length; i++) {
      view.setFloat32(i * 4, vector[i], Endian.little);
    }
    return bytes;
  }
}
