import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

const _reportResources = ['sales', 'returns', 'items', 'parties', 'payments', 'purchases', 'expenses'];

final _reportProvider = FutureProvider.autoDispose.family<Json, String>((ref, query) {
  ref.watch(changesProvider.select((c) => _reportResources.fold<int>(0, (sum, r) => sum + (c[r] ?? 0))));
  return ref.read(apiClientProvider).getJson('/reports/sales', query: Uri.splitQueryString(query));
});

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
  String _groupBy = 'day';
  String? _partyId;
  String? _categoryId;
  String? _paymentMethod;
  String? _paymentStatus;

  String get _query => Uri(queryParameters: {
        ..._range.toQuery(),
        'groupBy': _groupBy,
        'partyId': ?_partyId,
        'categoryId': ?_categoryId,
        'paymentMethod': ?_paymentMethod,
        'paymentStatus': ?_paymentStatus,
      }).query;

  Future<void> _export(Json report) async {
    final summary = report.obj('summary');
    final range = report.obj('range');
    final canProfit = report.boolean('canViewProfit');
    String esc(Object value) {
      final text = value.toString();
      return RegExp(r'[",\n]').hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;
    }

    final lines = <String>[
      'Sales Report,${range.str('from')} to ${range.str('to')}',
      '',
      'Summary',
      'Revenue,${summary.integer('revenue')}',
      if (canProfit) ...['Cost of Goods,${summary.integer('cost')}', 'Gross Profit,${summary.integer('profit')}', 'Profit Margin %,${summary.dbl('margin').toStringAsFixed(2)}'],
      'Orders,${summary.integer('orders')}',
      'Items Sold,${summary.integer('itemsSold')}',
      'Avg Order Value,${summary.dbl('avgOrderValue').toStringAsFixed(2)}',
      'Discounts,${summary.integer('discount')}',
      'Tax,${summary.integer('tax')}',
      'Amount Due,${summary.integer('due')}',
      'Returns,${summary.integer('returnsAmount')}',
      '',
      ['Product', 'Quantity', 'Orders', 'Revenue', if (canProfit) ...['Cost', 'Profit', 'Margin %']].map(esc).join(','),
      for (final p in report.objList('products'))
        [
          p.str('name'),
          p.integer('quantity'),
          p.integer('orders'),
          p.integer('revenue'),
          if (canProfit) ...[p.integer('cost'), p.integer('profit'), p.dbl('margin').toStringAsFixed(2)],
        ].map(esc).join(','),
    ];
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}sales-report_${range.str('from')}_${range.str('to')}.csv');
      await file.writeAsString('﻿${lines.join('\n')}');
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/csv')], subject: 'Sales report'));
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(_reportProvider(_query));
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
          DateRangeChip(
            value: _range,
            onChanged: (v) => setState(() {
              _range = v.isAll ? DateRangeValue.thisYear() : v;
              final days = _range.from == null || _range.to == null ? 31 : _range.to!.difference(_range.from!).inDays;
              _groupBy = days > 120 ? 'month' : (days > 31 ? 'week' : 'day');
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
            onRefresh: () => ref.refresh(_reportProvider(_query).future),
            child: AsyncValueView<Json>(
              value: report,
              onRetry: () => ref.invalidate(_reportProvider(_query)),
              data: (r) => _ReportBody(report: r),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report});
  final Json report;

  @override
  Widget build(BuildContext context) {
    final summary = report.obj('summary');
    final deltas = report.obj('deltas');
    final canProfit = report.boolean('canViewProfit');
    final trend = report.objList('trend');
    final l10n = context.l10n;
    String delta(String key) => deltas.containsKey(key) ? l10n.vsPrevious(formatPercent(deltas.dbl(key))) : '';
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
      children: [
        LayoutBuilder(builder: (context, c) {
          final w = (c.maxWidth - Insets.sm) / 2;
          return Wrap(spacing: Insets.sm, runSpacing: Insets.sm, children: [
            SizedBox(width: w, child: KpiCard(label: l10n.revenue, value: Text(formatMoneyCompact(summary.integer('revenue'))), caption: delta('revenue'))),
            if (canProfit)
              SizedBox(
                width: w,
                child: KpiCard(
                  label: l10n.profit,
                  tone: Tone.success,
                  value: Text(formatMoneyCompact(summary.integer('profit'))),
                  caption: l10n.marginPercent(summary.dbl('margin').toStringAsFixed(1)),
                ),
              ),
            SizedBox(width: w, child: KpiCard(label: l10n.orders, value: Text('${summary.integer('orders')}'), caption: delta('orders'))),
            SizedBox(width: w, child: KpiCard(label: l10n.avgOrder, value: Text(formatMoney(summary.dbl('avgOrderValue')))),),
            SizedBox(width: w, child: KpiCard(label: l10n.itemsSold, value: Text('${summary.integer('itemsSold')}'))),
            SizedBox(width: w, child: KpiCard(label: l10n.due, tone: Tone.warning, value: Text(formatMoneyCompact(summary.integer('due'))))),
            SizedBox(width: w, child: KpiCard(label: l10n.returnsLabel, tone: Tone.danger, value: Text(formatMoneyCompact(summary.integer('returnsAmount'))), caption: l10n.returnsCount(summary.integer('returnsCount')))),
            SizedBox(width: w, child: KpiCard(label: l10n.netRevenue, value: Text(formatMoneyCompact(summary.integer('netRevenue'))))),
          ]);
        }),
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
                        interval: (trend.length / 5).ceilToDouble().clamp(1, 1000),
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          if (i < 0 || i >= trend.length) return const SizedBox.shrink();
                          return Padding(padding: const EdgeInsets.only(top: 4), child: Text(trend[i].str('label'), style: context.text.labelSmall));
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
        _Breakdown(title: l10n.byCategory, slices: report.objList('categories')),
        _Breakdown(title: l10n.byPaymentMethod, slices: report.objList('paymentMethods'), label: paymentMethodLabel),
        if (report.objList('products').isNotEmpty) ...[
          SectionLabel(l10n.topProducts, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
          Card(
            child: Column(children: [
              for (final p in report.objList('products').take(15))
                ListTile(
                  dense: true,
                  title: Text(p.str('name'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text([l10n.productStats(p.integer('quantity'), p.integer('orders')), if (canProfit) l10n.marginPercent(p.dbl('margin').toStringAsFixed(0))].join(' · ')),
                  trailing: MoneyText(p.integer('revenue'), style: context.text.bodyMedium),
                ),
            ]),
          ),
        ],
        if (report.objList('customers').isNotEmpty) ...[
          SectionLabel(l10n.topCustomers, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
          Card(
            child: Column(children: [
              for (final c in report.objList('customers').take(10))
                ListTile(
                  dense: true,
                  leading: AppAvatar(label: c.str('name'), size: 32),
                  title: Text(c.str('name')),
                  subtitle: Text(l10n.ordersCount(c.integer('orders'))),
                  trailing: MoneyText(c.integer('revenue'), style: context.text.bodyMedium),
                ),
            ]),
          ),
        ],
      ],
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.title, required this.slices, this.label});
  final String title;
  final List<Json> slices;
  final String Function(String)? label;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return const SizedBox.shrink();
    final palette = context.status.chart;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionLabel(title, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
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
                    Text(formatMoney(slice.integer('revenue')), style: moneyStyle(context.text.bodyMedium)),
                    const SizedBox(width: Insets.sm),
                    SizedBox(width: 44, child: Text('${slice.dbl('share').toStringAsFixed(0)}%', textAlign: TextAlign.right, style: context.text.bodySmall)),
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
