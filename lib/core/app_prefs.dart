import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Device-level preferences from App settings (FEATURES.md §1 "App settings").
/// They survive sign-out: they describe the phone, not the user's data.
class AppPrefs {
  const AppPrefs({
    this.invoiceFormat = 'ask',
    this.scanSound = true,
    this.scanVibrate = true,
    this.scanAutoZoom = false,
    this.language,
  });

  /// `ask` (choose each time), `a4` or `roll80` (80 mm receipt printer).
  final String invoiceFormat;
  final bool scanSound;
  final bool scanVibrate;

  /// Step the scanner's zoom on its own until a code is read. Off by default:
  /// it moves the picture while someone is still aiming, which is worse than
  /// useless for a barcode already filling the frame. On for the shops whose
  /// labels are small or out of reach.
  final bool scanAutoZoom;

  /// `en`, `bn`, or null to follow the phone's language.
  final String? language;

  AppPrefs copyWith({
    String? invoiceFormat,
    bool? scanSound,
    bool? scanVibrate,
    bool? scanAutoZoom,
    String? language,
    bool systemLanguage = false,
  }) =>
      AppPrefs(
        invoiceFormat: invoiceFormat ?? this.invoiceFormat,
        scanSound: scanSound ?? this.scanSound,
        scanVibrate: scanVibrate ?? this.scanVibrate,
        scanAutoZoom: scanAutoZoom ?? this.scanAutoZoom,
        language: systemLanguage ? null : (language ?? this.language),
      );
}

class AppPrefsController extends Notifier<AppPrefs> {
  static const _kInvoice = 'pref.invoiceFormat';
  static const _kScanSound = 'pref.scanSound';
  static const _kScanVibrate = 'pref.scanVibrate';
  static const _kScanAutoZoom = 'pref.scanAutoZoom';
  static const _kLanguage = 'pref.language';

  @override
  AppPrefs build() {
    final prefs = ref.read(preferencesProvider);
    return AppPrefs(
      invoiceFormat: prefs.getString(_kInvoice) ?? 'ask',
      scanSound: prefs.getBool(_kScanSound) ?? true,
      scanVibrate: prefs.getBool(_kScanVibrate) ?? true,
      scanAutoZoom: prefs.getBool(_kScanAutoZoom) ?? false,
      language: prefs.getString(_kLanguage),
    );
  }

  Future<void> setInvoiceFormat(String format) async {
    state = state.copyWith(invoiceFormat: format);
    await ref.read(preferencesProvider).setString(_kInvoice, format);
  }

  Future<void> setScanSound(bool on) async {
    state = state.copyWith(scanSound: on);
    await ref.read(preferencesProvider).setBool(_kScanSound, on);
  }

  Future<void> setScanVibrate(bool on) async {
    state = state.copyWith(scanVibrate: on);
    await ref.read(preferencesProvider).setBool(_kScanVibrate, on);
  }

  Future<void> setScanAutoZoom(bool on) async {
    state = state.copyWith(scanAutoZoom: on);
    await ref.read(preferencesProvider).setBool(_kScanAutoZoom, on);
  }

  Future<void> setLanguage(String? code) async {
    state = state.copyWith(language: code, systemLanguage: code == null);
    final prefs = ref.read(preferencesProvider);
    if (code == null) {
      await prefs.remove(_kLanguage);
    } else {
      await prefs.setString(_kLanguage, code);
    }
  }
}

final appPrefsProvider = NotifierProvider<AppPrefsController, AppPrefs>(AppPrefsController.new);

/// The app locale: the chosen language, else the phone's when it is Bangla.
final localeProvider = Provider<Locale?>((ref) {
  final code = ref.watch(appPrefsProvider.select((p) => p.language));
  return code == null ? null : Locale(code);
});

class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'pref.themeMode';

  @override
  ThemeMode build() => switch (ref.read(preferencesProvider).getString(_key)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(preferencesProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
