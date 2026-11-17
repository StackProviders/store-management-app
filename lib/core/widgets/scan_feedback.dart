import 'dart:async';

import 'package:flutter/services.dart';

import '../app_prefs.dart';
import '../device_caps.dart';

const _channel = MethodChannel('my_store/scan_feedback');

/// Why a scanned code was not taken.
///
/// The kind matters as much as the message: it picks the sound, and a shop
/// scanning a boxful hears the difference without looking up. A code that is
/// nothing to this shop and a unit that is real but already gone are two
/// different problems, and sounded identical before.
enum ScanReject {
  /// Nothing in the catalogue or on the server matches the code.
  notFound,

  /// A serial that exists, on a unit that has already been sold.
  alreadySold,

  /// Already on this list — scanned twice, or picked by hand earlier.
  alreadyAdded,

  /// A serial the shop already holds on another item or another document.
  /// Not a mistake to punish, but it cannot be used twice.
  alreadyExists,

  /// A real serial, but not one of the item being scanned for.
  notForThisItem,

  /// The lookup itself failed (offline, server error).
  failed,
}

/// What a screen made of one scanned code.
///
/// Returned by the `onScan` of a continuous scan so the scanner can say what
/// happened *on the scanner*. The screens behind it used to show the reason
/// with a snackbar on their own context, which the full-screen scanner covers
/// — so while scanning, a rejected code gave a buzz and no explanation.
class ScanOutcome {
  const ScanOutcome.accepted({this.message})
      : rejection = null;

  const ScanOutcome.rejected(ScanReject this.rejection, {this.message});

  /// Why it was not taken, or null when it was.
  final ScanReject? rejection;

  /// What to show on the scanner. A rejection with no message still sounds
  /// and shows its kind, so a caller with nothing to add can stay silent.
  final String? message;

  bool get accepted => rejection == null;
}

/// The tone a given outcome plays.
///
/// Three, not two: accepted, "this is wrong" and "this is spent". The last
/// two are both refusals, but a shop needs to tell a code that means nothing
/// from a unit that is already on someone else's invoice.
String beepKindFor(ScanReject? rejection) => switch (rejection) {
      null => 'success',
      ScanReject.alreadySold || ScanReject.alreadyAdded || ScanReject.alreadyExists => 'warn',
      ScanReject.notFound || ScanReject.notForThisItem || ScanReject.failed => 'error',
    };

/// Plays a scanner tone: `success` (short and bright), `warn` (a falling
/// two-tone: read, understood, not usable) or `error` (two low buzzes).
/// Android synthesizes them natively (ScanFeedback.kt, media volume);
/// elsewhere the system click stands in.
Future<void> scanBeep({String kind = 'success'}) async {
  try {
    final played = await _channel.invokeMethod<bool>('beep', {'kind': kind});
    if (played ?? false) return;
  } on MissingPluginException {
    // Not Android: fall through to the system sound.
  } on PlatformException {
    // No audio output right now.
  }
  // Windows has no system click; its alert sound is the closest beep.
  await SystemSound.play(DeviceCaps.isDesktop ? SystemSoundType.alert : SystemSoundType.click);
}

/// Beep and vibration for one scan, following App settings → Scan sound /
/// Scan vibration.
///
/// A refusal buzzes harder than an acceptance taps, so the hand knows before
/// the eye does.
Future<void> scanFeedback(AppPrefs prefs, {required ScanOutcome outcome}) async {
  if (prefs.scanSound) unawaited(scanBeep(kind: beepKindFor(outcome.rejection)));
  if (prefs.scanVibrate) {
    await (outcome.accepted ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact());
  }
}
