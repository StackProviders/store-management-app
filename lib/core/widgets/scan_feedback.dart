import 'dart:async';

import 'package:flutter/services.dart';

import '../app_prefs.dart';
import '../device_caps.dart';

const _channel = MethodChannel('my_store/scan_feedback');

/// Plays the scanner beep: a short bright tone when a code is accepted, two
/// low buzzes when it is read but rejected. Android synthesizes it natively
/// (ScanFeedback.kt, media volume); elsewhere the system click stands in.
Future<void> scanBeep({required bool accepted}) async {
  try {
    final played = await _channel.invokeMethod<bool>('beep', {'kind': accepted ? 'success' : 'error'});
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
Future<void> scanFeedback(AppPrefs prefs, {required bool accepted}) async {
  if (prefs.scanSound) unawaited(scanBeep(accepted: accepted));
  if (prefs.scanVibrate) await (accepted ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact());
}
