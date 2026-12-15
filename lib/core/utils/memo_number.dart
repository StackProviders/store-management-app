// Memo numbers read `INV-A-125` (NEXT_TASKS ১৫): Latin letters and digits,
// whatever language the app is in. Before that they were `ক-১২৫`, a Bangla
// letter per member's book and Bangla digits. The server numbers new memos;
// this is for the numbers a phone already holds for selling offline.

/// The letters books were handed out under, in order (server
/// `lib/memo-rules.ts` `MEMO_LETTERS`).
const _letters = 'কখগঘচছজঝটঠডঢতথদধনপফবভমযরলশষসহ';

/// A book's code, in the letters' order: no I or O, which read as 1 and 0.
const _codes = 'ABCDEFGHJKLMNPQRSTUVWXYZ';

final _oldStyle = RegExp('^(?:(.+)-)?([$_letters]{1,2})-([০-৯0-9]+)\$');

String _codeAt(int index) {
  var code = '';
  for (var n = index; n >= 0; n = n ~/ _codes.length - 1) {
    code = _codes[n % _codes.length] + code;
  }
  return code;
}

/// A number of the older style in today's: `ক-১২৫` → `INV-A-125`,
/// `MIR-খ-৭` → `MIR-INV-B-7`. Anything else comes back as it is.
String modernMemoNumber(String number) {
  final match = _oldStyle.firstMatch(number);
  if (match == null) return number;
  final at = [for (final unit in match[2]!.codeUnits) _letters.indexOf(String.fromCharCode(unit))];
  final index = at.length == 1 ? at[0] : _letters.length * (1 + at[0]) + at[1];
  final serial = match[3]!.replaceAllMapped(RegExp('[০-৯]'), (m) => '${m[0]!.codeUnitAt(0) - 0x09E6}');
  final branch = match[1] == null ? '' : '${match[1]}-';
  return '${branch}INV-${_codeAt(index)}-$serial';
}
