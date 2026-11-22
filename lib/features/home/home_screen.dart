import 'dart:ui';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/app_gate.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/sync/live_sync.dart';
import '../../core/update/app_updater.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';
import '../items/stock_filter.dart';
import '../update/update_sheet.dart';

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

/// Bottom padding so the last card clears the floating tab bar.
double _bottomPad(BuildContext context) => tabScrollInset(context);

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
        body: AsyncValueView<StoreContext>(
          value: storeAsync,
          onRetry: () => ref.invalidate(storeContextProvider),
          loading: const _HomeSkeleton(),
          data: (store) => store.can('report', 'read') ? _Dashboard(store: store) : _SellerHome(store: store),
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

/// Gradient header: store switcher + actions, greeting, the headline number
/// and the four most-used actions. Extends under the status bar.
class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.store, required this.label, required this.amount, this.badge, this.caption});

  final StoreContext store;
  final String label;
  final num? amount;
  final Widget? badge;
  final String? caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final live = ref.watch(liveSyncProvider.select((s) => s.connected));
    final top = MediaQuery.paddingOf(context).top;
    final ids = ['new_sale', 'scan_sell', 'payment_in', 'expense', 'price_check', 'item'];
    final actions = QuickAction.available(store).where((a) => ids.contains(a.id)).take(4).toList();

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: HeroCard(
        radius: 0,
        padding: EdgeInsets.fromLTRB(Insets.lg, top + Insets.sm, Insets.lg, Insets.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            const SizedBox(height: Insets.xl),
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
            const SizedBox(height: Insets.md),
            Text(label, style: context.text.labelLarge?.copyWith(color: Colors.white.withValues(alpha: 0.75), fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            if (amount == null)
              const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: _HeroNumberSkeleton())
            else
              CountUpMoney(amount!, style: context.text.displaySmall?.copyWith(color: Colors.white)),
            if (badge != null || caption != null) ...[
              const SizedBox(height: Insets.sm),
              Row(
                children: [
                  ?badge,
                  if (badge != null && caption != null) const SizedBox(width: Insets.sm),
                  if (caption != null)
                    Flexible(
                      child: Text(
                        caption!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelMedium?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
                      ),
                    ),
                ],
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: Insets.xl),
              Row(
                children: [
                  for (var i = 0; i < actions.length; i++)
                    Expanded(
                      child: FadeSlideIn(
                        index: i,
                        child: QuickActionTile(action: actions[i], onHero: true, onTap: () => context.push(actions[i].route)),
                      ),
                    ),
                  // Keep tiles the same width when fewer than four are allowed.
                  for (var i = actions.length; i < 4; i++) const Expanded(child: SizedBox()),
                ],
              ),
            ],
          ],
        ),
      ),
    );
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

class _HeroNumberSkeleton extends StatelessWidget {
  const _HeroNumberSkeleton();

  @override
  Widget build(BuildContext context) => Shimmer(
        child: Container(
          width: 190,
          height: 34,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)),
        ),
      );
}

/// A newer app version exists (but isn't required yet): offer it once per version.
class _UpdatePrompt extends ConsumerWidget {
  const _UpdatePrompt();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.watch(appGateProvider);
    if (!ref.read(appGateProvider.notifier).showUpdatePrompt) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Insets.lg),
      child: AppCard(
        color: context.colors.primaryContainer.withValues(alpha: context.isDark ? 0.5 : 0.7),
        border: false,
        child: Row(
          children: [
            IconTile(AppIcons.update, size: 44, color: context.colors.primary),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.updateAvailable, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text(context.l10n.updateAvailableBody(gate.latestVersion ?? ''), style: context.text.bodySmall),
                ],
              ),
            ),
            TextButton(onPressed: () => ref.read(appGateProvider.notifier).dismissUpdate(), child: Text(context.l10n.later)),
            if (ref.read(apkInstallerProvider).supported || gate.storeUrl != null)
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
                onPressed: () => ref.read(apkInstallerProvider).supported
                    ? showUpdateSheet(context, ref)
                    : launchUrl(Uri.parse(gate.storeUrl!), mode: LaunchMode.externalApplication),
                child: Text(context.l10n.update),
              ),
          ],
        ),
      ),
    );
  }
}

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
    final header = _headerKey.currentContext?.size?.height ?? 0;
    final statusBar = MediaQuery.paddingOf(context).top;
    // Covered once the header's bottom edge reaches the status bar.
    final covered = header > 0 && notification.metrics.pixels >= header - statusBar - 4;
    if (covered != _covered) setState(() => _covered = covered);
    return false;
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
    final growth = metrics?.obj('revenue').dbl('growth');
    final l10n = context.l10n;

    return _HomeScroll(
      onRefresh: () async {
        await ref.read(catalogProvider.notifier).sync();
        return ref.refresh(dashboardProvider.future);
      },
      header: _HomeHeader(
        store: store,
        label: context.l10n.todaysSales,
        amount: metrics?.money('todayRevenue'),
        badge: growth == null ? null : TrendBadge(percent: growth, onHero: true),
        // Today's sales are net of returns (server); say how much came back so
        // a refunded sale doesn't just vanish from the figure.
        caption: metrics == null
            ? null
            : [
                store.viewPurchasePrice
                    ? l10n.profitAmount(formatMoney(metrics.money('todayProfit')))
                    : l10n.vsLastMonth(formatPercent(growth ?? 0)),
                if (metrics.money('todayReturns') > 0) l10n.returnedAmount(formatMoney(metrics.money('todayReturns'))),
              ].join(' · '),
      ),
      body: SliverPadding(
        padding: EdgeInsets.fromLTRB(0, 0, 0, _bottomPad(context)),
        sliver: SliverList.list(
          children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: Insets.lg), child: _UpdatePrompt()),
            if (dashboard.hasError && data == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                child: ErrorView(error: dashboard.error!, onRetry: () => ref.invalidate(dashboardProvider), compact: true),
              ),
            const SizedBox(height: Insets.lg),
            if (metrics == null) const _KpiStripSkeleton() else _KpiStrip(metrics: metrics, showProfit: store.viewPurchasePrice),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: Insets.lg),
              child: _WarrantyServiceCard(),
            ),
            if (data != null) ..._sections(context, data),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context, Json data) {
    final l10n = context.l10n;
    final charts = data.obj('charts');
    final lowStock = data.objList('lowStock');
    final recent = data.objList('recentSales');
    Widget padded(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: Insets.lg), child: child);
    return [
      padded(SectionHeader(l10n.salesLast30Days)),
      padded(FadeSlideIn(child: _SalesBarChart(days: charts.objList('bar'), showProfit: store.viewPurchasePrice))),
      if (charts.objList('area').isNotEmpty) ...[
        padded(SectionHeader(l10n.salesPurchasesExpenses)),
        padded(FadeSlideIn(child: _TrendChart(months: charts.objList('area')))),
      ],
      if (charts.objList('pie').isNotEmpty) ...[
        padded(SectionHeader(l10n.revenueByPaymentStatus)),
        padded(FadeSlideIn(child: _PaymentPie(slices: charts.objList('pie')))),
      ],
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
      padded(SectionHeader(l10n.recentSales, actionLabel: l10n.seeAll, onAction: () => context.go('/sales'))),
      if (recent.isEmpty)
        padded(AppCard(child: Text(l10n.noSalesYet, style: context.text.bodyMedium)))
      else
        padded(AppCard(
          padding: const EdgeInsets.symmetric(vertical: Insets.xs),
          child: Column(children: [
            for (var i = 0; i < recent.length && i < 5; i++) ...[
              if (i > 0) Divider(indent: 72, endIndent: Insets.lg, color: context.palette.hairline),
              _RecentSaleRow(sale: recent[i], showProfit: store.viewPurchasePrice),
            ],
          ]),
        )),
    ];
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
    return ListTile(
      onTap: () => context.push('/sales/${sale.str('id')}'),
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
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(
            sale.money('amount'),
            style: fullyReturned
                ? context.text.titleSmall?.copyWith(decoration: TextDecoration.lineThrough, color: context.palette.muted)
                : context.text.titleSmall,
            weight: FontWeight.w800,
          ),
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

/// Claims the shop still owes a customer. Self-contained: it asks the warranty
/// summary itself, shows nothing when there is nothing to act on, and nothing
/// at all for a role that cannot read claims.
final _warrantyHomeProvider = FutureProvider.autoDispose<Json>((ref) {
  ref.watch(changesProvider.select((c) => (c['warranty'] ?? 0) + (c['items'] ?? 0)));
  return ref.read(apiClientProvider).getJson('/warranty/claims/summary');
});

class _WarrantyServiceCard extends ConsumerWidget {
  const _WarrantyServiceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

/// Horizontally swipeable KPI cards.
class _KpiStrip extends StatelessWidget {
  const _KpiStrip({required this.metrics, required this.showProfit});
  final Json metrics;
  final bool showProfit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final revenue = metrics.obj('revenue');
    final growth = revenue.dbl('growth');
    final tiles = <Widget>[
      KpiCard(
        label: l10n.kpiThisMonth,
        icon: AppIcons.trendUp,
        value: Text(formatMoneyCompact(revenue.money('current'))),
        caption: l10n.vsLastMonth(formatPercent(growth)),
        tone: growth >= 0 ? Tone.success : Tone.danger,
        onTap: () => context.go('/sales'),
      ),
      KpiCard(label: l10n.cashInHand, icon: AppIcons.wallet, value: Text(formatMoneyCompact(metrics.money('handCash')))),
      KpiCard(
        label: l10n.customersOwe,
        icon: AppIcons.due,
        tone: Tone.warning,
        value: Text(formatMoneyCompact(metrics.money('totalDue'))),
        onTap: () => context.go('/parties'),
      ),
      KpiCard(label: l10n.expensesMonth, icon: AppIcons.expense, tone: Tone.danger, value: Text(formatMoneyCompact(metrics.obj('expenses').money('current')))),
      KpiCard(label: l10n.purchasesMonth, icon: AppIcons.purchase, tone: Tone.info, value: Text(formatMoneyCompact(metrics.obj('purchases').money('current')))),
      if (showProfit) ...[
        KpiCard(label: l10n.profitMonth, icon: AppIcons.savings, tone: Tone.success, value: Text(formatMoneyCompact(revenue.money('profit')))),
        KpiCard(label: l10n.stockValue, icon: AppIcons.stockValue, tone: Tone.primary, value: Text(formatMoneyCompact(metrics.money('inventoryValue')))),
      ],
    ];
    if (context.isWide) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
        child: LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth > 900 ? 4 : 3;
          final width = (constraints.maxWidth - (columns - 1) * Insets.sm) / columns;
          return Wrap(spacing: Insets.sm, runSpacing: Insets.sm, children: [for (final tile in tiles) SizedBox(width: width, child: tile)]);
        }),
      );
    }
    // Side-scrolling tiles while they fit; a two-column grid once the user's
    // text size makes a 168-wide tile too cramped to read
    // (docs/UI_REDESIGN.md D1).
    if (context.textScale > 1.3) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - Insets.sm) / 2;
            return Wrap(
              spacing: Insets.sm,
              runSpacing: Insets.sm,
              children: [for (final tile in tiles) SizedBox(width: width, child: tile)],
            );
          },
        ),
      );
    }
    return SizedBox(
      height: context.scaled(150),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
        itemCount: tiles.length,
        separatorBuilder: (_, _) => const SizedBox(width: Insets.sm),
        itemBuilder: (_, i) => FadeSlideIn(index: i, child: SizedBox(width: 168, child: tiles[i])),
      ),
    );
  }
}

class _KpiStripSkeleton extends StatelessWidget {
  const _KpiStripSkeleton();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: context.scaled(150),
        child: Shimmer(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(width: Insets.sm),
            itemBuilder: (_, _) => Container(
              width: 168,
              padding: const EdgeInsets.all(Insets.lg),
              decoration: BoxDecoration(color: context.palette.card, borderRadius: Radii.card),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [SkeletonBox(width: 34, height: 34, radius: 11), Spacer(), SkeletonBox(width: 80, height: 11), SizedBox(height: 8), SkeletonBox(width: 110, height: 18)],
              ),
            ),
          ),
        ),
      );
}

/// Whole-screen placeholder while the store context loads.
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White status-bar icons over the gradient.
      value: heroOverlay,
      // Scroll view, not a plain column: at 200% text the placeholder is
      // taller than a short phone and would otherwise overflow.
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          children: [
            Container(
              height: context.scaled(300) + MediaQuery.paddingOf(context).top,
              decoration: BoxDecoration(gradient: context.palette.hero, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32))),
            ),
            const SizedBox(height: Insets.lg),
            const _KpiStripSkeleton(),
          ],
        ),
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
        store: store,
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
            const _UpdatePrompt(),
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
