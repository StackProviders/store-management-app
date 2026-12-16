import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/visual_search/camera_frame.dart';
import 'package:store_management_app/core/visual_search/image_preprocessor.dart';
import 'package:store_management_app/core/visual_search/live_camera.dart';
import 'package:store_management_app/core/visual_search/live_recognizer.dart';
import 'package:store_management_app/core/visual_search/visual_search.dart';

/// The parts of the live photo search that need no camera and no model
/// (docs/VISUAL_SEARCH.md §11): what a frame becomes, and when the camera may
/// say it knows.

/// A picture four patches wide: red top left, green top right, blue bottom
/// left, white bottom right.
(int, int, int) _patch(double x, double y) => y < 0.5
    ? (x < 0.5 ? (220, 30, 30) : (30, 200, 30))
    : (x < 0.5 ? (30, 30, 220) : (235, 235, 235));

/// The upright picture as a sensor turned by [rotation] would hand it over.
CameraFrame _yuv(int uprightWidth, int uprightHeight, int rotation, {int padding = 0}) {
  final turned = rotation == 90 || rotation == 270;
  final width = turned ? uprightHeight : uprightWidth;
  final height = turned ? uprightWidth : uprightHeight;
  final stride = width + padding;
  final y = Uint8List(stride * height);
  final cStride = (width ~/ 2) * 2 + padding;
  final u = Uint8List(cStride * (height ~/ 2));
  final v = Uint8List(cStride * (height ~/ 2));
  for (var sy = 0; sy < height; sy++) {
    for (var sx = 0; sx < width; sx++) {
      final (ux, uy) = switch (rotation) {
        90 => (height - 1 - sy, sx),
        180 => (width - 1 - sx, height - 1 - sy),
        270 => (sy, width - 1 - sx),
        _ => (sx, sy),
      };
      final (r, g, b) = _patch(ux / uprightWidth, uy / uprightHeight);
      y[sy * stride + sx] = (0.299 * r + 0.587 * g + 0.114 * b).round();
      if (sx.isEven && sy.isEven && sy ~/ 2 < height ~/ 2) {
        // Two bytes apart, as most Androids interleave them.
        final at = (sy ~/ 2) * cStride + sx;
        u[at] = (128 - 0.168736 * r - 0.331264 * g + 0.5 * b).round().clamp(0, 255);
        v[at] = (128 + 0.5 * r - 0.418688 * g - 0.081312 * b).round().clamp(0, 255);
      }
    }
  }
  return CameraFrame(width: width, height: height, planes: [y, u, v], rowStrides: [stride, cStride, cStride], pixelStrides: const [1, 2, 2]);
}

CameraFrame _bgra(int width, int height) {
  final bytes = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final (r, g, b) = _patch(x / width, y / height);
      bytes.setAll((y * width + x) * 4, [b, g, r, 255]);
    }
  }
  return CameraFrame(width: width, height: height, planes: [bytes], rowStrides: [width * 4], pixelStrides: const [4], bgra: true);
}

void _expectPatches(RgbaImage image) {
  (int, int, int) at(double x, double y) {
    final i = ((y * image.height).floor() * image.width + (x * image.width).floor()) * 4;
    return (image.pixels[i], image.pixels[i + 1], image.pixels[i + 2]);
  }

  for (final (x, y) in const [(0.2, 0.2), (0.8, 0.2), (0.2, 0.8), (0.8, 0.8)]) {
    final (r, g, b) = at(x, y);
    final (wr, wg, wb) = _patch(x, y);
    expect((r - wr).abs() + (g - wg).abs() + (b - wb).abs(), lessThan(12), reason: 'at $x, $y: $r $g $b');
  }
}

Item _item(String id) => Item.fromJson({'id': id, 'name': id, 'type': 'product', 'status': 'active', 'salePrice': 100});

/// A unit vector along [axis], leaning to the next by [tilt].
Float32List _look(int axis, [double tilt = 0]) {
  final v = Float32List(16);
  v[axis] = math.sqrt(1 - tilt * tilt);
  v[axis + 1] = tilt;
  return v;
}

/// Frames told apart by number; [vectors] is what the model makes of each.
class _Scene {
  _Scene(this.known);

  /// What the shop knows: product by look.
  final Map<String, Float32List> known;
  late Float32List now;
  int embedded = 0;

  late final recognizer = LiveRecognizer(
    embed: (_) async {
      embedded++;
      return now;
    },
    rank: (vector) async => [
      for (final MapEntry(:key, :value) in known.entries)
        VisualMatch(item: _item(key), score: [for (var i = 0; i < 16; i++) vector[i] * value[i]].fold(0, (a, b) => a + b)),
    ]..sort((a, b) => b.score.compareTo(a.score)),
  );

  int _n = 0;

  /// [moved]: how different the picture is from the one before, 0 to 255.
  Future<LiveView> see(Float32List look, {double sharpness = 200, double brightness = 120, int moved = 40}) async {
    now = look;
    _n += moved;
    await recognizer.add(FrameReading(
      tensor: Float32List(0),
      sharpness: sharpness,
      brightness: brightness,
      thumb: Uint8List(256)..fillRange(0, 256, _n % 256),
    ));
    return recognizer.view;
  }
}

void main() {
  group('a frame', () {
    for (final rotation in const [0, 90, 180, 270]) {
      test('held so that it lies $rotation° over comes out upright, in colour', () {
        final frame = _yuv(120, 200, rotation, padding: 16);
        _expectPatches(cutSquare(CameraFrame(
          width: frame.width,
          height: frame.height,
          planes: frame.planes,
          rowStrides: frame.rowStrides,
          pixelStrides: frame.pixelStrides,
        ), rotation, const FrameSquare(10, 50, 100), 64));
      });
    }

    test('from an iPhone is read as well', () => _expectPatches(cutSquare(_bgra(120, 200), 0, const FrameSquare(10, 50, 100), 64)));

    test('is ready for the model, and says how sharp and bright it is', () {
      FrameReading read(CameraFrame frame) => readFrame(FrameRequest(frame: frame, rotation: 0, square: const FrameSquare(0, 0, 120), cropWidth: 224, cropHeight: 224));
      final clear = read(_bgra(120, 120));
      expect(clear.tensor, hasLength(3 * 224 * 224));
      expect(clear.brightness, inInclusiveRange(80, 160));
      expect(clear.sharpness, greaterThan(LiveRecognizer.blurryBelow));
      expect(clear.changeFrom(clear), 0);

      final dark = read(CameraFrame(width: 120, height: 120, planes: [Uint8List(120 * 120 * 4)], rowStrides: const [480], pixelStrides: const [4], bgra: true));
      expect(dark.brightness, 0);
      expect(dark.sharpness, 0);
      expect(clear.changeFrom(dark), greaterThan(LiveRecognizer.stillBelow));
    });
  });

  group('the square on screen', () {
    test('is the same square of the picture, with the edge the model cuts off', () {
      // A 720 × 1280 picture over a 360 × 800 screen is cut at its sides.
      final square = squareUnder(guide: (left: 60, top: 200, side: 240), viewWidth: 360, viewHeight: 800, uprightWidth: 720, uprightHeight: 1280);
      const scale = 800 / 1280;
      expect(square.side, closeTo(240 * 256 / 224 / scale, 0.01));
      expect(square.left + square.side / 2, closeTo(360, 0.01));
      expect(square.top + square.side / 2, closeTo(320 / scale, 0.01));
    });

    test('never leaves the picture', () {
      final square = squareUnder(guide: (left: 0, top: 0, side: 900), viewWidth: 900, viewHeight: 900, uprightWidth: 720, uprightHeight: 1280);
      expect(square.side, 720);
      expect(square.left, 0);
      expect(square.top, inInclusiveRange(0, 560));
    });
  });

  group('the picture for the barcode reader', () {
    for (final rotation in const [0, 90, 180, 270]) {
      test('is that square of the frame, $rotation° over', () {
        final frame = _yuv(120, 200, rotation);
        // The top left quarter: all red, whichever way the sensor lies.
        final bmp = greyPicture(frame, rotation, const FrameSquare(4, 4, 50));
        final data = ByteData.sublistView(bmp);
        expect(String.fromCharCodes(bmp.sublist(0, 2)), 'BM');
        expect(data.getUint32(2, Endian.little), bmp.length);
        expect((data.getInt32(18, Endian.little), data.getInt32(22, Endian.little)), (50, 50));
        final start = data.getUint32(10, Endian.little);
        final red = (0.299 * 220 + 0.587 * 30 + 0.114 * 30).round();
        for (final (x, y) in const [(0, 0), (49, 0), (0, 49), (49, 49)]) {
          expect(bmp[start + y * 52 + x], closeTo(red, 2), reason: '$x, $y');
        }
      });
    }
  });

  group('the camera', () {
    test('says what it is once two frames agree, and at once when nothing is like it', () async {
      final scene = _Scene({'Fan': _look(0), 'Bulb': _look(4)});
      expect(await scene.see(_look(0, 0.6)), isA<LiveLooking>());
      expect(await scene.see(_look(0, 0.6)), isA<LiveFound>().having((v) => v.match.item.id, 'item', 'Fan'));

      final sure = _Scene({'Fan': _look(0), 'Bulb': _look(4)});
      expect(await sure.see(_look(4)), isA<LiveFound>().having((v) => v.match.item.id, 'item', 'Bulb'));
    });

    test('shows both when two products look alike', () async {
      // The same packet in two sizes: whichever is ahead is ahead by a hair.
      final scene = _Scene({'Small': _look(0, 0.05), 'Large': _look(0, -0.05), 'Bulb': _look(4)});
      await scene.see(_look(0, 0.1));
      await scene.see(_look(0, 0.1));
      final view = await scene.see(_look(0, 0.1));
      expect(view, isA<LiveChoices>().having((v) => v.matches.map((m) => m.item.id), 'items', ['Small', 'Large']));

      // Ahead by more than that, but the other is still its twin.
      final twins = _Scene({'Small': _look(0), 'Large': _look(0, 0.4)});
      for (var i = 0; i < 3; i++) {
        await twins.see(_look(0));
      }
      expect(twins.recognizer.view, isA<LiveChoices>().having((v) => v.matches.length, 'how many', 2));
    });

    test('says so when it has never seen it, and keeps the views to teach it with', () async {
      final scene = _Scene({'Fan': _look(0)});
      await scene.see(_look(8));
      await scene.see(_look(8, 0.05));
      expect(await scene.see(_look(8, 0.5)), isA<LiveUnknown>());
      // Two of the three were the same view.
      expect(scene.recognizer.views, hasLength(2));
      // Nothing known at all ends the same way.
      final empty = _Scene({});
      for (var i = 0; i < 3; i++) {
        await empty.see(_look(8));
      }
      expect(empty.recognizer.view, isA<LiveUnknown>());
    });

    test('starts over when something else comes into view', () async {
      final scene = _Scene({'Fan': _look(0), 'Bulb': _look(4)});
      await scene.see(_look(0));
      expect(scene.recognizer.view, isA<LiveFound>());
      expect(await scene.see(_look(8)), isA<LiveLooking>());
      expect(scene.recognizer.views, hasLength(1));
      expect(await scene.see(_look(4)), isA<LiveFound>().having((v) => v.match.item.id, 'item', 'Bulb'));
    });

    test('keeps its answer through a poorer frame of the same product', () async {
      // Turned away little by little, until on its own the frame would say the
      // other: 0.66 against 0.75.
      final scene = _Scene({'Fan': _look(0), 'Bulb': _look(1)});
      for (final turn in const [0.0, 0.3, 0.55, 0.75]) {
        expect(await scene.see(_look(0, turn)), isA<LiveFound>().having((v) => v.match.item.id, 'item', 'Fan'), reason: '$turn');
      }
    });

    test('learns nothing from a dark or shaken frame, and says why after a few', () async {
      final scene = _Scene({'Fan': _look(0)});
      for (var i = 0; i < 2; i++) {
        expect(await scene.see(_look(0), sharpness: 2), isA<LiveLooking>().having((v) => v.hint, 'hint', LiveHint.none));
      }
      expect(await scene.see(_look(0), sharpness: 2), isA<LiveLooking>().having((v) => v.hint, 'hint', LiveHint.blurry));
      expect(await scene.see(_look(0), brightness: 5), isA<LiveLooking>().having((v) => v.hint, 'hint', LiveHint.dark));
      expect(scene.embedded, 0);
      // An answer is not taken back for a shaking hand.
      await scene.see(_look(0));
      for (var i = 0; i < 4; i++) {
        await scene.see(_look(0), sharpness: 2, moved: i.isEven ? 5 : -5);
      }
      expect(scene.recognizer.view, isA<LiveFound>());
    });

    test('lets go of its answer when only the bare counter is left', () async {
      final scene = _Scene({'Fan': _look(0)});
      expect(await scene.see(_look(0)), isA<LiveFound>());
      await scene.see(_look(0), sharpness: 7, moved: 60);
      await scene.see(_look(0), sharpness: 7, moved: 1);
      // Nothing there to hold steady, so it does not ask for that.
      expect(await scene.see(_look(0), sharpness: 7, moved: 1), isA<LiveLooking>().having((v) => v.hint, 'hint', LiveHint.none));
      expect(scene.recognizer.views, isEmpty);
    });

    test('rests while nothing moves', () async {
      final scene = _Scene({'Fan': _look(0)});
      for (var i = 0; i < 10; i++) {
        await scene.see(_look(0), moved: i > 0 ? 0 : 40);
      }
      expect(scene.embedded, LiveRecognizer.enoughFrames + 1);
      expect(scene.recognizer.view, isA<LiveFound>());
    });
  });

  group('what is shown', () {
    LiveFound found(String id) => LiveFound(VisualMatch(item: _item(id), score: 0.9));
    LiveChoices choices(List<String> ids) => LiveChoices([for (final id in ids) VisualMatch(item: _item(id), score: 0.6)]);
    final t0 = DateTime(2026, 12, 16, 10);
    DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

    test('stays under the finger for a moment after the camera has moved off', () {
      final hold = LiveHold()..update(found('Fan'), at(0));
      hold.update(const LiveLooking(), at(500));
      hold.update(const LiveUnknown(), at(2000));
      expect(hold.shown, isA<LiveFound>());
      hold.update(const LiveUnknown(), at(2600));
      expect(hold.shown, isA<LiveUnknown>());
    });

    test('another product replaces it at once, but not under a finger already coming down', () {
      final hold = LiveHold()..update(found('Fan'), at(0));
      expect(hold.settled(at(100)), isFalse);
      expect(hold.settled(at(400)), isTrue);
      hold.update(found('Bulb'), at(1000));
      expect((hold.shown as LiveFound).match.item.id, 'Bulb');
      expect(hold.settled(at(1100)), isFalse);
    });

    test('seeing the same thing again does not make it new', () {
      for (final view in [found('Fan'), choices(['Small', 'Large']), const LiveUnknown()]) {
        final hold = LiveHold();
        for (var ms = 0; ms < 1000; ms += 100) {
          hold.update(view, at(ms));
        }
        expect(hold.settled(at(1000)), isTrue, reason: '$view');
      }
    });

    test('what the last thing was like leaves the list with it', () {
      final hold = LiveHold()..update(choices(['Bulb', 'Small', 'Large']), at(0));
      hold.update(choices(['Small', 'Large']), at(400));
      expect((hold.shown as LiveChoices).matches.map((m) => m.item.id), ['Small', 'Large']);
    });

    test('the few to choose from keep their order', () {
      final hold = LiveHold()..update(choices(['Small', 'Large']), at(0));
      hold.update(choices(['Large', 'Small']), at(1000));
      expect((hold.shown as LiveChoices).matches.map((m) => m.item.id), ['Small', 'Large']);
      expect(hold.settled(at(1001)), isTrue);
    });
  });
}
