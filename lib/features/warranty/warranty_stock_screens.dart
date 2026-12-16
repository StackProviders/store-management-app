import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import '../parties/party_screens.dart' show callPhone;
import 'supplier_side.dart';

/// Warranty stock — every defective unit that is with a supplier to be
/// exchanged, across all suppliers.
///
/// One row is one unit, and it walks the three steps the shop actually runs:
///
///  1. **Pending** — the customer walked out with a replacement from stock (or
///     took a refund) and the unit they handed back is now on the shelf. Every
///     unit starts here.
///  2. **Sent** — it has gone to the supplier to be exchanged.
///  3. **Completed** — the supplier is done with it: another unit is in stock,
///     this one came back repaired, its price is off the account, or they gave
///     nothing.
///
/// The row sheet draws those three steps, so the shop can see at a glance where
/// a unit is and what the next move is.
/// The server derives the rows from the documents that already exist (a
/// replacement purchase return, or a claim sent to a supplier), so this page
/// can never disagree with them. Sending, settling and undoing are in
/// `supplier_side.dart`, shared with the warranty home page.
const _stockPath = '/warranty/stock';

/// The tabs, as the `status` filter `GET /warranty/stock` takes.
enum StockTab {
  pending('pending'),
  sent('sent'),
  overdue('overdue'),
  completed('completed');

  const StockTab(this.status);
  final String status;

  String get label => switch (this) {
        StockTab.pending => currentL10n.filterPending,
        StockTab.sent => currentL10n.filterAtSupplier,
        StockTab.overdue => currentL10n.overdueLabel,
        StockTab.completed => currentL10n.filterCompleted,
      };
}

/// The three steps a unit walks, in order. The sheet draws them as a journey.
const stockSteps = ['pending', 'sent', 'completed'];

/// The label for a row's own state, which the tabs reuse.
String stockStatusLabel(BuildContext context, String status) => switch (status) {
      'pending' => context.l10n.filterPending,
      'completed' => context.l10n.filterCompleted,
      _ => context.l10n.filterAtSupplier,
    };

/// What the shop does next with a unit in this state, in one short line.
String stockStepHint(BuildContext context, String status) => switch (status) {
      'pending' => context.l10n.stepPendingHint,
      'sent' => context.l10n.stepSentHint,
      _ => context.l10n.stepCompletedHint,
    };

Tone stockStatusTone(String status, {bool overdue = false}) => overdue
    ? Tone.danger
    : switch (status) {
        'pending' => Tone.info,
        'completed' => Tone.success,
        _ => Tone.warning,
      };

IconData stockStatusIcon(String status) => switch (status) {
      'pending' => AppIcons.returnIn,
      'completed' => AppIcons.checkCircle,
      _ => AppIcons.purchase,
    };

// ── List ───────────────────────────────────────────────────────────────────

class WarrantyStockScreen extends ConsumerStatefulWidget {
  const WarrantyStockScreen({super.key, this.initialStatus});

  /// Deep link from the home card / a notification, e.g. `?status=overdue`.
  final String? initialStatus;

  @override
  ConsumerState<WarrantyStockScreen> createState() => _WarrantyStockScreenState();
}

class _WarrantyStockScreenState extends ConsumerState<WarrantyStockScreen> {
  String _search = '';
  late StockTab? _tab = StockTab.values
      .where((t) => t.status == widget.initialStatus)
      .firstOrNull;

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final store = ref.watch(storeProvider);
    final canSend = store?.can('purchase', 'create') ?? false;
    final live = ref.changes(['returns', 'purchases', 'warranty', 'items']);
    final reload = Object.hash(_search, _tab);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.warrantyStock)),
      floatingActionButton: canSend
          ? FloatingActionButton.extended(
              heroTag: 'send-to-supplier',
              onPressed: () => context.push('/purchase-returns/new?type=replacement'),
              icon: const Icon(AppIcons.purchase),
              label: Text(context.l10n.sendToSupplier),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(
              hint: context.l10n.warrantyStockSearchHint,
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          FilterBar(children: [
            FilterPill(label: context.l10n.all, active: _tab == null, onTap: () => setState(() => _tab = null)),
            for (final tab in StockTab.values)
              FilterPill(label: tab.label, active: _tab == tab, onTap: () => setState(() => _tab = tab)),
          ]),
          Expanded(
            child: PagedListView<Json>(
              reloadKey: reload,
              liveKey: live,
              header: _StockSummary(reloadKey: Object.hash(reload, live)),
              fetch: (offset, limit) => api.getPage(
                _stockPath,
                (j) => j,
                query: {
                  'search': _search,
                  if (_tab != null) 'status': _tab!.status,
                  'offset': offset,
                  'limit': limit,
                },
              ),
              empty: EmptyState(
                icon: AppIcons.warranty,
                title: _tab == null ? context.l10n.noWarrantyStock : context.l10n.nothingHereYet,
                message: _tab == null ? context.l10n.warrantyStockEmptyHint : null,
                action: canSend && _tab == null
                    ? FilledButton.icon(
                        onPressed: () => context.push('/purchase-returns/new?type=replacement'),
                        icon: const Icon(AppIcons.purchase),
                        label: Text(context.l10n.sendToSupplier),
                      )
                    : null,
              ),
              itemBuilder: (context, row, _) => WarrantyStockTile(row: row),
            ),
          ),
        ],
      ),
    );
  }
}

/// One unit at a supplier: what it is, who has it, and how it is going.
class WarrantyStockTile extends ConsumerWidget {
  const WarrantyStockTile({super.key, required this.row, this.contentPadding});
  final Json row;

  /// Zero inside a card; the list default otherwise.
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final status = row.str('status');
    final inShop = status == 'pending';
    final overdue = row.boolean('overdue');
    final tone = stockStatusTone(status, overdue: overdue);
    final supplier = row.strOrNull('supplierName');
    final waitingFor = row.strOrNull('customerName');
    final quantity = row.qty('quantity');
    final outcome = SupplierOutcome.of(row.strOrNull('outcome'));

    return ListTile(
      contentPadding: contentPadding,
      leading: CircleAvatar(
        backgroundColor: toneColor(context, outcome?.tone ?? tone).withValues(alpha: 0.14),
        child: Icon(outcome?.icon ?? stockStatusIcon(status), color: toneColor(context, outcome?.tone ?? tone)),
      ),
      title: Text(
        quantity > 1 ? '${row.str('itemName')} × ${formatQuantity(quantity)}' : row.str('itemName'),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        [
          // A unit still in the shop has no supplier yet; say where it is.
          if (supplier != null) supplier else if (inShop) l10n.inYourShop,
          if (row.strOrNull('serialNo') != null) row.str('serialNo'),
          if (waitingFor != null) l10n.waitingFor(waitingFor),
          formatDate(row.date('since') ?? row.date('sentAt')),
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          StatusChip(
            status,
            label: outcome?.label(l10n) ?? stockStatusLabel(context, status),
            tone: outcome?.tone ?? tone,
            dense: true,
          ),
          if (overdue)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.daysLate(row.integer('daysOverdue')),
                style: context.text.bodySmall?.copyWith(color: context.status.danger),
              ),
            )
          else if (status == 'sent' && row.date('expectedAt') != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(formatDate(row.date('expectedAt')), style: context.text.bodySmall),
            ),
        ],
      ),
      onTap: () => showWarrantyStockSheet(context, ref, row),
    );
  }
}

final _stockSummaryProvider = FutureProvider.autoDispose.family<Json, Object>((ref, _) {
  return ref.read(apiClientProvider).getJson('$_stockPath/summary');
});

class _StockSummary extends ConsumerWidget {
  const _StockSummary({required this.reloadKey});
  final Object reloadKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return ref.watch(_stockSummaryProvider(reloadKey)).maybeWhen(
          orElse: () => const SizedBox(height: Insets.sm),
          data: (data) {
            final pending = data.integer('pending');
            final sent = data.integer('sent');
            final overdue = data.integer('overdue');
            final completed = data.integer('completed');
            if (pending == 0 && sent == 0 && completed == 0) return const SizedBox(height: Insets.sm);
            final rate = data.intOrNull('recoveryRate');
            // Three figures fit a phone row; the fourth only earns its place
            // when something is actually late.
            return Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: KpiCard(
                      label: l10n.inYourShop,
                      value: Text(formatNumber(pending), style: moneyStyle(context.text.headlineSmall)),
                      icon: AppIcons.returnIn,
                      tone: pending > 0 ? Tone.info : Tone.neutral,
                    ),
                  ),
                  const SizedBox(width: Insets.sm),
                  Expanded(
                    child: KpiCard(
                      label: l10n.atTheSupplier,
                      value: Text(formatNumber(sent), style: moneyStyle(context.text.headlineSmall)),
                      icon: AppIcons.purchase,
                      tone: sent > 0 ? Tone.warning : Tone.neutral,
                    ),
                  ),
                  const SizedBox(width: Insets.sm),
                  Expanded(
                    child: KpiCard(
                      label: overdue > 0 ? l10n.overdueLabel : l10n.filterCompleted,
                      value: Text(
                        formatNumber(overdue > 0 ? overdue : completed),
                        style: moneyStyle(context.text.headlineSmall),
                      ),
                      icon: overdue > 0 ? AppIcons.warning : AppIcons.checkCircle,
                      tone: overdue > 0
                          ? Tone.danger
                          : completed > 0
                              ? Tone.success
                              : Tone.neutral,
                    ),
                  ),
                ]),
                if (rate != null) ...[
                  const SizedBox(height: Insets.sm),
                  Text(
                    l10n.supplierRecoveryRate(formatNumber(rate), formatNumber(data.integer('suppliers'))),
                    style: context.text.bodySmall,
                  ),
                ],
              ]),
            );
          },
        );
  }
}

// ── One unit ───────────────────────────────────────────────────────────────

/// The whole story of one unit, and what can be done with it now.
Future<void> showWarrantyStockSheet(BuildContext context, WidgetRef ref, Json row) async {
  final l10n = context.l10n;
  final store = ref.read(storeProvider);
  final canSettle = row.boolean('canSettle') && (store?.can('purchase', 'create') ?? false);
  final outcome = SupplierOutcome.of(row.strOrNull('outcome'));
  final canSend = row.boolean('canSendToSupplier') && (store?.can('warranty', 'update') ?? false);
  final canOpenClaim = (store?.can('warranty', 'read') ?? false) && row.strOrNull('claimId') != null;
  final canOpenReturn = (store?.can('purchase', 'read') ?? false) && row.strOrNull('purchaseReturnId') != null;
  final status = row.str('status');
  // A replacement is taken back by deleting the purchase it came in on, and a
  // unit sent on a return of the shop's own by deleting that return.
  final canUndo = (store?.can('purchase', 'delete') ?? false) &&
      (status == 'sent'
          ? row.strOrNull('claimId') != null
          : status == 'completed' && outcome != null && outcome != SupplierOutcome.replaced);
  final replacementPurchase = (store?.can('purchase', 'read') ?? false) ? row.strOrNull('replacementPurchaseId') : null;
  final phone = row.strOrNull('customerPhone');
  final quantity = row.qty('quantity');
  final received = row.integer('receivedQty');

  await showAppSheet<void>(
    context,
    title: row.str('itemName'),
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Where this unit is in the loop, and what happens next.
        _Journey(status: status, outcome: outcome, overdue: row.boolean('overdue'), daysOverdue: row.integer('daysOverdue')),
        const SizedBox(height: Insets.lg),
        _Fact(label: l10n.quantity, value: formatQuantity(quantity)),
        if (outcome != null) _Fact(label: l10n.supplierAnswer, value: outcome.label(l10n)),
        if (row.money('creditAmount') > 0)
          _Fact(label: l10n.takenOffAccount, value: formatMoney(row.money('creditAmount'))),
        if (outcome == SupplierOutcome.replaced)
          _Fact(label: l10n.unitsReceived, value: '${formatQuantity(received)} / ${formatQuantity(quantity)}'),
        if (row.strOrNull('serialNo') != null) _Fact(label: l10n.serialImei, value: row.str('serialNo')),
        if (status == 'pending')
          _Fact(label: l10n.whereIsIt, value: l10n.inYourShop)
        else
          _Fact(label: l10n.supplier, value: row.strOrNull('supplierName') ?? '—'),
        if (row.strOrNull('supplierClaimRef') != null)
          _Fact(label: l10n.supplierTicket, value: row.str('supplierClaimRef')),
        if (row.strOrNull('referenceNumber') != null)
          _Fact(label: l10n.purchase, value: row.str('referenceNumber')),
        _Fact(
          label: status == 'pending' ? l10n.inHandSince : l10n.sentToSupplier,
          value: formatDate(row.date('since') ?? row.date('sentAt')),
        ),
        if (row.date('expectedAt') != null) _Fact(label: l10n.expectedBack, value: formatDate(row.date('expectedAt'))),
        if (row.date('receivedAt') != null) _Fact(label: l10n.received, value: formatDate(row.date('receivedAt'))),
        if (row.intOrNull('turnaroundDays') != null)
          _Fact(label: l10n.turnaround, value: l10n.daysCount(row.integer('turnaroundDays'))),
        if (row.strOrNull('customerName') != null)
          _Fact(
            label: l10n.waitingCustomer,
            value: row.str('customerName'),
            onTap: phone == null ? null : () => callPhone(phone),
            trailingIcon: phone == null ? null : AppIcons.phone,
          ),
        const SizedBox(height: Insets.lg),
        if (canSend) ...[
          Text(l10n.sendToSupplierHint, style: sheetContext.text.bodySmall),
          const SizedBox(height: Insets.sm),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              final suggested = row.objOrNull('suggestedSupplier');
              sendUnitsSheet(
                context,
                ref,
                [row],
                to: suggested == null ? null : (id: suggested.str('id'), name: suggested.strOrNull('name')),
              );
            },
            icon: const Icon(AppIcons.purchase),
            label: Text(l10n.sendToSupplier),
          ),
          const SizedBox(height: Insets.sm),
        ],
        if (canSettle) ...[
          FilledButton.icon(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              context.push(settlePath(supplierId: row.strOrNull('supplierPartyId'), unitId: unitKeyOf(row)));
            },
            icon: const Icon(AppIcons.returnIn),
            label: Text(l10n.writeWhatCame),
          ),
          const SizedBox(height: Insets.sm),
        ],
        if (canOpenClaim)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              context.push('/warranty/claims/${row.str('claimId')}');
            },
            icon: const Icon(AppIcons.warranty),
            label: Text(l10n.openClaim(row.str('claimNumber', l10n.warrantyService))),
          ),
        if (canOpenReturn) ...[
          const SizedBox(height: Insets.sm),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              context.push('/purchase-returns/${row.str('purchaseReturnId')}');
            },
            icon: const Icon(AppIcons.purchase),
            label: Text(l10n.openReturn),
          ),
        ],
        if (replacementPurchase != null && outcome == SupplierOutcome.replaced) ...[
          const SizedBox(height: Insets.sm),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              context.push('/purchases/$replacementPurchase');
            },
            icon: const Icon(AppIcons.receipt),
            label: Text(l10n.openReplacementPurchase),
          ),
        ],
        if (canUndo) ...[
          const SizedBox(height: Insets.xs),
          TextButton(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              undoSupplierStep(context, ref, row);
            },
            child: Text(status == 'completed' ? l10n.undoSupplierSaid : l10n.undoSent),
          ),
        ],
      ]),
    ),
  );
}

/// The three steps of the loop, drawn in order, with the one this unit is on
/// highlighted and the next move spelled out underneath.
///
/// This is the part that makes the ecosystem legible: a shop owner can see that
/// a unit goes shelf → supplier → back into stock, and where this one has got to.
class _Journey extends StatelessWidget {
  const _Journey({required this.status, required this.overdue, required this.daysOverdue, this.outcome});
  final String status;

  /// What the supplier did, once they are done.
  final SupplierOutcome? outcome;
  final bool overdue;
  final int daysOverdue;

  @override
  Widget build(BuildContext context) {
    final at = stockSteps.indexOf(status);
    final tone = stockStatusTone(status, overdue: overdue);
    final active = toneColor(context, tone);
    final muted = context.colors.onSurfaceVariant;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        for (var i = 0; i < stockSteps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: i <= at ? active : context.colors.outlineVariant,
              ),
            ),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: i <= at ? active.withValues(alpha: 0.16) : context.colors.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                i < at ? AppIcons.checkCircle : stockStatusIcon(stockSteps[i]),
                size: 16,
                color: i <= at ? active : muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              stockStatusLabel(context, stockSteps[i]),
              style: context.text.labelSmall?.copyWith(
                color: i <= at ? active : muted,
                fontWeight: i == at ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ]),
        ],
      ]),
      const SizedBox(height: Insets.md),
      Text(
        overdue
            ? context.l10n.daysLate(daysOverdue)
            : outcome == null || outcome == SupplierOutcome.replaced
                ? stockStepHint(context, status)
                : outcome!.label(context.l10n),
        textAlign: TextAlign.center,
        style: context.text.bodySmall?.copyWith(color: overdue ? context.status.danger : null),
      ),
    ]);
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.onTap, this.trailingIcon});
  final String label;
  final String value;
  final VoidCallback? onTap;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      child: Row(children: [
        Expanded(child: Text(label, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant))),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: Insets.xs),
          Icon(trailingIcon, size: 18, color: context.colors.primary),
        ],
      ]),
    );
    return onTap == null ? body : InkWell(onTap: onTap, child: body);
  }
}
