import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/features.dart';
import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/search_text.dart' show matchesText;
import '../../core/widgets/common.dart';
import '../../core/widgets/highlight_text.dart';
import '../../core/widgets/paged_list.dart' show ListRowCard;
import '../../core/widgets/scanner.dart';
import '../../core/widgets/voice_search.dart';
import '../../l10n/l10n.dart';
import '../branches/across_shops.dart' show OtherShopsResults;
import '../items/items_screen.dart' show ItemTile;
import '../sales/sales_list_screen.dart' show SaleTile;

/// What the search looks through. A tag shows one kind with every match;
/// "All" shows a few of each.
enum SearchKind { all, items, sales, parties, purchases }

/// One kind's matches from the server: the rows sent and how many match.
class SearchHits<T> {
  const SearchHits(this.items, this.total);
  final List<T> items;
  final int total;

  /// Every match is here (the overview's preview may already be all of them).
  bool get complete => items.length >= total;

  static SearchHits<T>? fromJson<T>(Json? json, T Function(Json) parse) {
    if (json == null) return null;
    final items = json.objList('items').map(parse).toList();
    return SearchHits(items, json.integer('total', items.length));
  }
}

/// `GET /search`: `null` for a kind that wasn't asked for or can't be read.
class RemoteSearch {
  const RemoteSearch({this.parties, this.sales, this.purchases});
  final SearchHits<Party>? parties;
  final SearchHits<Sale>? sales;
  final SearchHits<Purchase>? purchases;

  factory RemoteSearch.fromJson(Json json) => RemoteSearch(
        parties: SearchHits.fromJson(json.objOrNull('parties'), Party.fromJson),
        sales: SearchHits.fromJson(json.objOrNull('sales'), Sale.fromJson),
        purchases: SearchHits.fromJson(json.objOrNull('purchases'), Purchase.fromJson),
      );

  SearchHits<Object>? of(SearchKind kind) => switch (kind) {
        SearchKind.parties => parties,
        SearchKind.sales => sales,
        SearchKind.purchases => purchases,
        _ => null,
      };
}

/// One field across items (on-device), sales, parties and purchases (server).
/// Results appear as you type; every word must match, in any order, and the
/// matching text is picked out. Tags narrow it to one kind, unpaginated
/// (docs/UI_UX.md §4 "Search everywhere").
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  /// Rows per kind under "All"; the server sends the same number.
  static const _preview = 5;

  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  SearchKind _kind = SearchKind.all;

  /// Server answers by `kind|query`, so going back to a tag or an earlier
  /// spelling shows instantly.
  final _cache = <String, RemoteSearch>{};
  final _inflight = <String>{};

  /// The last query the overview arrived for: shown while the next one loads,
  /// so results don't blink on every keystroke.
  String? _shownQuery;
  Object? _error;

  // Item matches, kept until the query or the catalog changes.
  (String, List<Item>, List<Item>)? _itemMatches;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  static String _key(SearchKind kind, String query) => '${kind.name}|$query';

  static bool _isServerKind(SearchKind kind) => kind == SearchKind.sales || kind == SearchKind.parties || kind == SearchKind.purchases;

  void _changed(String value) {
    _debounce?.cancel();
    setState(() => _query = value.trim());
    _debounce = Timer(const Duration(milliseconds: 250), () => _searchServer(_query));
  }

  /// The overview (counts for every tag) plus, under a tag, all of its matches.
  Future<void> _searchServer(String query) async {
    if (query.isEmpty) {
      setState(() => _error = null);
      return;
    }
    await Future.wait([
      _fetch(SearchKind.all, query),
      if (_isServerKind(_kind)) _fetch(_kind, query),
    ]);
  }

  Future<void> _fetch(SearchKind kind, String query) async {
    final key = _key(kind, query);
    if (_cache.containsKey(key) || !_inflight.add(key)) return;
    setState(() => _error = null);
    try {
      final json = await ref.read(apiClientProvider).getJson('/search', query: {'q': query, 'type': kind.name});
      while (_cache.length >= 40) {
        _cache.remove(_cache.keys.first);
      }
      _cache[key] = RemoteSearch.fromJson(json);
      if (kind == SearchKind.all && query == _query) _shownQuery = query;
    } catch (error) {
      if (query == _query) _error = error;
    } finally {
      _inflight.remove(key);
      if (mounted) setState(() {});
    }
  }

  void _select(SearchKind kind) {
    if (kind == _kind) return;
    setState(() => _kind = kind);
    final overview = _cache[_key(SearchKind.all, _query)]?.of(kind);
    // Skip the call when the overview already holds every match.
    if (_query.isNotEmpty && _isServerKind(kind) && !(overview?.complete ?? false)) unawaited(_fetch(kind, _query));
  }

  /// Enter / a scan: an exact item code or serial number opens the item.
  Future<void> _submitted(String value) async {
    ScanMatch? match;
    try {
      match = await resolveScannedCode(ref, value);
    } catch (_) {}
    if (match != null && mounted) unawaited(context.push('/items/${match.item.id}'));
  }

  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.scanToSearch);
    if (code == null || !mounted) return;
    _controller.text = code;
    _changed(code);
    await _submitted(code);
  }

  /// The app's own pages and features that match, those by name first.
  List<AppFeature> _features() {
    final store = ref.read(storeProvider);
    if (store == null || _query.length < 2) return const [];
    final found = [for (final feature in appFeatures(context.l10n, store)) if (feature.matches(_query)) feature];
    bool named(AppFeature feature) => matchesText(_query, feature.title);
    return [...found.where(named), ...found.where((feature) => !named(feature))].take(_preview).toList();
  }

  Widget _featureRow(AppFeature feature) => ListRowCard(
        child: AppListRow(
          leading: IconTile(feature.icon, size: 44),
          title: HighlightText(feature.title, query: _query, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(feature.line, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: feature.off ? Text(context.l10n.featureOff, style: context.text.bodySmall) : null,
          onTap: () => openFeature(context, ref, feature),
        ),
      );

  List<Item> _items(CatalogState catalog) {
    final cached = _itemMatches;
    if (cached != null && cached.$1 == _query && identical(cached.$2, catalog.items)) return cached.$3;
    final matches = catalog.search(_query, limit: catalog.items.length);
    _itemMatches = (_query, catalog.items, matches);
    return matches;
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    final catalog = ref.watch(catalogProvider);
    final l10n = context.l10n;

    final kinds = [
      SearchKind.all,
      if (store?.can('items', 'read') ?? false) SearchKind.items,
      if (store?.can('sales', 'read') ?? false) SearchKind.sales,
      if (store?.can('parties', 'read') ?? false) SearchKind.parties,
      if (store?.can('purchase', 'read') ?? false) SearchKind.purchases,
    ];
    final kind = kinds.contains(_kind) ? _kind : SearchKind.all;

    final items = _query.isEmpty || !kinds.contains(SearchKind.items) ? const <Item>[] : _items(catalog);
    final settled = _cache.containsKey(_key(SearchKind.all, _query));
    final overview = _cache[_key(SearchKind.all, _query)] ?? (_shownQuery == null ? null : _cache[_key(SearchKind.all, _shownQuery!)]);
    final loading = _inflight.any((key) => key.endsWith('|$_query'));

    // Server counts stay (dimmed) while the next query loads, so the tags don't jump.
    int? countOf(SearchKind k) => switch (k) {
          SearchKind.all => null,
          SearchKind.items => items.length,
          _ => overview?.of(k)?.total,
        };

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _changed,
          onSubmitted: _submitted,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              tooltip: l10n.clear,
              icon: const Icon(AppIcons.close),
              onPressed: () {
                _controller.clear();
                _changed('');
              },
            )
          else
            VoiceSearchButton(
              onText: (text) {
                _controller.text = text;
                _changed(text);
              },
            ),
          if (ref.watch(itemScanProvider)) IconButton(tooltip: l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Column(
            children: [
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, Insets.sm),
                  itemCount: kinds.length,
                  separatorBuilder: (_, _) => const SizedBox(width: Insets.sm),
                  itemBuilder: (context, i) => _KindTag(
                    label: _kindLabel(context, kinds[i]),
                    count: _query.isEmpty ? null : countOf(kinds[i]),
                    stale: !settled && _isServerKind(kinds[i]),
                    selected: kinds[i] == kind,
                    onTap: () => _select(kinds[i]),
                  ),
                ),
              ),
              SizedBox(height: 2, child: loading ? const LinearProgressIndicator(minHeight: 2) : null),
            ],
          ),
        ),
      ),
      body: _query.isEmpty
          ? EmptyState(
              icon: AppIcons.manageSearch,
              title: l10n.searchEverything,
              message: l10n.searchEverythingHelp,
              action: OutlinedButton.icon(
                onPressed: () => context.push('/what-you-can-do'),
                icon: const Icon(AppIcons.idea),
                label: Text(l10n.whatYouCanDo),
              ),
            )
          : kind == SearchKind.all
              ? _overview(context, kinds, items, overview, settled: settled, loading: loading)
              : _single(context, kind, items, overview, loading: loading),
    );
  }

  /// "All": a few rows per kind, each with its count and a way into its tag.
  Widget _overview(BuildContext context, List<SearchKind> kinds, List<Item> items, RemoteSearch? overview, {required bool settled, required bool loading}) {
    final l10n = context.l10n;
    final sections = <Widget>[];
    // Pages and features first: they are few, and nothing else leads to them.
    if (_features() case final features when features.isNotEmpty) {
      sections
        ..add(SectionLabel(l10n.searchPages, padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xs)))
        ..addAll([for (final feature in features) _featureRow(feature)]);
    }
    void section(SearchKind kind, int total, List<Widget> rows) {
      if (rows.isEmpty) return;
      sections
        ..add(SectionLabel(
          '${_kindLabel(context, kind)} · ${formatNumber(total)}',
          padding: EdgeInsets.fromLTRB(Insets.lg, sections.isEmpty ? Insets.sm : Insets.lg, Insets.lg, Insets.xs),
          trailing: total > rows.length ? TextButton(onPressed: () => _select(kind), child: Text(l10n.seeAll)) : null,
        ))
        ..addAll(rows);
    }

    if (kinds.contains(SearchKind.items)) section(SearchKind.items, items.length, [for (final item in items.take(_preview)) _itemRow(item)]);
    for (final kind in [SearchKind.sales, SearchKind.parties, SearchKind.purchases]) {
      final hits = overview?.of(kind);
      if (hits != null) section(kind, hits.total, [for (final row in hits.items.take(_preview)) _row(context, row)]);
    }

    if (sections.isEmpty) {
      if (_error != null) return ErrorView(error: _error!, onRetry: () => _searchServer(_query));
      if (settled && !loading) {
        // Nothing here: what the other shops of the group have (plan step 5ঘ, ট১).
        return ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
          EmptyState(icon: AppIcons.searchOff, title: l10n.nothingMatches(_query)),
          OtherShopsResults(query: _query),
        ]);
      }
      return const SizedBox.shrink();
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: Insets.xxl),
      children: [
        if (_error != null) ErrorView(error: _error!, compact: true, onRetry: () => _searchServer(_query)),
        ...sections,
      ],
    );
  }

  /// One tag: every match, built lazily as it scrolls.
  Widget _single(BuildContext context, SearchKind kind, List<Item> items, RemoteSearch? overview, {required bool loading}) {
    final l10n = context.l10n;
    final List<Object> rows;
    final int total;
    if (kind == SearchKind.items) {
      rows = items;
      total = items.length;
    } else {
      final preview = _cache[_key(SearchKind.all, _query)]?.of(kind);
      final hits = _cache[_key(kind, _query)]?.of(kind) ?? ((preview?.complete ?? false) ? preview : null);
      if (hits != null) {
        rows = hits.items;
        total = hits.total;
      } else {
        if (_error != null) return ErrorView(error: _error!, onRetry: () => _fetch(kind, _query));
        // Until every match arrives, show the overview's first rows.
        final early = overview?.of(kind);
        if (early == null || early.items.isEmpty) return const SizedBox.shrink();
        rows = early.items;
        total = early.items.length;
      }
    }
    if (rows.isEmpty) {
      return loading ? const SizedBox.shrink() : EmptyState(icon: AppIcons.searchOff, title: l10n.nothingMatches(_query));
    }
    final truncated = total > rows.length && !loading;
    return ListView.builder(
      key: PageStorageKey(kind),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: Insets.xs, bottom: Insets.xxl),
      itemCount: rows.length + (truncated ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == rows.length) {
          // The server sends up to 500 per kind; past that, narrowing helps more than scrolling.
          return Padding(
            padding: const EdgeInsets.all(Insets.lg),
            child: Text(
              l10n.searchShowingFirst(rows.length, total),
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(color: context.palette.muted),
            ),
          );
        }
        final row = rows[i];
        return row is Item ? _itemRow(row) : _row(context, row);
      },
    );
  }

  /// Results sit on the same rounded cards as every other list in the app;
  /// they used to be bare rows on the canvas (docs/UI_REDESIGN.md C2).
  Widget _itemRow(Item item) => ListRowCard(
        child: ItemTile(item: item, showCost: ref.read(showCostProvider), highlight: _query),
      );

  Widget _row(BuildContext context, Object row) {
    return switch (row) {
      final Sale sale => ListRowCard(child: SaleTile(sale: sale, highlight: _query)),
      final Party party => ListRowCard(
          child: AppListRow(
            leading: AppAvatar(imageUrl: party.image, label: party.name, size: 44, square: true),
            title: HighlightText(party.name, query: _query, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: HighlightText([humanize(party.type), ?party.phone].join(' · '), query: _query, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: party.balance == 0 ? null : MoneyText(party.balance.abs(), style: context.text.titleSmall, weight: FontWeight.w800),
            onTap: () => context.push('/parties/${party.id}'),
          ),
        ),
      final Purchase purchase => ListRowCard(
          child: AppListRow(
            leading: AppAvatar(label: purchase.partyName, size: 44, square: true),
            title: HighlightText(purchase.partyName, query: _query, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: HighlightText(
              [purchase.referenceNumber ?? '—', formatDate(purchase.date), ?purchase.firstItemName].join(' · '),
              query: _query,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                MoneyText(purchase.total, style: context.text.titleSmall, weight: FontWeight.w800),
                const SizedBox(height: 4),
                purchase.isDraft ? const StatusChip('draft', dense: true) : StatusChip(purchase.paymentStatus, dense: true),
              ],
            ),
            onTap: () => context.push('/purchases/${purchase.id}'),
          ),
        ),
      _ => const SizedBox.shrink(),
    };
  }
}

String _kindLabel(BuildContext context, SearchKind kind) {
  final l10n = context.l10n;
  return switch (kind) {
    SearchKind.all => l10n.all,
    SearchKind.items => l10n.navItems,
    SearchKind.sales => l10n.sales,
    SearchKind.parties => l10n.navParties,
    SearchKind.purchases => l10n.purchases,
  };
}

/// A search tag: the kind and, once known, how many match.
class _KindTag extends StatelessWidget {
  const _KindTag({required this.label, required this.count, required this.stale, required this.selected, required this.onTap});

  final String label;
  final int? count;

  /// [count] is for the previous query; the new one is on its way.
  final bool stale;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? context.colors.onPrimary : context.colors.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        onTap: onTap,
        haptic: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? context.colors.primary : context.palette.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? context.colors.primary : context.palette.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: context.text.labelLarge?.copyWith(color: fg, fontWeight: FontWeight.w700)),
              if (count != null) ...[
                const SizedBox(width: 6),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: stale ? 0.45 : 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(
                      color: selected ? context.colors.onPrimary.withValues(alpha: 0.2) : context.colors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      formatNumber(count!),
                      style: context.text.labelSmall?.copyWith(
                        color: selected ? context.colors.onPrimary : (count == 0 ? context.palette.subtle : context.colors.primary),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
