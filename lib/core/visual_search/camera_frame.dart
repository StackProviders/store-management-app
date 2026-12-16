import 'dart:math' as math;
import 'dart:typed_data';

import 'image_preprocessor.dart';

/// One frame of the live camera, read for matching (docs/VISUAL_SEARCH.md
/// §11). Plain data and arithmetic: the camera plugin stays in the screen, and
/// all of this runs in an isolate.
class CameraFrame {
  const CameraFrame({required this.width, required this.height, required this.planes, required this.rowStrides, required this.pixelStrides, this.bgra = false});

  /// As the sensor gives it, which on a phone held upright is usually lying on
  /// its side ([FrameRequest.rotation]).
  final int width;
  final int height;

  /// Y, U and V (Android), or one BGRA plane (iPhone, [bgra]).
  final List<Uint8List> planes;
  final List<int> rowStrides;
  final List<int> pixelStrides;
  final bool bgra;
}

/// A square of the upright picture, in pixels.
class FrameSquare {
  const FrameSquare(this.left, this.top, this.side);
  final double left;
  final double top;
  final double side;
}

class FrameRequest {
  const FrameRequest({required this.frame, required this.rotation, required this.square, required this.cropWidth, required this.cropHeight});

  final CameraFrame frame;

  /// Degrees clockwise that stand the frame upright: 0, 90, 180 or 270.
  final int rotation;
  final FrameSquare square;

  /// The model's input size (`ModelManifest`).
  final int cropWidth;
  final int cropHeight;
}

/// A frame ready for the model, and whether it is worth showing to it.
class FrameReading {
  const FrameReading({required this.tensor, required this.sharpness, required this.brightness, required this.thumb});

  final Float32List tensor;

  /// How much fine detail there is (the variance of the Laplacian): low while
  /// the phone moves or before the camera has focused.
  final double sharpness;

  /// Mean luma, 0 to 255.
  final double brightness;

  /// 16 × 16 luma, to tell whether anything moved since the last one.
  final Uint8List thumb;

  static const thumbSide = 16;

  /// Mean difference from [other], 0 to 255.
  double changeFrom(FrameReading other) {
    var sum = 0;
    for (var i = 0; i < thumb.length; i++) {
      sum += (thumb[i] - other.thumb[i]).abs();
    }
    return sum / thumb.length;
  }
}

/// The square of the upright picture that lies under [guide] on screen, where
/// the preview covers [viewWidth] × [viewHeight] and is cut at the sides it
/// overflows ([uprightWidth] × [uprightHeight] scaled to cover).
///
/// Taken a little larger than the guide: preparing a picture for the model
/// cuts its edge off (256 → 224), and what is left should be the guide.
FrameSquare squareUnder({
  required ({double left, double top, double side}) guide,
  required double viewWidth,
  required double viewHeight,
  required double uprightWidth,
  required double uprightHeight,
}) {
  final scale = math.max(viewWidth / uprightWidth, viewHeight / uprightHeight);
  final shiftX = (uprightWidth * scale - viewWidth) / 2;
  final shiftY = (uprightHeight * scale - viewHeight) / 2;
  final side = math.min(guide.side * (256 / 224) / scale, math.min(uprightWidth, uprightHeight));
  final centreX = (guide.left + guide.side / 2 + shiftX) / scale;
  final centreY = (guide.top + guide.side / 2 + shiftY) / scale;
  return FrameSquare(
    (centreX - side / 2).clamp(0.0, uprightWidth - side),
    (centreY - side / 2).clamp(0.0, uprightHeight - side),
    side,
  );
}

/// Top-level, for `compute`.
FrameReading readFrame(FrameRequest request) {
  final side = (math.max(request.cropWidth, request.cropHeight) * 256 / 224).round();
  final image = cutSquare(request.frame, request.rotation, request.square, side);
  final luma = _luma(image);
  return FrameReading(
    tensor: ImagePreprocessor.runPreprocess(PreprocessRequest(image: image, cropWidth: request.cropWidth, cropHeight: request.cropHeight)),
    sharpness: _sharpness(luma, side),
    brightness: luma.isEmpty ? 0 : luma.fold<double>(0, (sum, v) => sum + v) / luma.length,
    thumb: _thumb(luma, side),
  );
}

/// [square] of the frame, upright, [size] pixels a side. Every pixel is the
/// mean of the box it covers, as the photo pipeline does, so a live frame and
/// a saved photo of the same thing come out alike.
RgbaImage cutSquare(CameraFrame frame, int rotation, FrameSquare square, int size) {
  final out = Uint8List(size * size * 4);
  final step = square.side / size;
  final taps = step.ceil().clamp(1, 4);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      var r = 0, g = 0, b = 0;
      for (var ty = 0; ty < taps; ty++) {
        for (var tx = 0; tx < taps; tx++) {
          final ux = (square.left + (x + (tx + 0.5) / taps) * step).floor();
          final uy = (square.top + (y + (ty + 0.5) / taps) * step).floor();
          final int sx, sy;
          switch (rotation) {
            case 90:
              (sx, sy) = (uy, frame.height - 1 - ux);
            case 180:
              (sx, sy) = (frame.width - 1 - ux, frame.height - 1 - uy);
            case 270:
              (sx, sy) = (frame.width - 1 - uy, ux);
            default:
              (sx, sy) = (ux, uy);
          }
          final px = sx.clamp(0, frame.width - 1);
          final py = sy.clamp(0, frame.height - 1);
          if (frame.bgra) {
            final at = py * frame.rowStrides[0] + px * 4;
            b += frame.planes[0][at];
            g += frame.planes[0][at + 1];
            r += frame.planes[0][at + 2];
          } else {
            final luma = frame.planes[0][py * frame.rowStrides[0] + px * frame.pixelStrides[0]];
            final cx = px >> 1;
            final cy = py >> 1;
            final u = frame.planes[1][cy * frame.rowStrides[1] + cx * frame.pixelStrides[1]] - 128;
            final v = frame.planes[2][cy * frame.rowStrides[2] + cx * frame.pixelStrides[2]] - 128;
            // BT.601, full range: what Android's camera gives.
            r += (luma + 1.402 * v).round().clamp(0, 255);
            g += (luma - 0.344136 * u - 0.714136 * v).round().clamp(0, 255);
            b += (luma + 1.772 * u).round().clamp(0, 255);
          }
        }
      }
      final count = taps * taps;
      final at = (y * size + x) * 4;
      out[at] = r ~/ count;
      out[at + 1] = g ~/ count;
      out[at + 2] = b ~/ count;
      out[at + 3] = 255;
    }
  }
  return RgbaImage(pixels: out, width: size, height: size);
}

Uint8List _luma(RgbaImage image) {
  final out = Uint8List(image.width * image.height);
  for (var i = 0; i < out.length; i++) {
    final at = i * 4;
    out[i] = (image.pixels[at] * 299 + image.pixels[at + 1] * 587 + image.pixels[at + 2] * 114) ~/ 1000;
  }
  return out;
}

double _sharpness(Uint8List luma, int side) {
  var sum = 0.0;
  var squares = 0.0;
  var count = 0;
  for (var y = 1; y < side - 1; y++) {
    for (var x = 1; x < side - 1; x++) {
      final at = y * side + x;
      final edge = (4 * luma[at] - luma[at - 1] - luma[at + 1] - luma[at - side] - luma[at + side]).toDouble();
      sum += edge;
      squares += edge * edge;
      count++;
    }
  }
  if (count == 0) return 0;
  final mean = sum / count;
  return squares / count - mean * mean;
}

Uint8List _thumb(Uint8List luma, int side) {
  const n = FrameReading.thumbSide;
  final out = Uint8List(n * n);
  final box = side / n;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      var sum = 0;
      var count = 0;
      for (var sy = (y * box).floor(); sy < ((y + 1) * box).floor(); sy++) {
        for (var sx = (x * box).floor(); sx < ((x + 1) * box).floor(); sx++) {
          sum += luma[sy * side + sx];
          count++;
        }
      }
      out[y * n + x] = count == 0 ? 0 : sum ~/ count;
    }
  }
  return out;
}
