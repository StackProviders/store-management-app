/// A whole Taka amount in words for invoices, in the Bangladeshi system
/// (hundred, thousand, lakh, crore): "One thousand two hundred fifty",
/// "এক হাজার দুইশত পঞ্চাশ". Negative amounts read as their absolute value.
String amountInWords(int amount, {required bool bangla}) {
  final n = amount.abs();
  if (n == 0) return bangla ? 'শূন্য' : 'Zero';
  final words = bangla ? _bangla(n) : _english(n);
  return bangla ? words : words[0].toUpperCase() + words.substring(1);
}

const _crore = 10000000;
const _lakh = 100000;

String _english(int n) {
  final parts = <String>[
    if (n >= _crore) '${_english(n ~/ _crore)} crore',
    if (n % _crore >= _lakh) '${_englishUnder100(n % _crore ~/ _lakh)} lakh',
    if (n % _lakh >= 1000) '${_englishUnder100(n % _lakh ~/ 1000)} thousand',
    if (n % 1000 >= 100) '${_englishOnes[n % 1000 ~/ 100]} hundred',
    if (n % 100 > 0) _englishUnder100(n % 100),
  ];
  return parts.join(' ');
}

String _englishUnder100(int n) => n < 20 ? _englishOnes[n] : _englishTens[n ~/ 10] + (n % 10 == 0 ? '' : '-${_englishOnes[n % 10]}');

const _englishOnes = [
  '', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', //
  'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _englishTens = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];

String _bangla(int n) {
  final parts = <String>[
    if (n >= _crore) '${_bangla(n ~/ _crore)} কোটি',
    if (n % _crore >= _lakh) '${_banglaUnder100[n % _crore ~/ _lakh]} লক্ষ',
    if (n % _lakh >= 1000) '${_banglaUnder100[n % _lakh ~/ 1000]} হাজার',
    if (n % 1000 >= 100) '${_banglaUnder100[n % 1000 ~/ 100]}শত',
    if (n % 100 > 0) _banglaUnder100[n % 100],
  ];
  return parts.join(' ');
}

/// 0–99: Bangla number words are irregular, so every one is listed.
const _banglaUnder100 = [
  '', 'এক', 'দুই', 'তিন', 'চার', 'পাঁচ', 'ছয়', 'সাত', 'আট', 'নয়', //
  'দশ', 'এগারো', 'বারো', 'তেরো', 'চৌদ্দ', 'পনেরো', 'ষোলো', 'সতেরো', 'আঠারো', 'উনিশ',
  'বিশ', 'একুশ', 'বাইশ', 'তেইশ', 'চব্বিশ', 'পঁচিশ', 'ছাব্বিশ', 'সাতাশ', 'আটাশ', 'ঊনত্রিশ',
  'ত্রিশ', 'একত্রিশ', 'বত্রিশ', 'তেত্রিশ', 'চৌত্রিশ', 'পঁয়ত্রিশ', 'ছত্রিশ', 'সাঁইত্রিশ', 'আটত্রিশ', 'ঊনচল্লিশ',
  'চল্লিশ', 'একচল্লিশ', 'বিয়াল্লিশ', 'তেতাল্লিশ', 'চুয়াল্লিশ', 'পঁয়তাল্লিশ', 'ছেচল্লিশ', 'সাতচল্লিশ', 'আটচল্লিশ', 'ঊনপঞ্চাশ',
  'পঞ্চাশ', 'একান্ন', 'বায়ান্ন', 'তিপ্পান্ন', 'চুয়ান্ন', 'পঞ্চান্ন', 'ছাপ্পান্ন', 'সাতান্ন', 'আটান্ন', 'ঊনষাট',
  'ষাট', 'একষট্টি', 'বাষট্টি', 'তেষট্টি', 'চৌষট্টি', 'পঁয়ষট্টি', 'ছেষট্টি', 'সাতষট্টি', 'আটষট্টি', 'ঊনসত্তর',
  'সত্তর', 'একাত্তর', 'বাহাত্তর', 'তিয়াত্তর', 'চুয়াত্তর', 'পঁচাত্তর', 'ছিয়াত্তর', 'সাতাত্তর', 'আটাত্তর', 'ঊনআশি',
  'আশি', 'একাশি', 'বিরাশি', 'তিরাশি', 'চুরাশি', 'পঁচাশি', 'ছিয়াশি', 'সাতাশি', 'আটাশি', 'ঊননব্বই',
  'নব্বই', 'একানব্বই', 'বিরানব্বই', 'তিরানব্বই', 'চুরানব্বই', 'পঁচানব্বই', 'ছিয়ানব্বই', 'সাতানব্বই', 'আটানব্বই', 'নিরানব্বই',
];
