import 'package:flutter/widgets.dart';

import '../core/utils/print_language.dart';
import 'app_localizations.dart';
import 'app_localizations_bn.dart';
import 'app_localizations_bn_numerals.dart';

export 'app_localizations.dart';

/// The one বাংলা instance, which writes the numbers inside plurals in Bangla
/// digits (`app_localizations_bn_numerals.dart`). It holds no state.
final _bnNumerals = AppLocalizationsBnNumerals();

/// Swaps the generated বাংলা strings for the ones whose numbers read as
/// Bangla.
///
/// Every reader of these strings goes through [L10nContext.l10n] or
/// [currentL10n], so doing it here reaches the whole app — including the
/// `localizationsDelegates` the widget tests build their own `MaterialApp`
/// with, which still hand out the generated class.
AppLocalizations _banglaNumerals(AppLocalizations value) => value is AppLocalizationsBn ? _bnNumerals : value;

extension L10nContext on BuildContext {
  /// UI strings for the current locale (English or বাংলা). Falls back to the
  /// last known strings outside a localized tree (e.g. bare widget tests).
  AppLocalizations get l10n => _banglaNumerals(Localizations.of<AppLocalizations>(this, AppLocalizations) ?? _current);
}

AppLocalizations _current = lookupAppLocalizations(const Locale('en'));

/// The strings for helpers that have no BuildContext (status chip labels,
/// payment method names). The app updates it whenever the locale changes;
/// widgets should prefer `context.l10n` so they rebuild on a language switch.
///
/// While a memo is drawn in its own language ([inPrintLanguage]) the code
/// drawing it gets that language's strings instead.
AppLocalizations get currentL10n {
  final memo = printLanguage;
  if (memo != null) return _banglaNumerals(lookupAppLocalizations(Locale(memo == 'bn' ? 'bn' : 'en')));
  return _banglaNumerals(_current);
}

void setCurrentL10n(AppLocalizations value) => _current = value;
