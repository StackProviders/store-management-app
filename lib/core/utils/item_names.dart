import 'search_text.dart';

/// What makes two item names the same item (NEXT_TASKS ৫): the same words
/// in any order, in either script, with ৫ and 5 alike, and a unit glued on
/// or spelled out ("ওসাকা 15 ওয়াট" = "15W Osaka" = "osaka ১৫ watt").
/// The server keeps the same rule in `lib/item-name-key.ts`.
String itemNameKey(String name) {
  final words = <String>[];
  for (final word in searchWords(normalizeSearch(name))) {
    // "15w" is a number and a unit.
    for (final part in word.split(_digitEdge)) {
      if (part.isEmpty) continue;
      final unit = _units[part];
      words.add(unit ?? (RegExp(r'^\d+$').hasMatch(part) ? _plainNumber(part) : romanize(part)));
    }
  }
  return (words..sort()).join(' ');
}

/// Between a digit and a letter, either way round.
final _digitEdge = RegExp(r'(?<=\d)(?=\D)|(?<=\D)(?=\d)');

/// "05" and "5" are the same number.
String _plainNumber(String digits) => digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');

/// Units as people write them, each to one spelling.
const _units = {
  'w': 'w', 'watt': 'w', 'watts': 'w', 'ওয়াট': 'w', 'ওয়াট': 'w', //
  'kg': 'kg', 'kgs': 'kg', 'kilo': 'kg', 'কেজি': 'kg', 'কিলো': 'kg',
  'g': 'g', 'gm': 'g', 'gms': 'g', 'gram': 'g', 'grams': 'g', 'গ্রাম': 'g',
  'ml': 'ml', 'মিলি': 'ml',
  'l': 'l', 'ltr': 'l', 'liter': 'l', 'litre': 'l', 'লিটার': 'l',
  'v': 'v', 'volt': 'v', 'ভোল্ট': 'v',
  'mah': 'mah',
  'inch': 'inch', 'inches': 'inch', 'ইঞ্চি': 'inch',
  'ft': 'ft', 'feet': 'ft', 'ফুট': 'ft',
  'mm': 'mm', 'মিমি': 'mm',
  'pc': 'pcs', 'pcs': 'pcs', 'piece': 'pcs', 'পিস': 'pcs',
};

/// The first of [names] that is the same item as [name], by [itemNameKey].
/// [except] leaves out the item being edited.
T? findSameName<T>(Iterable<T> items, String name, String Function(T) nameOf, {bool Function(T)? except}) {
  final key = itemNameKey(name);
  if (key.isEmpty) return null;
  for (final item in items) {
    if (except != null && except(item)) continue;
    if (itemNameKey(nameOf(item)) == key) return item;
  }
  return null;
}
