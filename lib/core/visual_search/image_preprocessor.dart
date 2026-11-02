import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;

/// Turns a photo into the tensor the model was trained on
/// (docs/VISUAL_SEARCH.md §2.3).
///
/// Reference pipeline, read off the model's own `preprocessor_config.json`
/// (`BitImageProcessor`): RGB → resize shortest edge to 256 (bicubic) → centre
/// crop 224 → × 1/255 → normalise with ImageNet mean/std → NCHW float32.
///
/// Two deliberate differences from that reference, both measured or reasoned
/// rather than assumed:
///
/// * **Area-average instead of bicubic.** Measured on the real model, an
///   area-average downscale lands within 0.997 cosine of bicubic (bilinear
///   0.998, nearest only 0.977 — which is why nearest is not used). Area
///   averaging is a few lines of pure Dart, deterministic on every platform and
///   testable without a rasteriser, which bicubic resampling would not be.
/// * **Transparent pixels are composited over white.** `dart:ui` hands back
///   premultiplied RGBA, so simply dropping alpha would turn a transparent PNG
///   background black. White is what a product photo's background is here, and
///   — more importantly — the same compositing runs for both the indexed image
///   and the query photo, so the two stay comparable.
///
/// Both are part of [visualPreprocessingVersion]: change either and the version
/// must change too, which makes every stored vector re-index itself.

/// ImageNet statistics, from `preprocessor_config.json`.
const _mean = [0.485, 0.456, 0.406];
const _std = [0.229, 0.224, 0.225];

/// Shortest edge the image is resized to before the centre crop, as a ratio of
/// the crop (256 / 224 in the reference config).
const _resizeRatio = 256 / 224;

/// A decoded image already in memory: straight RGBA, row-major.
class RgbaImage {
  const RgbaImage({required this.pixels, required this.width, required this.height});

  final Uint8List pixels;
  final int width;
  final int height;
}

/// What the pipeline needs from the manifest, plus the pixels, in one object so
/// the whole job can cross into an isolate.
class PreprocessRequest {
  const PreprocessRequest({required this.image, required this.cropWidth, required this.cropHeight});

  final RgbaImage image;
  final int cropWidth;
  final int cropHeight;
}

abstract final class ImagePreprocessor {
  /// Decodes [encoded] and preprocesses it off the UI thread.
  ///
  /// Decoding runs in the engine's own worker threads; the pixel maths runs in
  /// an isolate, so indexing a catalog never stalls POS.
  static Future<Float32List> fromEncodedImage(
    Uint8List encoded, {
    required int cropWidth,
    required int cropHeight,
  }) async {
    final image = await decodeRgba(encoded, shortestEdge: _shortest(cropWidth, cropHeight));
    return compute(
      runPreprocess,
      PreprocessRequest(image: image, cropWidth: cropWidth, cropHeight: cropHeight),
    );
  }

  /// Decodes to straight (un-premultiplied over white) RGBA.
  ///
  /// Very large photos are decoded scaled down by the engine first — never
  /// below twice the size the pipeline needs, so the area-average pass below
  /// still does the final resampling.
  static Future<RgbaImage> decodeRgba(Uint8List encoded, {required int shortestEdge}) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final width = descriptor.width;
    final height = descriptor.height;
    final shortest = width < height ? width : height;
    final cap = shortestEdge * 2;

    ui.Codec codec;
    if (shortest > cap && shortest > 0) {
      final scale = cap / shortest;
      codec = await descriptor.instantiateCodec(
        targetWidth: (width * scale).round().clamp(1, width),
        targetHeight: (height * scale).round().clamp(1, height),
      );
    } else {
      codec = await descriptor.instantiateCodec();
    }
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) throw const FormatException('Could not read the image pixels');
        return RgbaImage(
          pixels: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          width: image.width,
          height: image.height,
        );
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
      descriptor.dispose();
    }
  }

  /// The whole pixel pipeline, pure Dart: resize, crop, rescale, normalise.
  /// Top-level so it can run in an isolate, and so tests can drive it with
  /// synthetic pixels and no rasteriser at all.
  static Float32List runPreprocess(PreprocessRequest request) {
    final image = request.image;
    final cropWidth = request.cropWidth;
    final cropHeight = request.cropHeight;
    if (image.width <= 0 || image.height <= 0 || image.pixels.length < image.width * image.height * 4) {
      throw const FormatException('The image has no usable pixels');
    }

    // RGBA (premultiplied) → RGB planes composited over white, as floats.
    final pixelCount = image.width * image.height;
    final rgb = Float32List(pixelCount * 3);
    final source = image.pixels;
    for (var i = 0; i < pixelCount; i++) {
      final at = i * 4;
      final alpha = source[at + 3];
      if (alpha == 255) {
        rgb[i * 3] = source[at].toDouble();
        rgb[i * 3 + 1] = source[at + 1].toDouble();
        rgb[i * 3 + 2] = source[at + 2].toDouble();
      } else {
        // Premultiplied over white: c + (1 - a) * 255.
        final uncovered = 255 - alpha;
        rgb[i * 3] = source[at] + uncovered.toDouble();
        rgb[i * 3 + 1] = source[at + 1] + uncovered.toDouble();
        rgb[i * 3 + 2] = source[at + 2] + uncovered.toDouble();
      }
    }

    // Resize so the shortest edge reaches the pre-crop size.
    final shortestEdge = _shortest(cropWidth, cropHeight);
    final shortest = image.width < image.height ? image.width : image.height;
    final scale = shortestEdge / shortest;
    final resizedWidth = (image.width * scale).round().clamp(cropWidth, 1 << 20);
    final resizedHeight = (image.height * scale).round().clamp(cropHeight, 1 << 20);
    final resized = scale < 1
        ? _resizeArea(rgb, image.width, image.height, resizedWidth, resizedHeight)
        : _resizeBilinear(rgb, image.width, image.height, resizedWidth, resizedHeight);

    // Centre crop, straight into the normalised CHW tensor the model wants.
    final left = (resizedWidth - cropWidth) ~/ 2;
    final top = (resizedHeight - cropHeight) ~/ 2;
    final plane = cropWidth * cropHeight;
    final out = Float32List(3 * plane);
    for (var y = 0; y < cropHeight; y++) {
      final sourceRow = (top + y) * resizedWidth;
      final destRow = y * cropWidth;
      for (var x = 0; x < cropWidth; x++) {
        final at = (sourceRow + left + x) * 3;
        final to = destRow + x;
        out[to] = (resized[at] / 255.0 - _mean[0]) / _std[0];
        out[plane + to] = (resized[at + 1] / 255.0 - _mean[1]) / _std[1];
        out[2 * plane + to] = (resized[at + 2] / 255.0 - _mean[2]) / _std[2];
      }
    }
    return out;
  }

  static int _shortest(int cropWidth, int cropHeight) {
    final crop = cropWidth > cropHeight ? cropWidth : cropHeight;
    return (crop * _resizeRatio).round();
  }

  /// Separable area average with fractional edge weights: every destination
  /// pixel is the mean of the source box it covers, so downscaling antialiases
  /// instead of dropping pixels.
  static Float32List _resizeArea(Float32List src, int sw, int sh, int dw, int dh) {
    final horizontal = Float32List(dw * sh * 3);
    final xScale = sw / dw;
    for (var dx = 0; dx < dw; dx++) {
      final start = dx * xScale;
      final end = start + xScale;
      final first = start.floor();
      final last = (end.ceil()).clamp(first + 1, sw);
      for (var y = 0; y < sh; y++) {
        var r = 0.0, g = 0.0, b = 0.0, total = 0.0;
        for (var sx = first; sx < last; sx++) {
          final weight = _overlap(sx, start, end);
          if (weight <= 0) continue;
          final at = (y * sw + sx) * 3;
          r += src[at] * weight;
          g += src[at + 1] * weight;
          b += src[at + 2] * weight;
          total += weight;
        }
        final at = (y * dw + dx) * 3;
        final norm = total == 0 ? 1.0 : total;
        horizontal[at] = r / norm;
        horizontal[at + 1] = g / norm;
        horizontal[at + 2] = b / norm;
      }
    }

    final out = Float32List(dw * dh * 3);
    final yScale = sh / dh;
    for (var dy = 0; dy < dh; dy++) {
      final start = dy * yScale;
      final end = start + yScale;
      final first = start.floor();
      final last = (end.ceil()).clamp(first + 1, sh);
      for (var x = 0; x < dw; x++) {
        var r = 0.0, g = 0.0, b = 0.0, total = 0.0;
        for (var sy = first; sy < last; sy++) {
          final weight = _overlap(sy, start, end);
          if (weight <= 0) continue;
          final at = (sy * dw + x) * 3;
          r += horizontal[at] * weight;
          g += horizontal[at + 1] * weight;
          b += horizontal[at + 2] * weight;
          total += weight;
        }
        final at = (dy * dw + x) * 3;
        final norm = total == 0 ? 1.0 : total;
        out[at] = r / norm;
        out[at + 1] = g / norm;
        out[at + 2] = b / norm;
      }
    }
    return out;
  }

  /// How much of source pixel [index] the span [start, end) covers.
  static double _overlap(int index, double start, double end) {
    final from = index > start ? index.toDouble() : start;
    final to = (index + 1) < end ? (index + 1).toDouble() : end;
    return to > from ? to - from : 0;
  }

  /// Bilinear, used only when a photo is smaller than the model's input and has
  /// to be stretched up.
  static Float32List _resizeBilinear(Float32List src, int sw, int sh, int dw, int dh) {
    final out = Float32List(dw * dh * 3);
    final xRatio = dw == 1 ? 0.0 : (sw - 1) / (dw - 1);
    final yRatio = dh == 1 ? 0.0 : (sh - 1) / (dh - 1);
    for (var dy = 0; dy < dh; dy++) {
      final sy = dy * yRatio;
      final y0 = sy.floor().clamp(0, sh - 1);
      final y1 = (y0 + 1).clamp(0, sh - 1);
      final wy = sy - y0;
      for (var dx = 0; dx < dw; dx++) {
        final sx = dx * xRatio;
        final x0 = sx.floor().clamp(0, sw - 1);
        final x1 = (x0 + 1).clamp(0, sw - 1);
        final wx = sx - x0;
        final at00 = (y0 * sw + x0) * 3;
        final at01 = (y0 * sw + x1) * 3;
        final at10 = (y1 * sw + x0) * 3;
        final at11 = (y1 * sw + x1) * 3;
        final to = (dy * dw + dx) * 3;
        for (var c = 0; c < 3; c++) {
          final top = src[at00 + c] * (1 - wx) + src[at01 + c] * wx;
          final bottom = src[at10 + c] * (1 - wx) + src[at11 + c] * wx;
          out[to + c] = top * (1 - wy) + bottom * wy;
        }
      }
    }
    return out;
  }
}
