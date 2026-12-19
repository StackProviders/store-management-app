import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import 'report_data.dart';

/// The three ways the period can be broken down.
///
/// The order is the order of the tabs, and the index is what the route carries,
/// so a "See all" on the report lands on the section it was pressed from.
enum BreakdownTab { items, categories, customers }

/// What a list is ordered by. Not every column exists on every tab: categories
/// have no quantity and no due, so each tab offers only the keys it can sort.
enum _SortKey { revenue, profit, due, quantity, orders }

/// Every figure in the period, line by line.
///
/// The report screen answers "how did the shop do"; this answers "where did it
/// come from" — which products earned, which categories carry the shop, who
/// bought and who still owes. It reads the report the screen behind it already
/// loaded ([reportProvider] keyed by the same query), so the days shown here
/// are always the days shown there.
class ReportBreakdownScreen extends ConsumerStatefulWidget {
  const ReportBreakdownScreen({super.key, required this.query, this.initialTab = BreakdownTab.items});

  /// The report query, exactly as the report screen built it.
  final String query;
  final BreakdownTab initialTab;

  @override
  ConsumerState<ReportBreakdownScreen> createState() => _ReportBreakdownScreenState();
}

class _ReportBreakdownScreenState extends ConsumerState<ReportBreakdownScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: BreakdownTab.values.length, vsync: this, initialIndex: widget.initialTab.index)
    ..addListener(_onTab);

  /// The tab the search box belongs to. Read eagerly in [initState]: a lazy
  /// field would first be read by [_onTab] after the index had moved.
  int _shown = 0;
  String _search = '';
  final _sort = <BreakdownTab, _SortKey>{};

  /// The search box filters the tab in front of it, so moving tab clears it
  /// rather than silently hiding rows on the new one. This listens to the
  /// controller rather than to taps, because a swipe moves tab too.
  void _onTab() {
    if (_tabs.index == _shown || !mounted) return;
    setState(() {
      _shown = _tabs.index;
      _search = '';
    });
  }

  @override
  void initState() {
    super.initState();
    _shown = _tabs.index;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  BreakdownTab get _current => BreakdownTab.values[_tabs.index];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final report = ref.watch(reportProvider(widget.query));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.detailedReport)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
          child: PillTabBar(controller: _tabs, labels: [l10n.products, l10n.categories, l10n.customers]),
        ),
        Expanded(child: _body(context, report)),
      ]),
    );
  }

  Widget _body(BuildContext context, AsyncValue<Json> report) {
    final l10n = context.l10n;
    return AsyncValueView<Json>(
        value: report,
        onRetry: () => ref.invalidate(reportProvider(widget.query)),
        data: (r) {
          final canProfit = r.boolean('canViewProfit') && !ref.watch(costHiddenProvider);
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.sm),
              child: SearchField(
                // Rebuilt per tab so the box empties when the tab changes.
                key: ValueKey(_current),
                hint: l10n.search,
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  KeepAlivePage(child: _BreakdownList(
                    tab: BreakdownTab.items,
                    rows: r.objList('products'),
                    search: _search,
                    canProfit: canProfit,
                    sort: _sort[BreakdownTab.items] ?? _SortKey.revenue,
                    sortKeys: [_SortKey.revenue, if (canProfit) _SortKey.profit, _SortKey.due, _SortKey.quantity],
                    onSort: (k) => setState(() => _sort[BreakdownTab.items] = k),
                  )),
                  KeepAlivePage(child: _BreakdownList(
                    tab: BreakdownTab.categories,
                    rows: r.objList('categories'),
                    search: _search,
                    canProfit: canProfit,
                    sort: _sort[BreakdownTab.categories] ?? _SortKey.revenue,
                    sortKeys: [_SortKey.revenue, if (canProfit) _SortKey.profit],
                    onSort: (k) => setState(() => _sort[BreakdownTab.categories] = k),
                  )),
                  KeepAlivePage(child: _BreakdownList(
                    tab: BreakdownTab.customers,
                    rows: r.objList('customers'),
                    search: _search,
                    canProfit: canProfit,
                    sort: _sort[BreakdownTab.customers] ?? _SortKey.revenue,
                    sortKeys: [_SortKey.revenue, if (canProfit) _SortKey.profit, _SortKey.due, _SortKey.orders],
                    onSort: (k) => setState(() => _sort[BreakdownTab.customers] = k),
                  )),
                ],
              ),
            ),
          ]);
        },
      );
  }
}

/// One tab: a totals strip, a sort control, then every row that matched.
class _BreakdownList extends StatelessWidget {
  const _BreakdownList({
    required this.tab,
    required this.rows,
    required this.search,
    required this.canProfit,
    required this.sort,
    required this.sortKeys,
    required this.onSort,
  });

  final BreakdownTab tab;
  final List<Json> rows;
  final String search;
  final bool canProfit;
  final _SortKey sort;
  final List<_SortKey> sortKeys;
  final ValueChanged<_SortKey> onSort;

  /// A row's name, whatever the tab calls it.
  static String _name(BreakdownTab tab, Json row) => tab == BreakdownTab.categories ? row.str('label') : row.str('name');

  double _value(Json row, _SortKey key) => switch (key) {
        _SortKey.revenue => row.dbl('revenue'),
        _SortKey.profit => row.dbl('profit'),
        _SortKey.due => row.dbl('due'),
        _SortKey.quantity => row.dbl('quantity'),
        _SortKey.orders => row.dbl('orders'),
      };

  static String _sortLabel(BuildContext context, _SortKey key) => switch (key) {
        _SortKey.revenue => context.l10n.revenue,
        _SortKey.profit => context.l10n.profit,
        _SortKey.due => context.l10n.due,
        _SortKey.quantity => context.l10n.quantity,
        _SortKey.orders => context.l10n.orders,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final needle = search.trim().toLowerCase();
    final visible = [
      for (final row in rows)
        if (needle.isEmpty || _name(tab, row).toLowerCase().contains(needle)) row,
    ]..sort((a, b) => _value(b, sort).compareTo(_value(a, sort)));

    if (visible.isEmpty) {
      return EmptyState(
        icon: needle.isEmpty ? AppIcons.chartLine : AppIcons.search,
        title: needle.isEmpty ? l10n.noDataYet : l10n.noMatchingRows,
      );
    }

    // Totals for what is on screen, so a search narrows the figures with it.
    final revenue = roundMoney(visible.fold<double>(0, (sum, r) => sum + r.money('revenue')));
    final profit = roundMoney(visible.fold<double>(0, (sum, r) => sum + r.money('profit')));
    final due = roundMoney(visible.fold<double>(0, (sum, r) => sum + r.money('due')));
    // The most sold, which is the first row only while the list is by sales.
    final top = visible.fold<double>(0, (most, r) => math.max(most, r.dbl('revenue')));

    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, 96),
      children: [
        _TotalsStrip(count: visible.length, revenue: revenue, profit: profit, due: due, canProfit: canProfit, showDue: tab != BreakdownTab.categories),
        if (sortKeys.length > 1)
          FilterBar(children: [
            OptionFilterChip<_SortKey>(
              label: l10n.sortBy,
              value: sort,
              options: sortKeys,
              optionLabel: (k) => _sortLabel(context, k),
              onChanged: (k) => onSort(k ?? _SortKey.revenue),
            ),
          ]),
        Card(
          child: Column(children: [
            for (var i = 0; i < visible.length; i++)
              _BreakdownRow(
                rank: i + 1,
                tab: tab,
                row: visible[i],
                canProfit: canProfit,
                // Every bar is read against the biggest row on screen, so the
                // shape of the list is visible at a glance however large or
                // small the shop's numbers happen to be.
                fraction: top > 0 ? visible[i].dbl('revenue') / top : 0,
              ),
          ]),
        ),
        if (tab == BreakdownTab.items && due > 0)
          Padding(
            padding: const EdgeInsets.only(top: Insets.md),
            child: Text(l10n.dueApportionedNote, style: context.text.bodySmall?.copyWith(color: context.palette.subtle)),
          ),
      ],
    );
  }
}

/// What the rows on screen add up to.
class _TotalsStrip extends StatelessWidget {
  const _TotalsStrip({
    required this.count,
    required this.revenue,
    required this.profit,
    required this.due,
    required this.canProfit,
    required this.showDue,
  });

  final int count;
  final Money revenue;
  final Money profit;
  final Money due;
  final bool canProfit;
  final bool showDue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.sm, bottom: Insets.xs),
      child: Row(children: [
        Expanded(child: _Figure(label: l10n.rowsShown(count), value: formatMoneyCompact(revenue), caption: l10n.revenue)),
        if (canProfit) Expanded(child: _Figure(label: '', value: formatMoneyCompact(profit), caption: l10n.profit, tone: context.status.success)),
        if (showDue) Expanded(child: _Figure(label: '', value: formatMoneyCompact(due), caption: l10n.due, tone: context.status.warning)),
      ]),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.caption, this.tone});
  final String label;
  final String value;
  final String caption;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) Text(label, style: context.text.labelSmall?.copyWith(color: context.palette.subtle)),
        Text(value, style: context.text.titleMedium?.copyWith(color: tone), maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(caption, style: context.text.bodySmall?.copyWith(color: context.palette.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

/// One product, category or customer.
class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.rank, required this.tab, required this.row, required this.canProfit, required this.fraction});

  final int rank;
  final BreakdownTab tab;
  final Json row;
  final bool canProfit;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final due = row.money('due');
    final stats = switch (tab) {
      BreakdownTab.items => [
          l10n.productStats(row.qty('quantity'), row.integer('orders')),
          if (canProfit) l10n.marginPercent(formatNumber(row.dbl('margin'))),
        ],
      BreakdownTab.categories => [l10n.shareOfSales(formatNumber(row.dbl('share')))],
      BreakdownTab.customers => [l10n.orderCount(row.integer('orders'))],
    };

    return AppListRow(
      leading: _Rank(rank),
      title: Text(_BreakdownList._name(tab, row), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(stats.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
          Padding(
            padding: const EdgeInsets.only(top: 6, right: Insets.sm),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: fraction.clamp(0, 1),
                minHeight: 4,
                backgroundColor: context.palette.hairline,
                valueColor: AlwaysStoppedAnimation(context.colors.primary.withValues(alpha: 0.55)),
              ),
            ),
          ),
        ],
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          MoneyText(row.money('revenue'), style: context.text.titleSmall),
          if (canProfit)
            Text(
              formatMoneyCompact(row.money('profit')),
              style: context.text.bodySmall?.copyWith(color: context.status.success),
            ),
          if (due > 0 && tab != BreakdownTab.categories)
            Text(
              l10n.dueAmount(formatMoneyCompact(due)),
              style: context.text.bodySmall?.copyWith(color: context.status.warning),
            ),
        ],
      ),
    );
  }
}

/// The row's place in the order, so the list stays readable once it is sorted
/// by something other than the money on the right.
class _Rank extends StatelessWidget {
  const _Rank(this.rank);
  final int rank;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: context.palette.field, shape: BoxShape.circle),
      child: Text('$rank', style: context.text.labelSmall?.copyWith(color: context.palette.muted)),
    );
  }
}
