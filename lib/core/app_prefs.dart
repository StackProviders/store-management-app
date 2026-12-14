import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Device-level preferences from App settings (FEATURES.md §1 "App settings").
/// They survive sign-out: they describe the phone, not the user's data.
class AppPrefs {
  const AppPrefs({
    this.invoiceFormat = 'ask',
    this.invoiceFormatChosen = false,
    this.scanSound = true,
    this.scanVibrate = true,
    this.scanAutoZoom = false,
    this.language,
    this.hideCost = false,
    this.voiceInput = true,
  });

  /// `ask` (choose each time), `a4` or `roll80` (80 mm receipt printer).
  final String invoiceFormat;

  /// The paper was set on this phone (in App settings, or by the one-time
  /// question at the first print). Until then the first memo asks.
  final bool invoiceFormatChosen;
  final bool scanSound;
  final bool scanVibrate;

  /// Step the scanner's zoom on its own until a code is read. Off by default:
  /// it moves the picture while someone is still aiming, which is worse than
  /// useless for a barcode already filling the frame. On for the shops whose
  /// labels are small or out of reach.
  final bool scanAutoZoom;

  /// `en`, `bn`, or null to follow the phone's language.
  final String? language;

  /// "কেনা দাম লুকান" (plan step 4ঙ): on this device no cost price, profit
  /// or stock value shows anywhere except the purchase screens, for whoever
  /// is signed in. Per device so the counter phone can keep it hidden while
  /// the owner's own phone shows it; turning it off asks for the app lock.
  final bool hideCost;

  /// The mic on search and name boxes (NEXT_TASKS ২). Off hides every one.
  final bool voiceInput;

  AppPrefs copyWith({
    String? invoiceFormat,
    bool? scanSound,
    bool? scanVibrate,
    bool? scanAutoZoom,
    String? language,
    bool systemLanguage = false,
    bool? hideCost,
    bool? voiceInput,
  }) =>
      AppPrefs(
        invoiceFormat: invoiceFormat ?? this.invoiceFormat,
        invoiceFormatChosen: invoiceFormat != null || invoiceFormatChosen,
        scanSound: scanSound ?? this.scanSound,
        scanVibrate: scanVibrate ?? this.scanVibrate,
        scanAutoZoom: scanAutoZoom ?? this.scanAutoZoom,
        language: systemLanguage ? null : (language ?? this.language),
        hideCost: hideCost ?? this.hideCost,
        voiceInput: voiceInput ?? this.voiceInput,
      );
}

class AppPrefsController extends Notifier<AppPrefs> {
  static const _kInvoice = 'pref.invoiceFormat';
  static const _kScanSound = 'pref.scanSound';
  static const _kScanVibrate = 'pref.scanVibrate';
  static const _kScanAutoZoom = 'pref.scanAutoZoom';
  static const _kLanguage = 'pref.language';
  static const _kHideCost = 'pref.hideCost';
  static const _kVoiceInput = 'pref.voiceInput';

  @override
  AppPrefs build() {
    final prefs = ref.read(preferencesProvider);
    return AppPrefs(
      invoiceFormat: prefs.getString(_kInvoice) ?? 'ask',
      invoiceFormatChosen: prefs.containsKey(_kInvoice),
      scanSound: prefs.getBool(_kScanSound) ?? true,
      scanVibrate: prefs.getBool(_kScanVibrate) ?? true,
      scanAutoZoom: prefs.getBool(_kScanAutoZoom) ?? false,
      language: prefs.getString(_kLanguage),
      hideCost: prefs.getBool(_kHideCost) ?? false,
      voiceInput: prefs.getBool(_kVoiceInput) ?? true,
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

  Future<void> setVoiceInput(bool on) async {
    state = state.copyWith(voiceInput: on);
    await ref.read(preferencesProvider).setBool(_kVoiceInput, on);
  }

  /// Callers ask for the app lock before turning it off ([confirmShowCost]).
  Future<void> setHideCost(bool on) async {
    state = state.copyWith(hideCost: on);
    await ref.read(preferencesProvider).setBool(_kHideCost, on);
  }
}

final appPrefsProvider = NotifierProvider<AppPrefsController, AppPrefs>(AppPrefsController.new);

/// Whether cost prices, profit and stock value show on this screen: the
/// role must be allowed them (`viewPurchasePrice`, which the server enforces
/// too) and this device must not hide them (plan step 4ঙ). Every screen
/// except the purchase ones asks this instead of reading the role alone.
final showCostProvider = Provider<bool>((ref) {
  final allowed = ref.watch(storeProvider.select((store) => store?.viewPurchasePrice ?? false));
  return allowed && !ref.watch(appPrefsProvider.select((p) => p.hideCost));
});

/// The role may see cost, but this device hides it: the reports say so, and
/// the till warns about a price below cost without showing the number.
final costHiddenProvider = Provider<bool>((ref) {
  final allowed = ref.watch(storeProvider.select((store) => store?.viewPurchasePrice ?? false));
  return allowed && ref.watch(appPrefsProvider.select((p) => p.hideCost));
});

/// The app locale: the chosen language, else Bangla (plan step 7, ঢ১৬).
final localeProvider = Provider<Locale?>((ref) {
  return Locale(ref.watch(appPrefsProvider.select((p) => p.language)) ?? 'bn');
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
