import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/search_text.dart';
import '../../l10n/l10n.dart';

/// The Parties tab's list, held on the phone so it can be filtered by
/// balance, sorted and searched by phone (docs/FEATURES.md §5).
///
/// `GET /parties` filters by type and name only, and pages at most 100 at a
/// time. Asking "who owes me money" of a paged list would only search the
/// pages already scrolled through, so each tab loads its whole list once:
/// the first page says how many there are, the rest come four at a time, and
/// a refresh after a change is mostly `304 Not Modified` from the HTTP
/// cache. A shop with 300 customers is three requests.
final partyDirectoryProvider = FutureProvider.autoDispose.family<List<Party>, String>((ref, type) async {
  ref.watch(activeStoreIdProvider);
  // A sale, purchase or payment moves a balance; reload when one lands.
  ref.watch(changesProvider.select((c) => (c['parties'] ?? 0) + (c['sales'] ?? 0) + (c['purchases'] ?? 0) + (c['payments'] ?? 0)));
  final api = ref.read(apiClientProvider);

  Future<PageResult<Party>> page(int offset) =>
      api.getPage('/parties', Party.fromJson, query: {'type': type, 'limit': _pageSize, 'offset': offset});

  final first = await page(0);
  final byId = <String, Party>{for (final party in first.items) party.id: party};
  final total = first.total.clamp(0, _maxParties);
  final offsets = [for (var offset = _pageSize; offset < total; offset += _pageSize) offset];
  for (var i = 0; i < offsets.length; i += 4) {
    final pages = await Future.wait([for (final offset in offsets.skip(i).take(4)) page(offset)]);
    // Keyed by id: a party added while this loads shifts the pages by one,
    // and would otherwise be listed twice.
    for (final result in pages) {
      for (final party in result.items) {
        byId.putIfAbsent(party.id, () => party);
      }
    }
  }
  return byId.values.toList();
});

/// Parties of [type] whose whole NID number is [digits]. Only the server
/// has whole numbers; a party on the phone carries the last four digits
/// (API_CONTRACT 3.4).
final partyNidSearchProvider = FutureProvider.autoDispose.family<List<Party>, (String, String)>((ref, args) async {
  final (type, digits) = args;
  final page = await ref.read(apiClientProvider).getPage('/parties', Party.fromJson, query: {'type': type, 'search': digits, 'limit': 20});
  return page.items;
});

/// The digits of [query] when it could be a whole NID number (10, 13 or 17
/// digits, Bangla or not, spaces allowed), else null.
String? nidQuery(String query) {
  final digits = normalizeSearch(query).replaceAll(RegExp(r'[\s-]'), '');
  if (!RegExp(r'^\d+$').hasMatch(digits)) return null;
  return const {10, 13, 17}.contains(digits.length) ? digits : null;
}

/// The API's own ceiling for one page.
const _pageSize = 100;

/// Far beyond any one shop; it only bounds the work if a list ever is.
const _maxParties = 5000;

/// Which parties a tab shows, by where their balance stands.
///
/// Read through [Party.due], which turns the shop's single sign into "owed
/// the usual way round": a customer who owes the shop, or a supplier the
/// shop owes. Below zero is money paid ahead.
enum PartyBalanceFilter {
  all,
  due,
  advance,
  settled;

  bool matches(Party party) => switch (this) {
        all => true,
        due => party.hasDue,
        advance => party.inAdvance,
        settled => !party.hasDue && !party.inAdvance,
      };

  /// Where the shop also buys from customers (or sells to suppliers), what is
  /// below zero is not only money paid ahead: [bothWays] names who is to pay.
  String label(AppLocalizations l10n, {required bool customers, bool bothWays = false}) => switch (this) {
        all => l10n.all,
        due => customers ? l10n.partyFilterToCollect : l10n.partyFilterToPay,
        advance => !bothWays ? l10n.partyFilterAdvance : (customers ? l10n.partyFilterToPay : l10n.partyFilterToCollect),
        settled => l10n.settled,
      };
}

/// How the Parties list is ordered. Kept on the device ([prefKey]).
enum PartySort {
  newest,
  nameAsc,
  balanceHigh;

  static const prefKey = 'parties.sort';

  static PartySort parse(String? value) => values.firstWhere((s) => s.name == value, orElse: () => newest);

  String label(AppLocalizations l10n) => switch (this) {
        newest => l10n.partySortNewest,
        nameAsc => l10n.partySortName,
        balanceHigh => l10n.partySortBalance,
      };

  IconData get icon => switch (this) {
        newest => AppIcons.addedDate,
        nameAsc => AppIcons.textName,
        balanceHigh => AppIcons.due,
      };
}

/// [parties] narrowed to [filter] and [query], in [sort] order.
///
/// [parties] arrive newest first (the server's order), which is what
/// [PartySort.newest] keeps; the other orders fall back to it on ties.
List<Party> filterParties(List<Party> parties, {PartyBalanceFilter filter = PartyBalanceFilter.all, String query = '', PartySort sort = PartySort.newest}) {
  final search = _PartyQuery(query);
  final shown = [
    for (final party in parties)
      if (filter.matches(party) && search.matches(party)) party,
  ];
  final order = {for (var i = 0; i < parties.length; i++) parties[i].id: i};
  int byAge(Party a, Party b) => order[a.id]!.compareTo(order[b.id]!);
  switch (sort) {
    case PartySort.newest:
      break;
    case PartySort.nameAsc:
      shown.sort((a, b) {
        final named = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return named != 0 ? named : byAge(a, b);
      });
    case PartySort.balanceHigh:
      shown.sort((a, b) {
        final owed = b.due.compareTo(a.due);
        return owed != 0 ? owed : byAge(a, b);
      });
  }
  return shown;
}

/// A search typed into the Parties tab.
///
/// Matches the name, address or father's name the way the catalog matches item names
/// (`core/catalog.dart`): each word typed must start some word of the party,
/// spelled as typed, romanized, or by its consonants, so "rahim" finds
/// "রহিম" and a typo in the vowels still lands. Three digits or more also
/// look inside the phone number, which is how a shop most often knows who
/// is on the line.
class _PartyQuery {
  _PartyQuery(String text) : normalized = normalizeSearch(text).trim() {
    words = searchWords(normalized);
    spellings = words.map(romanize).toList();
    skeletons = spellings.map(skeletonOf).toList();
    digits = normalized.replaceAll(RegExp(r'\D'), '');
  }

  final String normalized;
  late final List<String> words;
  late final List<String> spellings;
  late final List<String> skeletons;
  late final String digits;

  bool matches(Party party) {
    if (normalized.isEmpty) return true;
    final entry = _entries[party] ??= _PartyEntry(party);
    if (digits.length >= 3 && entry.phoneDigits.contains(digits)) return true;
    if (entry.text.contains(normalized)) return true;
    for (var i = 0; i < words.length; i++) {
      if (!entry.matchesWord(words[i], spellings[i], skeletons[i])) return false;
    }
    return words.isNotEmpty;
  }

  /// Worked out once per party, not on every keystroke.
  static final _entries = Expando<_PartyEntry>();
}

class _PartyEntry {
  _PartyEntry(Party party)
      : text = normalizeSearch('${party.name} ${party.address ?? ''} ${party.extra.fatherName ?? ''}'),
        phoneDigits = normalizeSearch(party.phone ?? '').replaceAll(RegExp(r'\D'), '') {
    words = searchWords(text);
    spellings = words.map(romanize).toList();
    skeletons = spellings.map(skeletonOf).toList();
  }

  final String text;
  final String phoneDigits;
  late final List<String> words;
  late final List<String> spellings;
  late final List<String> skeletons;

  bool matchesWord(String word, String spelling, String skeleton) {
    for (var i = 0; i < words.length; i++) {
      if (words[i].startsWith(word)) return true;
      if (spelling.length >= 2 && spellings[i].startsWith(spelling)) return true;
      if (skeleton.length >= 2 && skeletons[i].startsWith(skeleton)) return true;
    }
    return false;
  }
}
