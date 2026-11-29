import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

/// The last `200` body of a GET and the server's ETag for it.
class CachedBody {
  const CachedBody({required this.etag, required this.body, required this.storedAt});

  final String etag;

  /// Raw JSON text. Decoded per use, so callers can't mutate the cached copy.
  final String body;
  final DateTime storedAt;

  dynamic decode() => jsonDecode(body);

  Map<String, dynamic> toJson() => {'etag': etag, 'storedAt': storedAt.toIso8601String(), 'body': body};

  static CachedBody? fromJson(Object? json) {
    if (json is! Map) return null;
    final etag = json['etag'];
    final body = json['body'];
    if (etag is! String || body is! String) return null;
    return CachedBody(etag: etag, body: body, storedAt: DateTime.tryParse('${json['storedAt']}') ?? DateTime.now());
  }
}

/// Conditional-GET cache for the mobile API (docs/ARCHITECTURE.md §6).
///
/// The server's ETags are derived from per-store change counters, so a
/// matching `If-None-Match` means "nothing this screen shows has changed" and
/// the server answers `304` without running a single data query. This cache
/// keeps the bodies those 304s refer to: a small in-memory LRU in front of one
/// file per URL in the app cache directory (survives restarts, so the first
/// screen after a cold start revalidates instead of downloading).
///
/// The same bodies are the offline fallback: when the network fails, the last
/// known response is shown with an "offline" notice instead of an error.
class HttpCache {
  HttpCache({this.memoryEntries = 150, this.maxDiskBytes = 40 * 1024 * 1024, Future<Directory> Function()? directory})
      : _directory = directory ?? _defaultDirectory;

  final int memoryEntries;
  final int maxDiskBytes;
  final Future<Directory> Function() _directory;

  // Map literals are insertion-ordered (LinkedHashMap): first key = least recently used.
  final _memory = <String, CachedBody>{};
  Future<Directory?>? _dir;
  Future<void> _writes = Future.value();
  int _generation = 0;

  static Future<Directory> _defaultDirectory() async => Directory('${(await getApplicationCacheDirectory()).path}/http');

  Future<Directory?> _ensureDir() => _dir ??= () async {
        // No app folder in the browser: the cache is memory-only there.
        if (kIsWeb) return null;
        try {
          final dir = await _directory();
          await dir.create(recursive: true);
          unawaited(_prune(dir));
          return dir;
        } catch (_) {
          return null; // Memory-only (tests, unusual platforms).
        }
      }();

  String _fileName(String key) => '${sha1.convert(utf8.encode(key))}.json';

  Future<CachedBody?> read(String key) async {
    final hit = _memory.remove(key);
    if (hit != null) {
      _memory[key] = hit; // most recently used last
      return hit;
    }
    final dir = await _ensureDir();
    if (dir == null) return null;
    try {
      final file = File('${dir.path}/${_fileName(key)}');
      if (!await file.exists()) return null;
      final entry = CachedBody.fromJson(jsonDecode(await file.readAsString()));
      if (entry != null) _remember(key, entry);
      return entry;
    } catch (_) {
      return null;
    }
  }

  void _remember(String key, CachedBody entry) {
    _memory.remove(key);
    _memory[key] = entry;
    while (_memory.length > memoryEntries) {
      _memory.remove(_memory.keys.first);
    }
  }

  /// Stores in memory at once; the file is written in the background
  /// (atomically, via a temp file) so the response isn't delayed.
  void write(String key, CachedBody entry) {
    _remember(key, entry);
    final generation = _generation;
    _writes = _writes.then((_) async {
      final dir = await _ensureDir();
      if (dir == null || generation != _generation) return;
      try {
        final name = _fileName(key);
        final temp = File('${dir.path}/$name.tmp');
        await temp.writeAsString(jsonEncode(entry.toJson()), flush: false);
        if (generation != _generation) {
          await temp.delete();
          return;
        }
        await temp.rename('${dir.path}/$name');
      } catch (_) {}
    });
  }

  /// Drops everything (sign-out, account switch).
  Future<void> clear() async {
    _generation++;
    _memory.clear();
    await _writes;
    final dir = await _ensureDir();
    if (dir == null) return;
    try {
      await for (final entity in dir.list()) {
        if (entity is File) await entity.delete();
      }
    } catch (_) {}
  }

  /// Keeps the directory under [maxDiskBytes], oldest files first.
  Future<void> _prune(Directory dir) async {
    try {
      final files = <File, FileStat>{};
      await for (final entity in dir.list()) {
        if (entity is File) files[entity] = await entity.stat();
      }
      var total = files.values.fold<int>(0, (sum, stat) => sum + stat.size);
      if (total <= maxDiskBytes) return;
      final oldestFirst = files.entries.toList()..sort((a, b) => a.value.modified.compareTo(b.value.modified));
      for (final entry in oldestFirst) {
        if (total <= maxDiskBytes * 0.8) break;
        total -= entry.value.size;
        await entry.key.delete();
      }
    } catch (_) {}
  }
}
