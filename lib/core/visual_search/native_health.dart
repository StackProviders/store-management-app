import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers.dart';

/// Survives what Dart cannot catch.
///
/// Everything else in visual search turns a failure into an `EmbedException`
/// and shows a sentence. A crash *inside* the native runtime is different: it
/// takes the process with it, so no exception is thrown, no state is written,
/// and the next launch starts as if nothing had happened — opens the sheet,
/// starts indexing, runs the same inference, and dies again. That loop is far
/// worse than the feature simply being absent, because the app becomes
/// unusable on that screen rather than merely unable to search by photo.
///
/// So a mark goes to disk *before* native code is handed any work, and is
/// cleared when the work comes back. A mark still there at the next launch
/// means the process never returned from it. After [deathsBeforeGivingUp] of
/// those, the model is refused on this device until someone asks again.
///
/// Only session creation is guarded, not every inference. Creating the session
/// runs a probe inference, so an artifact this device's runtime cannot execute
/// dies there — and once the probe has returned, the model has demonstrably
/// run here. That keeps this to two preference writes per app run rather than
/// two per indexed photo.
class NativeModelHealth {
  NativeModelHealth(this._prefs);

  final SharedPreferences _prefs;

  /// Named anew once (were `visual_model_native_*`): until 3.6.0 every release
  /// build for Android stripped classes the runtime needs, so what the old
  /// names recorded was this app's own fault (§10.3), and says nothing about
  /// the phone. Each gets a fresh start.
  static const _markKey = 'visual_model_in_flight_2';
  static const _deathsKey = 'visual_model_deaths_2';

  /// One is enough to stop doing it *by itself*.
  ///
  /// A single death might be the OS reclaiming memory from a backgrounded app
  /// mid-inference rather than the model being wrong, so this is not a verdict
  /// that the model is broken — it only withdraws permission to load it
  /// unprompted. The user is shown the runtime failure and can try again,
  /// which clears the count. Waiting for a second death would mean crashing
  /// the app a second time to learn something a single tap can tell us.
  static const int deathsBeforeGivingUp = 1;

  /// Deaths already written down.
  int get deaths => _prefs.getInt(_deathsKey) ?? 0;

  /// A mark from a run that has not cleared it: either native code is being
  /// driven right now, or the process it belonged to never came back.
  bool get pending => _prefs.getBool(_markKey) ?? false;

  /// This device has killed the app often enough that the model must not be
  /// loaded again on its own.
  ///
  /// Counts the pending mark, because the decision is needed synchronously
  /// while the app is starting — before [reconcile] has had a chance to turn
  /// that mark into a number. Waiting would mean deciding the model is fine,
  /// loading it, and dying again.
  bool get givenUp => deaths + (pending ? 1 : 0) >= deathsBeforeGivingUp;

  /// Turns a mark left behind by a process that never came back into a
  /// recorded death. Called once per launch, before anything treats the
  /// installed model as usable.
  Future<int> reconcile() async {
    if (!pending) return deaths;
    // The death is written down *before* the mark is spent. Done the other way
    // round there is a window — short, but synchronous readers land in it —
    // where the mark is gone and the count has not risen yet, and [givenUp]
    // answers false for a device that has just been killed by this model.
    final total = deaths + 1;
    await _prefs.setInt(_deathsKey, total);
    await _prefs.remove(_markKey);
    return total;
  }

  /// Runs [work] with the mark on disk, flushed before [work] starts so a
  /// crash inside it is visible to the next launch.
  Future<T> guard<T>(Future<T> Function() work) async {
    await _prefs.setBool(_markKey, true);
    try {
      return await work();
    } finally {
      await _prefs.remove(_markKey);
    }
  }

  /// The user asked to try again, or a different model was installed, so the
  /// recorded deaths no longer describe what would happen.
  Future<void> forgive() async {
    await _prefs.remove(_markKey);
    await _prefs.remove(_deathsKey);
  }
}

final nativeModelHealthProvider = Provider<NativeModelHealth>(
  (ref) => NativeModelHealth(ref.read(preferencesProvider)),
);
