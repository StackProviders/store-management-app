import 'package:flutter/services.dart';

import 'money.dart';

/// What an editable numeric field accepts, and what it holds afterwards.
///
/// Every numeric field in the app used `FilteringTextInputFormatter.digitsOnly`,
/// which is `[0-9]` only. On a phone set to বাংলা the keyboard's number row
/// emits Bangla digits (০-৯), so the shop owner typed an amount and **nothing
/// appeared**; pasting `৳২,৫০০` out of an invoice or out of an SMS this app
/// sent left the field empty too. The fields that had no formatter at all —
/// a party's opening balance, a custom warranty period, a loan's interest —
/// took the Bangla digits, showed them, and then failed their own validator
/// ("Enter a whole number") or silently saved 0.
///
/// So: a numeric field rewrites Bangla digits to 0-9 as they arrive and keeps
/// only what its kind allows. The field always holds digits it can parse, and
/// never shows the user a number it is about to reject. Amounts are still
/// *displayed* in Bangla digits everywhere else (`formatMoney`); this is only
/// about what can be typed into a box and read back out.
class DigitsInputFormatter extends TextInputFormatter {
  const DigitsInputFormatter({this.signed = false, this.decimal = false, this.maxDecimals});

  /// Allow a single leading minus (an opening balance can be negative).
  final bool signed;

  /// Allow one decimal point (rates, money, quantities).
  final bool decimal;

  /// Digits kept after the point, when [decimal]; null keeps them all.
  /// Further digits are dropped as they are typed, so a box never shows more
  /// places than the server keeps.
  final int? maxDecimals;

  /// Whole numbers only: counts, days, PINs.
  static const whole = DigitsInputFormatter();

  /// A value that may be negative, such as an opening balance in whole taka.
  static const wholeSigned = DigitsInputFormatter(signed: true);

  /// A rate or factor that need not land on a whole number.
  static const decimalNumber = DigitsInputFormatter(decimal: true);

  /// Money, to the paisa: `42.50`, `5.08`.
  static const money = DigitsInputFormatter(decimal: true, maxDecimals: 2);

  /// Money that may be negative (an opening balance that is an advance).
  static const moneySigned = DigitsInputFormatter(signed: true, decimal: true, maxDecimals: 2);

  /// A quantity or stock figure, to a thousandth: `1.5`, `0.25`.
  static const quantity = DigitsInputFormatter(decimal: true, maxDecimals: 3);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final normalized = toWesternDigits(newValue.text);
    final out = StringBuffer();
    var seenDot = false;
    var places = 0;
    for (var i = 0; i < normalized.length; i++) {
      final char = normalized[i];
      if (char.codeUnitAt(0) >= 0x30 && char.codeUnitAt(0) <= 0x39) {
        if (seenDot && maxDecimals != null && places >= maxDecimals!) continue;
        if (seenDot) places++;
        out.write(char);
      } else if (signed && char == '-' && out.isEmpty) {
        out.write(char);
      } else if (decimal && (char == '.' || char == '।') && !seenDot && (maxDecimals == null || maxDecimals! > 0)) {
        // A Bangla keyboard may offer the dari (।) where a point would be.
        seenDot = true;
        out.write('.');
      }
    }
    final text = out.toString();
    if (text == newValue.text) return newValue;
    // Keep the caret where the user left it, measured from the end, so
    // rewriting ০ to 0 (same length) or dropping a stray character does not
    // throw the cursor to the start mid-word.
    final fromEnd = newValue.text.length - newValue.selection.baseOffset;
    final offset = (text.length - fromEnd).clamp(0, text.length);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
      composing: TextRange.empty,
    );
  }
}
