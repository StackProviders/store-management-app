/// Numbers said aloud, written as digits (NEXT_TASKS ৩): voice gives
/// "ওসাকা পাঁচ ওয়াট" or "Osaka fifteen watt", and the shop's item is
/// "Osaka 5W" / "ওসাকা 15 ওয়াট". Words become ASCII digits, the way item
/// names are usually written; Bangla digits (৫) become 5 too. Everything
/// else is left as it was said.
String spokenNumbersToDigits(String text) {
  final out = <String>[];
  int? total; // the number being read, null when not inside one
  var current = 0;

  void flush() {
    if (total != null) out.add('${total! + current}');
    total = null;
    current = 0;
  }

  for (final raw in text.trim().split(RegExp(r'\s+'))) {
    if (raw.isEmpty) continue;
    final word = _fold(raw.toLowerCase());
    final parts = word.contains('-') ? word.split('-') : [word];
    final values = [for (final p in parts) _value(p)];
    if (values.any((v) => v == null)) {
      flush();
      out.add(_asciiDigits(raw));
      continue;
    }
    for (final v in values.cast<_Word>()) {
      switch (v) {
        case _Word(kind: _Kind.thousand):
          total = (total ?? 0) + (current == 0 ? 1 : current) * 1000;
          current = 0;
        case _Word(kind: _Kind.hundred):
          total ??= 0;
          current = (current == 0 ? 1 : current) * 100;
        case _Word(:final value):
          // "twenty five" and "পাঁচশো পঞ্চাশ" add up; "পাঁচ পাঁচ" is two numbers.
          final fits = total == null ||
              (current % 100 == 0 && (value < 100 || current == 0)) ||
              (current % 10 == 0 && current % 100 >= 20 && value < 10);
          if (!fits) flush();
          total ??= 0;
          current += value;
      }
    }
  }
  flush();
  return out.join(' ');
}

enum _Kind { number, hundred, thousand }

class _Word {
  const _Word(this.value, [this.kind = _Kind.number]);
  final int value;
  final _Kind kind;
}

_Word? _value(String word) {
  if (_hundred.contains(word)) return const _Word(100, _Kind.hundred);
  if (_thousand.contains(word)) return const _Word(1000, _Kind.thousand);
  final n = _numbers[word];
  if (n != null) return _Word(n);
  // "পাঁচশো", "দুইশ", "একশত": a number glued to "hundred".
  for (final suffix in const ['শো', 'শত', 'শ']) {
    if (word.endsWith(suffix)) {
      final head = _numbers[word.substring(0, word.length - suffix.length)];
      if (head != null && head > 0 && head < 10) return _Word(head * 100);
    }
  }
  return null;
}

/// য়, ড়, ঢ় come as one letter or as a letter and a dot below; read both.
String _fold(String s) => s.replaceAll('\u09AF\u09BC', '\u09DF').replaceAll('\u09A1\u09BC', '\u09DC').replaceAll('\u09A2\u09BC', '\u09DD');

String _asciiDigits(String s) =>
    String.fromCharCodes(s.runes.map((c) => c >= 0x09E6 && c <= 0x09EF ? 0x30 + c - 0x09E6 : c));

const _hundred = {'hundred', 'শো', 'শ', 'শত'};
const _thousand = {'thousand', 'হাজার'};

const _bangla = [
  'শূন্য', 'এক', 'দুই', 'তিন', 'চার', 'পাঁচ', 'ছয়', 'সাত', 'আট', 'নয়', //
  'দশ', 'এগারো', 'বারো', 'তেরো', 'চৌদ্দ', 'পনেরো', 'ষোলো', 'সতেরো', 'আঠারো', 'উনিশ',
  'বিশ', 'একুশ', 'বাইশ', 'তেইশ', 'চব্বিশ', 'পঁচিশ', 'ছাব্বিশ', 'সাতাশ', 'আঠাশ', 'ঊনত্রিশ',
  'ত্রিশ', 'একত্রিশ', 'বত্রিশ', 'তেত্রিশ', 'চৌত্রিশ', 'পঁয়ত্রিশ', 'ছত্রিশ', 'সাঁইত্রিশ', 'আটত্রিশ', 'ঊনচল্লিশ',
  'চল্লিশ', 'একচল্লিশ', 'বিয়াল্লিশ', 'তেতাল্লিশ', 'চুয়াল্লিশ', 'পঁয়তাল্লিশ', 'ছেচল্লিশ', 'সাতচল্লিশ', 'আটচল্লিশ', 'ঊনপঞ্চাশ',
  'পঞ্চাশ', 'একান্ন', 'বাহান্ন', 'তিপ্পান্ন', 'চুয়ান্ন', 'পঞ্চান্ন', 'ছাপ্পান্ন', 'সাতান্ন', 'আটান্ন', 'ঊনষাট',
  'ষাট', 'একষট্টি', 'বাষট্টি', 'তেষট্টি', 'চৌষট্টি', 'পঁয়ষট্টি', 'ছেষট্টি', 'সাতষট্টি', 'আটষট্টি', 'ঊনসত্তর',
  'সত্তর', 'একাত্তর', 'বাহাত্তর', 'তিয়াত্তর', 'চুয়াত্তর', 'পঁচাত্তর', 'ছিয়াত্তর', 'সাতাত্তর', 'আটাত্তর', 'ঊনআশি',
  'আশি', 'একাশি', 'বিরাশি', 'তিরাশি', 'চুরাশি', 'পঁচাশি', 'ছিয়াশি', 'সাতাশি', 'অষ্টআশি', 'ঊননব্বই',
  'নব্বই', 'একানব্বই', 'বিরানব্বই', 'তিরানব্বই', 'চুরানব্বই', 'পঁচানব্বই', 'ছিয়ানব্বই', 'সাতানব্বই', 'আটানব্বই', 'নিরানব্বই',
];

const _english = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', //
  'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _tens = ['twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];

/// Other spellings the recognizer writes.
const _alsoBangla = {
  'ষোল': 16, 'কুড়ি': 20, 'তিরিশ': 30, 'উনত্রিশ': 29, 'উনচল্লিশ': 39,
  'উনপঞ্চাশ': 49, 'উনষাট': 59, 'উনসত্তর': 69, 'উনআশি': 79, 'আটাশি': 88, 'উননব্বই': 89, 'একশো': 100, 'একশ': 100,
};

final Map<String, int> _numbers = {
  for (var i = 0; i < _bangla.length; i++) _fold(_bangla[i]): i,
  for (var i = 0; i < _english.length; i++) _english[i]: i,
  for (var i = 0; i < _tens.length; i++) _tens[i]: (i + 2) * 10,
  for (final e in _alsoBangla.entries) _fold(e.key): e.value,
};
