import 'dart:convert';
import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../branches/across_shops.dart' show ReportShopChip;
import '../finance/expense_categories.dart' show expenseLabel;
import 'profit_statement.dart';
import 'report_breakdown_screen.dart';
import 'report_data.dart';

final _filterOptionsProvider = FutureProvider.autoDispose<Json>((ref) => ref.read(apiClientProvider).getJson('/reports/filter-options'));

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key, this.initialRange});

  /// The days to open on, when a daily or monthly summary sent you here.
  ///
  /// Without it the screen opens on this month, which for a notification about
  /// yesterday or about last month shows different figures from the message
  /// that was tapped.
  final DateRangeValue? initialRange;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late DateRangeValue _range = widget.initialRange ?? DateRangeValue.thisMonth();
  late String _groupBy = _groupingFor(_range);
  String? _partyId;
  String? _categoryId;
  String? _paymentMethod;
  String? _paymentStatus;

  /// How far apart to space the trend's points, for a range of this length.
  ///
  /// Applied when the screen opens as well as when the chip changes, so a
  /// summary that deep-links into a long range does not arrive showing a
  /// point per day.
  static String _groupingFor(DateRangeValue range) {
    final days = range.from == null || range.to == null ? 31 : range.to!.difference(range.from!).inDays;
    return days > 120 ? 'month' : (days > 31 ? 'week' : 'day');
  }

  String get _query => Uri(queryParameters: {
        ..._range.toQuery(),
        'groupBy': _groupBy,
        'partyId': ?_partyId,
        'categoryId': ?_categoryId,
        'paymentMethod': ?_paymentMethod,
        'paymentStatus': ?_paymentStatus,
        // Another branch, or every shop (plan step 5ঘ, ট৩).
        'shop': ?_shop,
      }).query;

  String? _shop;

  Future<void> _export(Json report) async {
    final summary = report.obj('summary');
    final range = report.obj('range');
    // Hidden on this device (plan step 4ঙ): the file leaves profit out too.
    final canProfit = report.boolean('canViewProfit') && !ref.read(costHiddenProvider);
    String esc(Object value) {
      // Numbers as a spreadsheet reads them: 1250, 42.5, 1.125 (never 1250.0).
      final text = value is num ? jsonNumber(value, places: 3).toString() : value.toString();
      return RegExp(r'[",\n]').hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;
    }

    final statement = ProfitStatement.of(report);
    final lines = <String>[
      'Sales Report,${range.str('from')} to ${range.str('to')}',
      '',
      if (statement != null) ...[
        'Account',
        'Sales,${esc(statement.sales)}',
        'Returns,${esc(statement.returns)}',
        if (canProfit) ...[
          'Tax,${esc(statement.tax)}',
          'Sales with no cost price,${esc(statement.uncosted ?? 0)}',
          'Cost of Goods,${esc(statement.goodsCost ?? 0)}',
          'Profit from Sales,${esc(statement.grossProfit ?? 0)}',
        ],
        'Shop Expenses,${esc(statement.expenses)}',
        if (canProfit) 'Net Profit,${esc(statement.netProfit ?? 0)}',
        if (statement.personal != null) 'Personal Spending,${esc(statement.personal!)}',
        'Loans Repaid,${esc(statement.loanRepaid)}',
        if (canProfit && statement.left != null) 'Left After All,${esc(statement.left!)}',
        '',
        ['Expense', 'Kind', 'Amount'].map(esc).join(','),
        for (final row in report.obj('statement').objList('categories'))
          [expenseLabel(row.str('category')), row.str('kind'), row.money('amount')].map(esc).join(','),
        '',
      ],
      'Summary',
      'Revenue,${esc(summary.money('revenue'))}',
      if (canProfit) ...['Cost of Goods,${esc(summary.money('cost'))}', 'Gross Profit,${esc(summary.money('profit'))}', 'Profit Margin %,${summary.dbl('margin').toStringAsFixed(2)}'],
      'Orders,${summary.integer('orders')}',
      'Items Sold,${esc(summary.qty('itemsSold'))}',
      'Avg Order Value,${summary.dbl('avgOrderValue').toStringAsFixed(2)}',
      'Discounts,${esc(summary.money('discount'))}',
      'Tax,${esc(summary.money('tax'))}',
      'Amount Due,${esc(summary.money('due'))}',
      'Returns,${esc(summary.money('returnsAmount'))}',
      if (summary.money('services') > 0) 'Services,${esc(summary.money('services'))}',
      '',
      ['Product', 'Quantity', 'Orders', 'Revenue', if (canProfit) ...['Cost', 'Profit', 'Margin %'], 'Due (apportioned)'].map(esc).join(','),
      for (final p in report.objList('products'))
        [
          p.str('name'),
          p.qty('quantity'),
          p.integer('orders'),
          p.money('revenue'),
          if (canProfit) ...[p.money('cost'), p.money('profit'), p.dbl('margin').toStringAsFixed(2)],
          p.money('due'),
        ].map(esc).join(','),
      // The other two breakdowns follow, so one file answers the same three
      // questions the detailed report does rather than only the first.
      if (report.objList('categories').isNotEmpty) ...[
        '',
        ['Category', 'Revenue', if (canProfit) 'Profit', 'Share %'].map(esc).join(','),
        for (final c in report.objList('categories'))
          [
            c.str('label'),
            c.money('revenue'),
            if (canProfit) c.money('profit'),
            c.dbl('share').toStringAsFixed(2),
          ].map(esc).join(','),
      ],
      if (report.objList('customers').isNotEmpty) ...[
        '',
        ['Customer', 'Orders', 'Revenue', if (canProfit) 'Profit', 'Due'].map(esc).join(','),
        for (final c in report.objList('customers'))
          [
            c.str('name'),
            c.integer('orders'),
            c.money('revenue'),
            if (canProfit) c.money('profit'),
            c.money('due'),
          ].map(esc).join(','),
      ],
    ];
    final name = 'sales-report_${range.str('from')}_${range.str('to')}.csv';
    try {
      if (kIsWeb) {
        // No temp folder in the browser: hand over the bytes, which the share
        // sheet takes or, where the browser can't share files, downloads.
        final bytes = utf8.encode('﻿${lines.join('\n')}');
        await SharePlus.instance.share(ShareParams(files: [XFile.fromData(bytes, name: name, mimeType: 'text/csv')], subject: 'Sales report'));
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      await file.writeAsString('﻿${lines.join('\n')}');
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/csv')], subject: 'Sales report'));
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(reportProvider(_query));
    final options = ref.watch(_filterOptionsProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.reports),
        actions: [
          if (report.hasValue)
            IconButton(tooltip: context.l10n.exportCsv, icon: const Icon(AppIcons.export), onPressed: () => _export(report.value!)),
        ],
      ),
      body: Column(children: [
        FilterBar(children: [
          ReportShopChip(value: _shop, onChanged: (v) => setState(() => _shop = v)),
          DateRangeChip(
            value: _range,
            onChanged: (v) => setState(() {
              _range = v.isAll ? DateRangeValue.thisYear() : v;
              _groupBy = _groupingFor(_range);
            }),
          ),
          OptionFilterChip<String>(
            label: context.l10n.group,
            value: _groupBy,
            options: const ['day', 'week', 'month'],
            optionLabel: (v) => switch (v) { 'week' => context.l10n.byWeek, 'month' => context.l10n.byMonth, _ => context.l10n.byDay },
            onChanged: (v) => setState(() => _groupBy = v ?? 'day'),
          ),
          if (options != null) ...[
            OptionFilterChip<String>(
              label: context.l10n.customer,
              value: _partyId,
              options: options.objList('customers').map((c) => c.str('id')).toList(),
              optionLabel: (id) => options.objList('customers').firstWhere((c) => c.str('id') == id, orElse: () => {}).str('name', context.l10n.customer),
              onChanged: (v) => setState(() => _partyId = v),
            ),
            OptionFilterChip<String>(
              label: context.l10n.category,
              value: _categoryId,
              options: options.objList('categories').map((c) => c.str('id')).toList(),
              optionLabel: (id) => options.objList('categories').firstWhere((c) => c.str('id') == id, orElse: () => {}).str('name', context.l10n.category),
              onChanged: (v) => setState(() => _categoryId = v),
            ),
          ],
          OptionFilterChip<String>(label: context.l10n.method, value: _paymentMethod, options: paymentMethods, optionLabel: paymentMethodLabel, onChanged: (v) => setState(() => _paymentMethod = v)),
          OptionFilterChip<String>(label: context.l10n.payment, value: _paymentStatus, options: const ['paid', 'partial', 'unpaid'], optionLabel: statusLabel, onChanged: (v) => setState(() => _paymentStatus = v)),
        ]),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(reportProvider(_query).future),
            child: AsyncValueView<Json>(
              value: report,
              onRetry: () => ref.invalidate(reportProvider(_query)),
              data: (r) => _ReportBody(report: r, query: _query, range: _range),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Opens every row behind a section, on the tab it was pressed from.
///
/// The query travels in the link rather than the loaded report, so the screen
/// that opens asks [reportProvider] for the very same key and gets the figures
/// already in memory — and still works if the link is followed cold.
void _openBreakdown(BuildContext context, String query, BreakdownTab tab) {
  context.push(Uri(
    path: '/reports/breakdown',
    queryParameters: {...Uri.splitQueryString(query), 'tab': tab.name},
  ).toString());
}

class _SeeAll extends StatelessWidget {
  const _SeeAll({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.xs, vertical: 2),
          child: Text(
            '${context.l10n.seeAll} ›',
            style: context.text.labelMedium?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w700),
          ),
        ),
      );
}

class _ReportBody extends ConsumerStatefulWidget {
  const _ReportBody({required this.report, required this.query, required this.range});
  final Json report;
  final String query;
  final DateRangeValue range;

  @override
  ConsumerState<_ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends ConsumerState<_ReportBody> {
  /// The figures past the four an owner asks for every day.
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final query = widget.query;
    final summary = report.obj('summary');
    final deltas = report.obj('deltas');
    // The owner hid cost on this device (plan step 4ঙ): no profit anywhere,
    // and a line saying why, so its absence doesn't read as a lost figure.
    final costHidden = report.boolean('canViewProfit') && ref.watch(costHiddenProvider);
    final canProfit = report.boolean('canViewProfit') && !costHidden;
    final trend = report.objList('trend');
    // A date under every so many days, about five in all.
    final dateStep = (trend.length / 5).ceil().clamp(1, 1000);
    final services = report.objList('products').where((p) => p.boolean('isService')).toList();
    final goods = report.objList('products').where((p) => !p.boolean('isService')).toList();
    final l10n = context.l10n;
    // Sales and profit are its first and last lines, so no cards repeat them;
    // a report cut to a customer or a category has none, and keeps its cards.
    final statement = ProfitStatement.of(report);
    final store = ref.watch(storeProvider);
    final here = !Uri.splitQueryString(query).containsKey('shop');
    String delta(String key) => l10n.vsPrevious(formatPercent(deltas.dbl(key)));
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
      children: [
        if (costHidden)
          Padding(
            padding: const EdgeInsets.only(bottom: Insets.sm),
            child: Row(
              children: [
                Icon(AppIcons.hidden, size: 16, color: context.palette.muted),
                const SizedBox(width: Insets.xs),
                Expanded(child: Text(l10n.costHiddenNote, style: context.text.bodySmall?.copyWith(color: context.palette.muted))),
              ],
            ),
          ),
        if (statement != null) ...[
          ProfitStatementCard(
            statement: statement,
            orders: summary.integer('orders'),
            range: widget.range,
            onExpenses: here && (store?.can('expenses', 'read') ?? false)
                ? () => context.push(Uri(path: '/expenses', queryParameters: widget.range.toQuery()).toString())
                : null,
          ),
          const SizedBox(height: Insets.sm),
        ],
        LayoutBuilder(builder: (context, c) {
          // Four to a row on a computer screen (the owner's pick, 2026-12-15).
          final perRow = c.maxWidth >= Layout.split ? 4 : 2;
          // Four figures, in the words a shop uses (NEXT_TASKS ২১).
          final cards = [
            if (statement == null) KpiCard(
              label: l10n.revenue,
              value: Text(formatMoneyCompact(summary.money('revenue'))),
              caption: l10n.orderCount(summary.integer('orders')),
            ),
            if (statement == null && canProfit)
              KpiCard(
                label: l10n.profit,
                tone: Tone.success,
                value: Text(formatMoneyCompact(summary.money('profit'))),
                caption: l10n.profitPer100(formatNumber(summary.dbl('margin'), digits: 1)),
              ),
            KpiCard(
              label: l10n.due,
              tone: Tone.warning,
              value: Text(formatMoneyCompact(summary.money('due'))),
              caption: l10n.stillToCollect,
            ),
            KpiCard(
              label: l10n.returnsLabel,
              tone: Tone.danger,
              value: Text(formatMoneyCompact(summary.money('returnsAmount'))),
              caption: l10n.returnsCount(summary.integer('returnsCount')),
            ),
          ];
          // A row's cards are one height, though only some have a caption.
          return Column(children: [
            for (var i = 0; i < cards.length; i += perRow) ...[
              if (i > 0) const SizedBox(height: Insets.sm),
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var j = i; j < i + perRow; j++) ...[
                    if (j > i) const SizedBox(width: Insets.sm),
                    Expanded(child: j < cards.length ? cards[j] : const SizedBox.shrink()),
                  ],
                ]),
              ),
            ],
          ]);
        }),
        const SizedBox(height: Insets.sm),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.xs),
          child: Column(children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.moreFigures, style: context.text.titleSmall),
              subtitle: _more ? null : Text([l10n.avgOrder, l10n.itemsSold, l10n.netRevenue].join(', ')),
              trailing: Icon(_more ? AppIcons.expandLess : AppIcons.expandMore),
              onTap: () => setState(() => _more = !_more),
            ),
            if (_more) ...[
              KeyValueRow(l10n.netRevenue, formatMoney(summary.money('netRevenue'))),
              KeyValueRow(l10n.avgOrder, formatMoney(summary.dbl('avgOrderValue'))),
              KeyValueRow(l10n.itemsSold, formatQuantity(summary.qty('itemsSold'))),
              // Against the period just before this one.
              for (final (label, key) in [(l10n.revenue, 'revenue'), (l10n.orders, 'orders')])
                if (deltas.containsKey(key)) KeyValueRow(label, delta(key)),
              const SizedBox(height: Insets.sm),
            ],
          ]),
        ),
        if (trend.isNotEmpty) ...[
          SectionLabel(l10n.trend, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.lg, Insets.lg, Insets.sm),
              child: SizedBox(
                height: 200,
                child: LineChart(LineChartData(
                  minY: 0,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 44,
                        getTitlesWidget: (v, _) => Text(formatMoneyCompact(v).replaceAll('৳', ''), style: context.text.labelSmall),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: dateStep.toDouble(),
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i < 0 || i >= trend.length) return const SizedBox.shrink();
                          // The chart always asks for its last day too, which printed
                          // over the date before it when the two were close.
                          if (i % dateStep != 0) return const SizedBox.shrink();
                          // Kept inside the chart: the last day's date ran off its edge.
                          return SideTitleWidget(
                            meta: meta,
                            space: 4,
                            fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                            child: Text(_periodLabel(trend[i]), style: context.text.labelSmall),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [for (var i = 0; i < trend.length; i++) FlSpot(i.toDouble(), trend[i].dbl('revenue'))],
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: context.colors.primary,
                      barWidth: 2.5,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(show: true, color: context.colors.primary.withValues(alpha: 0.08)),
                    ),
                    if (canProfit)
                      LineChartBarData(
                        spots: [for (var i = 0; i < trend.length; i++) FlSpot(i.toDouble(), trend[i].dbl('profit'))],
                        isCurved: true,
                        preventCurveOverShooting: true,
                        color: context.status.success,
                        barWidth: 2,
                        dotData: const FlDotData(show: false),
                      ),
                  ],
                )),
              ),
            ),
          ),
        ],
        _Breakdown(
          title: l10n.byCategory,
          slices: report.objList('categories'),
          trailing: report.objList('categories').isEmpty
              ? null
              : _SeeAll(onTap: () => _openBreakdown(context, query, BreakdownTab.categories)),
        ),
        _Breakdown(title: l10n.byPaymentMethod, slices: report.objList('paymentMethods'), label: paymentMethodLabel),
        // What repairs, labour and the like brought in, apart from the goods.
        if (services.isNotEmpty) ...[
          SectionLabel(l10n.services, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
          Card(
            child: Column(children: [
              ListTile(
                leading: IconTile(AppIcons.wrench, color: context.colors.primary, size: 36),
                title: Text(l10n.servicesTotal, style: context.text.titleSmall),
                trailing: MoneyText(summary.money('services'), style: context.text.titleMedium, weight: FontWeight.w800),
              ),
              for (final p in services.take(15))
                ListTile(
                  dense: true,
                  title: Text(p.str('name'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(l10n.serviceTimes(formatQuantity(p.qty('quantity')))),
                  trailing: MoneyText(p.money('revenue'), style: context.text.bodyMedium),
                ),
            ]),
          ),
        ],
        if (goods.isNotEmpty) ...[
          SectionLabel(
            l10n.topProducts,
            padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
            trailing: _SeeAll(onTap: () => _openBreakdown(context, query, BreakdownTab.items)),
          ),
          Card(
            child: Column(children: [
              for (final p in goods.take(15))
                ListTile(
                  dense: true,
                  title: Text(p.str('name'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text([l10n.productStats(p.qty('quantity'), p.integer('orders')), if (canProfit) l10n.marginPercent(formatNumber(p.dbl('margin')))].join(' · ')),
                  trailing: MoneyText(p.money('revenue'), style: context.text.bodyMedium),
                ),
            ]),
          ),
        ],
        if (report.objList('customers').isNotEmpty) ...[
          SectionLabel(
            l10n.topCustomers,
            padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
            trailing: _SeeAll(onTap: () => _openBreakdown(context, query, BreakdownTab.customers)),
          ),
          Card(
            child: Column(children: [
              for (final c in report.objList('customers').take(10))
                ListTile(
                  dense: true,
                  leading: AppAvatar(label: c.str('name'), size: 32),
                  title: Text(c.str('name')),
                  subtitle: Text(l10n.ordersCount(c.integer('orders'))),
                  trailing: MoneyText(c.money('revenue'), style: context.text.bodyMedium),
                ),
            ]),
          ),
        ],
      ],
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.title, required this.slices, this.label, this.trailing});
  final String title;
  final List<Json> slices;
  final String Function(String)? label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return const SizedBox.shrink();
    final palette = context.status.chart;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionLabel(title, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm), trailing: trailing),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(children: [
            for (final (i, slice) in slices.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(label == null ? slice.str('label') : label!(slice.str('label')))),
                    Text(formatMoney(slice.money('revenue')), style: moneyStyle(context.text.bodyMedium)),
                    const SizedBox(width: Insets.sm),
                    SizedBox(width: 44, child: Text('${formatNumber(slice.dbl('share'))}%', textAlign: TextAlign.right, style: context.text.bodySmall)),
                  ]),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: (slice.dbl('share') / 100).clamp(0, 1),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    color: palette[i % palette.length],
                  ),
                ]),
              ),
          ]),
        ),
      ),
    ]);
  }
}

/// A chart period in the app's language: the server's `label` is English
/// ("Dec 1"), its `key` the day (`2026-12-01`) or month (`2026-12`).
String _periodLabel(Json point) {
  final key = point.str('key', '');
  final day = DateTime.tryParse(key.length == 7 ? '$key-01' : key);
  if (day == null) return point.str('label');
  return key.length == 7 ? formatMonth(day) : formatDateShort(day);
}
