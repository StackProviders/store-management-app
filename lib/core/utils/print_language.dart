import 'dart:async';

/// The language a memo is being drawn in, when it isn't the app's (invoice
/// settings `language`): the l10n, money and date helpers read it, so a
/// Bangla memo can print from a phone in English and the other way round.
/// Only code run inside [inPrintLanguage] sees it; the screens never do.
String? get printLanguage => Zone.current[#printLanguage] as String?;

/// Runs [body] with its memo text, numbers and dates in [code] (`bn` or
/// `en`); null runs it as is.
Future<T> inPrintLanguage<T>(String? code, Future<T> Function() body) =>
    code == null ? body() : runZoned(body, zoneValues: {#printLanguage: code});
