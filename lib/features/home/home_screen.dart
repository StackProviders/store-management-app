import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/features.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/sync/live_sync.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/balanced_columns.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/readable_width.dart';
import '../../core/widgets/tile_grid.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart';
import '../branches/all_shops.dart' show AllShopsHomeCard;
import '../cash_close/cash_close_screens.dart' show CashCloseHomeCard;
import '../items/shop_modules.dart' show ExpiringCard;
import '../items/stock_filter.dart';
import '../parties/party_directory.dart' show partyDirectoryProvider;
import '../reports/profit_statement.dart' show MonthHomeCard, monthStatementProvider;
import '../sales/unsent_screens.dart' show UnsentBar;
import '../shop/more_features_screen.dart';
import '../transfers/transfer_cards.dart';
import '../transfers/transfer_models.dart' show transferSummaryProvider;
import 'getting_started.dart' show SetupChecklistCard;
import 'home_lists.dart';
import 'home_tiles.dart';

/// Today on one page, for the person looking: the whole shop for the owner,
/// only their own sales and the money they took for staff (the server scopes
/// `/sales` to what the role may read). Plus the latest memos: five show, and
/// a computer shows more where a column has room ([GrowingRows]).
final homeTodayProvider = FutureProvider.autoDispose<(Json, List<Sale>)>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => (c['sales'] ?? 0) + (c['returns'] ?? 0) + (c['payments'] ?? 0)));
  final api = ref.read(apiClientProvider);
  final today = DateRangeValue.today().toQuery();
  final results = await Future.wait([
    api.getJson('/sales/summary', query: today),
    api.getPage('/sales', Sale.fromJson, query: {'limit': homeListMost}),
  ]);
  return (results[0] as Json, (results[1] as PageResult<Sale>).items);
});

/// Bottom padding so the last card clears the floating tab bar, on the
/// phone, the only place there is one.
double _bottomPad(BuildContext context) => context.isWide ? Insets.xxl : tabScrollInset(context);

/// The widest Home gets on a large monitor.
const _desktopHomeWidth = 760.0;

/// Home in two columns on a computer screen (the owner's pick, 2026-12-15):
/// the day's work on the left, the shop's other cards on the right, rather
/// than one narrow column with empty sides.
const _desktopHomeWideWidth = 1240.0;
bool _homeTwoColumns(BuildContext context) => context.isExpanded && MediaQuery.sizeOf(context).width >= 1200;

/// Home (plan step 1, StockDesk's approved home): today's sales with the cash
/// that came in and what went on credit, the shop's tiles, the latest memos.
/// The "New sale" button is the shell's. Charts and the month's figures live
/// in Reports (হিসাব), where an owner goes to study them.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeAsync = ref.watch(storeContextProvider);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Theme-coloured status-bar icons (error state); the header and the
      // loading skeleton switch them to white over the gradient.
      value: systemOverlayFor(Theme.of(context).brightness),
      child: Scaffold(
        body: ReadableWidth(
          maxWidth: _homeTwoColumns(context) ? _desktopHomeWideWidth : _desktopHomeWidth,
          child: AsyncValueView<StoreContext>(
            value: storeAsync,
            onRetry: () => ref.invalidate(storeContextProvider),
            loading: const _HomeSkeleton(),
            // A store from before shop types: its owner picks one, once
            // (plan answer খ৯).
            data: (store) => store.needsShopType
                ? const SafeArea(bottom: false, child: ShopTypePrompt())
                // A godown sells nothing: its own Home (plan step 5খ, ঝ১৪).
                : store.isGodown
                    ? _GodownHome(store: store)
                    : _ShopHome(store: store),
          ),
        ),
      ),
    );
  }
}

class _ShopHome extends ConsumerWidget {
  const _ShopHome({required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(homeTodayProvider);
    final summary = today.value?.$1;
    final l10n = context.l10n;
    // Staff see their own day (decision of round 3): "You took", not "Cash in".
    final mine = !store.can('report', 'read');
    final sold = summary?.money('netSalesAmount', summary.money('totalSalesAmount'));
    final chips = summary == null
        ? _pendingChips(l10n)
        : [
            _HeroPill(
              icon: AppIcons.moneyIn,
              label: '${mine ? l10n.homeMyCashIn : l10n.homeCashIn} ${formatWholeMoney(summary.money('receivedAmount'))}',
            ),
            _HeroPill(
              icon: AppIcons.due,
              label: '${mine ? l10n.homeMyOnCredit : l10n.homeOnCredit} ${formatWholeMoney(summary.money('balance'))}',
            ),
            // Part of the sales above: repairs, labour and the like.
            if (summary.money('serviceAmount') > 0)
              _HeroPill(icon: AppIcons.wrench, label: '${l10n.service} ${formatWholeMoney(summary.money('serviceAmount'))}'),
            // Today's sales are net of returns; say how much came back so a
            // refunded sale doesn't just vanish from the figure.
            if (summary.money('returnsAmount') > 0) _HeroPill(icon: AppIcons.returns, label: l10n.returnedAmount(formatWholeMoney(summary.money('returnsAmount')))),
          ];

    // Under the tiles, the day's work first (NEXT_TASKS ২১).
    final cards = [
      // Goods on the way to this shop, until counted in (plan step 5খ, ঝ৩).
      const IncomingGoodsBar(),
      // Count the drawer (plan step 4গ).
      const CashCloseHomeCard(),
      // The month's sales, expenses and real profit (NEXT_TASKS ৪৯).
      const MonthHomeCard(),
      // "মেয়াদ শেষ হচ্ছে (n)" (plan step 5, ঠ২).
      const ExpiringCard(),
      const _WarrantyServiceCard(),
      // On a computer the lists below are on the same screen and say it all.
      if (store.can('items', 'read') && !_homeTwoColumns(context)) const _StockShortcuts(),
      // A new shop's first steps (plan step 6, ড২).
      SetupChecklistCard(store: store),
      // Every shop of the group, today: the main store's owner (plan step 5ক).
      const AllShopsHomeCard(),
    ];
    final columns = _homeTwoColumns(context);
    final memos = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (today.hasError && today.value == null)
        Padding(
          padding: const EdgeInsets.only(top: Insets.lg),
          child: ErrorView(error: today.error!, compact: true, onRetry: () => ref.invalidate(homeTodayProvider)),
        ),
      SectionHeader(l10n.homeLastMemos, actionLabel: l10n.seeAll, onAction: () => openPage(context, ref, '/sales')),
      Flexible(
        child: switch (today.value?.$2) {
          null => _rowsCard(context, min: 3, [for (var i = 0; i < (columns ? 8 : 3); i++) _PendingSaleRow(index: i % 3, showProfit: false)]),
          [] => GrowingSpace(builder: (context, tall) => _NoMemos(tall: tall)),
          final sales => _rowsCard(context, [for (final sale in sales.take(columns ? homeListMost : homeListRows)) _MemoRow(sale: sale)]),
        },
      ),
    ]);

    return _HomeScroll(
      onRefresh: () async {
        await ref.read(catalogProvider.notifier).sync();
        ref.invalidate(monthStatementProvider);
        if (store.can('parties', 'read')) ref.invalidate(partyDirectoryProvider('customer'));
        return ref.refresh(homeTodayProvider.future);
      },
      header: _HomeHeader(label: mine ? l10n.mySalesToday : l10n.todaysSales, amount: sold, chips: chips),
      body: SliverPadding(
        padding: EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, _bottomPad(context)),
        sliver: SliverList.list(
          children: [
            // How long the trial or the plan has left: for the owner, right under
            // today's sales.
            const PlanBanner(),
            // Memos and payments made without the internet (plan step 4খ).
            const UnsentBar(),
            // Who owes, what ran out, what runs low come last (NEXT_TASKS ৫৬).
            if (columns)
              BalancedColumns(
                gap: Insets.xl,
                settled: _settled(ref, store, today),
                children: [
                  BalancedCell(
                    side: ColumnSide.left,
                    fixed: true,
                    // Level with the first card beside it.
                    child: Padding(padding: const EdgeInsets.only(top: Insets.lg), child: _ShopTiles(store: store, fill: true)),
                  ),
                  for (final card in cards) BalancedCell(side: ColumnSide.right, child: card),
                  BalancedCell(side: ColumnSide.left, fixed: true, grows: true, spans: true, child: memos),
                  const BalancedCell(side: ColumnSide.right, grows: true, child: DuesHomeCard(most: homeListMost)),
                  const BalancedCell(side: ColumnSide.left, grows: true, child: StockListsHomeCard(only: StockFilter.out, most: homeListMost)),
                  const BalancedCell(side: ColumnSide.right, grows: true, child: StockListsHomeCard(only: StockFilter.low, most: homeListMost)),
                  if (!_settled(ref, store, today)) const BalancedCell(side: ColumnSide.right, grows: true, child: _LoadingSpace()),
                ],
              )
            else ...[
              const SizedBox(height: Insets.lg),
              _ShopTiles(store: store),
              ...cards,
              memos,
              const DuesHomeCard(),
              const StockListsHomeCard(),
            ],
          ],
        ),
      ),
    );
  }
}

/// A godown's Home (plan step 5খ, ঝ১৪): goods coming, buying and sending,
/// what is running low, and today's challans in and out. No sales.
/// Everything Home's two columns are arranged by has been read, or could not be.
bool _settled(WidgetRef ref, StoreContext store, AsyncValue<Object?> today) {
  bool waits(AsyncValue<Object?> value) => value.isLoading && !value.hasValue;
  return !waits(today) &&
      ref.watch(catalogProvider.select((catalog) => catalog.loaded)) &&
      !(store.can('parties', 'read') && waits(ref.watch(partyDirectoryProvider('customer')))) &&
      !(store.can('report', 'read') && waits(ref.watch(monthStatementProvider)));
}

/// [rows] in one card with lines between them: the first few, and more where
/// there is room.
Widget _rowsCard(BuildContext context, List<Widget> rows, {int min = homeListRows}) => AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      child: GrowingRows(min: min, children: [
        for (final (i, row) in rows.indexed)
          if (i == 0) row else Column(mainAxisSize: MainAxisSize.min, children: [Divider(height: 1, indent: 70, endIndent: 14, color: context.palette.hairline), row]),
      ]),
    );

/// Nothing sold yet: one line, or in the middle of the space it was given.
class _NoMemos extends StatelessWidget {
  const _NoMemos({required this.tall});
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final text = Text(context.l10n.homeNoMemos, style: context.text.bodyMedium, textAlign: tall ? TextAlign.center : null);
    return AppCard(
      child: tall
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [const IconTile(AppIcons.receipt, size: 52), const SizedBox(height: Insets.md), text]),
            )
          : Row(children: [const IconTile(AppIcons.receipt, size: 40), const SizedBox(width: Insets.md), Expanded(child: text)]),
    );
  }
}

/// Fills the shorter column while its lists are still being read: no height of
/// its own, and as many rows as there is room for.
class _LoadingSpace extends StatelessWidget {
  const _LoadingSpace();

  @override
  Widget build(BuildContext context) => GrowingRows(min: 0, children: [
        for (var i = 0; i < 6; i++) SkeletonList(count: 1, padding: EdgeInsets.only(top: i == 0 ? Insets.lg : Insets.sm)),
      ]);
}

class _GodownHome extends ConsumerWidget {
  const _GodownHome({required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final summary = ref.watch(transferSummaryProvider).value;
    final chips = [
      if (summary != null) ...[
        _HeroPill(icon: AppIcons.inbox, label: l10n.receivedTodayCount(formatNumber(summary.receivedToday.length))),
        _HeroPill(icon: AppIcons.transport, label: l10n.sentTodayCount(formatNumber(summary.sentToday.length))),
      ],
    ];
    final canBuy = store.can('purchase', 'create');
    // Sending is the main store owner's (ঝ১৪, চ১০); the server says so too.
    // The main store's owner, or whoever runs this shop (plan step 5গ, ঞ১৩).
    final canSend = store.seesAllShops || (store.inGroup && store.isManagerOrOwner);
    return _HomeScroll(
      onRefresh: () async {
        await ref.read(catalogProvider.notifier).sync();
        return ref.refresh(transferSummaryProvider.future);
      },
      header: _HomeHeader(label: l10n.godownToday, amount: null, showAmount: false, chips: chips),
      body: SliverPadding(
        padding: EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, _bottomPad(context)),
        sliver: SliverList.list(
          children: [
            const PlanBanner(),
            const UnsentBar(),
            const IncomingGoodsBar(),
            if (canBuy || canSend) ...[
              const SizedBox(height: Insets.lg),
              Row(children: [
                if (canBuy)
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => context.push('/purchases/new'),
                      icon: const Icon(AppIcons.purchase),
                      label: Text(l10n.buyGoods),
                    ),
                  ),
                if (canBuy && canSend) const SizedBox(width: Insets.sm),
                if (canSend)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push('/transfers/new'),
                      icon: const Icon(AppIcons.transport),
                      label: Text(l10n.sendGoods),
                    ),
                  ),
              ]),
            ],
            const SizedBox(height: Insets.md),
            if (store.can('items', 'read')) const _StockShortcuts(),
            const GodownTodayCard(),
          ],
        ),
      ),
    );
  }
}

/// The shop's tiles ([HomeTile.forStore]), or the ones picked on this phone,
/// then "আরও". Big, three to a row, each one tap from its page; four to a row
/// from a sixth tile on. Holding one opens the page that arranges them.
class _ShopTiles extends ConsumerWidget {
  const _ShopTiles({required this.store, this.fill = false});
  final StoreContext store;

  /// The last row as wide as the others, however few are in it.
  final bool fill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tiles = HomeTile.forStore(store, chosen: ref.watch(homeTilesProvider));
    final labels = [for (final tile in tiles) tile.label(l10n), l10n.tileMore];
    return TileGrid(
      phoneColumns: tiles.length > 5 ? 4 : 3,
      fillLastRow: fill,
      labels: labels,
      tiles: [
        for (final tile in tiles)
          MenuTile(icon: tile.icon, color: tile.color(context), label: tile.label(l10n), onTap: () => openPage(context, ref, tile.route), onLongPress: () => context.push('/home-tiles')),
        MenuTile(icon: AppIcons.moreGrid, color: context.colors.onSurfaceVariant, label: l10n.tileMore, onTap: () => context.go('/more')),
      ],
    );
  }
}

/// One of the latest memos: who, which memo and when, the amount, and what is
/// still due on it.
class _MemoRow extends StatelessWidget {
  const _MemoRow({required this.sale});
  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final due = sale.due.toDouble();
    return AppListRow(
      onTap: () => context.push('/sales/${sale.id}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: AppAvatar(label: sale.partyName, size: 42),
      title: Text(sale.partyName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [sale.invoiceNumber, if (sale.date != null) timeAgo(sale.date!)].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(
            sale.total,
            style: sale.fullyReturned || sale.isCancelled
                ? context.text.titleSmall?.copyWith(decoration: TextDecoration.lineThrough, color: context.palette.muted)
                : context.text.titleSmall,
            weight: FontWeight.w800,
          ),
          const SizedBox(height: 2),
          // A cancelled memo is owed nothing: it says so in red instead.
          if (sale.isCancelled)
            const StatusChip('cancelled', dense: true)
          else if (sale.returnStatus != null)
            StatusChip(sale.returnStatus!, dense: true)
          else if (due > 0)
            Text(l10n.dueAmount(formatMoney(due)), style: context.text.labelSmall?.copyWith(color: context.status.danger))
          else
            const StatusChip('paid', dense: true),
        ],
      ),
    );
  }
}

class _HomeSkeleton extends ConsumerWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return _HomeScroll(
      onRefresh: () => ref.refresh(storeContextProvider.future),
      header: _HomeHeader(label: l10n.todaysSales, amount: null, chips: _pendingChips(l10n)),
      body: SliverPadding(
        padding: EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, _bottomPad(context)),
        sliver: const SliverToBoxAdapter(child: SkeletonList(count: 3, padding: EdgeInsets.zero)),
      ),
    );
  }
}

/// The header's figures under today's total while they load.
List<Widget> _pendingChips(AppLocalizations l10n) => [
      _Pending(_HeroPill(icon: AppIcons.moneyIn, label: '${l10n.homeCashIn} ${formatMoney(1000)}'), radius: 999, onHero: true),
      _Pending(_HeroPill(icon: AppIcons.due, label: '${l10n.homeOnCredit} ${formatMoney(1000)}'), radius: 999, onHero: true),
    ];

String _greeting(AppLocalizations l10n, String? name) => greetingFor(DateTime.now(), l10n, name);

/// The Home greeting for the phone's own clock (NEXT_TASKS ১): morning
/// 5–12, noon 12–3, afternoon 3–6, evening 6–8, night 8–5. One in the
/// morning was "Good morning" before.
String greetingFor(DateTime now, AppLocalizations l10n, String? name) {
  final hour = now.hour;
  final part = hour >= 5 && hour < 12
      ? l10n.goodMorning
      : hour >= 12 && hour < 15
          ? l10n.goodNoon
          : hour >= 15 && hour < 18
              ? l10n.goodAfternoon
              : hour >= 18 && hour < 20
                  ? l10n.goodEvening
                  : l10n.goodNight;
  final first = displayFirstName(name);
  return first.isEmpty ? part : l10n.greetingWithName(part, first);
}

/// Titles that come before a name here and are not what anyone is called.
const _nameTitles = {
  'md', 'mohammad', 'mohammed', 'muhammad', 'mohd', 'mst', 'mosammat', 'mr', 'mrs', 'ms', //
  'মোঃ', 'মো', 'মোহাম্মদ', 'মুহাম্মদ', 'মোছাঃ', 'মোছা', 'মোসাম্মৎ', 'মিসেস',
};

/// The name to greet: the first word that is not a title ("MD Minhas" →
/// "Minhas", "মোঃ করিম" → "করিম"). A name of titles only keeps its first word.
String displayFirstName(String? name) {
  final words = (name ?? '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  for (final word in words) {
    final bare = word.toLowerCase().replaceAll(RegExp(r'[.:ঃ]+$'), '');
    if (!_nameTitles.contains(bare) && !_nameTitles.contains(word.toLowerCase())) return word;
  }
  return words.isEmpty ? '' : words.first;
}

// ── Header ─────────────────────────────────────────────────────────────────

/// Gradient header: store switcher + actions, greeting and the headline
/// number. Extends under the status bar. The shop's tiles are below it
/// ([_ShopTiles]).
class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.label, required this.amount, this.chips = const [], this.showAmount = true});

  final String label;
  final num? amount;

  /// A godown has no takings to show: the label and chips stand alone.
  final bool showAmount;

  /// Small figures under the total ([_HeroPill]s), wrapping on a narrow phone.
  final List<Widget> chips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final live = ref.watch(liveSyncProvider.select((s) => s.connected));
    final top = MediaQuery.paddingOf(context).top;
    // Desktop: the sidebar already holds the store, search, bell and
    // account, and the header is a card on the page rather than a band
    // under the status bar.
    final desktop = context.isExpanded;

    final header = ClipRRect(
      borderRadius: desktop ? BorderRadius.circular(Radii.lg + 8) : const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: HeroCard(
        radius: 0,
        padding: desktop
            ? const EdgeInsets.fromLTRB(Insets.xl, Insets.xl, Insets.xl, Insets.xl)
            : EdgeInsets.fromLTRB(Insets.lg, top + Insets.sm, Insets.lg, Insets.lg + Insets.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!desktop) ...[
            Row(
              children: [
                const Expanded(child: Align(alignment: Alignment.centerLeft, child: StoreSwitcherTitle(onHero: true))),
                TonalIconButton(
                  icon: AppIcons.search,
                  tooltip: context.l10n.search,
                  onHero: true,
                  onPressed: () => context.push('/search'),
                ),
                const SizedBox(width: Insets.sm),
                const NotificationBell(onHero: true),
                const SizedBox(width: Insets.sm),
                Pressable(
                  onTap: () => context.push('/account'),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5)),
                    child: AppAvatar(imageUrl: user?.image, label: user?.name ?? '?', size: 36, glass: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Insets.md),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    _greeting(context.l10n, user?.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600),
                  ),
                ),
                if (live) const _LiveDot(),
              ],
            ),
            const SizedBox(height: Insets.xs),
            Text(label, style: context.text.labelLarge?.copyWith(color: Colors.white.withValues(alpha: 0.75), fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            if (!showAmount)
              const SizedBox.shrink()
            else if (amount == null)
              // The total's own line, so the chips under it don't move.
              _Pending(
                Text(formatMoney(10000), maxLines: 1, style: moneyStyle(context.text.displaySmall?.copyWith(color: Colors.white), weight: FontWeight.w800)),
                radius: 10,
                inset: 6,
                onHero: true,
              )
            else
              CountUpMoney(amount!, whole: true, style: context.text.displaySmall?.copyWith(color: Colors.white)),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: Insets.sm),
              Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: chips),
            ],
          ],
        ),
      ),
    );
    if (!desktop) return header;
    return Padding(padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0), child: header);
  }
}

/// "● Live" while the real-time connection is up.
class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Pulse(color: AppColors.mint),
          const SizedBox(width: 6),
          Text(context.l10n.liveStatus, style: context.text.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.color});
  final Color color;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 8,
      height: 8,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: 1 + _controller.value * 1.6,
              child: Container(
                decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: (1 - _controller.value) * 0.6)),
              ),
            ),
            Container(decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color)),
          ],
        ),
      ),
    );
  }
}

/// Where a figure goes while it loads: a shimmering bar exactly the size of
/// [shape], a stand-in for what will be there ("৳10,000" in the figure's own
/// style, a trend badge, a margin line), so nothing on the page moves when
/// the figure arrives. [inset] trims a text line's bar to about the height
/// of its letters.
class _Pending extends StatelessWidget {
  const _Pending(this.shape, {this.radius = 6, this.inset = 0, this.onHero = false});

  final Widget shape;
  final double radius;
  final double inset;

  /// On the header's gradient, where the page's skeleton grey doesn't show.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Takes the room, says nothing to a screen reader.
        Opacity(opacity: 0, child: shape),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: inset),
            child: Shimmer(
              child: onHero
                  ? DecoratedBox(decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(radius)))
                  : SkeletonBox(width: double.infinity, height: double.infinity, radius: radius),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Home ──────────────────────────────────────────────────────────────────

/// Home's scroll view: the gradient header scrolls up under the status bar.
/// Once it has gone, a frosted band (like the floating tab bar) fills the
/// status bar so content never runs into the clock and battery icons, and the
/// icons switch from white to the theme's colours (white icons vanish on the
/// light theme's page).
class _HomeScroll extends StatefulWidget {
  const _HomeScroll({required this.header, required this.body, required this.onRefresh});

  final Widget header;
  final Widget body;
  final RefreshCallback onRefresh;

  @override
  State<_HomeScroll> createState() => _HomeScrollState();
}

class _HomeScrollState extends State<_HomeScroll> {
  final _headerKey = GlobalKey();
  bool _covered = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) return false;
    final pixels = notification.metrics.pixels;
    // The list can report a scroll in the middle of laying itself out (its
    // length changed under the current offset), when the header's size can't
    // be read yet: decide once the frame is done.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _update(pixels));
    } else {
      _update(pixels);
    }
    return false;
  }

  void _update(double pixels) {
    if (!mounted) return;
    final header = _headerKey.currentContext?.size?.height ?? 0;
    final statusBar = MediaQuery.paddingOf(context).top;
    // Covered once the header's bottom edge reaches the status bar.
    final covered = header > 0 && pixels >= header - statusBar - 4;
    if (covered != _covered) setState(() => _covered = covered);
  }

  @override
  Widget build(BuildContext context) {
    final statusBar = MediaQuery.paddingOf(context).top;
    final palette = context.palette;
    final onPage = systemOverlayFor(Theme.of(context).brightness);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _covered ? onPage : heroOverlay,
      child: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: RefreshIndicator(
              edgeOffset: statusBar,
              onRefresh: widget.onRefresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: KeyedSubtree(key: _headerKey, child: widget.header)),
                  widget.body,
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: statusBar,
            child: IgnorePointer(
              child: AnimatedOpacity(
                key: const ValueKey('status-bar-band'),
                opacity: _covered ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.canvas.withValues(alpha: context.isDark ? 0.86 : 0.9),
                        border: Border(bottom: BorderSide(color: palette.hairline.withValues(alpha: 0.6), width: 0.5)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A figure under today's total, on the gradient: frosted, small, and one
/// line so a row of them wraps instead of overflowing a narrow phone.
class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: Colors.white.withValues(alpha: 0.9)),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ),
      ]),
    );
  }
}

/// A recent sale while the dashboard loads: [_RecentSaleRow]'s layout
/// (avatar, name, when and profit, amount and "Paid") with a bar where each
/// will be.
class _PendingSaleRow extends StatelessWidget {
  const _PendingSaleRow({required this.index, required this.showProfit});
  final int index;
  final bool showProfit;

  /// Stand-ins of different lengths, so the bars don't read as a table.
  static const _names = ['Walk-in customer', 'Rahim Store', 'Karim Uddin', 'Nasir Electronics', 'Shila Akter'];
  static const _amounts = [12450, 3200, 48000, 950, 7800];

  @override
  Widget build(BuildContext context) {
    final when = timeAgo(DateTime.now().subtract(Duration(minutes: 20 + 50 * index)));
    final amount = _amounts[index % _amounts.length];
    return AppListRow(
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: const _Pending(SizedBox.square(dimension: 42), radius: 999),
      title: _Pending(Text(_names[index % _names.length], maxLines: 1), inset: 2),
      subtitle: _Pending(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(when, maxLines: 1),
            if (showProfit) ...[
              Text(' · ', style: context.text.labelSmall),
              SaleProfitLabel(amount / 10),
            ],
          ],
        ),
        inset: 2,
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _Pending(MoneyText(amount, style: context.text.titleSmall, weight: FontWeight.w800), inset: 2),
          const SizedBox(height: 2),
          const _Pending(StatusChip('paid', dense: true), radius: 999),
        ],
      ),
    );
  }
}

/// Claims the shop still owes a customer. Self-contained: it asks the warranty
/// summary itself, shows nothing when there is nothing to act on, and nothing
/// at all for a role that cannot read claims or a store with warranty off.
final _warrantyHomeProvider = FutureProvider.autoDispose<Json>((ref) {
  ref.watch(changesProvider.select((c) => (c['warranty'] ?? 0) + (c['items'] ?? 0)));
  return ref.read(apiClientProvider).getJson('/warranty/claims/summary');
});

class _WarrantyServiceCard extends ConsumerWidget {
  const _WarrantyServiceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(warrantyProvider)) return const SizedBox.shrink();
    if (!(ref.watch(storeProvider)?.can('warranty', 'read') ?? false)) return const SizedBox.shrink();
    final summary = ref.watch(_warrantyHomeProvider).value;
    if (summary == null) return const SizedBox.shrink();

    final ready = summary.integer('readyForHandover');
    final waiting = summary.integer('awaitingStock') + summary.integer('withSupplier');
    final overdue = summary.integer('overdue');
    if (ready == 0 && waiting == 0) return const SizedBox.shrink();

    final tone = ready > 0 ? context.status.success : context.status.warning;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.lg),
      child: AppCard(
        onTap: () => context.push('/warranty'),
        child: Row(children: [
          IconTile(ready > 0 ? AppIcons.checkCircle : AppIcons.timer, color: tone, size: 40),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.warranty, style: context.text.titleSmall),
              Text(
                [
                  if (ready > 0) l10n.claimsReadyCount(ready),
                  if (waiting > 0) l10n.claimsAwaitingCount(waiting),
                ].join(' · '),
                style: context.text.bodySmall,
              ),
            ]),
          ),
          if (overdue > 0) StatusChip('overdue', label: l10n.overdueLabel, dense: true),
          const SizedBox(width: Insets.xs),
          const Icon(AppIcons.chevronRight, size: 18),
        ]),
      ),
    );
  }
}

/// "3 out of stock ›  2 running low ›" under the low-stock heading: each opens
/// the Items list on that filter alone.
///
/// Counted from the on-device catalog among active items, the same set the
/// dashboard's card is drawn from, so the figure here is the length of the
/// list it opens.
class _StockShortcuts extends ConsumerWidget {
  const _StockShortcuts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    if (!catalog.loaded) return const SizedBox.shrink();
    final active = catalog.items.where((i) => i.status == 'active');
    final out = active.where(StockFilter.out.matches).length;
    final low = active.where(StockFilter.low.matches).length;
    if (out == 0 && low == 0) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.sm),
      child: Wrap(
        spacing: Insets.sm,
        runSpacing: Insets.xs,
        children: [
          if (out > 0) _StockShortcut(label: l10n.stockOutCount(out), color: context.status.danger, route: StockFilter.out.route),
          if (low > 0) _StockShortcut(label: l10n.stockLowCount(low), color: context.status.warning, route: StockFilter.low.route),
        ],
      ),
    );
  }
}

class _StockShortcut extends StatelessWidget {
  const _StockShortcut({required this.label, required this.color, required this.route});
  final String label;
  final Color color;
  final String route;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Pressable(
        onTap: () => context.push(route),
        haptic: true,
        // The pill is drawn small; the target around it is a full 48.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Layout.minTarget),
          child: Align(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.fromLTRB(Insets.md, 7, Insets.sm, 7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(AppIcons.chevronRight, size: 14, color: color),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
