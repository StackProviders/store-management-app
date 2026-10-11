import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

extension L10nContext on BuildContext {
  /// UI strings for the current locale (English or বাংলা). Falls back to the
  /// last known strings outside a localized tree (e.g. bare widget tests).
  AppLocalizations get l10n => Localizations.of<AppLocalizations>(this, AppLocalizations) ?? _current;
}

AppLocalizations _current = lookupAppLocalizations(const Locale('en'));

/// The strings for helpers that have no BuildContext (status chip labels,
/// payment method names). The app updates it whenever the locale changes;
/// widgets should prefer `context.l10n` so they rebuild on a language switch.
AppLocalizations get currentL10n => _current;

void setCurrentL10n(AppLocalizations value) => _current = value;
