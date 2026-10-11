import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import 'sale_detail_screen.dart' show shareOrPrintInvoice;

class SalesListScreen extends ConsumerStatefulWidget {
  const SalesListScreen({super.key});

  @override
  ConsumerState<SalesListScreen> createState() => _SalesListScreenState();
}

class _SalesListScreenState extends ConsumerState<SalesListScreen> {
  String _search = '';
  DateRangeValue _range = DateRangeValue.all();
  String? _status;
  String? _paymentStatus;

  Map<String, dynamic> get _query => {
        'search': _search,
        'status': _status,
        'paymentStatus': _paymentStatus,
        ..._range.toQuery(),
      };

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final store = ref.watch(storeProvider);
    final reload = Object.hash(_search, _range.key, _status, _paymentStatus, ref.changes(['sales', 'returns', 'payments']));
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.sales),
        actions: [
          IconButton(tooltip: l10n.salesReturns, icon: const Icon(Icons.assignment_return_outlined), onPressed: () => context.push('/sales-returns')),
          IconButton(tooltip: l10n.warrantyChecker, icon: const Icon(Icons.verified_user_outlined), onPressed: () => context.push('/warranty')),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(hint: l10n.searchSalesHint, onChanged: (v) => setState(() => _search = v)),
          ),
          FilterBar(children: [
            DateRangeChip(value: _range, onChanged: (v) => setState(() => _range = v)),
            OptionFilterChip<String>(
              label: l10n.payment,
              value: _paymentStatus,
              options: const ['paid', 'partial', 'unpaid'],
              optionLabel: statusLabel,
              onChanged: (v) => setState(() => _paymentStatus = v),
            ),
            OptionFilterChip<String>(
              label: l10n.status,
              value: _status,
              options: const ['completed', 'draft'],
              optionLabel: statusLabel,
              onChanged: (v) => setState(() => _status = v),
            ),
          ]),
          Expanded(
            child: PagedListView<Sale>(
              reloadKey: reload,
              header: _SalesSummary(query: _range.toQuery(), reloadKey: reload, showProfit: store?.viewPurchasePrice ?? false),
              fetch: (offset, limit) => api.getPage('/sales', Sale.fromJson, query: {..._query, 'offset': offset, 'limit': limit}),
              empty: EmptyState(
                icon: Icons.receipt_long_outlined,
                title: _search.isEmpty ? l10n.noSalesYet : l10n.noSalesMatch,
                message: _search.isEmpty ? l10n.firstSaleHint : null,
                action: (store?.can('sales', 'create') ?? false) && _search.isEmpty
                    ? FilledButton.icon(onPressed: () => context.push('/pos'), icon: const Icon(Icons.point_of_sale_rounded), label: Text(l10n.newSale))
                    : null,
              ),
              itemBuilder: (context, sale, _) => SaleTile(sale: sale),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sale row; long-press for share / collect / edit (docs/UI_UX.md §4).
class SaleTile extends ConsumerWidget {
  const SaleTile({super.key, required this.sale});
  final Sale sale;

  Future<void> _actions(BuildContext context, WidgetRef ref) async {
    final store = ref.read(storeProvider);
    final action = await pickOption<String>(
      context,
      title: '${sale.invoiceNumber} · ${sale.partyName}',
      options: [
        'view',
        if (!sale.isDraft) 'share',
        if (sale.due > 0 && sale.partyId != null && (store?.can('payment', 'create') ?? false)) 'collect',
        if (store?.can('sales', 'update') ?? false) 'edit',
      ],
      label: (o) => switch (o) {
        'share' => context.l10n.shareInvoice,
        'collect' => context.l10n.collectAmount(formatMoney(sale.due)),
        'edit' => context.l10n.edit,
        _ => context.l10n.view,
      },
      icon: (o) => switch (o) {
        'share' => Icons.share_outlined,
        'collect' => Icons.payments_outlined,
        'edit' => Icons.edit_outlined,
        _ => Icons.receipt_long_outlined,
      },
    );
    if (!context.mounted) return;
    switch (action) {
      case 'view':
        await context.push('/sales/${sale.id}');
      case 'share':
        await shareOrPrintInvoice(context, ref, '/sales/${sale.id}/invoice', print: false);
      case 'collect':
        await context.push('/payments/new?type=IN&partyId=${sale.partyId}&saleId=${sale.id}');
      case 'edit':
        await context.push('/sales/${sale.id}/edit');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      onLongPress: () => _actions(context, ref),
      tileColor: sale.isDraft ? context.status.warning.withValues(alpha: 0.06) : null,
      leading: AppAvatar(label: sale.partyName, size: 42),
      title: Text(sale.partyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        [sale.invoiceNumber, formatDateTime(sale.date), if (sale.itemCount > 0) context.l10n.itemCount(sale.itemCount)].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(sale.total, style: context.text.bodyLarge),
          const SizedBox(height: 3),
          sale.isDraft ? const StatusChip('draft', dense: true) : StatusChip(sale.paymentStatus, dense: true),
        ],
      ),
      onTap: () => context.push('/sales/${sale.id}'),
    );
  }
}

final _salesSummaryProvider = FutureProvider.autoDispose.family<Json, String>((ref, queryKey) async {
  final query = Uri.splitQueryString(queryKey);
  return ref.read(apiClientProvider).getJson('/sales/summary', query: query);
});

class _SalesSummary extends ConsumerWidget {
  const _SalesSummary({required this.query, required this.reloadKey, required this.showProfit});
  final Map<String, String> query;
  final Object reloadKey;
  final bool showProfit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = '${Uri(queryParameters: query).query}&_=$reloadKey';
    final summary = ref.watch(_salesSummaryProvider(key));
    final l10n = context.l10n;
    return summary.maybeWhen(
      orElse: () => const SizedBox(height: Insets.sm),
      data: (data) => SizedBox(
        height: 104,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
          children: [
            KpiCard(width: 150, label: l10n.totalSales, value: Text(formatMoneyCompact(data.integer('totalSalesAmount'))), caption: l10n.invoicesCount(data.integer('totalCount'))),
            const SizedBox(width: Insets.sm),
            KpiCard(width: 150, label: l10n.received, tone: Tone.success, value: Text(formatMoneyCompact(data.integer('receivedAmount')))),
            const SizedBox(width: Insets.sm),
            KpiCard(width: 150, label: l10n.due, tone: Tone.warning, value: Text(formatMoneyCompact(data.integer('balance')))),
            if (showProfit && data.containsKey('profit')) ...[
              const SizedBox(width: Insets.sm),
              KpiCard(width: 150, label: l10n.profit, tone: Tone.success, value: Text(formatMoneyCompact(data.integer('profit')))),
            ],
          ],
        ),
      ),
    );
  }
}
