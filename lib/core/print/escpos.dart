import 'dart:math' as math;
import 'dart:typed_data';

/// Dots across the printable width of a thermal roll at 203 dpi: 48 mm of a
/// 58 mm roll, 72 mm of an 80 mm one. Almost every Bluetooth receipt printer
/// sold for shops uses these.
abstract final class PrinterDots {
  static const roll58 = 384;
  static const roll80 = 576;
}

/// ESC/POS commands that print a picture and then feed and cut the paper.
///
/// The receipt goes as one black-and-white picture (`GS v 0` raster), not as
/// printer text: a thermal printer's own fonts have no Bangla, and the
/// picture carries the receipt exactly as the app laid it out (plan answer
/// 4ঘ). [rgba] is [width] × [height] pixels, 4 bytes each, as a PDF page is
/// rasterised; it is scaled to [dots] across.
///
/// A pixel prints black when, laid on white paper, it is darker than
/// [threshold] (0–255). The picture goes in bands of [band] rows: the cheap
/// printers hold little in their buffer and drop the end of one long image.
/// Blank rows at the bottom are left out, so the paper is not wasted.
Uint8List escPosImage(
  Uint8List rgba,
  int width,
  int height, {
  required int dots,
  int threshold = 150,
  int band = 128,
}) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    throw ArgumentError('The picture is empty or shorter than $width × $height');
  }
  final rowBytes = (dots + 7) >> 3;
  final scale = width / dots;
  final rows = math.max(1, (height / scale).round());
  final bits = Uint8List(rowBytes * rows);
  var lastInk = -1;

  for (var y = 0; y < rows; y++) {
    final top = math.min((y * scale).floor(), height - 1);
    final bottom = math.max(top + 1, math.min(((y + 1) * scale).floor(), height));
    var ink = false;
    for (var x = 0; x < dots; x++) {
      final left = math.min((x * scale).floor(), width - 1);
      final right = math.max(left + 1, math.min(((x + 1) * scale).floor(), width));
      // The average lightness of the pixels this dot covers.
      var sum = 0;
      var count = 0;
      for (var sy = top; sy < bottom; sy++) {
        for (var sx = left; sx < right; sx++) {
          sum += _lightness(rgba, (sy * width + sx) * 4);
          count++;
        }
      }
      if (sum < threshold * count) {
        bits[y * rowBytes + (x >> 3)] |= 0x80 >> (x & 7);
        ink = true;
      }
    }
    if (ink) lastInk = y;
  }

  final printed = lastInk + 1;
  final out = BytesBuilder(copy: false)..add(const [0x1B, 0x40]); // ESC @: start clean
  for (var start = 0; start < printed; start += band) {
    final count = math.min(band, printed - start);
    out
      ..add([0x1D, 0x76, 0x30, 0x00, rowBytes & 0xFF, rowBytes >> 8, count & 0xFF, count >> 8])
      ..add(Uint8List.sublistView(bits, start * rowBytes, (start + count) * rowBytes));
  }
  out
    ..add(const [0x1B, 0x64, 0x04]) // ESC d 4: feed the receipt past the tear bar
    ..add(const [0x1D, 0x56, 0x42, 0x00]); // GS V B: cut, where there is a cutter
  return out.toBytes();
}

/// 0 (black) to 255 (white), with transparency showing the white paper.
int _lightness(Uint8List rgba, int i) {
  final alpha = rgba[i + 3];
  final luma = (299 * rgba[i] + 587 * rgba[i + 1] + 114 * rgba[i + 2]) ~/ 1000;
  return 255 - ((255 - luma) * alpha ~/ 255);
}
