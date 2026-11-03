import 'dart:math' as math;

import 'package:intl/intl.dart';

/// Money is always an `int` in BDT major units, matching the server
/// (every money column in prisma/schema.prisma is an Int). Never a double.
typedef Money = int;

// South-Asian grouping in both languages; Bangla digits when the app is in
// বাংলা (docs/ARCHITECTURE.md §9). The ৳ always leads, as it does in shops.
String _locale = 'en_IN';
late NumberFormat _currency;
late NumberFormat _plain;
late NumberFormat _quantity;
late NumberFormat _compact;
late NumberFormat _axis;
bool _ready = false;

void _build() {
  _currency = NumberFormat.currency(locale: _locale, symbol: '৳', decimalDigits: 0, customPattern: '¤#,##,##0');
  _plain = NumberFormat('#,##,##0', _locale);
  _quantity = NumberFormat('#,##,##0.##', _locale);
  _compact = NumberFormat.compactCurrency(locale: _locale, symbol: '৳', decimalDigits: 1);
  _axis = NumberFormat.compact(locale: _locale);
  _ready = true;
}

void _ensure() {
  if (!_ready) _build();
}

/// Switches number formatting to `en` or `bn` (Bangla digits).
void setMoneyLanguage(String languageCode) {
  final next = languageCode == 'bn' ? 'bn' : 'en_IN';
  if (next == _locale && _ready) return;
  _locale = next;
  _build();
}

/// ৳1,25,000 (South-Asian digit grouping, as used across Bangladesh).
String formatMoney(num value) {
  _ensure();
  return _currency.format(value);
}

/// 1,25,000 without the symbol (inputs, tables).
String formatNumber(num value) {
  _ensure();
  return _plain.format(value);
}

/// 1.63 / 2 / 1,25,000 — a count that may not land on a whole unit, with
/// trailing zeros dropped. Quantities only; money stays an `int`.
String formatQuantity(num value) {
  _ensure();
  return _quantity.format(value);
}

/// ৳1.2L style for KPI tiles.
String formatMoneyCompact(num value) {
  _ensure();
  if (value.abs() < 100000) return formatMoney(value);
  return _compact.format(value);
}

/// 20K / 1.5L style chart-axis label (no symbol).
String formatAxis(num value) {
  _ensure();
  return value.abs() < 1000 ? _plain.format(value) : _axis.format(value);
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

/// Parses user input like "1,250", "৳ 1250" or "১,২৫০" into whole taka.
Money parseMoney(String input) {
  final ascii = input.replaceAllMapped(RegExp('[০-৯]'), (m) => '${m[0]!.codeUnitAt(0) - 0x09E6}');
  final digits = ascii.replaceAll(RegExp(r'[^0-9\-]'), '');
  if (digits.isEmpty || digits == '-') return 0;
  return int.tryParse(digits) ?? 0;
}

/// [percent]% of [amount] in whole taka, half a taka rounding up, worked
/// in integers so no fraction of a taka is ever carried.
Money percentOf(Money amount, int percent) => (amount * percent + 50) ~/ 100;

String formatPercent(num value, {int digits = 1}) {
  _ensure();
  final sign = value > 0 ? '+' : '';
  final number = NumberFormat.decimalPatternDigits(locale: _locale, decimalDigits: digits).format(value);
  return '$sign$number%';
}
