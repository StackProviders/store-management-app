@Tags(['benchmarks'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/visual_search/embedding_store.dart';
import 'package:store_management_app/core/visual_search/image_preprocessor.dart';

/// Measures the parts of visual search that run in Dart: the pixel pipeline and
/// the vector scan. Not a regression suite — it prints numbers for
/// docs/VISUAL_SEARCH.md §8.
///
///   flutter test --tags benchmarks --run-skipped test/visual_search_bench_test.dart
///
/// These are host numbers. **Model inference and end-to-end latency have to be
/// measured on a real Android phone**; nothing here can stand in for that.

const _crop = 224;
const _dimension = 384;

Uint8List _photo(int width, int height) {
  final pixels = Uint8List(width * height * 4);
  final random = math.Random(7);
  for (var i = 0; i < width * height; i++) {
    pixels[i * 4] = random.nextInt(256);
    pixels[i * 4 + 1] = random.nextInt(256);
    pixels[i * 4 + 2] = random.nextInt(256);
    pixels[i * 4 + 3] = 255;
  }
  return pixels;
}

Duration _median(List<Duration> runs) {
  runs.sort();
  return runs[runs.length ~/ 2];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pixel pipeline, per photo', () {
    for (final (label, width, height) in [
      ('indexing (tr:w-384)', 384, 384),
      ('camera photo', 1024, 1024),
      ('camera photo, 4:3', 1024, 768),
    ]) {
      final request = PreprocessRequest(
        image: RgbaImage(pixels: _photo(width, height), width: width, height: height),
        cropWidth: _crop,
        cropHeight: _crop,
      );
      ImagePreprocessor.runPreprocess(request); // warm up
      final runs = <Duration>[];
      for (var i = 0; i < 9; i++) {
        final watch = Stopwatch()..start();
        ImagePreprocessor.runPreprocess(request);
        runs.add(watch.elapsed);
      }
      stdout.writeln('  $label ${width}x$height: median ${_median(runs).inMicroseconds / 1000} ms');
    }
  });

  test('vector scan, per search', () async {
    final dir = await Directory.systemTemp.createTemp('visual_bench');
    addTearDown(() => dir.delete(recursive: true));
    final random = math.Random(11);

    Float32List unit() {
      final vector = Float32List(_dimension);
      var sum = 0.0;
      for (var i = 0; i < _dimension; i++) {
        vector[i] = random.nextDouble() * 2 - 1;
        sum += vector[i] * vector[i];
      }
      final norm = math.sqrt(sum);
      for (var i = 0; i < _dimension; i++) {
        vector[i] = vector[i] / norm;
      }
      return vector;
    }

    for (final count in [500, 2000, 10000]) {
      final store = await EmbeddingStore.open(
        support: dir,
        storeId: 'bench$count',
        header: EmbeddingIndexHeader(
          storeId: 'bench$count',
          modelId: 'bench',
          modelVersion: '1',
          dimension: _dimension,
          preprocessingVersion: '1',
          provider: 'CPU',
        ),
      );
      await store.putAll([
        for (var i = 0; i < count; i++) ('item$i', 'https://img/$i.jpg', unit()),
      ]);

      final query = unit();
      await store.bestScoresByItem(query); // warm the vector cache
      final runs = <Duration>[];
      for (var i = 0; i < 9; i++) {
        final watch = Stopwatch()..start();
        await store.bestScoresByItem(query);
        runs.add(watch.elapsed);
      }
      final bytes = await File('${dir.path}/visual_search/bench$count/index.bin').length();
      stdout.writeln('  $count vectors: median ${_median(runs).inMicroseconds / 1000} ms, '
          'index ${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB');
    }
  });
}
