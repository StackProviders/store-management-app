import 'dart:math' as math;
import 'dart:typed_data';

import 'camera_frame.dart';
import 'visual_search.dart';

/// What the live camera makes of what it is pointed at (docs/VISUAL_SEARCH.md
/// §11). The screen feeds it frames; it says when it knows.
sealed class LiveView {
  const LiveView();
}

/// Why it has nothing to say yet.
enum LiveHint { none, dark, blurry }

class LiveLooking extends LiveView {
  const LiveLooking([this.hint = LiveHint.none]);
  final LiveHint hint;
}

/// One product, and nothing else close.
class LiveFound extends LiveView {
  const LiveFound(this.match);
  final VisualMatch match;
}

/// It is like these, and which one is for a person to say.
class LiveChoices extends LiveView {
  const LiveChoices(this.matches);
  final List<VisualMatch> matches;
}

/// A clear look at something this shop has not shown it.
class LiveUnknown extends LiveView {
  const LiveUnknown();
}

/// Watches frame after frame, so one blurred or badly lit frame decides
/// nothing.
///
/// Frames of the same thing are averaged into one description: the hand
/// shakes, the light flickers and the product turns a little, and what stays
/// is the product. Something else coming into view starts it over.
///
/// The figures were set on the live catalog's own vectors (2026-12-16, §10.4):
/// with [sureScore] and [sureLead] together, no known product was taken for
/// another. They do not stop a product the shop never showed it from looking
/// like one it did, about one time in six there, which is why nothing is ever
/// put on a bill without a tap.
class LiveRecognizer {
  LiveRecognizer({required this.embed, required this.rank});

  final Future<Float32List> Function(Float32List tensor) embed;

  /// Products by likeness, strongest first, with no threshold.
  final Future<List<VisualMatch>> Function(Float32List vector) rank;

  static const sureScore = 0.70;
  static const sureLead = 0.05;

  /// So alike, and so far ahead, that one frame will do.
  static const certainScore = 0.85;
  static const certainLead = 0.10;

  /// Like enough to offer.
  static const offerScore = 0.55;

  /// Frames of the same thing before it says "one of these" or "never seen it".
  static const enoughFrames = 3;

  /// Less alike than this from one frame to the next is another thing.
  static const sameThing = 0.55;

  static const darkBelow = 30.0;
  static const blurryBelow = 12.0;

  /// Nothing moved by more than this: the last answer stands, and the phone
  /// is spared the work.
  static const stillBelow = 3.0;

  /// Views apart enough to be worth teaching both.
  static const newView = 0.93;
  static const maxViews = 4;

  Float32List? _mean;
  Float32List? _last;
  FrameReading? _lastFrame;
  int _frames = 0;
  String? _sureId;
  int _sureFor = 0;
  int _poor = 0;
  final List<Float32List> _views = [];
  LiveView _view = const LiveLooking();

  LiveView get view => _view;

  /// The clear views of what is in front of the camera, to teach it with.
  List<Float32List> get views => List.unmodifiable(_views);

  /// Forgets what it was looking at: the next frame is a new thing.
  void reset() {
    _mean = null;
    _last = null;
    _lastFrame = null;
    _frames = 0;
    _sureId = null;
    _sureFor = 0;
    _poor = 0;
    _views.clear();
    _view = const LiveLooking();
  }

  /// Takes one frame in. True when it was worth keeping a picture of.
  Future<bool> add(FrameReading frame) async {
    final hint = frame.brightness < darkBelow
        ? LiveHint.dark
        : frame.sharpness < blurryBelow
            ? LiveHint.blurry
            : LiveHint.none;
    if (hint != LiveHint.none) {
      // One poor frame is a hand moving. Several are worth saying, unless an
      // answer already stands.
      _poor++;
      if (_poor >= enoughFrames && _view is LiveLooking) _view = LiveLooking(hint);
      return false;
    }
    _poor = 0;

    final previous = _lastFrame;
    if (previous != null && _frames > enoughFrames && frame.changeFrom(previous) < stillBelow) return false;

    final vector = await embed(frame.tensor);
    if (_last case final last? when _dot(last, vector) < sameThing) reset();
    _last = vector;
    _lastFrame = frame;
    _frames++;
    if (_views.every((seen) => _dot(seen, vector) < newView)) {
      _views.add(vector);
      if (_views.length > maxViews) _views.removeAt(0);
    }
    _view = _decide(await rank(_mean = _blend(_mean, vector)));
    return true;
  }

  LiveView _decide(List<VisualMatch> matches) {
    if (matches.isEmpty) return _frames >= enoughFrames ? const LiveUnknown() : const LiveLooking();
    final best = matches.first;
    final lead = best.score - (matches.length > 1 ? matches[1].score : 0);
    if (best.score >= sureScore && lead >= sureLead) {
      _sureFor = _sureId == best.item.id ? _sureFor + 1 : 1;
      _sureId = best.item.id;
      if (_sureFor >= 2 || (best.score >= certainScore && lead >= certainLead)) return LiveFound(best);
    } else {
      _sureFor = 0;
      // It was sure a moment ago and the same product is still first: a worse
      // frame is no reason to take the answer back.
      if (_view case LiveFound(:final match) when match.item.id == best.item.id && best.score >= offerScore) return LiveFound(best);
    }
    if (_frames < enoughFrames) return const LiveLooking();
    if (best.score < offerScore) return const LiveUnknown();
    final floor = math.max(0.5, best.score - 0.15);
    return LiveChoices([for (final match in matches.take(3)) if (match.score >= floor) match]);
  }

  /// The new frame counts as much as all before it: steady, but not slow to
  /// follow the product as it turns.
  static Float32List _blend(Float32List? mean, Float32List vector) {
    if (mean == null) return vector;
    final out = Float32List(vector.length);
    var squares = 0.0;
    for (var i = 0; i < out.length; i++) {
      out[i] = mean[i] + vector[i];
      squares += out[i] * out[i];
    }
    final length = math.sqrt(squares);
    if (length == 0) return vector;
    for (var i = 0; i < out.length; i++) {
      out[i] /= length;
    }
    return out;
  }

  static double _dot(Float32List a, Float32List b) {
    var sum = 0.0;
    for (var i = 0; i < a.length; i++) {
      sum += a[i] * b[i];
    }
    return sum;
  }
}

/// What the screen shows, which is steadier than what the camera sees: an
/// answer stays where it is while a finger goes for it, though the phone
/// moves with the hand.
class LiveHold {
  static const keep = Duration(milliseconds: 2500);

  /// A row that only just came up under a finger was not what it aimed at.
  static const settle = Duration(milliseconds: 350);

  LiveView _shown = const LiveLooking();
  DateTime _since = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _seen = DateTime.fromMillisecondsSinceEpoch(0);

  LiveView get shown => _shown;

  /// Whether a tap now is meant for what is shown.
  bool settled(DateTime now) => now.difference(_since) >= settle;

  void update(LiveView view, DateTime now) {
    final before = _shown;
    final same = switch ((before, view)) {
      (LiveFound(match: final a), LiveFound(match: final b)) => a.item.id == b.item.id,
      // The same few: left in the order they came up in.
      (LiveChoices(matches: final a), LiveChoices(matches: final b)) => a.any((match) => match.item.id == b.first.item.id),
      _ => false,
    };
    if (same) {
      _seen = now;
      return;
    }
    final answer = before is LiveFound || before is LiveChoices;
    if (answer && (view is LiveLooking || view is LiveUnknown) && now.difference(_seen) < keep) return;
    _since = now;
    _shown = view;
    _seen = now;
  }

  void clear() {
    _shown = const LiveLooking();
  }
}
