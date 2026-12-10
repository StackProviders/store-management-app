import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/filters.dart';
import '../../l10n/l10n.dart';
import '../cash_close/cash_close_screens.dart' show CashResultChip;
import '../store/store_screens.dart' show roleLabel;
import '../transfers/transfer_cards.dart' show OnTheWayLine;
import 'across_shops.dart' show collectAllDues;

// All-branch totals (plan step 5ক, answers জ১–জ৯): the main store owner's
// view of every shop of the group, from whichever shop they are in. Online
// only: nothing here is kept on the phone.

/// One shop of the group: `ShopRef` in API_CONTRACT 3.2.
class GroupShop {
  const GroupShop({required this.id, required this.name, this.code, this.isMain = false, this.isGodown = false});

  final String id;
  final String name;
  final String? code;
  final bool isMain;
  final bool isGodown;

  factory GroupShop.fromJson(Json json) => GroupShop(
        id: json.str('id'),
        name: json.str('name'),
        code: json.strOrNull('code'),
        isMain: json.boolean('isMain'),
        isGodown: json.boolean('isGodown'),
      );

  /// "Mirpur (MIR)", or the name alone.
  String get label => code == null ? name : '$name ($code)';
}

/// The five figures of a period (জ৩), for a shop or for all of them.
class ShopFigures {
  const ShopFigures({
    required this.sales,
    required this.received,
    required this.newDue,
    required this.expenses,
    this.profit,
  });

  final Money sales;

  /// Taken at the counter plus due collected in the period (জ২).
  final Money received;
  final Money newDue;
  final Money expenses;

  /// Null when the person may not see cost.
  final Money? profit;

  factory ShopFigures.fromJson(Json json) => ShopFigures(
        sales: json.money('sales'),
        received: json.money('received'),
        newDue: json.money('newDue'),
        expenses: json.money('expenses'),
        profit: json.moneyOrNull('profit'),
      );
}

class GroupTotals {
  const GroupTotals({required this.shops, required this.total, required this.canViewProfit});

  final List<(GroupShop, ShopFigures)> shops;
  final ShopFigures total;
  final bool canViewProfit;

  factory GroupTotals.fromJson(Json json) => GroupTotals(
        shops: [for (final row in json.objList('shops')) (GroupShop.fromJson(row), ShopFigures.fromJson(row))],
        total: ShopFigures.fromJson(json.obj('total')),
        canViewProfit: json.boolean('canViewProfit'),
      );
}

/// Refetch when money moves in this shop (the others' changes show on the
/// next open or pull).
int _moneyChanges(Ref ref) =>
    ref.watch(changesProvider.select((c) => (c['sales'] ?? 0) + (c['returns'] ?? 0) + (c['payments'] ?? 0) + (c['expenses'] ?? 0)));

/// Totals for a period, keyed by its query (`from`/`to`).
final groupTotalsProvider = FutureProvider.autoDispose.family<GroupTotals, ({String from, String to})>((ref, range) async {
  ref.watch(activeStoreIdProvider);
  _moneyChanges(ref);
  final json = await ref.read(apiClientProvider).getJson('/branches/totals', query: {'from': range.from, 'to': range.to});
  return GroupTotals.fromJson(json);
});

({String from, String to}) _rangeKey(DateRangeValue range) {
  final query = range.toQuery();
  final today = isoDay(DateTime.now());
  return (from: query['from'] ?? today, to: query['to'] ?? today);
}

final _groupCashProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.watch(activeStoreIdProvider);
  _moneyChanges(ref);
  return ref.read(apiClientProvider).getJson('/branches/cash');
});

final _groupStockProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.watch(activeStoreIdProvider);
  return ref.read(apiClientProvider).getJson('/branches/stock');
});

final _groupDuesProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.watch(activeStoreIdProvider);
  _moneyChanges(ref);
  return ref.read(apiClientProvider).getJson('/branches/dues');
});

/// A customer of this shop in every shop of the group, by mobile number (জ৭, জ৮).
final customerDueAcrossProvider = FutureProvider.autoDispose.family<Json, String>((ref, partyId) async {
  ref.watch(activeStoreIdProvider);
  _moneyChanges(ref);
  return ref.read(apiClientProvider).getJson('/branches/customer-due/$partyId');
});

/// Profit shows when the server allows it and this device doesn't hide cost (ছ২).
bool _showProfit(WidgetRef ref, bool serverAllows) => serverAllows && ref.watch(showCostProvider);

// ── Home card ─────────────────────────────────────────────────────────────

/// "All branches · today" on Home (জ৩): the five totals, then one line per
/// shop with its sales and profit. Tapping opens the full page.
class AllShopsHomeCard extends ConsumerWidget {
  const AllShopsHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.seesAllShops ?? false)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final key = _rangeKey(DateRangeValue.today());
    final totals = ref.watch(groupTotalsProvider(key));
    return Padding(
      padding: const EdgeInsets.only(top: Insets.lg),
      child: AppCard(
        onTap: () => context.push('/branches/all'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconTile(AppIcons.branches, color: context.status.violet, size: 40),
            const SizedBox(width: Insets.md),
            Expanded(child: Text(l10n.allShopsToday, style: context.text.titleSmall)),
            const Icon(AppIcons.chevronRight, size: 18),
          ]),
          const SizedBox(height: Insets.md),
          totals.when(
            skipLoadingOnReload: true,
            loading: () => const SkeletonBox(height: 96),
            error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(groupTotalsProvider(key))),
            data: (data) {
              final showProfit = _showProfit(ref, data.canViewProfit);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _FiguresGrid(figures: data.total, showProfit: showProfit),
                const SizedBox(height: Insets.sm),
                Divider(height: Insets.lg, color: context.palette.hairline),
                for (final (shop, figures) in data.shops)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          shop.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyMedium?.copyWith(fontWeight: shop.isMain ? FontWeight.w700 : null),
                        ),
                      ),
                      const SizedBox(width: Insets.sm),
                      Text(formatMoney(figures.sales), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      if (showProfit) ...[
                        const SizedBox(width: Insets.md),
                        Text(
                          '${l10n.profit} ${formatMoney(figures.profit ?? 0)}',
                          style: context.text.bodySmall?.copyWith(color: (figures.profit ?? 0) < 0 ? context.status.danger : context.status.success),
                        ),
                      ],
                    ]),
                  ),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}

/// The five figures, two to a row: sales, money in, new due, expenses, profit.
class _FiguresGrid extends StatelessWidget {
  const _FiguresGrid({required this.figures, required this.showProfit});
  final ShopFigures figures;
  final bool showProfit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cells = [
      _Figure(l10n.sales, figures.sales, strong: true),
      _Figure(l10n.shopMoneyIn, figures.received, hint: l10n.withDueCollected),
      _Figure(l10n.shopNewDue, figures.newDue, color: figures.newDue > 0 ? context.status.warning : null),
      _Figure(l10n.expenses, figures.expenses),
      if (showProfit)
        _Figure(l10n.profit, figures.profit ?? 0, color: (figures.profit ?? 0) < 0 ? context.status.danger : context.status.success),
    ];
    return Wrap(
      runSpacing: Insets.md,
      children: [
        for (final cell in cells) FractionallySizedBox(widthFactor: 0.5, child: cell),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.amount, {this.hint, this.color, this.strong = false});
  final String label;
  final Money amount;
  final String? hint;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: Insets.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        if (hint != null) Text(hint!, style: context.text.labelSmall?.copyWith(color: context.palette.muted)),
        MoneyText(
          amount,
          style: (strong ? context.text.titleMedium : context.text.titleSmall)?.copyWith(color: color),
          weight: strong ? FontWeight.w800 : FontWeight.w700,
        ),
      ]),
    );
  }
}

// ── The page ──────────────────────────────────────────────────────────────

/// Everything about every shop on one page (জ৪): a period's accounts per
/// shop and in all, then the drawers, low stock, stock value and customers'
/// dues as they are now.
class AllShopsScreen extends ConsumerStatefulWidget {
  const AllShopsScreen({super.key});

  @override
  ConsumerState<AllShopsScreen> createState() => _AllShopsScreenState();
}

class _AllShopsScreenState extends ConsumerState<AllShopsScreen> {
  DateRangeValue _range = DateRangeValue.today();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final key = _rangeKey(_range);
    final totals = ref.watch(groupTotalsProvider(key));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.allShops)),
      body: Column(children: [
        FilterBar(children: [
          DateRangeChip(
            value: _range,
            // Like the reports page: "all time" means this year.
            onChanged: (value) => setState(() => _range = value.isAll ? DateRangeValue.thisYear() : value),
          ),
        ]),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(_groupCashProvider);
              ref.invalidate(_groupStockProvider);
              ref.invalidate(_groupDuesProvider);
              return ref.refresh(groupTotalsProvider(key).future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.xxl),
              children: [
                SectionLabel(l10n.allShopsAccounts, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
                totals.when(
                  skipLoadingOnReload: true,
                  loading: () => const SkeletonBox(height: 160),
                  error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(groupTotalsProvider(key))),
                  data: (data) {
                    final showProfit = _showProfit(ref, data.canViewProfit);
                    return Column(children: [
                      for (final (shop, figures) in data.shops)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Insets.md),
                          child: SectionCard(
                            title: shop.label,
                            trailing: shop.isMain ? StatusChip('main', label: l10n.mainShopTag, tone: Tone.primary, dense: true) : null,
                            child: _FiguresGrid(figures: figures, showProfit: showProfit),
                          ),
                        ),
                      SectionCard(title: l10n.allShopsTotal, child: _FiguresGrid(figures: data.total, showProfit: showProfit)),
                    ]);
                  },
                ),
                const _CashSection(),
                const _StockSection(),
                const _DuesSection(),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

/// A section whose figures are "now", not the period's.
Widget _section(BuildContext context, String title, AsyncValue<Json> value, VoidCallback retry, Widget Function(Json) data) {
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    SectionLabel(title, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
    value.when(
      skipLoadingOnReload: true,
      loading: () => const SkeletonBox(height: 96),
      error: (e, _) => ErrorView(error: e, compact: true, onRetry: retry),
      data: data,
    ),
  ]);
}

/// Who counted today in each shop, short or over, and what each drawer
/// should hold now (জ৫). Only a view: counting is done in the shop itself.
class _CashSection extends ConsumerWidget {
  const _CashSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return _section(context, l10n.allShopsCash, ref.watch(_groupCashProvider), () => ref.invalidate(_groupCashProvider), (json) {
      return Column(children: [
        for (final row in json.objList('shops'))
          Padding(
            padding: const EdgeInsets.only(bottom: Insets.md),
            child: SectionCard(
              title: GroupShop.fromJson(row).label,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.drawersShouldHave(formatMoney(row.money('expectedNow'))), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                for (final person in row.objList('people'))
                  Padding(
                    padding: const EdgeInsets.only(top: Insets.sm),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(person.strOrNull('name') ?? roleLabel(person.str('role')), maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(l10n.cashShouldHave(formatMoney(person.money('expectedNow'))), style: context.text.bodySmall),
                        ]),
                      ),
                      const SizedBox(width: Insets.sm),
                      if (person.boolean('countedToday') && person.objOrNull('lastClose') != null)
                        CashResultChip(difference: person.obj('lastClose').money('difference'))
                      else
                        StatusChip('not-counted', label: l10n.notCountedToday, tone: Tone.neutral, dense: true),
                    ]),
                  ),
              ]),
            ),
          ),
      ]);
    });
  }
}

/// Low stock per shop (জ৬), and what each shop's stock cost.
class _StockSection extends ConsumerWidget {
  const _StockSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final stock = ref.watch(_groupStockProvider);
    final showValue = _showProfit(ref, stock.value?.boolean('canViewCost') ?? false);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _section(context, l10n.lowStock, stock, () => ref.invalidate(_groupStockProvider), (json) {
        return Column(children: [
          for (final row in json.objList('shops'))
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: SectionCard(
                title: GroupShop.fromJson(row).label,
                trailing: row.integer('lowCount') > 0
                    ? StatusChip('low', label: formatNumber(row.integer('lowCount')), tone: Tone.warning, dense: true)
                    : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (row.integer('lowCount') == 0) Text(l10n.nothingLow, style: context.text.bodySmall),
                  for (final item in row.objList('low'))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text(item.str('name'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: Insets.sm),
                        Text(
                          l10n.lowStockLine(formatQuantity(item.qty('currentStock')), formatQuantity(item.qty('minStockAlert'))),
                          style: context.text.bodySmall?.copyWith(color: item.qty('currentStock') <= 0 ? context.status.danger : context.status.warning),
                        ),
                      ]),
                    ),
                  if (row.integer('lowCount') > row.objList('low').length)
                    Text(l10n.moreItems(formatNumber(row.integer('lowCount') - row.objList('low').length)), style: context.text.bodySmall),
                ]),
              ),
            ),
        ]);
      }),
      // Only for whoever may see cost, on a device that doesn't hide it (ছ২).
      if (showValue && stock.value != null) ...[
        SectionLabel(l10n.allShopsStockValue, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
        SectionCard(
          child: Column(children: [
            for (final row in stock.value!.objList('shops')) KeyValueRow(GroupShop.fromJson(row).label, formatMoney(row.money('value'))),
            Divider(color: context.palette.hairline),
            KeyValueRow(l10n.allShopsTotal, formatMoney(stock.value!.money('value')), emphasize: true),
          ]),
        ),
      ],
      // Goods between shops that haven't all arrived (plan step 5খ, ঝ১৫).
      if (stock.value?.objOrNull('onTheWay') case final onTheWay? when onTheWay.integer('count') > 0)
        OnTheWayLine(count: onTheWay.integer('count'), value: showValue ? onTheWay.moneyOrNull('value') : null),
    ]);
  }
}

/// Everyone who owes any shop, one row per person, largest first (জ৭).
class _DuesSection extends ConsumerWidget {
  const _DuesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return _section(context, l10n.allShopsDues, ref.watch(_groupDuesProvider), () => ref.invalidate(_groupDuesProvider), (json) {
      final shops = {for (final row in json.objList('shops')) row.str('id'): GroupShop.fromJson(row)};
      final customers = json.objList('customers');
      if (customers.isEmpty) return AppCard(child: Text(l10n.noOneOwes, style: context.text.bodyMedium));
      return SectionCard(
        title: l10n.allShopsTotal,
        trailing: MoneyText(json.money('total'), style: context.text.titleSmall?.copyWith(color: context.status.warning), weight: FontWeight.w800),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, row) in customers.indexed) ...[
            if (i > 0) Divider(height: Insets.lg, color: context.palette.hairline),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(row.str('name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(row.strOrNull('phone') ?? l10n.noNumber, style: context.text.bodySmall),
                  Text(
                    [
                      for (final share in row.objList('shops'))
                        '${shops[share.str('storeId')]?.label ?? ''} ${formatMoney(share.money('due'))}',
                    ].join(' · '),
                    style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                  ),
                ]),
              ),
              const SizedBox(width: Insets.sm),
              MoneyText(row.money('total'), style: context.text.titleSmall?.copyWith(color: context.status.warning), weight: FontWeight.w700),
            ]),
          ],
          if (json.integer('count') > customers.length)
            Padding(
              padding: const EdgeInsets.only(top: Insets.md),
              child: Text(l10n.morePeople(formatNumber(json.integer('count') - customers.length)), style: context.text.bodySmall),
            ),
        ]),
      );
    });
  }
}

// ── A customer's page ─────────────────────────────────────────────────────

/// "Due in all branches" on a customer's page (জ৭), for the main store's
/// owner, when the same mobile number is a customer of another shop too.
class CustomerDueAcrossCard extends ConsumerWidget {
  const CustomerDueAcrossCard({super.key, required this.partyId});
  final String partyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.seesAllShops ?? false)) return const SizedBox.shrink();
    final result = ref.watch(customerDueAcrossProvider(partyId)).value;
    final shops = result?.objList('shops') ?? const [];
    // Only this shop knows them: its own figure is already on the page.
    if (shops.length < 2) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: SectionCard(
        title: l10n.dueInAllShops,
        trailing: MoneyText(result!.money('total'), style: context.text.titleSmall?.copyWith(color: context.status.warning), weight: FontWeight.w800),
        child: Column(children: [
          for (final share in shops) KeyValueRow(GroupShop.fromJson(share).label, formatMoney(share.money('due'))),
          // "সব শাখার বাকি নিন" (plan step 5ঘ, ট৫).
          if (result.money('total') > 0) ...[
            const SizedBox(height: Insets.sm),
            OutlinedButton.icon(
              onPressed: () => collectAllDues(context, ref, partyId: partyId, across: result),
              icon: const Icon(AppIcons.moneyIn),
              label: Text(l10n.collectAllDues),
            ),
          ],
        ]),
      ),
    );
  }
}
