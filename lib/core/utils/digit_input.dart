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
  const DigitsInputFormatter({this.signed = false, this.decimal = false});

  /// Allow a single leading minus (an opening balance can be negative).
  final bool signed;

  /// Allow one decimal point (interest rates).
  final bool decimal;

  /// Whole numbers only: quantities, amounts in whole taka, PINs.
  static const whole = DigitsInputFormatter();

  /// A value that may be negative, such as an opening balance.
  static const wholeSigned = DigitsInputFormatter(signed: true);

  /// A rate or factor that need not land on a whole number.
  static const decimalNumber = DigitsInputFormatter(decimal: true);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final normalized = toWesternDigits(newValue.text);
    final out = StringBuffer();
    var seenDot = false;
    for (var i = 0; i < normalized.length; i++) {
      final char = normalized[i];
      if (char.codeUnitAt(0) >= 0x30 && char.codeUnitAt(0) <= 0x39) {
        out.write(char);
      } else if (signed && char == '-' && out.isEmpty) {
        out.write(char);
      } else if (decimal && char == '.' && !seenDot) {
        seenDot = true;
        out.write(char);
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
