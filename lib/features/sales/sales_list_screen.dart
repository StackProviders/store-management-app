import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/highlight_text.dart';
import '../../core/widgets/master_detail.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import 'cancel_sale.dart';
import 'sale_detail_screen.dart' show SaleDetailScreen, shareOrPrintInvoice;
import 'unsent_screens.dart' show UnsentSalesSection;

class SalesListScreen extends ConsumerStatefulWidget {
  const SalesListScreen({super.key});

  @override
  ConsumerState<SalesListScreen> createState() => _SalesListScreenState();
}

class _SalesListScreenState extends ConsumerState<SalesListScreen> {
  final _searchController = TextEditingController();
  String _search = '';
  // The last 30 days first: recent sales, never an empty list on the 1st of
  // the month. "All time" pages through everything as the list scrolls.
  DateRangeValue _range = DateRangeValue.lastDays(30);
  String? _status;
  // paid / due / partial / unpaid; Received and Due on the summary set it.
  String? _paymentStatus;

  /// A search always runs over every sale. The invoice someone is hunting for
  /// — by serial, by item, by phone number — is usually older than whatever
  /// period happens to be on screen, and a search that quietly stopped at the
  /// period just answered "No sales match". The period applies to browsing,
  /// so it comes back, untouched, the moment the search is cleared.
  bool get _searching => _search.isNotEmpty;

  Map<String, dynamic> get _query => {
        'search': _search,
        ...paymentFilterQuery(_paymentStatus, status: _status, settledStatus: 'completed'),
        if (!_searching) ..._range.toQuery(),
      };

  void _searchChanged(String value) => setState(() => _search = value);

  void _pickRange(DateRangeValue range) => setState(() => _range = range);

  /// Tapping a summary figure filters to it; tapping it again clears it.
  void _togglePayment(String value) => setState(() {
        _paymentStatus = _paymentStatus == value ? null : value;
        if (_paymentStatus != null && _status == 'draft') _status = null;
      });

  /// Scan a product's barcode or a serial to find the sales it appears in.
  /// The code goes in the search box so it is visible and easy to clear.
  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.scanBarcode);
    if (code == null || !mounted) return;
    _searchController.text = code;
    _searchChanged(code);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final store = ref.watch(storeProvider);
    final reload = Object.hash(_search, _range.key, _status, _paymentStatus);
    final live = ref.changes(['sales', 'returns', 'payments']);
    final l10n = context.l10n;
    // Desktop: the list as a table, the picked sale open beside it.
    return MasterDetail(
      detail: (id) => SaleDetailScreen(id: id),
      placeholder: Scaffold(body: EmptyState(icon: AppIcons.sales, title: l10n.selectSaleToView)),
      master: Builder(builder: (context) => _list(context, api, store, reload, live)),
    );
  }

  Widget _list(BuildContext context, ApiClient api, StoreContext? store, Object reload, Object? live) {
    final l10n = context.l10n;
    final table = MasterDetail.isSplit(context);
    return Scaffold(
      appBar: AppBar(
        title: LargeTitle(l10n.sales),
        actions: [
          TonalIconButton(tooltip: l10n.salesReturns, icon: AppIcons.returns, onPressed: () => context.push('/sales-returns')),
          if (store?.itemSettings.warrantyEnabled ?? false) ...[
            const SizedBox(width: Insets.sm),
            TonalIconButton(tooltip: l10n.warrantyChecker, icon: AppIcons.warranty, onPressed: () => context.push('/warranty')),
          ],
          const SizedBox(width: Insets.lg),
        ],
      ),
      body: Column(
        children: [
          // The period is for browsing. While searching it is not applied, so
          // it is not shown either: no control may claim to narrow results it
          // is not narrowing.
          if (!_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
              child: PillSegments<DateRangePreset>(
                expand: true,
                segments: [(DateRangePreset.last30, l10n.rangeLast30Days), (DateRangePreset.all, l10n.rangeAllTime)],
                selected: _range.preset,
                onChanged: (preset) => _pickRange(preset == DateRangePreset.all ? DateRangeValue.all() : DateRangeValue.lastDays(30)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(
              voice: true,
              controller: _searchController,
              hint: l10n.searchSalesHint,
              onChanged: _searchChanged,
              trailing: ref.watch(itemScanProvider) ? IconButton(tooltip: l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan) : null,
            ),
          ),
          FilterBar(children: [
            if (!_searching) DateRangeChip(value: _range, onChanged: _pickRange),
            OptionFilterChip<String>(
              label: l10n.payment,
              value: _paymentStatus,
              options: paymentFilterOptions,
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
              liveKey: live,
              pageSize: 30,
              // Table rows draw their own rules.
              cards: !table,
              separator: false,
              // A period total says nothing about what a search turned up, and
              // it pushes the matches off the screen, so searching drops it.
              header: _searching && !table
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Memos made without the internet, on top (plan step 4খ).
                        if (!_searching) const UnsentSalesSection(),
                        if (!_searching)
                          _SalesSummary(
                            query: _range.toQuery(),
                            // Only the range changes the figures: a filter tap keeps the card on screen.
                            reloadKey: Object.hash(_range.key, live),
                            showProfit: ref.watch(showCostProvider),
                            rangeLabel: _range.label,
                            payment: _paymentStatus,
                            onPayment: _togglePayment,
                          ),
                        if (table) const _SalesTableHeader(),
                      ],
                    ),
              fetch: (offset, limit) => api.getPage('/sales', Sale.fromJson, query: {..._query, 'offset': offset, 'limit': limit}),
              // Rows come newest-created first, so days follow createdAt.
              sectionOf: (sale) => (sale.createdAt ?? sale.date) == null ? null : isoDay((sale.createdAt ?? sale.date)!),
              sectionHeader: (context, sale) => _DayHeader(date: sale.createdAt ?? sale.date),
              endLabel: l10n.allSalesLoaded,
              empty: _empty(context, store),
              itemBuilder: (context, sale, _) => SaleTile(sale: sale),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context, StoreContext? store) {
    final l10n = context.l10n;
    final filtered = _search.isNotEmpty || _status != null || _paymentStatus != null;
    if (filtered) return EmptyState(icon: AppIcons.sales, title: l10n.noSalesMatch);
    if (!_range.isAll) {
      // Nothing in this period: older sales are one tap away.
      return EmptyState(
        icon: AppIcons.sales,
        title: l10n.noSalesInRange(_range.label),
        action: OutlinedButton.icon(
          onPressed: () => _pickRange(DateRangeValue.all()),
          icon: const Icon(AppIcons.calendar),
          label: Text(l10n.showAllTime),
        ),
      );
    }
    return EmptyState(
      icon: AppIcons.sales,
      title: l10n.noSalesYet,
      message: l10n.firstSaleHint,
      action: (store?.can('sales', 'create') ?? false)
          ? FilledButton.icon(onPressed: () => context.push('/pos'), icon: const Icon(AppIcons.pos), label: Text(l10n.newSale))
          : null,
    );
  }
}

/// Sale row; long-press for share / collect / edit / cancel (docs/UI_UX.md §4).
class SaleTile extends ConsumerWidget {
  const SaleTile({super.key, required this.sale, this.highlight});
  final Sale sale;

  /// Search text to pick out; search results also name the first item, which
  /// is often what matched.
  final String? highlight;

  Future<void> _actions(BuildContext context, WidgetRef ref) async {
    final store = ref.read(storeProvider);
    final action = await pickOption<String>(
      context,
      title: '${sale.invoiceNumber} · ${sale.partyName}',
      options: [
        'view',
        if (!sale.isDraft) 'share',
        // A cancelled memo is only read.
        if (sale.due > 0 && !sale.isCancelled && sale.partyId != null && (store?.can('payment', 'create') ?? false)) 'collect',
        if ((store?.can('sales', 'update') ?? false) && !sale.isCancelled) 'edit',
        // Owners and managers, and a role the shop has given it; the server
        // checks the author either way. Memos are cancelled, never deleted.
        if ((store?.can('sales', 'delete') ?? false) && !sale.isCancelled) 'cancel',
      ],
      label: (o) => switch (o) {
        'share' => context.l10n.shareInvoice,
        'collect' => context.l10n.collectAmount(formatMoney(sale.due)),
        'edit' => context.l10n.edit,
        'cancel' => context.l10n.cancelSale,
        _ => context.l10n.view,
      },
      icon: (o) => switch (o) {
        'share' => AppIcons.share,
        'collect' => AppIcons.payments,
        'edit' => AppIcons.edit,
        'cancel' => AppIcons.xCircle,
        _ => AppIcons.sales,
      },
      destructive: (o) => o == 'cancel',
    );
    if (!context.mounted) return;
    switch (action) {
      case 'view':
        await _open(context);
      case 'share':
        await shareOrPrintInvoice(context, ref, '/sales/${sale.id}/invoice', print: false);
      case 'collect':
        await context.push('/payments/new?type=IN&partyId=${sale.partyId}&saleId=${sale.id}');
      case 'edit':
        await context.push('/sales/${sale.id}/edit');
      case 'cancel':
        // The list row stays, marked cancelled; the detail screen names the
        // returns and claims that go with it, so this asks the plain way.
        await confirmAndCancelSale(context, ref, sale);
    }
  }

  /// Beside the list on desktop, as its own page otherwise.
  Future<void> _open(BuildContext context) => MasterDetail.open(context, id: sale.id, route: '/sales/${sale.id}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The server sends `profit` only to the roles it grants viewPurchasePrice
    // to — owner and manager. Checking here as well keeps the margin off the
    // row if a cached invoice from a privileged session is still around.
    final showProfit = ref.watch(showCostProvider);
    // A cancelled memo earned nothing.
    final profit = showProfit && !sale.isCancelled ? sale.profit : null;

    if (MasterDetail.isSplit(context)) {
      return _SaleTableRow(
        sale: sale,
        profit: profit,
        highlight: highlight,
        selected: MasterDetail.selectedOf(context) == sale.id,
        onTap: () => _open(context),
        onActions: () => _actions(context, ref),
      );
    }

    final row = AppListRow(
      onLongPress: () => _actions(context, ref),
      onTap: () => _open(context),
      leading: AppAvatar(label: sale.partyName, size: 44, square: true),
      title: HighlightText(sale.partyName, query: highlight, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          HighlightText(
            [
              sale.invoiceNumber,
              if (sale.isExchange) context.l10n.exchangeInvoice,
              timeAgo(sale.date),
              if (sale.returnedAmount > 0) context.l10n.returnedAmount(formatMoney(sale.returnedAmount)),
              if (highlight != null && sale.firstItemName != null)
                sale.itemCount > 1 ? '${sale.firstItemName} +${sale.itemCount - 1}' : sale.firstItemName!
              else if (sale.itemCount > 0)
                context.l10n.itemCount(sale.itemCount),
            ].join(' · '),
            query: highlight,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (profit != null) ...[
            const SizedBox(height: 3),
            SaleProfitLabel(profit),
          ],
        ],
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          MoneyText(
            sale.total,
            style: sale.fullyReturned || sale.isCancelled
                ? context.text.titleSmall?.copyWith(decoration: TextDecoration.lineThrough, color: context.palette.muted)
                : context.text.titleSmall,
            weight: FontWeight.w800,
          ),
          const SizedBox(height: 4),
          _SaleStatusChip(sale),
        ],
      ),
    );
    if (!sale.isDraft) return row;
    // A draft is not money yet: tint the whole row so it reads differently
    // from the invoices around it.
    return ColoredBox(color: context.status.warning.withValues(alpha: 0.06), child: row);
  }
}

/// The one chip a sale row shows: cancelled (red) first, then draft, then a
/// return, which says more about the invoice than how it was paid.
class _SaleStatusChip extends StatelessWidget {
  const _SaleStatusChip(this.sale);
  final Sale sale;

  @override
  Widget build(BuildContext context) {
    if (sale.isCancelled) return const StatusChip('cancelled', dense: true);
    if (sale.isDraft) return const StatusChip('draft', dense: true);
    return StatusChip(sale.returnStatus ?? sale.paymentStatus, dense: true);
  }
}

// ── Desktop table ──────────────────────────────────────────────────────────

/// Column widths shared by the header and every row, so the columns line up.
const _avatarColumn = 36.0 + Insets.md;
const _statusColumn = 96.0;
const _customerFlex = 5;
const _whenFlex = 3;
const _amountFlex = 3;

/// The column titles above the desktop sales table.
class _SalesTableHeader extends StatelessWidget {
  const _SalesTableHeader();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = context.text.labelMedium?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w700);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg + 3, Insets.md, Insets.lg, Insets.xs),
      child: Row(children: [
        const SizedBox(width: _avatarColumn),
        Expanded(flex: _customerFlex, child: Text(l10n.customer, style: style)),
        Expanded(flex: _whenFlex, child: Text(l10n.date, style: style)),
        Expanded(flex: _amountFlex, child: Text(l10n.amount, style: style, textAlign: TextAlign.end)),
        SizedBox(width: _statusColumn, child: Text(l10n.status, style: style, textAlign: TextAlign.end)),
      ]),
    );
  }
}

/// A sale as one line of the desktop table: who, when, how much, paid or not.
/// The one open in the pane is tinted and marked on its leading edge.
class _SaleTableRow extends StatelessWidget {
  const _SaleTableRow({
    required this.sale,
    required this.profit,
    required this.highlight,
    required this.selected,
    required this.onTap,
    required this.onActions,
  });

  final Sale sale;
  final Money? profit;
  final String? highlight;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onActions;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final primary = context.colors.primary;
    final muted = context.text.bodySmall?.copyWith(color: palette.muted);
    final background = selected
        ? context.colors.primaryContainer.withValues(alpha: context.isDark ? 0.35 : 0.55)
        : sale.isDraft
            ? Color.alphaBlend(context.status.warning.withValues(alpha: 0.06), palette.card)
            : palette.card;
    return Semantics(
      selected: selected,
      child: Material(
        color: background,
        child: InkWell(
          onTap: onTap,
          onLongPress: onActions,
          // Right-click: the same actions as a long press on a phone.
          onSecondaryTap: onActions,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: selected ? primary : Colors.transparent, width: 3),
                bottom: BorderSide(color: palette.hairline),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.md),
            child: Row(
              children: [
                AppAvatar(label: sale.partyName, size: 36, square: true),
                const SizedBox(width: Insets.md),
                Expanded(
                  flex: _customerFlex,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HighlightText(
                        sale.partyName,
                        query: highlight,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      HighlightText(
                        [sale.invoiceNumber, if (sale.isExchange) context.l10n.exchangeInvoice].join(' · '),
                        query: highlight,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: _whenFlex,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(timeAgo(sale.date), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
                      if (sale.itemCount > 0) Text(context.l10n.itemCount(sale.itemCount), maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                    ],
                  ),
                ),
                Expanded(
                  flex: _amountFlex,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MoneyText(
                        sale.total,
                        style: sale.fullyReturned || sale.isCancelled
                            ? context.text.titleSmall?.copyWith(decoration: TextDecoration.lineThrough, color: palette.muted)
                            : context.text.titleSmall,
                        weight: FontWeight.w800,
                      ),
                      if (profit != null) SaleProfitLabel(profit!),
                    ],
                  ),
                ),
                SizedBox(
                  width: _statusColumn,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: _SaleStatusChip(sale),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final _salesSummaryProvider = FutureProvider.autoDispose.family<Json, String>((ref, queryKey) async {
  final query = Uri.splitQueryString(queryKey);
  return ref.read(apiClientProvider).getJson('/sales/summary', query: query);
});

class _SalesSummary extends ConsumerWidget {
  const _SalesSummary({
    required this.query,
    required this.reloadKey,
    required this.showProfit,
    required this.rangeLabel,
    required this.payment,
    required this.onPayment,
  });
  final Map<String, String> query;
  final Object reloadKey;
  final bool showProfit;
  final String rangeLabel;
  final String? payment;
  final ValueChanged<String> onPayment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = '${Uri(queryParameters: query).query}&_=$reloadKey';
    final summary = ref.watch(_salesSummaryProvider(key));
    final l10n = context.l10n;
    return summary.maybeWhen(
      orElse: () => const SizedBox(height: Insets.sm),
      data: (data) => SummaryStrip(
        label: '${l10n.totalSales} · $rangeLabel',
        amount: data.money('totalSalesAmount'),
        // Just the invoice count. The returned total used to sit beside it and
        // pushed the line into a second row, which reads as a broken heading
        // rather than a figure worth having there — and a return already shows
        // on the invoice it belongs to, and again on that sale's own page.
        caption: l10n.invoicesCount(data.integer('totalCount')),
        stats: [
          SummaryStat(l10n.received, data.money('receivedAmount'),
              color: context.status.success, selected: payment == 'paid', onTap: () => onPayment('paid')),
          SummaryStat(l10n.due, data.money('balance'), color: context.status.warning, selected: payment == 'due', onTap: () => onPayment('due')),
          if (showProfit && data.containsKey('profit')) SummaryStat(l10n.profit, data.money('profit'), color: context.colors.primary),
        ],
      ),
    );
  }
}

/// "Today" / "Yesterday" / date above the first sale of each day.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.date});
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg + 4, Insets.md, Insets.lg, Insets.xs),
      child: Text(
        date == null ? '—' : relativeDay(date!),
        style: context.text.labelLarge?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w700),
      ),
    );
  }
}
