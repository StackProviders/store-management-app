import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/providers.dart';
import '../../l10n/l10n.dart';

/// Biometric / PIN app lock. Sessions never expire in the app, so the device
/// itself is the security boundary (docs/mobile-api/AUTH.md §5).
class AppLockState {
  const AppLockState({
    required this.enabled,
    required this.hasPin,
    required this.locked,
    required this.timeoutMinutes,
    this.biometricAvailable = false,
  });

  final bool enabled;
  final bool hasPin;
  final bool locked;
  final int timeoutMinutes;
  final bool biometricAvailable;

  AppLockState copyWith({bool? enabled, bool? hasPin, bool? locked, int? timeoutMinutes, bool? biometricAvailable}) => AppLockState(
        enabled: enabled ?? this.enabled,
        hasPin: hasPin ?? this.hasPin,
        locked: locked ?? this.locked,
        timeoutMinutes: timeoutMinutes ?? this.timeoutMinutes,
        biometricAvailable: biometricAvailable ?? this.biometricAvailable,
      );
}

class AppLockController extends Notifier<AppLockState> {
  static const _kEnabled = 'lock.enabled';
  static const _kTimeout = 'lock.timeoutMinutes';
  static const _kHasPin = 'lock.hasPin';
  static const _kPinHash = 'lock.pinHash';

  final _localAuth = LocalAuthentication();
  DateTime? _backgroundedAt;

  @override
  AppLockState build() {
    final prefs = ref.read(preferencesProvider);
    final enabled = prefs.getBool(_kEnabled) ?? false;
    final hasPin = prefs.getBool(_kHasPin) ?? false;
    final signedIn = ref.read(tokenStoreProvider).hasSession;
    Future<void>(_checkBiometrics);
    // Any end of session (sign-out, revoked device) drops this user's lock.
    ref.listen(sessionProvider.select((s) => s.status), (previous, next) {
      if (next == SessionStatus.signedOut && previous != SessionStatus.signedOut) unawaited(reset());
    });
    return AppLockState(
      enabled: enabled,
      hasPin: hasPin,
      // Cold start with an active session: ask before showing data.
      locked: enabled && signedIn,
      timeoutMinutes: prefs.getInt(_kTimeout) ?? 5,
    );
  }

  Future<void> _checkBiometrics() async {
    try {
      final available = await _localAuth.isDeviceSupported() && await _localAuth.canCheckBiometrics;
      if (ref.mounted) state = state.copyWith(biometricAvailable: available);
    } catch (_) {}
  }

  void onBackground() => _backgroundedAt = DateTime.now();

  void onForeground() {
    final since = _backgroundedAt;
    _backgroundedAt = null;
    if (!state.enabled || since == null || !ref.read(tokenStoreProvider).hasSession) return;
    if (DateTime.now().difference(since) >= Duration(minutes: state.timeoutMinutes)) {
      state = state.copyWith(locked: true);
    }
  }

  /// Device biometrics or system credential (PIN/pattern) prompt.
  Future<bool> unlockWithDevice() async {
    try {
      final ok = await _localAuth.authenticate(localizedReason: currentL10n.unlockReason, persistAcrossBackgrounding: true);
      if (ok) state = state.copyWith(locked: false);
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<bool> unlockWithPin(String pin) async {
    final stored = await ref.read(tokenStoreProvider).readSecret(_kPinHash);
    if (stored == null) return false;
    final parts = stored.split(':');
    if (parts.length != 2) return false;
    final ok = _hash(pin, parts[0]) == parts[1];
    if (ok) state = state.copyWith(locked: false);
    return ok;
  }

  Future<void> enable({required String pin}) async {
    await setPin(pin);
    await ref.read(preferencesProvider).setBool(_kEnabled, true);
    state = state.copyWith(enabled: true, locked: false);
  }

  Future<void> disable() async {
    await ref.read(preferencesProvider).setBool(_kEnabled, false);
    state = state.copyWith(enabled: false, locked: false);
  }

  Future<void> setPin(String pin) async {
    final salt = base64Url.encode(List<int>.generate(16, (_) => Random.secure().nextInt(256)));
    await ref.read(tokenStoreProvider).writeSecret(_kPinHash, '$salt:${_hash(pin, salt)}');
    await ref.read(preferencesProvider).setBool(_kHasPin, true);
    state = state.copyWith(hasPin: true);
  }

  Future<void> setTimeout(int minutes) async {
    await ref.read(preferencesProvider).setInt(_kTimeout, minutes);
    state = state.copyWith(timeoutMinutes: minutes);
  }

  /// Called on sign-out so the next user isn't asked for the old PIN.
  Future<void> reset() async {
    await ref.read(tokenStoreProvider).writeSecret(_kPinHash, null);
    final prefs = ref.read(preferencesProvider);
    await prefs.remove(_kEnabled);
    await prefs.remove(_kHasPin);
    state = state.copyWith(enabled: false, hasPin: false, locked: false);
  }

  /// PBKDF2-style stretching with HMAC-SHA256 (10k rounds).
  String _hash(String pin, String salt) {
    List<int> digest = utf8.encode('$salt:$pin');
    final hmac = Hmac(sha256, utf8.encode(salt));
    for (var i = 0; i < 10000; i++) {
      digest = hmac.convert(digest).bytes;
    }
    return base64Url.encode(digest);
  }
}

final appLockProvider = NotifierProvider<AppLockController, AppLockState>(AppLockController.new);
