/// Text matching for on-device search, across Bangla and English.
///
/// A shop names things either way ("Charger", "চার্জার") and people type in
/// whichever script their keyboard is on. So every word also gets a rough
/// Latin spelling ([romanize]) and the consonants of that spelling
/// ([skeletonOf]): "চার্জার" and "charger" both come out as `crjr` and find
/// each other. Vowels are left out of the skeleton because the two scripts
/// disagree on them most ("bulb" is written "বাল্ব"); the full spelling is
/// still there to rank the closer match first.
library;

/// Lowercase, Bangla digits as ASCII, invisible joiners dropped, and nukta
/// letters and split vowel signs composed, so a word typed on two different
/// keyboards compares equal.
String normalizeSearch(String text) {
  final runes = text.toLowerCase().runes.toList();
  final out = StringBuffer();
  for (var i = 0; i < runes.length; i++) {
    var c = runes[i];
    if (_invisible.contains(c)) continue;
    if (c >= 0x09E6 && c <= 0x09EF) c = 0x30 + (c - 0x09E6);
    final next = i + 1 < runes.length ? runes[i + 1] : -1;
    final composed = _compose[(c, next)];
    if (composed != null) {
      out.writeCharCode(composed);
      i++;
      continue;
    }
    out.writeCharCode(c);
  }
  return out.toString();
}

/// The words of [normalized] text: runs of letters, vowel signs and digits.
List<String> searchWords(String normalized) =>
    normalized.split(_separators).where((word) => word.isNotEmpty).toList();

/// Whether every word of [query] is in [text], as typed or by its sound in
/// the other script ("kisti" finds "কিস্তি"). For a short list of names; items
/// have their own ranked search. An empty [query] matches everything.
bool matchesText(String query, String text) {
  final all = normalizeSearch(text);
  final spellings = searchWords(all).map(romanize).toList();
  return searchWords(normalizeSearch(query)).every((word) {
    final sound = romanize(word);
    return all.contains(word) || (sound.length >= 3 && spellings.any((spelling) => spelling.startsWith(sound)));
  });
}

/// [normalized] with everything between words removed ("type-c" → "typec"),
/// so a query typed without its spaces or dashes still matches.
String compactSearch(String normalized) => normalized.replaceAll(_separators, '');

/// A rough Latin spelling of one normalized [word], the same for a Bangla
/// word and the English one it is borrowed from: "ফ্যান" and "fan" are both
/// `fan`, "ক্যাবল" and "cable" both `kabl`.
String romanize(String word) {
  if (word.isEmpty) return word;
  return word.runes.any(_isBangla) ? _romanizeBangla(word) : _romanizeLatin(word);
}

/// How Bangla spells out a run of English capitals ("LED" is এলইডি, "USB"
/// ইউএসবি), as [romanize] reads that Bangla: `elidi`, `iuesbi`. Null for
/// anything but 2 to 5 Latin letters.
String? acronymSpelling(String word) {
  if (!_acronym.hasMatch(word)) return null;
  return _collapse(word.toUpperCase().split('').map((letter) => _letterNames[letter]!).join());
}

final _acronym = RegExp(r'^[A-Za-z]{2,5}$');

/// The Bangla name of each English letter, romanized: এ, বি, সি, ডি…
const _letterNames = {
  'A': 'e', 'B': 'bi', 'C': 'si', 'D': 'di', 'E': 'i', 'F': 'ef', 'G': 'ji', 'H': 'eic', 'I': 'ai',
  'J': 'je', 'K': 'ke', 'L': 'el', 'M': 'em', 'N': 'en', 'O': 'o', 'P': 'pi', 'Q': 'kiu', 'R': 'ar',
  'S': 'es', 'T': 'ti', 'U': 'iu', 'V': 'bi', 'W': 'dabliu', 'X': 'eks', 'Y': 'oiai', 'Z': 'jed',
};

/// The consonants of a [romanize]d word, repeats collapsed (`charger` →
/// `crjr`). Digits stay, so "33w" keeps its "33".
String skeletonOf(String romanized) => _collapse(romanized.replaceAll(_vowels, ''));

/// Edit distance from [query] to the closest prefix of [word] (insertions,
/// deletions, substitutions and swaps of neighbours), so "chargr" is one
/// edit from "charger". Anything over [max] comes back as `max + 1`.
int prefixDistance(String query, String word, int max) => _distance(query, word, max, prefix: true);

/// Edit distance between the whole of [a] and [b], or `max + 1` when it is
/// more than [max].
int editDistance(String a, String b, int max) => _distance(a, b, max, prefix: false);

int _distance(String query, String word, int max, {required bool prefix}) {
  final a = query.runes.toList();
  final b = word.runes.toList();
  if (a.isEmpty) return prefix ? 0 : (b.length <= max ? b.length : max + 1);
  if (b.length < a.length - max || (!prefix && b.length > a.length + max)) return max + 1;
  // Rows of the Damerau–Levenshtein table. The answer is the best cell of
  // the last row rather than its end, because any prefix of the word may
  // be where the match stops.
  var twoBack = <int>[];
  var previous = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, i);
    var rowBest = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var value = _min3(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost);
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] && twoBack[j - 2] + 1 < value) {
        value = twoBack[j - 2] + 1;
      }
      current[j] = value;
      if (value < rowBest) rowBest = value;
    }
    if (rowBest > max) return max + 1;
    twoBack = previous;
    previous = current;
  }
  if (!prefix) return previous.last <= max ? previous.last : max + 1;
  var best = max + 1;
  for (final value in previous) {
    if (value < best) best = value;
  }
  return best;
}

int _min3(int a, int b, int c) => a < b ? (a < c ? a : c) : (b < c ? b : c);

bool _isBangla(int c) => c >= 0x0980 && c <= 0x09FF;

final _separators = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
final _shortU = RegExp('(?<![aeiou])u(?=[bcdfgjklmnpqrstvxz](?:[bcdfghjklmnpqrstvxz]|\$))');
final _vowels = RegExp('[aeiou]');

/// Zero-width joiners and spaces, the soft hyphen and the byte-order mark.
const _invisible = {0x200B, 0x200C, 0x200D, 0x00AD, 0xFEFF};

/// Two code points some keyboards send for what is one letter elsewhere.
const _compose = <(int, int), int>{
  (0x09A1, 0x09BC): 0x09DC, // ড + ় → ড়
  (0x09A2, 0x09BC): 0x09DD, // ঢ + ় → ঢ়
  (0x09AF, 0x09BC): 0x09DF, // য + ় → য়
  (0x09C7, 0x09BE): 0x09CB, // ে + া → ো
  (0x09C7, 0x09D7): 0x09CC, // ে + ৗ → ৌ
};

String _collapse(String text) {
  final out = StringBuffer();
  int? last;
  for (final c in text.runes) {
    if (c != last) out.writeCharCode(c);
    last = c;
  }
  return out.toString();
}

/// English spelling to roughly how Bangla writes the sound: "ph" is ফ (f),
/// a soft "c" is স (s), "v" is ভ (b), a final silent "e" is dropped.
String _romanizeLatin(String word) {
  // The short "u" of hub, bus and bulb is আ in Bangla (হাব, বাস, বাল্ব);
  // the long one of tube and unit, before a consonant and a vowel, is not.
  var s = word.replaceAll(_shortU, 'a');
  if (s.length > 3 && s.endsWith('e') && !_vowels.hasMatch(s[s.length - 2])) s = s.substring(0, s.length - 1);
  s = s
      .replaceAll(RegExp('^kn'), 'n')
      .replaceAll(RegExp('^wr'), 'r')
      .replaceAll(RegExp('[st]ion'), 'sn')
      // "C" holds the চ sound until the hard "c" has become "k".
      .replaceAll('tch', 'C')
      .replaceAll('ch', 'C')
      .replaceAll('sh', 's')
      .replaceAll('ph', 'f')
      .replaceAll(RegExp('(?<=[aeiou])gh'), '')
      .replaceAll('ck', 'k')
      .replaceAll('kh', 'k')
      .replaceAll('gh', 'g')
      .replaceAll('th', 't')
      .replaceAll('dh', 'd')
      .replaceAll('bh', 'b')
      .replaceAll('jh', 'j')
      .replaceAll(RegExp('c(?=[eiy])'), 's')
      .replaceAll('c', 'k')
      .replaceAll('C', 'c')
      .replaceAll(RegExp('g(?=[eiy])'), 'j')
      .replaceAll(RegExp('ng(?![aeiou])'), 'n')
      .replaceAll('x', 'ks')
      .replaceAll('q', 'k')
      .replaceAll('z', 'j')
      .replaceAll('v', 'b')
      .replaceAll('w', 'u')
      .replaceAll('y', 'i')
      .replaceAll('ee', 'i')
      .replaceAll('ea', 'i')
      .replaceAll('oo', 'u');
  return _collapse(s);
}

String _romanizeBangla(String word) {
  final runes = word.runes.toList();
  final out = StringBuffer();
  for (var i = 0; i < runes.length; i++) {
    final c = runes[i];
    if (c == _hasant) continue;
    // য after a hasant is the ya-phala: the "æ" of ব্যাগ (bag), not a "j".
    if (c == 0x09AF && i > 0 && runes[i - 1] == _hasant) {
      out.write('a');
      continue;
    }
    final sound = _banglaSounds[c];
    if (sound != null) {
      out.write(sound);
    } else if (!_isBangla(c)) {
      out.writeCharCode(c);
    }
  }
  return _collapse(out.toString());
}

const _hasant = 0x09CD;

const _banglaSounds = <int, String>{
  // Consonants, aspirated ones folded into their plain pair.
  0x0995: 'k', 0x0996: 'k', 0x0997: 'g', 0x0998: 'g', 0x0999: 'n', // ক খ গ ঘ ঙ
  0x099A: 'c', 0x099B: 'c', 0x099C: 'j', 0x099D: 'j', 0x099E: 'n', // চ ছ জ ঝ ঞ
  0x099F: 't', 0x09A0: 't', 0x09A1: 'd', 0x09A2: 'd', 0x09A3: 'n', // ট ঠ ড ঢ ণ
  0x09A4: 't', 0x09A5: 't', 0x09A6: 'd', 0x09A7: 'd', 0x09A8: 'n', // ত থ দ ধ ন
  0x09AA: 'p', 0x09AB: 'f', 0x09AC: 'b', 0x09AD: 'b', 0x09AE: 'm', // প ফ ব ভ ম
  0x09AF: 'j', 0x09B0: 'r', 0x09B2: 'l', // য র ল
  0x09B6: 's', 0x09B7: 's', 0x09B8: 's', 0x09B9: 'h', // শ ষ স হ
  0x09DC: 'r', 0x09DD: 'r', 0x09DF: 'i', 0x09CE: 't', // ড় ঢ় য় ৎ
  0x09F0: 'r', 0x09F1: 'u', // ৰ ৱ
  0x0982: 'n', // ং
  // Vowels and vowel signs.
  0x0985: 'o', 0x0986: 'a', 0x0987: 'i', 0x0988: 'i', 0x0989: 'u', 0x098A: 'u', // অ আ ই ঈ উ ঊ
  0x098B: 'ri', 0x098F: 'e', 0x0990: 'oi', 0x0993: 'o', 0x0994: 'ou', // ঋ এ ঐ ও ঔ
  0x09BE: 'a', 0x09BF: 'i', 0x09C0: 'i', 0x09C1: 'u', 0x09C2: 'u', 0x09C3: 'ri', // া ি ী ু ূ ৃ
  0x09C7: 'e', 0x09C8: 'oi', 0x09CB: 'o', 0x09CC: 'ou', 0x09D7: 'ou', // ে ৈ ো ৌ ৗ
};
