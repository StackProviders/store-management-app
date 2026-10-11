import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/app_gate.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';

const _dashboardResources = ['sales', 'purchases', 'expenses', 'payments', 'items', 'returns'];

final dashboardProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => _dashboardResources.fold<int>(0, (s, r) => s + (c[r] ?? 0))));
  return ref.read(apiClientProvider).getJson('/dashboard');
});

final _sellerTodayProvider = FutureProvider.autoDispose<(Json, List<Sale>)>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['sales'] ?? 0));
  final api = ref.read(apiClientProvider);
  final today = DateRangeValue.today().toQuery();
  final results = await Future.wait([
    api.getJson('/sales/summary', query: today),
    api.getPage('/sales', Sale.fromJson, query: {'limit': 5}),
  ]);
  return (results[0] as Json, (results[1] as PageResult<Sale>).items);
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeAsync = ref.watch(storeContextProvider);
    final user = ref.watch(sessionProvider).user;
    return Scaffold(
      appBar: AppBar(
        title: const StoreSwitcherTitle(),
        actions: [
          IconButton(tooltip: context.l10n.search, icon: const Icon(Icons.search_rounded), onPressed: () => context.push('/search')),
          const NotificationBell(),
          IconButton(
            tooltip: context.l10n.account,
            onPressed: () => context.push('/account'),
            icon: AppAvatar(imageUrl: user?.image, label: user?.name ?? '?', size: 30),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: AsyncValueView<StoreContext>(
        value: storeAsync,
        onRetry: () => ref.invalidate(storeContextProvider),
        data: (store) => store.can('report', 'read') ? _Dashboard(store: store) : _SellerHome(store: store),
      ),
    );
  }
}

/// A newer app version exists (but isn't required yet): offer it once per version.
class _UpdatePrompt extends ConsumerWidget {
  const _UpdatePrompt();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.watch(appGateProvider);
    if (!ref.read(appGateProvider.notifier).showUpdatePrompt) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Card(
        color: context.colors.primary.withValues(alpha: 0.08),
        child: ListTile(
          leading: Icon(Icons.system_update_rounded, color: context.colors.primary),
          title: Text(context.l10n.updateAvailable),
          subtitle: Text(context.l10n.updateAvailableBody(gate.latestVersion ?? '')),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(onPressed: () => ref.read(appGateProvider.notifier).dismissUpdate(), child: Text(context.l10n.later)),
            if (gate.storeUrl != null)
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
                onPressed: () => launchUrl(Uri.parse(gate.storeUrl!), mode: LaunchMode.externalApplication),
                child: Text(context.l10n.update),
              ),
          ]),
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

class _QuickGrid extends StatelessWidget {
  const _QuickGrid({required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context) {
    final ids = ['new_sale', 'scan_sell', 'price_check', 'payment_in', 'expense', 'item'];
    final actions = QuickAction.available(store).where((a) => ids.contains(a.id)).toList();
    if (actions.isEmpty) return const SizedBox.shrink();
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: context.isWide ? 6 : 3,
      mainAxisSpacing: Insets.sm,
      crossAxisSpacing: Insets.sm,
      childAspectRatio: 1.15,
      children: [for (final a in actions) QuickActionTile(action: a, onTap: () => context.push(a.route))],
    );
  }
}

// ── Owner / manager dashboard ─────────────────────────────────────────────

class _Dashboard extends ConsumerWidget {
  const _Dashboard({required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    final user = ref.watch(sessionProvider).user;
    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(catalogProvider.notifier).sync();
        return ref.refresh(dashboardProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
        children: [
          Text(_greeting(context.l10n, user?.name), style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: Insets.md),
          const _UpdatePrompt(),
          dashboard.when(
            skipLoadingOnRefresh: true,
            loading: () => const _KpiSkeleton(),
            error: (error, _) => ErrorView(error: error, onRetry: () => ref.invalidate(dashboardProvider), compact: true),
            data: (data) => _Kpis(metrics: data.obj('metrics'), showProfit: store.viewPurchasePrice),
          ),
          const SizedBox(height: Insets.lg),
          _QuickGrid(store: store),
          ...dashboard.maybeWhen(
            orElse: () => const <Widget>[],
            data: (data) {
              final charts = data.obj('charts');
              final lowStock = data.objList('lowStock');
              final recent = data.objList('recentSales');
              return [
                SectionLabel(context.l10n.salesLast30Days, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                _SalesBarChart(days: charts.objList('bar'), showProfit: store.viewPurchasePrice),
                if (charts.objList('area').isNotEmpty) ...[
                  SectionLabel(context.l10n.salesPurchasesExpenses, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                  _TrendChart(months: charts.objList('area')),
                ],
                if (charts.objList('pie').isNotEmpty) ...[
                  SectionLabel(context.l10n.revenueByPaymentStatus, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                  _PaymentPie(slices: charts.objList('pie')),
                ],
                SectionLabel(
                  context.l10n.lowStock,
                  padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
                  trailing: TextButton(onPressed: () => context.go('/items'), child: Text(context.l10n.allItems)),
                ),
                if (lowStock.isEmpty)
                  Card(child: ListTile(leading: const Icon(Icons.check_circle_outline_rounded), title: Text(context.l10n.stockLooksGood)))
                else
                  Card(
                    child: Column(children: [
                      for (final item in lowStock.take(6))
                        ListTile(
                          dense: true,
                          title: Text(item.str('name'), maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: item.strOrNull('itemCode') == null ? null : Text(item.str('itemCode')),
                          trailing: StatusChip(
                            item.integer('currentStock') <= 0 ? 'out' : 'low',
                            label: context.l10n.leftInStock(item.integer('currentStock')),
                          ),
                          onTap: () => context.push('/items/${item.str('id')}'),
                        ),
                    ]),
                  ),
                SectionLabel(
                  context.l10n.recentSales,
                  padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
                  trailing: TextButton(onPressed: () => context.go('/sales'), child: Text(context.l10n.allSales)),
                ),
                if (recent.isEmpty)
                  Card(child: ListTile(title: Text(context.l10n.noSalesYet)))
                else
                  Card(
                    child: Column(children: [
                      for (final sale in recent.take(5))
                        ListTile(
                          leading: AppAvatar(label: sale.str('name'), size: 38),
                          title: Text(sale.str('name'), maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(timeAgo(sale.date('date'))),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              MoneyText(sale.integer('amount'), style: context.text.bodyLarge),
                              if (sale.integer('dueAmount') > 0)
                                Text(context.l10n.dueAmount(formatMoney(sale.integer('dueAmount'))), style: context.text.labelSmall?.copyWith(color: context.status.danger)),
                            ],
                          ),
                          onTap: () => context.push('/sales/${sale.str('id')}'),
                        ),
                    ]),
                  ),
              ];
            },
          ),
        ],
      ),
    );
  }
}

class _KpiSkeleton extends StatelessWidget {
  const _KpiSkeleton();
  @override
  Widget build(BuildContext context) => const Row(children: [
        Expanded(child: Card(child: Padding(padding: EdgeInsets.all(Insets.lg), child: SkeletonBox(height: 48)))),
        SizedBox(width: Insets.sm),
        Expanded(child: Card(child: Padding(padding: EdgeInsets.all(Insets.lg), child: SkeletonBox(height: 48)))),
      ]);
}

class _Kpis extends StatelessWidget {
  const _Kpis({required this.metrics, required this.showProfit});
  final Json metrics;
  final bool showProfit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final revenue = metrics.obj('revenue');
    final expenses = metrics.obj('expenses');
    final purchases = metrics.obj('purchases');
    final growth = revenue.dbl('growth');
    final tiles = <Widget>[
      KpiCard(
        label: l10n.kpiToday,
        icon: Icons.today_rounded,
        value: Text(formatMoney(metrics.integer('todayRevenue'))),
        caption: showProfit ? l10n.profitAmount(formatMoney(metrics.integer('todayProfit'))) : null,
        onTap: () => context.go('/sales'),
      ),
      KpiCard(
        label: l10n.kpiThisMonth,
        icon: Icons.trending_up_rounded,
        value: Text(formatMoneyCompact(revenue.integer('current'))),
        caption: l10n.vsLastMonth(formatPercent(growth)),
        tone: growth >= 0 ? Tone.success : Tone.danger,
      ),
      KpiCard(label: l10n.cashInHand, icon: Icons.account_balance_wallet_outlined, value: Text(formatMoneyCompact(metrics.integer('handCash')))),
      KpiCard(
        label: l10n.customersOwe,
        icon: Icons.pending_actions_outlined,
        tone: Tone.warning,
        value: Text(formatMoneyCompact(metrics.integer('totalDue'))),
        onTap: () => context.go('/parties'),
      ),
      KpiCard(label: l10n.expensesMonth, icon: Icons.receipt_outlined, tone: Tone.danger, value: Text(formatMoneyCompact(expenses.integer('current')))),
      KpiCard(label: l10n.purchasesMonth, icon: Icons.local_shipping_outlined, tone: Tone.info, value: Text(formatMoneyCompact(purchases.integer('current')))),
      if (showProfit) ...[
        KpiCard(label: l10n.profitMonth, icon: Icons.savings_outlined, tone: Tone.success, value: Text(formatMoneyCompact(revenue.integer('profit')))),
        KpiCard(label: l10n.stockValue, icon: Icons.inventory_outlined, value: Text(formatMoneyCompact(metrics.integer('inventoryValue')))),
      ],
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth > 900 ? 4 : 2;
      final width = (constraints.maxWidth - (columns - 1) * Insets.sm) / columns;
      return Wrap(
        spacing: Insets.sm,
        runSpacing: Insets.sm,
        children: [for (final tile in tiles) SizedBox(width: width, child: tile)],
      );
    });
  }
}

class _SalesBarChart extends StatelessWidget {
  const _SalesBarChart({required this.days, required this.showProfit});
  final List<Json> days;
  final bool showProfit;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return Card(child: ListTile(title: Text(context.l10n.noSalesLast30Days)));
    final maxY = days.fold<double>(0, (m, d) => d.dbl('sales') > m ? d.dbl('sales') : m);
    final primary = context.colors.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.lg, Insets.lg, Insets.sm),
        child: SizedBox(
          height: 180,
          child: BarChart(BarChartData(
            maxY: maxY <= 0 ? 1 : maxY * 1.15,
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: maxY <= 0 ? 1 : maxY / 3,
              getDrawingHorizontalLine: (_) => FlLine(color: context.colors.outlineVariant.withValues(alpha: 0.4), strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 44,
                  interval: maxY <= 0 ? 1 : maxY / 3,
                  getTitlesWidget: (value, meta) => Text(formatMoneyCompact(value).replaceAll('৳', ''), style: context.text.labelSmall),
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
                    return Padding(padding: const EdgeInsets.only(top: 4), child: Text(formatDateShort(date), style: context.text.labelSmall));
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, _, rod, _) {
                  final day = days[group.x];
                  final date = DateTime.tryParse(day.str('date'));
                  final profit = showProfit ? '\n${context.l10n.profitAmount(formatMoney(day.integer('profit')))}' : '';
                  return BarTooltipItem('${formatDateShort(date)}\n${formatMoney(rod.toY)}$profit', const TextStyle(color: Colors.white, fontSize: 12));
                },
              ),
            ),
            barGroups: [
              for (var i = 0; i < days.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(toY: days[i].dbl('sales'), color: primary, width: 6, borderRadius: BorderRadius.circular(2)),
                ]),
            ],
          )),
        ),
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
      (context.l10n.legendExpenses, 'other', palette[0]),
    ];
    final maxY = months.fold<double>(0, (m, d) {
      for (final s in series) {
        if (d.dbl(s.$2) > m) m = d.dbl(s.$2);
      }
      return m;
    });
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.lg, Insets.lg, Insets.sm),
        child: Column(
          children: [
            SizedBox(
              height: 180,
              child: LineChart(LineChartData(
                minY: 0,
                maxY: maxY <= 0 ? 1 : maxY * 1.15,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      interval: maxY <= 0 ? 1 : maxY / 3,
                      getTitlesWidget: (value, meta) => Text(formatMoneyCompact(value).replaceAll('৳', ''), style: context.text.labelSmall),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i < 0 || i >= months.length) return const SizedBox.shrink();
                        return Text(months[i].str('month'), style: context.text.labelSmall);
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
                      barWidth: 2.5,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(show: true, color: s.$3.withValues(alpha: 0.08)),
                    ),
                ],
              )),
            ),
            const SizedBox(height: Insets.sm),
            Wrap(spacing: Insets.lg, children: [for (final s in series) _Legend(color: s.$3, label: s.$1)]),
          ],
        ),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Insets.lg),
        child: Row(
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: PieChart(PieChartData(
                centerSpaceRadius: 32,
                sectionsSpace: 2,
                sections: [
                  for (final slice in slices)
                    PieChartSectionData(
                      value: slice.dbl('revenue'),
                      color: toneColor(context, toneFor(slice.str('status'))),
                      radius: 24,
                      showTitle: false,
                    ),
                ],
              )),
            ),
            const SizedBox(width: Insets.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final slice in slices)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          _Legend(color: toneColor(context, toneFor(slice.str('status'))), label: statusLabel(slice.str('status'))),
                          const Spacer(),
                          Text(total <= 0 ? '—' : '${(slice.dbl('revenue') / total * 100).toStringAsFixed(0)}%'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: context.text.bodySmall),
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
    final user = ref.watch(sessionProvider).user;
    final lowStock = catalog.items.where((i) => i.isLowStock || i.isOutOfStock).take(6).toList();
    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(catalogProvider.notifier).sync();
        return ref.refresh(_sellerTodayProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
        children: [
          Text(_greeting(context.l10n, user?.name), style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: Insets.md),
          const _UpdatePrompt(),
          today.when(
            skipLoadingOnRefresh: true,
            loading: () => const _KpiSkeleton(),
            error: (error, _) => ErrorView(error: error, compact: true, onRetry: () => ref.invalidate(_sellerTodayProvider)),
            data: (data) => Row(children: [
              Expanded(
                child: KpiCard(
                  label: context.l10n.mySalesToday,
                  icon: Icons.today_rounded,
                  value: Text(formatMoney(data.$1.integer('totalSalesAmount'))),
                  caption: context.l10n.invoicesReceived(data.$1.integer('totalCount'), formatMoney(data.$1.integer('receivedAmount'))),
                ),
              ),
            ]),
          ),
          const SizedBox(height: Insets.lg),
          _QuickGrid(store: store),
          SectionLabel(
            context.l10n.myRecentSales,
            padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
            trailing: TextButton(onPressed: () => context.go('/sales'), child: Text(context.l10n.all)),
          ),
          ...today.maybeWhen(
            orElse: () => const <Widget>[],
            data: (data) => data.$2.isEmpty
                ? [Card(child: ListTile(title: Text(context.l10n.noSalesToday)))]
                : [
                    Card(
                      child: Column(children: [
                        for (final sale in data.$2)
                          ListTile(
                            title: Text(sale.partyName),
                            subtitle: Text('${sale.invoiceNumber} · ${timeAgo(sale.date)}'),
                            trailing: MoneyText(sale.total, style: context.text.bodyLarge),
                            onTap: () => context.push('/sales/${sale.id}'),
                          ),
                      ]),
                    ),
                  ],
          ),
          if (lowStock.isNotEmpty) ...[
            SectionLabel(context.l10n.lowStock, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
            Card(
              child: Column(children: [
                for (final item in lowStock)
                  ListTile(
                    dense: true,
                    title: Text(item.name),
                    trailing: StatusChip(item.isOutOfStock ? 'out' : 'low', label: context.l10n.leftInStock(item.currentStock)),
                    onTap: () => context.push('/items/${item.id}'),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
