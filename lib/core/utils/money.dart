import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'print_language.dart';

/// Money in BDT major units, to the paisa (৳4.20, ৳5.08), matching the
/// server: every money column in prisma/schema.prisma is a Float kept to two
/// places (store-management/lib/decimal.ts). Rows written while those columns
/// were Int read back as the same whole numbers.
///
/// A double carries binary noise (`0.1 + 0.2` is `0.30000000000000004`), so
/// every amount the app works out goes through [roundMoney] before it is
/// shown, compared or sent. The server decides the real figures; this is the
/// preview.
typedef Money = double;

/// A quantity or a stock count, to a thousandth (1.5 kg, 0.25 kg, 1.125 kg).
/// Kept in the unit the server keeps it in; see [roundQty].
typedef Qty = double;

/// Places kept for money and for quantities, as on the server.
const moneyDecimals = 2;
const quantityDecimals = 3;

/// [value] rounded half away from zero to [places] decimals, without the
/// binary noise a double carries (1.005 rounds to 1.01, as a person would).
/// Never -0.0; NaN and infinity read as 0.
double roundTo(num value, int places) {
  if (!value.isFinite) return 0;
  final factor = math.pow(10, places).toDouble();
  final scaled = double.parse((value.abs() * factor).toStringAsPrecision(15));
  final result = value.sign * scaled.round() / factor;
  return result == 0 ? 0.0 : result.toDouble();
}

/// An amount of money, to the paisa.
Money roundMoney(num value) => roundTo(value, moneyDecimals);

/// A quantity or stock figure, to a thousandth.
Qty roundQty(num value) => roundTo(value, quantityDecimals);

/// Whether [value] has paisa once rounded: 42.5 does, 42 and 42.0 do not.
bool hasPaisa(num value) => (roundMoney(value) * 100).round() % 100 != 0;

/// Whether [value] is a whole number once rounded to a thousandth.
bool isWholeQty(num value) {
  final qty = roundQty(value);
  return qty == qty.truncateToDouble();
}

/// [value] as JSON for the server: an `int` when it is whole, so a request
/// from a shop that never types a decimal reads exactly as before
/// (`"quantity": 2`, not `2.0`), else the double, rounded to [places].
num jsonNumber(num value, {int places = moneyDecimals}) {
  final rounded = roundTo(value, places);
  return rounded == rounded.truncateToDouble() ? rounded.toInt() : rounded;
}

/// [jsonNumber] for a quantity, to a thousandth.
num jsonQty(num value) => jsonNumber(value, places: quantityDecimals);

// South-Asian grouping in both languages; Bangla digits when the app is in
// বাংলা (docs/ARCHITECTURE.md §9). The ৳ always leads, as it does in shops.
String _locale = 'en_IN';

class _Formats {
  _Formats(this.locale)
      : currency = NumberFormat.currency(locale: locale, symbol: '৳', decimalDigits: 0, customPattern: '¤#,##,##0'),
        currencyPaisa = NumberFormat.currency(locale: locale, symbol: '৳', decimalDigits: 2, customPattern: '¤#,##,##0.00'),
        plain = NumberFormat('#,##,##0', locale),
        plainPaisa = NumberFormat('#,##,##0.00', locale),
        quantity = NumberFormat('#,##,##0.###', locale),
        // Deliberately NOT compactCurrency: see [formatMoneyCompact].
        compact = NumberFormat.compact(locale: locale),
        axis = NumberFormat.compact(locale: locale);

  final String locale;
  final NumberFormat currency;
  final NumberFormat currencyPaisa;
  final NumberFormat plain;
  final NumberFormat plainPaisa;
  final NumberFormat quantity;
  final NumberFormat compact;
  final NumberFormat axis;
}

_Formats? _app;
final _memo = <String, _Formats>{};

/// The app's formats, or a memo's own language while one is drawn
/// ([printLanguage]).
_Formats get _f {
  final memo = printLanguage;
  if (memo != null) return _memo.putIfAbsent(memo, () => _Formats(memo == 'bn' ? 'bn' : 'en_IN'));
  return _app ??= _Formats(_locale);
}

/// Switches number formatting to `en` or `bn` (Bangla digits).
void setMoneyLanguage(String languageCode) {
  final next = languageCode == 'bn' ? 'bn' : 'en_IN';
  if (next == _locale && _app != null) return;
  _locale = next;
  _app = _Formats(_locale);
}

/// ৳1,25,000 (South-Asian digit grouping, as used across Bangladesh).
///
/// Whole taka read exactly as they always have; an amount with paisa shows
/// both places (৳42.50, ৳5.08) rather than being rounded away.
String formatMoney(num value) {
  final amount = roundMoney(value);
  return (hasPaisa(amount) ? _f.currencyPaisa : _f.currency).format(amount);
}

/// The nearest whole taka, ৳41,583 for 41,583.30: for the big totals on Home,
/// the Stock page and the Sales page, which are read at a glance. Only ever for
/// showing one of those: a bill, a price and what somebody owes keep their
/// paisa ([formatMoney]).
String formatWholeMoney(num value) => formatMoney(roundTo(value, 0));

/// 1,250 or 42.50 without the symbol, for money in a table cell.
String formatMoneyPlain(num value) {
  final amount = roundMoney(value);
  return (hasPaisa(amount) ? _f.plainPaisa : _f.plain).format(amount);
}

/// Money as the digits to put back into an editable field: `1250`, `42.5`,
/// `5.08`. No grouping and no symbol, and 0-9 whatever the language, so the
/// box's own parser reads it straight back.
String moneyInputText(num value) => _inputText(roundMoney(value), moneyDecimals);

/// What a money box starts with: nothing for 0, so the "0" hint shows and
/// the shop types over nothing (NEXT_TASKS ৭). An empty box reads as 0.
String moneyFieldText(num value) => roundMoney(value) == 0 ? '' : moneyInputText(value);

/// [moneyFieldText] for a quantity box.
String quantityFieldText(num value) => roundQty(value) == 0 ? '' : quantityInputText(value);

/// A quantity as the digits to put back into an editable field: `2`, `1.5`,
/// `0.25`, `1.125`.
String quantityInputText(num value) => _inputText(roundQty(value), quantityDecimals);

String _inputText(double value, int places) {
  if (value == value.truncateToDouble()) return value.toInt().toString();
  var text = value.toStringAsFixed(places);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// 1,25,000 without the symbol (inputs, tables), in the current language's
/// digits.
///
/// [digits] keeps that many decimals, for a figure that goes inside a message
/// rather than standing on its own — "{percent}% margin". `toStringAsFixed`
/// is what not to use there: it writes 0-9 whatever the language, which put
/// "34% মার্জিন" beside money already reading "৳৯৮,৩০০". A CSV or anything
/// else read back by a machine does want 0-9, and keeps `toStringAsFixed`.
String formatNumber(num value, {int digits = 0}) {
  if (digits == 0) return _f.plain.format(value);
  return NumberFormat.decimalPatternDigits(locale: _f.locale, decimalDigits: digits).format(value);
}

/// 1.5 / 0.25 / 1.125 / 2 / 1,25,000 — a count that may not land on a whole
/// unit, to a thousandth, with trailing zeros dropped.
String formatQuantity(num value) {
  return _f.quantity.format(roundQty(value));
}

/// ৳1.2L style for KPI tiles.
///
/// The symbol is placed here rather than by `compactCurrency`, which follows
/// each locale's own currency pattern: in Bangla that puts ৳ *after* the
/// amount, and the compact unit is already a two-letter abbreviation, so a
/// lakh came out as "১.৪৭ লা৳" — the symbol reading as part of the word. Every
/// other amount in the app leads with the symbol (`formatMoney`'s
/// `¤#,##,##0`), so this does too: "৳১.৪৭ লা".
///
/// English is unchanged: it led with the symbol already ("৳1.47L").
///
/// The unit itself is CLDR's short form — হা, লা, কো for thousand, lakh,
/// crore — which is what the report's chart axis shows as well.
///
/// The sign leads, so a negative reads "-৳1.2L" rather than "৳-1.2L".
String formatMoneyCompact(num value) {
  if (value.abs() < 100000) return formatMoney(value);
  return '${value.isNegative ? '-' : ''}৳${_f.compact.format(value.abs())}';
}

/// 20K / 1.5L style chart-axis label (no symbol).
String formatAxis(num value) {
  return value.abs() < 1000 ? _f.plain.format(value) : _f.axis.format(value);
}

/// A round step (1, 2, 2.5 or 5 × 10ⁿ) splitting 0…[max] into about [ticks] parts.
double niceStep(double max, {int ticks = 3}) {
  if (max <= 0) return 1;
  final raw = max / ticks;
  final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  for (final factor in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
    if (raw <= factor * magnitude) return factor * magnitude;
  }
  return 10 * magnitude;
}

/// Bangla digits (০১২৩৪৫৬৭৮৯) rewritten as 0-9, everything else untouched.
///
/// Numbers are *shown* in Bangla digits when the app is in বাংলা, but anything
/// read back from a text field has to be understood whatever the keyboard
/// produced: a Bangla keyboard's number row emits ০-৯, and so does a
/// number pasted out of an invoice or an SMS this app sent. Every parser
/// below starts here, and editable numeric fields normalise through
/// `DigitsInputFormatter` (core/utils/digit_input.dart) so the field itself
/// always holds 0-9 and can never show a number its own validator rejects.
String toWesternDigits(String input) =>
    input.replaceAllMapped(RegExp('[০-৯]'), (m) => '${m[0]!.codeUnitAt(0) - 0x09E6}');

/// 0-9 rewritten as Bangla digits (০১২৩৪৫৬৭৮৯), everything else untouched.
///
/// The other direction, for *showing* a number that was built without a
/// locale-aware formatter. Numbers normally reach the screen through
/// [formatMoney], [formatQuantity] or a localized message, all of which
/// already use the current language's digits; this is for the places that
/// cannot, chiefly the counts inside an ICU plural
/// (`lib/l10n/app_localizations_bn_numerals.dart`).
///
/// It rewrites digits wherever they are, so never run it over text that
/// carries a code, a serial or anything else a person has to read back as
/// typed.
String toBanglaDigits(String input) =>
    input.replaceAllMapped(RegExp('[0-9]'), (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x30 + 0x09E6));

/// Parses user input like "1,250", "৳ 42.50" or "১,২৫০.৫" into money, to the
/// paisa. Anything that is not a number is 0.
Money parseMoney(String input) => roundMoney(parseDecimal(input) ?? 0);

/// Parses a typed quantity ("1.5", "০.২৫") to a thousandth, or null when the
/// box holds no number.
Qty? parseQuantity(String input) {
  final value = parseDecimal(input);
  return value == null ? null : roundQty(value);
}

/// A whole number from a text field, or null when there is no number in it.
///
/// Unlike `int.tryParse` this reads Bangla digits, ignores grouping commas,
/// spaces and a ৳, and keeps a leading minus. Null (rather than 0) so a
/// validator can tell "empty" from "not a number".
int? parseWholeNumber(String input) {
  final digits = toWesternDigits(input).replaceAll(RegExp(r'[^0-9-]'), '');
  final negative = digits.startsWith('-');
  final body = digits.replaceAll('-', '');
  if (body.isEmpty) return null;
  final value = int.tryParse(body);
  if (value == null) return null;
  return negative ? -value : value;
}

/// A decimal from a text field (money, quantities, rates), or null.
/// Reads Bangla digits and ignores grouping commas.
double? parseDecimal(String input) {
  final cleaned = toWesternDigits(input).replaceAll(',', '').replaceAll(RegExp(r'[^0-9.\-]'), '');
  final body = cleaned.startsWith('-') ? cleaned.substring(1) : cleaned;
  if (body.isEmpty || body == '.') return null;
  final value = double.tryParse(body);
  if (value == null) return null;
  return cleaned.startsWith('-') ? -value : value;
}

/// [percent]% of [amount], the way a percentage discount is taken.
///
/// In whole taka, half a taka rounding up, while [amount] is itself whole
/// taka, exactly as before paisa existed (10% of ৳105 is ৳11); to the paisa
/// once [amount] has paisa of its own (10% of ৳42.50 is ৳4.25). The web
/// form takes it the same way (store-management/lib/decimal.ts).
Money percentOf(Money amount, num percent) {
  final exact = amount * percent / 100;
  return hasPaisa(amount) ? roundMoney(exact) : roundTo(exact, 0);
}

/// [part] as a percentage of [whole]; 0 when there is nothing to measure
/// against.
///
/// A day with no sales yet has no margin, and a month with no sales has
/// nothing to grow from: both read 0%, not NaN, infinity or a scary −100%.
double sharePercent(num part, num whole) {
  if (!part.isFinite || !whole.isFinite || whole <= 0) return 0;
  final percent = part / whole * 100;
  return percent.isFinite ? percent : 0;
}

/// A percentage, "+12.5%" for a change; [signed] false for a share such as a
/// margin, which is not a rise ("28.1%").
String formatPercent(num value, {int digits = 1, bool signed = true}) {
  // Nothing to report reads "0%", not "0.0%" or "NaN%".
  if (!value.isFinite || value.abs() < 0.05) value = 0;
  if (value == 0) digits = 0;
  final sign = signed && value > 0 ? '+' : '';
  final number = NumberFormat.decimalPatternDigits(locale: _f.locale, decimalDigits: digits).format(value);
  return '$sign$number%';
}
