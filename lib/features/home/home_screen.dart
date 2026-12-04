import 'dart:ui';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/sync/live_sync.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/readable_width.dart';
import '../../core/widgets/tile_grid.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart';
import '../items/stock_filter.dart';

const _dashboardResources = ['sales', 'purchases', 'expenses', 'payments', 'items', 'returns'];

final dashboardProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => _dashboardResources.fold<int>(0, (s, r) => s + (c[r] ?? 0))));
  return ref.read(apiClientProvider).getJson('/dashboard');
});

final _sellerTodayProvider = FutureProvider.autoDispose<(Json, List<Sale>)>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => (c['sales'] ?? 0) + (c['returns'] ?? 0)));
  final api = ref.read(apiClientProvider);
  final today = DateRangeValue.today().toQuery();
  final results = await Future.wait([
    api.getJson('/sales/summary', query: today),
    api.getPage('/sales', Sale.fromJson, query: {'limit': 5}),
  ]);
  return (results[0] as Json, (results[1] as PageResult<Sale>).items);
});

/// "28.1% margin", or "0% margin" when there is nothing to measure (no
/// sales yet): never NaN, and never 0.0.
String _margin(AppLocalizations l10n, double percent) =>
    l10n.marginPercent(formatNumber(percent, digits: percent.abs() < 0.05 ? 0 : 1));

/// Bottom padding so the last card clears the floating tab bar, on the
/// phone, the only place there is one.
double _bottomPad(BuildContext context) => context.isWide ? Insets.xxl : tabScrollInset(context);

/// The widest Home gets on a large monitor: two columns of cards, not a
/// strip of charts across the whole screen.
const _desktopHomeWidth = 1240.0;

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
          maxWidth: _desktopHomeWidth,
          child: AsyncValueView<StoreContext>(
            value: storeAsync,
            onRetry: () => ref.invalidate(storeContextProvider),
            loading: const _HomeSkeleton(),
            data: (store) => store.can('report', 'read') ? _Dashboard(store: store) : _SellerHome(store: store),
          ),
        ),
      ),
    );
  }
}

String _greeting(AppLocalizations l10n, String? name) {
  final hour = DateTime.now().hour;
  final part = hour < 12 ? l10n.goodMorning : (hour < 17 ? l10n.goodAfternoon : l10n.goodEvening);
  final first = (name ?? '').trim().split(' ').first;
  return first.isEmpty ? part : l10n.greetingWithName(part, first);
}

// ── Header ─────────────────────────────────────────────────────────────────

/// Gradient header: store switcher + actions, greeting and the headline
/// number. Extends under the status bar. The create actions are below it, in
/// [_QuickActions], every one of them rather than the four that fitted here.
class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.label, required this.amount, this.chips = const [], this.caption});

  final String label;
  final num? amount;

  /// Small figures under the total ([_HeroPill]s), wrapping on a narrow phone.
  final List<Widget> chips;
  final String? caption;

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
            if (amount == null)
              // The total's own line, so the chips under it don't move.
              _Pending(
                Text(formatMoney(10000), maxLines: 1, style: moneyStyle(context.text.displaySmall?.copyWith(color: Colors.white), weight: FontWeight.w800)),
                radius: 10,
                inset: 6,
                onHero: true,
              )
            else
              CountUpMoney(amount!, style: context.text.displaySmall?.copyWith(color: Colors.white)),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: Insets.sm),
              Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: chips),
            ],
            if (caption != null) ...[
              const SizedBox(height: Insets.sm),
              Text(
                caption!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
              ),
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

/// The header's figures under today's total while they load, for a role
/// that will see them.
List<Widget> _pendingChips(AppLocalizations l10n, {required bool showProfit}) => [
      if (showProfit) ...[
        _Pending(_HeroPill(icon: AppIcons.savings, label: l10n.profitAmount(formatMoney(1000))), radius: 999, onHero: true),
        _Pending(_HeroPill(icon: AppIcons.chartLine, label: _margin(l10n, 10)), radius: 999, onHero: true),
      ],
    ];

// ── Owner / manager dashboard ─────────────────────────────────────────────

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

class _Dashboard extends ConsumerWidget {
  const _Dashboard({required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    final data = dashboard.value;
    final metrics = data?.obj('metrics');
    final l10n = context.l10n;

    // Today, and only today: the hero used to carry the month's growth
    // beside today's figure, so a quiet morning read "৳0 ↘ −29.3%".
    final todaySales = metrics?.money('todayRevenue');
    final todayProfit = metrics?.money('todayProfit') ?? 0;
    final todayReturns = metrics?.money('todayReturns') ?? 0;
    final chips = metrics == null
        ? _pendingChips(l10n, showProfit: store.viewPurchasePrice)
        : [
            if (store.viewPurchasePrice) ...[
              _HeroPill(icon: AppIcons.savings, label: l10n.profitAmount(formatMoney(todayProfit))),
              _HeroPill(
                icon: AppIcons.chartLine,
                // 0% until something is sold: a margin of nothing is nothing.
                label: _margin(l10n, sharePercent(todayProfit, todaySales ?? 0)),
              ),
            ],
            // Today's sales are net of returns (server); say how much came
            // back so a refunded sale doesn't just vanish from the figure.
            if (todayReturns > 0) _HeroPill(icon: AppIcons.returns, label: l10n.returnedAmount(formatMoney(todayReturns))),
          ];

    return _HomeScroll(
      onRefresh: () async {
        await ref.read(catalogProvider.notifier).sync();
        return ref.refresh(dashboardProvider.future);
      },
      header: _HomeHeader(label: l10n.todaysSales, amount: todaySales, chips: chips),
      body: SliverPadding(
        padding: EdgeInsets.fromLTRB(0, 0, 0, _bottomPad(context)),
        sliver: SliverLayoutBuilder(
          builder: (context, constraints) => SliverList.list(
          children: [
            // A trial running out, a plan in its grace days: for the owner.
            const PlanBanner(),
            if (dashboard.hasError && data == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                child: ErrorView(error: dashboard.error!, onRetry: () => ref.invalidate(dashboardProvider), compact: true),
              ),
            // The figures first, then what to do about them.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              child: SectionHeader(l10n.homeOverview, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.md)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              // Loading or not, the same grid: the figures fill in where
              // their bars were.
              child: _Overview(metrics: metrics, showProfit: store.viewPurchasePrice),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              child: _QuickActions(store: store),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: Insets.lg),
              child: _WarrantyServiceCard(),
            ),
            if (data != null)
              ..._sections(context, data, columns: constraints.crossAxisExtent >= Layout.split)
            else if (!dashboard.hasError)
              _pendingSales(context, columns: constraints.crossAxisExtent >= Layout.split),
          ],
          ),
        ),
      ),
    );
  }

  /// Recent sales while the dashboard loads: its header and five rows the
  /// size of a sale's, where the sales will be (the right-hand column on
  /// desktop). Five because a shop past its first few sales always lists five.
  Widget _pendingSales(BuildContext context, {required bool columns}) {
    final l10n = context.l10n;
    final sales = Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(l10n.recentSales, actionLabel: l10n.seeAll, onAction: () => context.go('/sales')),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.xs),
            child: Column(children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) Divider(height: 1, indent: 70, endIndent: 14, color: context.palette.hairline),
                _PendingSaleRow(index: i, showProfit: store.viewPurchasePrice),
              ],
            ]),
          ),
        ],
      ),
    );
    if (!columns) return sales;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [const Spacer(flex: 3), Expanded(flex: 2, child: sales)],
    );
  }

  /// What needs doing first (the latest sales, the shelves running short),
  /// then how the shop is trending. [columns] (desktop) puts the trends on
  /// the left and what needs doing on the right.
  List<Widget> _sections(BuildContext context, Json data, {required bool columns}) {
    final l10n = context.l10n;
    final charts = data.obj('charts');
    final lowStock = data.objList('lowStock');
    final recent = data.objList('recentSales');
    Widget padded(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: Insets.lg), child: child);
    final sales = [
      padded(SectionHeader(l10n.recentSales, actionLabel: l10n.seeAll, onAction: () => context.go('/sales'))),
      if (recent.isEmpty)
        padded(AppCard(
          child: Row(children: [
            const IconTile(AppIcons.sales, size: 40),
            const SizedBox(width: Insets.md),
            Expanded(child: Text(l10n.noSalesYet, style: context.text.titleSmall)),
          ]),
        ))
      else
        padded(AppCard(
          padding: const EdgeInsets.symmetric(vertical: Insets.xs),
          child: Column(children: [
            for (var i = 0; i < recent.length && i < 5; i++) ...[
              if (i > 0) Divider(height: 1, indent: 70, endIndent: 14, color: context.palette.hairline),
              _RecentSaleRow(sale: recent[i], showProfit: store.viewPurchasePrice),
            ],
          ]),
        )),
    ];
    final low = [
      // The card lists what the server counts as at or below its alert
      // level, which takes in everything with nothing left, so "See all"
      // opens both; the shortcuts under it open each on its own.
      padded(SectionHeader(
        l10n.lowStock,
        actionLabel: l10n.seeAll,
        onAction: store.can('items', 'read') ? () => context.push(StockFilter.restock.route) : null,
      )),
      if (lowStock.isNotEmpty && store.can('items', 'read')) padded(const _StockShortcuts()),
      if (lowStock.isEmpty)
        padded(AppCard(
          child: Row(children: [
            IconTile(AppIcons.checkCircle, color: context.status.success, size: 40),
            const SizedBox(width: Insets.md),
            Expanded(child: Text(l10n.stockLooksGood, style: context.text.titleSmall)),
          ]),
        ))
      else
        SizedBox(
          // Scales with the user's text size: a fixed box clipped the name
          // and the stock chip (docs/UI_REDESIGN.md D2).
          height: context.scaled(118),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
            itemCount: lowStock.length.clamp(0, 12),
            separatorBuilder: (_, _) => const SizedBox(width: Insets.sm),
            itemBuilder: (context, i) => FadeSlideIn(index: i, child: _LowStockCard(item: lowStock[i])),
          ),
        ),
    ];
    final trends = [
      padded(SectionHeader(l10n.salesLast30Days)),
      padded(FadeSlideIn(child: _SalesBarChart(days: charts.objList('bar'), showProfit: store.viewPurchasePrice))),
      if (charts.objList('area').isNotEmpty) ...[
        padded(SectionHeader(l10n.salesPurchasesExpenses)),
        padded(FadeSlideIn(child: _TrendChart(months: charts.objList('area')))),
      ],
    ];
    final split = [
      if (charts.objList('pie').isNotEmpty) ...[
        padded(SectionHeader(l10n.revenueByPaymentStatus)),
        padded(FadeSlideIn(child: _PaymentPie(slices: charts.objList('pie')))),
      ],
    ];
    if (!columns) return [...sales, ...low, ...trends, ...split];
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...trends, ...split])),
          Expanded(flex: 2, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...sales, ...low])),
        ],
      ),
    ];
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

/// "Quick actions": what the create sheet offers, on Home itself and for the
/// same roles, each on its own card: eight, two full rows on a phone. The
/// second is Scan & sell, or Price checker for a store that tracks no serial
/// numbers ([QuickAction.available]). Nothing at all for a role that may
/// create nothing.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context) {
    final actions = QuickAction.available(store);
    if (actions.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(context.l10n.quickActionsTitle, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.md)),
        QuickActionGrid(actions: actions),
      ],
    );
  }
}

class _RecentSaleRow extends StatelessWidget {
  const _RecentSaleRow({required this.sale, required this.showProfit});
  final Json sale;

  /// Owner and manager only; the server omits `profit` for everyone else.
  final bool showProfit;

  @override
  Widget build(BuildContext context) {
    final due = sale.money('dueAmount');
    final returnStatus = sale.strOrNull('returnStatus');
    final fullyReturned = returnStatus == 'returned' || returnStatus == 'exchanged';
    final profit = showProfit ? sale.moneyOrNull('profit') : null;
    // AppListRow, not ListTile: a ListTile's trailing column clipped the
    // amount above its chip at large text (docs/UI_REDESIGN.md D3).
    return AppListRow(
      onTap: () => context.push('/sales/${sale.str('id')}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: AppAvatar(label: sale.str('name'), size: 42),
      title: Text(sale.str('name'), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(timeAgo(sale.date('date')), maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (profit != null) ...[
            Text(' · ', style: context.text.labelSmall?.copyWith(color: context.palette.subtle)),
            SaleProfitLabel(profit),
          ],
        ],
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(
            sale.money('amount'),
            style: fullyReturned
                ? context.text.titleSmall?.copyWith(decoration: TextDecoration.lineThrough, color: context.palette.muted)
                : context.text.titleSmall,
            weight: FontWeight.w800,
          ),
          const SizedBox(height: 2),
          if (returnStatus != null)
            StatusChip(returnStatus, dense: true)
          else if (due > 0)
            Text(context.l10n.dueAmount(formatMoney(due)), style: context.text.labelSmall?.copyWith(color: context.status.danger))
          else
            const StatusChip('paid', dense: true),
        ],
      ),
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
        onTap: () => context.push('/warranty/claims'),
        child: Row(children: [
          IconTile(ready > 0 ? AppIcons.checkCircle : AppIcons.timer, color: tone, size: 40),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.warrantyService, style: context.text.titleSmall),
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
      padding: const EdgeInsets.only(bottom: Insets.sm),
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

class _LowStockCard extends StatelessWidget {
  const _LowStockCard({required this.item});
  final Json item;

  @override
  Widget build(BuildContext context) {
    final stock = item.qty('currentStock');
    final out = stock <= 0;
    final color = out ? context.status.danger : context.status.warning;
    return SizedBox(
      width: 156,
      child: AppCard(
        onTap: () => context.push('/items/${item.str('id')}'),
        padding: const EdgeInsets.all(Insets.md + 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              IconTile(AppIcons.items, color: color, size: 32),
              const Spacer(),
              StatusChip(out ? 'out' : 'low', label: context.l10n.leftInStock(formatQuantity(stock)), dense: true),
            ]),
            const Spacer(),
            Text(item.str('name'), maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(height: 1.25)),
            if (item.strOrNull('itemCode') != null)
              Text(item.str('itemCode'), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// The shop at a glance: every figure on screen at once, in a grid.
///
/// It was a sideways strip, which on a phone showed two tiles and a half
/// ("Customers ৳12,49…") and hid the rest behind a swipe nobody knew to make.
/// Two columns on a phone, one from 1.5× text, three or four on
/// a tablet; tiles in a row share a height, and an odd tile out takes the
/// whole last row.
///
/// While [metrics] loads it is this same grid, the same tiles for the same
/// role, with a bar where each figure, trend and margin will be: when they
/// arrive they fill in where their bars were and nothing moves.
class _Overview extends ConsumerWidget {
  const _Overview({required this.metrics, required this.showProfit});
  final Json? metrics;
  final bool showProfit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final metrics = this.metrics;
    final revenue = metrics?.obj('revenue');
    final monthSales = revenue?.money('current');
    // The server already reads 0% when last month sold nothing. A month that
    // has sold nothing yet is 0% too, not −100% on the 1st.
    final rawGrowth = revenue?.dbl('growth') ?? 0;
    final growth = (monthSales ?? 0) <= 0 || !rawGrowth.isFinite ? 0.0 : rawGrowth;
    final monthProfit = revenue?.money('profit');
    final marginStyle = context.text.labelSmall?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w600);

    final tiles = <_OverviewTile>[
      _OverviewTile(
        icon: AppIcons.trendUp,
        tone: Tone.primary,
        label: l10n.salesMonth,
        amount: monthSales,
        footer: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // A typical month's trend ("+12.5%") for its width.
            if (metrics == null) const _Pending(TrendBadge(percent: 12.5), radius: 999) else TrendBadge(percent: growth),
            const SizedBox(width: 6),
            Text(l10n.vsLastMonthPlain, maxLines: 1, style: context.text.labelSmall?.copyWith(color: context.palette.muted)),
          ],
        ),
        onTap: () => context.go('/sales'),
      ),
      if (showProfit)
        _OverviewTile(
          icon: AppIcons.savings,
          tone: (monthProfit ?? 0) < 0 ? Tone.danger : Tone.success,
          label: l10n.profitMonth,
          amount: monthProfit,
          footer: monthProfit == null
              ? _Pending(Text(_margin(l10n, 10), style: marginStyle), inset: 1)
              : Text(_margin(l10n, sharePercent(monthProfit, monthSales ?? 0)), style: marginStyle),
        ),
      _OverviewTile(icon: AppIcons.wallet, tone: Tone.info, label: l10n.cashInHand, amount: metrics?.money('handCash')),
      _OverviewTile(
        icon: AppIcons.due,
        tone: Tone.warning,
        label: l10n.customersOwe,
        amount: metrics?.money('totalDue'),
        // The Parties tab, on its Customers list.
        onTap: () {
          ref.read(partiesTabTypeProvider.notifier).set('customer');
          context.go('/parties');
        },
      ),
      _OverviewTile(icon: AppIcons.expense, tone: Tone.danger, label: l10n.expensesMonth, amount: metrics?.obj('expenses').money('current')),
      _OverviewTile(icon: AppIcons.purchase, tone: Tone.info, label: l10n.purchasesMonth, amount: metrics?.obj('purchases').money('current')),
      if (showProfit) _OverviewTile(icon: AppIcons.stockValue, tone: Tone.primary, label: l10n.stockValue, amount: metrics?.money('inventoryValue')),
    ];
    return _TileGrid(tiles: tiles);
  }
}

/// Tiles in rows of the same height, as many columns as the width allows.
/// Every tile's name is set at one size ([LabelFit]): on one line when they
/// all fit across a tile (a 360-wide phone, "Purchases (month)" included),
/// else on two with room for two kept in every tile, so the figures under
/// them line up across a row.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});
  final List<_OverviewTile> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      // One column from 1.5× on a phone.
      final columns = context.isWide
          ? (constraints.maxWidth > 900 ? 4 : 3)
          : (context.textScale >= 1.5 ? 1 : 2);
      final width = (constraints.maxWidth - Insets.sm * (columns - 1)) / columns;
      final caption = LabelFit.of(
        context,
        [for (final tile in tiles) tile.label],
        room: width - _OverviewTile.captionInset,
        style: _OverviewTile.captionStyle(context),
      );
      final laidOut = [for (final tile in tiles) tile.withCaption(caption)];
      final rows = <Widget>[];
      for (var start = 0; start < laidOut.length; start += columns) {
        final row = laidOut.sublist(start, (start + columns).clamp(0, laidOut.length));
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < row.length; i++) ...[
                if (i > 0) const SizedBox(width: Insets.sm),
                Expanded(child: row[i]),
              ],
            ],
          ),
        ));
      }
      return Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: Insets.sm),
          FadeSlideIn(index: i, child: rows[i]),
        ],
      ]);
    });
  }
}

/// One figure: what it is across the top, the amount beside its icon, and a
/// line of context under it.
class _OverviewTile extends StatelessWidget {
  const _OverviewTile({
    required this.icon,
    required this.tone,
    required this.label,
    required this.amount,
    this.footer,
    this.onTap,
    this.caption,
  });

  final IconData icon;
  final Tone tone;
  final String label;

  /// Null while it loads: a bar the size of a five-figure amount.
  final num? amount;
  final Widget? footer;
  final VoidCallback? onTap;

  /// How [_TileGrid] sets every tile's name, so they match.
  final LabelFit? caption;

  /// What a tile's width loses before its name: padding 12 + 10, and the
  /// chevron 14 with its gap 4 (kept on every tile, so all share one size).
  static const captionInset = 40.0;

  static TextStyle captionStyle(BuildContext context) =>
      context.text.labelMedium!.copyWith(fontSize: 12, color: context.palette.muted, fontWeight: FontWeight.w600, height: 1.2);

  _OverviewTile withCaption(LabelFit value) => value == caption
      ? this
      : _OverviewTile(icon: icon, tone: tone, label: label, amount: amount, footer: footer, onTap: onTap, caption: value);

  @override
  Widget build(BuildContext context) {
    final color = toneColor(context, tone);
    final name = (caption ?? LabelFit(captionStyle(context))).text(label, textAlign: TextAlign.start, alignment: AlignmentDirectional.centerStart);
    // Shrinks rather than wraps: a lakh-sized figure stays one line on a
    // 320-wide phone.
    Text figureText(num value) => Text(
          // Whole taka at a glance; the paisa are on the screens behind.
          formatMoneyCompact(value.round()),
          maxLines: 1,
          style: moneyStyle(context.text.titleMedium?.copyWith(fontSize: 17), weight: FontWeight.w800),
        );
    final amount = this.amount;
    final figure = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: amount == null ? _Pending(figureText(10000), inset: 3) : figureText(amount),
    );
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The name has the tile's whole width rather than what is left
          // beside the icon, so it fits on one line.
          Row(
            children: [
              Expanded(child: name),
              if (onTap != null) ...[const SizedBox(width: 4), Icon(AppIcons.chevronRight, size: 14, color: context.palette.subtle)],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              IconTile(icon, color: color, size: 32, radius: 10, iconSize: 17),
              const SizedBox(width: 10),
              Expanded(child: figure),
            ],
          ),
          // One line, set a little smaller where it must be ("−89.7% vs last
          // month" on a 320-wide phone), never split under its badge.
          if (footer != null) ...[
            const SizedBox(height: 8),
            FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: footer),
          ],
        ],
      ),
    );
  }
}

/// Home while the store context loads: the real header (store, greeting,
/// search, bell) with bars for today's figures, and the Overview's grid with
/// a bar for each figure. The role isn't known yet, so it is the owner's:
/// every tile, and the profit chips.
class _HomeSkeleton extends ConsumerWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return _HomeScroll(
      onRefresh: () => ref.refresh(storeContextProvider.future),
      header: _HomeHeader(label: l10n.todaysSales, amount: null, chips: _pendingChips(l10n, showProfit: true)),
      body: SliverPadding(
        padding: EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, _bottomPad(context)),
        sliver: SliverList.list(children: [
          SectionHeader(l10n.homeOverview, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.md)),
          const _Overview(metrics: null, showProfit: true),
        ]),
      ),
    );
  }
}

// ── Charts ─────────────────────────────────────────────────────────────────

class _SalesBarChart extends StatelessWidget {
  const _SalesBarChart({required this.days, required this.showProfit});
  final List<Json> days;
  final bool showProfit;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return AppCard(child: Text(context.l10n.noSalesLast30Days));
    final peak = days.fold<double>(0, (m, d) => d.dbl('sales') > m ? d.dbl('sales') : m);
    final step = niceStep(peak);
    final maxY = peak <= 0 ? 1.0 : (peak / step).ceil() * step;
    final total = days.fold<double>(0, (s, d) => s + d.dbl('sales'));
    final primary = context.colors.primary;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, Insets.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CountUpMoney(total, compact: true, style: context.text.headlineSmall),
          const SizedBox(height: Insets.md),
          SizedBox(
            height: context.scaled(170),
            child: BarChart(BarChartData(
              maxY: maxY,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) => FlLine(color: context.palette.hairline, strokeWidth: 1, dashArray: const [4, 4]),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    interval: step,
                    getTitlesWidget: (value, meta) => _AxisLabel(value),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 7,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= days.length || index % 7 != 0) return const SizedBox.shrink();
                      final date = DateTime.tryParse(days[index].str('date'));
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(formatDateShort(date), style: context.text.labelSmall?.copyWith(color: context.palette.subtle)),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => context.isDark ? const Color(0xFF2A3833) : const Color(0xFF13201C),
                  tooltipBorderRadius: BorderRadius.circular(10),
                  getTooltipItem: (group, _, rod, _) {
                    final day = days[group.x];
                    final date = DateTime.tryParse(day.str('date'));
                    final profit = showProfit ? '\n${context.l10n.profitAmount(formatMoney(day.money('profit')))}' : '';
                    return BarTooltipItem(
                      '${formatDateShort(date)}\n${formatMoney(rod.toY)}$profit',
                      const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    );
                  },
                ),
              ),
              barGroups: [
                for (var i = 0; i < days.length; i++)
                  BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                      toY: days[i].dbl('sales'),
                      width: 6,
                      borderRadius: BorderRadius.circular(4),
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [primary.withValues(alpha: 0.55), primary],
                      ),
                      backDrawRodData: BackgroundBarChartRodData(show: true, toY: maxY, color: context.palette.field),
                    ),
                  ]),
              ],
            )),
          ),
        ],
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.months});
  final List<Json> months;

  @override
  Widget build(BuildContext context) {
    final palette = context.status.chart;
    final series = [
      (context.l10n.legendSales, 'desktop', context.colors.primary),
      (context.l10n.legendPurchases, 'mobile', palette[1]),
      (context.l10n.legendExpenses, 'other', palette[2]),
    ];
    final peak = months.fold<double>(0, (m, d) {
      for (final s in series) {
        if (d.dbl(s.$2) > m) m = d.dbl(s.$2);
      }
      return m;
    });
    final step = niceStep(peak);
    final maxY = peak <= 0 ? 1.0 : (peak / step).ceil() * step;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.lg, Insets.lg, Insets.md),
      child: Column(
        children: [
          SizedBox(
            height: context.scaled(180),
            child: LineChart(LineChartData(
              minY: 0,
              maxY: maxY,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) => FlLine(color: context.palette.hairline, strokeWidth: 1, dashArray: const [4, 4]),
              ),
              borderData: FlBorderData(show: false),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => context.isDark ? const Color(0xFF2A3833) : const Color(0xFF13201C),
                  tooltipBorderRadius: BorderRadius.circular(10),
                  getTooltipItems: (spots) => [
                    for (final spot in spots)
                      LineTooltipItem(formatMoneyCompact(spot.y), TextStyle(color: spot.bar.color, fontWeight: FontWeight.w800, fontSize: 12)),
                  ],
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    interval: step,
                    getTitlesWidget: (value, meta) => _AxisLabel(value),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 || i >= months.length) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(months[i].str('month'), style: context.text.labelSmall?.copyWith(color: context.palette.subtle)),
                      );
                    },
                  ),
                ),
              ),
              lineBarsData: [
                for (final s in series)
                  LineChartBarData(
                    spots: [for (var i = 0; i < months.length; i++) FlSpot(i.toDouble(), months[i].dbl(s.$2))],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: s.$3,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [s.$3.withValues(alpha: 0.18), s.$3.withValues(alpha: 0.0)],
                      ),
                    ),
                  ),
              ],
            )),
          ),
          const SizedBox(height: Insets.md),
          Wrap(spacing: Insets.lg, runSpacing: Insets.xs, children: [for (final s in series) _Legend(color: s.$3, label: s.$1)]),
        ],
      ),
    );
  }
}

class _PaymentPie extends StatelessWidget {
  const _PaymentPie({required this.slices});
  final List<Json> slices;

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<double>(0, (s, e) => s + e.dbl('revenue'));
    return AppCard(
      child: Row(
        children: [
          SizedBox(
            width: 128,
            height: 128,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(PieChartData(
                  centerSpaceRadius: 40,
                  sectionsSpace: 3,
                  startDegreeOffset: -90,
                  sections: [
                    for (final slice in slices)
                      PieChartSectionData(
                        value: slice.dbl('revenue'),
                        color: toneColor(context, toneFor(slice.str('status'))),
                        radius: 20,
                        showTitle: false,
                      ),
                  ],
                )),
                Text(formatMoneyCompact(total), style: moneyStyle(context.text.labelLarge, weight: FontWeight.w800)),
              ],
            ),
          ),
          const SizedBox(width: Insets.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final slice in slices)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        _Legend(color: toneColor(context, toneFor(slice.str('status'))), label: statusLabel(slice.str('status'))),
                        const Spacer(),
                        Text(
                          total <= 0 ? '—' : '${formatNumber(slice.dbl('revenue') / total * 100)}%',
                          style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AxisLabel extends StatelessWidget {
  const _AxisLabel(this.value);
  final double value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Text(
          formatAxis(value),
          maxLines: 1,
          textAlign: TextAlign.right,
          style: context.text.labelSmall?.copyWith(color: context.palette.subtle, fontWeight: FontWeight.w600),
        ),
      );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: context.text.labelMedium?.copyWith(color: context.palette.muted)),
      ]);
}

// ── Seller home (no report access) ────────────────────────────────────────

class _SellerHome extends ConsumerWidget {
  const _SellerHome({required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(_sellerTodayProvider);
    final catalog = ref.watch(catalogProvider);
    // Active items only, like the owner's card and the list "See all" opens.
    final lowStock = catalog.items.where((i) => i.status == 'active' && StockFilter.restock.matches(i)).take(10).toList();
    final summary = today.value?.$1;
    final l10n = context.l10n;
    return _HomeScroll(
      onRefresh: () async {
        await ref.read(catalogProvider.notifier).sync();
        return ref.refresh(_sellerTodayProvider.future);
      },
      header: _HomeHeader(
        label: l10n.mySalesToday,
        // Net of what came back today (server), like the owner's figure.
        amount: summary?.money('netSalesAmount', summary.money('totalSalesAmount')),
        caption: summary == null
            ? null
            : [
                l10n.invoicesReceived(summary.integer('totalCount'), formatMoney(summary.money('receivedAmount'))),
                if (summary.money('returnsAmount') > 0) l10n.returnedAmount(formatMoney(summary.money('returnsAmount'))),
              ].join(' · '),
      ),
      body: SliverPadding(
        padding: EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, _bottomPad(context)),
        sliver: SliverList.list(
          children: [
            _QuickActions(store: store),
            const _WarrantyServiceCard(),
            if (today.hasError && today.value == null)
              Padding(
                padding: const EdgeInsets.only(top: Insets.lg),
                child: ErrorView(error: today.error!, compact: true, onRetry: () => ref.invalidate(_sellerTodayProvider)),
              ),
            SectionHeader(l10n.myRecentSales, actionLabel: l10n.seeAll, onAction: () => context.go('/sales')),
            ...today.maybeWhen(
              orElse: () => const [SkeletonList(count: 3, padding: EdgeInsets.zero)],
              data: (data) => data.$2.isEmpty
                  ? [
                      AppCard(
                        child: Row(children: [
                          const IconTile(AppIcons.sales, size: 40),
                          const SizedBox(width: Insets.md),
                          Expanded(child: Text(l10n.noSalesToday, style: context.text.titleSmall)),
                        ]),
                      ),
                    ]
                  : [
                      AppCard(
                        padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                        child: Column(children: [
                          for (var i = 0; i < data.$2.length; i++) ...[
                            if (i > 0) Divider(indent: 72, endIndent: Insets.lg, color: context.palette.hairline),
                            ListTile(
                              leading: AppAvatar(label: data.$2[i].partyName, size: 42),
                              title: Text(data.$2[i].partyName, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${data.$2[i].invoiceNumber} · ${timeAgo(data.$2[i].date)}'),
                              trailing: MoneyText(data.$2[i].total, style: context.text.titleSmall, weight: FontWeight.w800),
                              onTap: () => context.push('/sales/${data.$2[i].id}'),
                            ),
                          ],
                        ]),
                      ),
                    ],
            ),
            if (lowStock.isNotEmpty) ...[
              SectionHeader(
                l10n.lowStock,
                actionLabel: l10n.seeAll,
                onAction: store.can('items', 'read') ? () => context.push(StockFilter.restock.route) : null,
              ),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                child: Column(children: [
                  for (var i = 0; i < lowStock.length; i++) ...[
                    if (i > 0) Divider(indent: 72, endIndent: Insets.lg, color: context.palette.hairline),
                    ListTile(
                      leading: IconTile(AppIcons.items, color: lowStock[i].isOutOfStock ? context.status.danger : context.status.warning, size: 40),
                      title: Text(lowStock[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: StatusChip(lowStock[i].isOutOfStock ? 'out' : 'low', label: l10n.leftInStock(stockAmount(lowStock[i], lowStock[i].currentStock))),
                      onTap: () => context.push('/items/${lowStock[i].id}'),
                    ),
                  ],
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
