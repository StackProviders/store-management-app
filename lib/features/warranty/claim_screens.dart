import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/pdf/documents_pdf.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import '../parties/party_screens.dart' show callPhone;
import 'supplier_side.dart';
import 'take_in_screen.dart' show GiveOut, showReplaceSheet;

/// Warranty service: claims, the stock queue and handovers.
///
/// The server owns every rule — coverage, whether a swap is possible, the queue
/// order, the warranty the replacement carries. These screens read what it
/// decided and never recompute it (`docs/RETURNS_WARRANTY_PLAN.md`).
const claimsPath = '/warranty/claims';

/// Status groups behind the list tabs.
enum ClaimTab {
  open('open,in_repair'),
  ready('ready_for_handover'),
  awaiting('awaiting_stock'),
  // The supplier side is its own axis: a claim settled from stock keeps its
  // own status while its broken unit is away, so filtering by status would
  // miss exactly the units the shop is chasing.
  supplier(null, supplierState: 'with_supplier'),
  closed('resolved,rejected,cancelled');

  const ClaimTab(this.statuses, {this.supplierState});
  final String? statuses;
  final String? supplierState;

  String get label => switch (this) {
        ClaimTab.open => currentL10n.filterOpen,
        ClaimTab.ready => currentL10n.filterReady,
        ClaimTab.awaiting => currentL10n.filterAwaitingStock,
        ClaimTab.supplier => currentL10n.filterWithSupplier,
        ClaimTab.closed => currentL10n.filterClosed,
      };
}

/// What the claim's defective unit is doing, said in one short chip. Empty
/// when there is nothing to recover from a supplier.
String? supplierStateLabel(BuildContext context, String state) => switch (state) {
      'to_send' => context.l10n.filterPending,
      'with_supplier' => context.l10n.filterAtSupplier,
      'received' => context.l10n.replacementReceived,
      _ => null,
    };

Tone supplierStateTone(String state) => switch (state) {
      'to_send' => Tone.info,
      'with_supplier' => Tone.warning,
      _ => Tone.success,
    };

/// Statuses where the shop still owes the customer something (server:
/// `CLAIM_ACTIVE_STATUSES`), as the comma list `GET /warranty/claims` takes.
const activeClaimStatuses = 'open,in_repair,awaiting_stock,with_supplier,ready_for_handover';

/// Whether the shop can still act on this claim.
bool _isActive(String status) => activeClaimStatuses.split(',').contains(status);

// ── List ───────────────────────────────────────────────────────────────────

class ClaimsListScreen extends ConsumerStatefulWidget {
  const ClaimsListScreen({super.key});

  @override
  ConsumerState<ClaimsListScreen> createState() => _ClaimsListScreenState();
}

class _ClaimsListScreenState extends ConsumerState<ClaimsListScreen> {
  String _search = '';
  ClaimTab? _tab;

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final store = ref.watch(storeProvider);
    final canCreate = store?.can('warranty', 'create') ?? false;
    final live = ref.changes(['warranty', 'items']);
    final reload = Object.hash(_search, _tab);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.warrantyClaims)),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              heroTag: 'new-claim',
              onPressed: () => context.push('$claimsPath/new'),
              icon: const Icon(AppIcons.warranty),
              label: Text(context.l10n.newClaim),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(hint: context.l10n.claimLookupHint, onChanged: (v) => setState(() => _search = v)),
          ),
          FilterBar(children: [
            FilterPill(label: context.l10n.all, active: _tab == null, onTap: () => setState(() => _tab = null)),
            for (final tab in ClaimTab.values)
              FilterPill(label: tab.label, active: _tab == tab, onTap: () => setState(() => _tab = tab)),
          ]),
          Expanded(
            child: PagedListView<Json>(
              reloadKey: reload,
              liveKey: live,
              header: _ClaimsSummary(reloadKey: Object.hash(reload, live)),
              fetch: (offset, limit) => api.getPage(
                claimsPath,
                (j) => j,
                query: {
                  'search': _search,
                  if (_tab?.statuses != null) 'status': _tab!.statuses,
                  if (_tab?.supplierState != null) 'supplierState': _tab!.supplierState,
                  'offset': offset,
                  'limit': limit,
                },
              ),
              empty: EmptyState(
                icon: AppIcons.warranty,
                title: context.l10n.noClaimsYet,
                message: context.l10n.claimsEmptyHint,
                action: canCreate
                    ? FilledButton.icon(
                        onPressed: () => context.push('$claimsPath/new'),
                        icon: const Icon(AppIcons.scan),
                        label: Text(context.l10n.startClaim),
                      )
                    : null,
              ),
              itemBuilder: (context, row, _) => ClaimTile(claim: row),
            ),
          ),
        ],
      ),
    );
  }
}

/// One claim in a list: unit, claim number, customer, status and promise date.
/// Also shown on the item and customer screens.
class ClaimTile extends StatelessWidget {
  const ClaimTile({super.key, required this.claim, this.contentPadding});
  final Json claim;

  /// Zero inside a card; the list default otherwise.
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) {
    final status = claim.str('status');
    final who = claim.strOrNull('customerName') ?? claim.strOrNull('customerPhone') ?? context.l10n.customer;
    final promised = claim.date('promisedDate');
    final overdue = promised != null && _isActive(status) && promised.isBefore(DateTime.now());
    final supplierState = claim.str('supplierState', 'none');
    // Once they are done, what they did: not every unit comes back replaced.
    final outcome = supplierState == 'received' ? SupplierOutcome.of(claim.strOrNull('supplierOutcome')) : null;
    // On an active claim the status already says what to do; the second chip
    // is for the supplier side a closed claim would otherwise hide.
    final supplierLabel =
        _isActive(status) && supplierState != 'with_supplier'
            ? null
            : outcome?.label(context.l10n) ?? supplierStateLabel(context, supplierState);

    return ListTile(
      contentPadding: contentPadding,
      leading: CircleAvatar(
        backgroundColor: toneColor(context, toneFor(status)).withValues(alpha: 0.14),
        child: Icon(status == 'ready_for_handover' ? AppIcons.checkCircle : AppIcons.warranty,
            color: toneColor(context, toneFor(status))),
      ),
      title: Text(claim.str('itemName'), style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        '${claim.str('claimNumber')} · $who · ${formatDate(claim.date('createdAt'))}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          StatusChip(status, dense: true),
          // A claim settled from stock reads "Resolved" for the customer while
          // its broken unit is still the shop's to recover. Say where it is,
          // or the work looks finished when it is not.
          if (supplierLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: StatusChip(
                supplierState,
                label: supplierLabel,
                tone: outcome?.tone ?? supplierStateTone(supplierState),
                dense: true,
              ),
            )
          else if (overdue)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: StatusChip('overdue', label: context.l10n.overdueLabel, dense: true),
            )
          else if (promised != null && _isActive(status))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(formatDate(promised), style: context.text.bodySmall),
            ),
        ],
      ),
      onTap: () => context.push('$claimsPath/${claim.str('id')}'),
    );
  }
}

final _claimsSummaryProvider = FutureProvider.autoDispose.family<Json, Object>((ref, _) {
  return ref.read(apiClientProvider).getJson('$claimsPath/summary');
});

class _ClaimsSummary extends ConsumerWidget {
  const _ClaimsSummary({required this.reloadKey});
  final Object reloadKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(_claimsSummaryProvider(reloadKey));
    return summary.maybeWhen(
      orElse: () => const SizedBox(height: Insets.sm),
      data: (data) {
        final ready = data.integer('readyForHandover');
        final waiting = data.integer('awaitingStock') + data.integer('withSupplier');
        final overdue = data.integer('overdue');
        if (ready == 0 && waiting == 0 && overdue == 0) return const SizedBox(height: Insets.sm);
        return Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
          child: Row(children: [
            Expanded(
              child: KpiCard(
                label: context.l10n.readyToHandOver,
                value: Text(formatNumber(ready), style: moneyStyle(context.text.headlineSmall)),
                icon: AppIcons.checkCircle,
                tone: ready > 0 ? Tone.success : Tone.neutral,
              ),
            ),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: KpiCard(
                label: context.l10n.filterAwaitingStock,
                value: Text(formatNumber(waiting), style: moneyStyle(context.text.headlineSmall)),
                icon: AppIcons.timer,
                tone: waiting > 0 ? Tone.warning : Tone.neutral,
              ),
            ),
            if (overdue > 0) ...[
              const SizedBox(width: Insets.sm),
              Expanded(
                child: KpiCard(
                  label: context.l10n.overdueLabel,
                  value: Text(formatNumber(overdue), style: moneyStyle(context.text.headlineSmall)),
                  icon: AppIcons.warning,
                  tone: Tone.danger,
                ),
              ),
            ],
          ]),
        );
      },
    );
  }
}

class _StockLine extends StatelessWidget {
  const _StockLine({required this.replacement});
  final Json replacement;

  @override
  Widget build(BuildContext context) {
    final available = replacement.integer('available');
    final reserved = replacement.qty('reservedStock');
    final waiting = replacement.integer('waitingAhead');
    final tone = available > 0 ? Tone.success : Tone.warning;

    return Row(children: [
      Icon(available > 0 ? AppIcons.warehouse : AppIcons.timer, color: toneColor(context, tone), size: 20),
      const SizedBox(width: Insets.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            context.l10n.availableNow(available),
            style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: toneColor(context, tone)),
          ),
          if (reserved > 0 || waiting > 0)
            Text(
              [
                if (reserved > 0) context.l10n.reservedForClaims(formatQuantity(reserved)),
                if (waiting > 0) context.l10n.waitingAhead(waiting),
              ].join(' · '),
              style: context.text.bodySmall,
            ),
        ]),
      ),
    ]);
  }
}

// ── Moves on a claim ───────────────────────────────────────────────────────

/// Every list a claim can change, for `ref.notifyChanged`.
const claimChanges = ['warranty', 'items', 'sales', 'purchases', 'returns', 'parties', 'expenses', 'notifications'];

/// One POST to `/warranty/claims/:id/<action>`, with its own idempotency key.
Future<bool> postClaimAction(
  BuildContext context,
  WidgetRef ref, {
  required String claimId,
  required String action,
  required Map<String, dynamic> body,
  String? success,
}) async {
  final ok = await runTask(
    context,
    () => ref.read(apiClientProvider).create('$claimsPath/$claimId/$action', body),
    success: success,
  );
  if (ok) ref.notifyChanged(claimChanges);
  return ok;
}

// ── Detail ────────────────────────────────────────────────────────────────

final _claimProvider = FutureProvider.autoDispose.family<Json, String>((ref, id) {
  ref.watch(changesProvider.select((c) => c['warranty'] ?? 0));
  return ref.read(apiClientProvider).getJson('$claimsPath/$id');
});

class ClaimDetailScreen extends ConsumerWidget {
  const ClaimDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claim = ref.watch(_claimProvider(id));
    return Scaffold(
      appBar: AppBar(
        title: Text(claim.value?.str('claimNumber') ?? context.l10n.warrantyClaims),
        actions: [
          if (claim.hasValue)
            IconButton(
              tooltip: context.l10n.claimSlip,
              icon: const Icon(AppIcons.share),
              onPressed: () => shareClaimSlip(context, ref, claim.value!),
            ),
          IconButton(
            tooltip: context.l10n.refresh,
            icon: const Icon(AppIcons.refresh),
            onPressed: () => ref.invalidate(_claimProvider(id)),
          ),
        ],
      ),
      body: AsyncValueView<Json>(
        value: claim,
        onRetry: () => ref.invalidate(_claimProvider(id)),
        data: (data) => _ClaimDetail(claim: data),
      ),
      bottomNavigationBar: claim.value == null ? null : _ClaimActionBar(claim: claim.value!),
    );
  }
}

class _ClaimDetail extends ConsumerWidget {
  const _ClaimDetail({required this.claim});
  final Json claim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = claim.str('status');
    final replacement = claim.objOrNull('replacement');
    final events = claim.objList('events');
    final promised = claim.date('promisedDate');
    final ready = claim.date('readyAt');
    final texted = claim.date('readySmsAt');
    // A text from before it was ready this time is old news.
    final told = ready != null && texted != null && !texted.isBefore(ready);

    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 140),
      children: [
        if (status == 'ready_for_handover')
          _Banner(
            icon: AppIcons.checkCircle,
            tone: Tone.success,
            text: [
              claim.str('readyUnit') == 'own' ? context.l10n.ownUnitBackHint : context.l10n.stockArrivedHandOver,
              if (told) context.l10n.customerTextedOn(formatDate(texted)),
            ].join('\n'),
          ),
        if (status == 'awaiting_stock' && promised != null)
          _Banner(
            icon: AppIcons.timer,
            tone: promised.isBefore(DateTime.now()) ? Tone.danger : Tone.warning,
            text: context.l10n.promisedOn(formatDate(promised)),
          ),
        SectionCard(
          title: context.l10n.theUnit,
          trailing: StatusChip(status),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(claim.str('itemName'), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (claim.strOrNull('serialNo') != null) CopyOnHold(text: claim.str('serialNo'), child: Text(context.l10n.serialNo(claim.str('serialNo')))),
            const SizedBox(height: Insets.sm),
            Text(claim.str('issue')),
            if (claim.strOrNull('accessories') != null) ...[
              const SizedBox(height: Insets.xs),
              Text('${context.l10n.accessories}: ${claim.str('accessories')}', style: context.text.bodySmall),
            ],
            const Divider(height: Insets.lg),
            KeyValueRow(context.l10n.coverage, null, valueWidget: StatusChip(claim.str('coverage'), dense: true)),
            if (claim.integer('warrantyDays') > 0)
              KeyValueRow(
                context.l10n.warranty,
                claim.str('warrantyLabel', context.l10n.daysCount(claim.integer('warrantyDays'))),
              ),
            KeyValueRow(context.l10n.sold, formatDate(claim.date('soldAt'))),
            if (claim.integer('warrantyDays') > 0)
              KeyValueRow(context.l10n.expires, formatDate(claim.date('expiryDate'))),
            if (claim.strOrNull('coverageOverrideReason') != null)
              KeyValueRow(context.l10n.acceptOutsideWarranty, claim.str('coverageOverrideReason')),
            KeyValueRow(
              context.l10n.invoice,
              claim.str('invoiceNumber'),
              valueWidget: TextButton(
                onPressed: () => context.push('/sales/${claim.str('saleId')}'),
                child: Text(claim.str('invoiceNumber')),
              ),
            ),
          ]),
        ),
        const SizedBox(height: Insets.md),
        SectionCard(
          title: context.l10n.customer,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(claim.str('customerName', context.l10n.customer), style: const TextStyle(fontWeight: FontWeight.w600)),
            if (claim.strOrNull('customerPhone') != null)
              Padding(
                padding: const EdgeInsets.only(top: Insets.xs),
                child: Row(children: [
                  Expanded(child: Text(claim.str('customerPhone'))),
                  IconButton(
                    tooltip: context.l10n.call,
                    icon: const Icon(AppIcons.call),
                    onPressed: () => callPhone(claim.str('customerPhone')),
                  ),
                ]),
              ),
            if (claim.strOrNull('partyId') != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.push('/parties/${claim.str('partyId')}'),
                  child: Text(context.l10n.details),
                ),
              ),
          ]),
        ),
        if (replacement != null) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.replacement,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(replacement.str('itemName'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: Insets.sm),
              _StockLine(replacement: replacement),
              if (claim.strOrNull('replacementSerialNo') != null) ...[
                const Divider(height: Insets.lg),
                KeyValueRow(context.l10n.handedOver, formatDate(claim.date('handedOverAt'))),
                CopyOnHold(text: claim.str('replacementSerialNo'), child: KeyValueRow(context.l10n.serialNo(claim.str('replacementSerialNo')), null)),
                if (claim.intOrNull('replacementWarrantyDays') != null)
                  KeyValueRow(
                    context.l10n.warranty,
                    context.l10n.replacementWarrantyLeft(claim.integer('replacementWarrantyDays')),
                  ),
              ],
            ]),
          ),
        ],
        // After a swap from stock the customer is gone but their broken unit is
        // not: say so here, where the shop lands, instead of leaving them to
        // find the register on their own.
        if (claim.boolean('canSendToSupplier') && (claim.date('handedOverAt') ?? claim.date('keptAt')) != null) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.warrantyStock,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Said not to be sent: not on the pile, until it is put back.
              if (claim.date('keptAt') case final kept?) ...[
                Text(context.l10n.wontBeSentSince(formatDate(kept)), style: context.text.bodyMedium),
                if (ref.watch(storeProvider)?.can('warranty', 'update') ?? false)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => keepUnits(context, ref, [claim.str('id')], keep: false),
                      icon: const Icon(AppIcons.returnIn, size: 18),
                      label: Text(context.l10n.putBackToSend),
                    ),
                  ),
              ] else ...[
                Text(context.l10n.unitLeftBehindHint, style: context.text.bodyMedium),
                const SizedBox(height: Insets.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push('/warranty?pile=toSend'),
                    icon: const Icon(AppIcons.returnIn, size: 18),
                    label: Text(context.l10n.openWarrantyStock),
                  ),
                ),
              ],
            ]),
          ),
        ],
        if (claim.strOrNull('supplierPartyId') != null) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.supplier,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (claim.date('sentToSupplierAt') != null)
                KeyValueRow(context.l10n.sentToSupplierOn(formatDate(claim.date('sentToSupplierAt'))), null),
              if (claim.strOrNull('supplierClaimRef') != null)
                KeyValueRow(context.l10n.supplierSlipNo, claim.str('supplierClaimRef')),
              if (SupplierOutcome.of(claim.strOrNull('supplierOutcome')) case final outcome?)
                KeyValueRow(context.l10n.supplierAnswer, outcome.label(context.l10n)),
              if (claim.money('supplierCredit') > 0)
                KeyValueRow(context.l10n.takenOffAccount, formatMoney(claim.money('supplierCredit'))),
              if (claim.strOrNull('purchaseReturnId') != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => context.push('/purchase-returns/${claim.str('purchaseReturnId')}'),
                    child: Text(context.l10n.purchaseReturns),
                  ),
                ),
            ]),
          ),
        ],
        if (claim.money('repairCost') > 0) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.repairCost,
            child: MoneyText(claim.money('repairCost'), style: context.text.titleMedium),
          ),
        ],
        if (claim.objOrNull('charge') case final charge? when !charge.boolean('cancelled')) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.takenFromCustomer,
            child: Row(children: [
              Expanded(child: MoneyText(charge.money('amount'), style: context.text.titleMedium)),
              TextButton(
                onPressed: () => context.push('/sales/${charge.str('saleId')}'),
                child: Text(charge.str('invoiceNumber')),
              ),
            ]),
          ),
        ],
        const SizedBox(height: Insets.md),
        SectionCard(
          title: context.l10n.claimTimeline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final event in events.reversed) _TimelineRow(event: event)],
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.tone, required this.text});
  final IconData icon;
  final Tone tone;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(context, tone);
    return Container(
      margin: const EdgeInsets.only(bottom: Insets.md),
      padding: const EdgeInsets.all(Insets.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.18 : 0.1),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Row(children: [
        Icon(icon, color: color),
        const SizedBox(width: Insets.sm),
        Expanded(child: Text(text, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: color))),
      ]),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.event});
  final Json event;

  @override
  Widget build(BuildContext context) {
    final to = event.strOrNull('toStatus');
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: Insets.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              to == null ? humanize(event.str('type')) : statusLabel(to),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (event.strOrNull('note') != null) Text(event.str('note'), style: context.text.bodySmall),
            Text(formatDateTime(event.date('createdAt')), style: context.text.bodySmall),
          ]),
        ),
      ]),
    );
  }
}

/// Everything a claim's action bar can offer.
enum ClaimAction { replace, fulfill, giveBack, queue, repair, completeRepair, supplier, receive, refund, note, reject, cancel, delete, slip }

/// What the action bar offers for [claim]: the one action it is waiting for,
/// and the rest behind "more". Only moves the server lists in `nextStatuses`
/// (its status machine) and the role may make are offered, so nothing on
/// screen ends in a refusal.
({ClaimAction? primary, List<ClaimAction> more}) claimActionsFor(
  Json claim, {
  required bool canUpdate,
  required bool canManage,
  required bool canDelete,
  required bool canReceive,
}) {
  final status = claim.str('status');
  final next = claim.strList('nextStatuses').toSet();
  final available = claim.objOrNull('replacement')?.integer('available') ?? 0;
  final fromSupplier = canReceive && claim.boolean('canSettleSupplier');
  // The supplier side outlives the claim: once the customer has been settled
  // from stock, the unit they handed back is still the shop's to exchange, and
  // the server says so rather than the app guessing from the status.
  final holdsUnit = claim.boolean('canSendToSupplier');

  var primary = !canUpdate
      ? null
      : switch (status) {
          // The supplier repaired the customer's own unit: nothing leaves stock.
          'ready_for_handover' when claim.str('readyUnit') == 'own' => ClaimAction.giveBack,
          'ready_for_handover' => ClaimAction.fulfill,
          'in_repair' => ClaimAction.completeRepair,
          'open' => available > 0 ? ClaimAction.replace : ClaimAction.queue,
          'awaiting_stock' => available > 0 ? ClaimAction.fulfill : (holdsUnit ? ClaimAction.supplier : null),
          'with_supplier' => available > 0 ? ClaimAction.fulfill : (fromSupplier ? ClaimAction.receive : null),
          _ => null,
        };
  // Never a move the server would refuse.
  final target = switch (primary) {
    ClaimAction.replace || ClaimAction.fulfill || ClaimAction.giveBack || ClaimAction.completeRepair => 'resolved',
    ClaimAction.queue => 'awaiting_stock',
    ClaimAction.supplier => 'with_supplier',
    _ => null,
  };
  if (target != null && !next.contains(target)) primary = null;
  // A closed claim that handed a unit over: the customer's paper is what's
  // left — unless their broken unit is still here, which is the next job.
  if (status == 'resolved' && claim.date('handedOverAt') != null) {
    primary = canUpdate && holdsUnit ? ClaimAction.supplier : ClaimAction.slip;
  }

  final more = <ClaimAction>[
    if (fromSupplier) ClaimAction.receive,
    if (canUpdate) ...[
      if (next.contains('awaiting_stock')) ClaimAction.queue,
      if (next.contains('in_repair')) ClaimAction.repair,
      if (holdsUnit) ClaimAction.supplier,
      if (canManage && next.contains('resolved')) ClaimAction.refund,
      if (next.isNotEmpty) ClaimAction.note,
      if (next.contains('rejected')) ClaimAction.reject,
      if (next.contains('cancelled')) ClaimAction.cancel,
    ],
    // Deleting undoes whatever the claim did (server: undoWarrantyClaim).
    // The slip stays reachable when sending the unit on took the primary spot.
    if (status == 'resolved' && claim.date('handedOverAt') != null) ClaimAction.slip,
    if (canDelete) ClaimAction.delete,
  ]..remove(primary);

  return (primary: primary, more: more);
}

class _ClaimActionBar extends ConsumerWidget {
  const _ClaimActionBar({required this.claim});
  final Json claim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final manage = store?.manageAllSales ?? false;
    final (:primary, :more) = claimActionsFor(
      claim,
      canUpdate: store?.can('warranty', 'update') ?? false,
      canManage: manage,
      canDelete: manage && (store?.can('warranty', 'delete') ?? false),
      canReceive: store?.can('purchase', 'create') ?? false,
    );
    if (primary == null && more.isEmpty) return const SizedBox.shrink();

    final status = claim.str('status');
    return BottomActionBar(
      child: Row(children: [
        if (more.isNotEmpty) ...[
          IconButton.outlined(
            tooltip: context.l10n.claimActions,
            icon: const Icon(AppIcons.more),
            onPressed: () => _moreActions(context, ref, more),
          ),
          const SizedBox(width: Insets.sm),
        ],
        Expanded(
          child: primary != null
              ? FilledButton.icon(
                  onPressed: () => runClaimAction(context, ref, claim, primary),
                  icon: Icon(_actionIcon(primary)),
                  label: Text(_actionLabel(context, primary)),
                )
              : Text(
                  status == 'with_supplier' ? context.l10n.awaitingReplacement : statusLabel(status),
                  style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
        ),
      ]),
    );
  }

  Future<void> _moreActions(BuildContext context, WidgetRef ref, List<ClaimAction> options) async {
    final picked = await pickOption<ClaimAction>(
      context,
      title: context.l10n.claimActions,
      options: options,
      destructive: (a) => a == ClaimAction.reject || a == ClaimAction.cancel || a == ClaimAction.delete,
      icon: _actionIcon,
      label: (a) => _actionLabel(context, a),
    );
    if (picked == null || !context.mounted) return;
    await runClaimAction(context, ref, claim, picked);
  }
}

String _actionLabel(BuildContext context, ClaimAction action) {
  final l10n = context.l10n;
  return switch (action) {
    ClaimAction.replace => l10n.replaceNow,
    ClaimAction.fulfill => l10n.handOverNow,
    ClaimAction.giveBack => l10n.giveToCustomer,
    ClaimAction.queue => l10n.queueForStock,
    ClaimAction.repair => l10n.startRepair,
    ClaimAction.completeRepair => l10n.completeRepair,
    ClaimAction.supplier => l10n.sendToSupplier,
    ClaimAction.receive => l10n.writeWhatCame,
    ClaimAction.refund => l10n.refundClaim,
    ClaimAction.note => l10n.addNote,
    ClaimAction.reject => l10n.rejectClaim,
    ClaimAction.cancel => l10n.cancelClaim,
    ClaimAction.delete => l10n.deleteClaim,
    ClaimAction.slip => l10n.claimSlip,
  };
}

IconData _actionIcon(ClaimAction action) => switch (action) {
      ClaimAction.replace || ClaimAction.fulfill || ClaimAction.giveBack => AppIcons.checkCircle,
      ClaimAction.queue => AppIcons.timer,
      ClaimAction.repair || ClaimAction.completeRepair => AppIcons.build,
      ClaimAction.supplier => AppIcons.purchase,
      ClaimAction.receive => AppIcons.returnIn,
      ClaimAction.refund => AppIcons.moneyOut,
      ClaimAction.note => AppIcons.note,
      ClaimAction.reject => AppIcons.xCircle,
      ClaimAction.cancel => AppIcons.close,
      ClaimAction.delete => AppIcons.delete,
      ClaimAction.slip => AppIcons.share,
    };

Future<void> runClaimAction(BuildContext context, WidgetRef ref, Json claim, ClaimAction action) async {
  final id = claim.str('id');
  switch (action) {
    case ClaimAction.replace:
    case ClaimAction.fulfill:
      await _handOver(context, ref, claim, action: action == ClaimAction.replace ? 'replace' : 'fulfill');
    case ClaimAction.queue:
      await _queue(context, ref, claimId: id, promised: claim.date('promisedDate'));
    case ClaimAction.repair:
      await _startRepair(context, ref, id);
    case ClaimAction.completeRepair:
      await _completeRepair(context, ref, claim);
    case ClaimAction.giveBack:
      await _completeRepair(context, ref, claim, title: context.l10n.giveToCustomer);
    case ClaimAction.supplier:
      await sendUnitsSheet(context, ref, [claim]);
    case ClaimAction.receive:
      await context.push(settlePath(supplierId: claim.strOrNull('supplierPartyId'), unitId: id));
    case ClaimAction.refund:
      await _refund(context, ref, claim);
    case ClaimAction.note:
      await _addNote(context, ref, id);
    case ClaimAction.reject:
      await _reject(context, ref, id);
    case ClaimAction.cancel:
      final ok = await confirmAction(
        context,
        title: context.l10n.cancelClaim,
        confirmLabel: context.l10n.cancelClaim,
        destructive: true,
      );
      if (ok && context.mounted) {
        await postClaimAction(context, ref, claimId: id, action: 'cancel', body: const {}, success: context.l10n.claimCancelledMsg);
      }
    case ClaimAction.delete:
      await _delete(context, ref, id);
    case ClaimAction.slip:
      await shareClaimSlip(context, ref, claim);
  }
}

/// The claim slip (or, once a unit went out, the handover slip) as a PDF.
Future<void> shareClaimSlip(BuildContext context, WidgetRef ref, Json claim) async {
  final store = ref.read(storeProvider);
  final bytes = await runWithProgress(
    context,
    () => buildClaimSlipPdf(claim, storeName: store?.name ?? 'Store', storeLogo: store?.logo),
  );
  if (bytes != null) await sharePdfBytes(bytes, 'claim-${pdfFileSlug(claim.str('claimNumber'))}.pdf');
}

/// Hand a replacement unit over: `replace` for a claim decided on the spot,
/// `fulfill` for one that waited in the queue. Both end `resolved / replaced`.
Future<void> _handOver(BuildContext context, WidgetRef ref, Json claim, {required String action}) async {
  final unit = claim.objOrNull('replacement');
  final give = await showReplaceSheet(
    context,
    give: GiveOut(
      name: unit?.strOrNull('itemName') ?? claim.str('itemName'),
      available: unit?.integer('available') ?? 0,
      serials: unit?.strList('serials') ?? const [],
    ),
    quantity: claim.integer('replacementQty', 1),
    promised: action == 'fulfill',
  );
  if (give == null || !context.mounted) return;
  await postClaimAction(
    context,
    ref,
    claimId: claim.str('id'),
    action: action,
    body: {for (final field in give.entries) if (field.key != 'type') field.key: field.value},
    success: context.l10n.replacementHandedOver,
  );
}

/// When the shop says it will have the replacement. Null when dismissed; a
/// record with a null date when none was promised.
Future<({DateTime? date})?> askPromisedDate(BuildContext context, {DateTime? initial}) {
  var promised = initial;
  return showAppSheet<({DateTime? date})>(
    context,
    title: context.l10n.queueForStock,
    builder: (sheetContext) => StatefulBuilder(
      builder: (innerContext, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(innerContext.l10n.noStockQueueInstead, style: innerContext.text.bodyMedium),
          const SizedBox(height: Insets.lg),
          DateField(
            label: innerContext.l10n.promisedDate,
            value: promised,
            clearable: true,
            firstDate: DateTime.now().subtract(const Duration(days: 1)),
            onChanged: (value) => setState(() => promised = value),
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: () => Navigator.of(sheetContext).pop((date: promised)),
            child: Text(innerContext.l10n.queueForStock),
          ),
        ]),
      ),
    ),
  );
}

Future<void> _queue(BuildContext context, WidgetRef ref, {required String claimId, DateTime? promised}) async {
  final picked = await askPromisedDate(context, initial: promised);
  if (picked == null || !context.mounted) return;
  await postClaimAction(
    context,
    ref,
    claimId: claimId,
    action: 'queue',
    body: {if (picked.date != null) 'promisedDate': picked.date!.toUtc().toIso8601String()},
    success: context.l10n.claimQueued,
  );
}

/// Off to the repairer. What it costs is asked when it comes back, when the
/// shop knows.
Future<void> _startRepair(BuildContext context, WidgetRef ref, String id) async {
  final note = TextEditingController();
  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.startRepair,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTextField(controller: note, label: sheetContext.l10n.note, maxLines: 2),
        const SizedBox(height: Insets.lg),
        FilledButton(
          onPressed: () => Navigator.of(sheetContext).pop(true),
          child: Text(sheetContext.l10n.startRepair),
        ),
      ]),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await postClaimAction(
    context,
    ref,
    claimId: id,
    action: 'repair',
    body: {'done': false, if (note.text.trim().isNotEmpty) 'note': note.text.trim()},
  );
}

/// The unit is fixed and goes home with its customer. What the repair cost the
/// shop goes into Expenses, and what the customer paid for it becomes a memo,
/// both written by the server together with the claim.
Future<void> _completeRepair(BuildContext context, WidgetRef ref, Json claim, {String? title}) async {
  final l10n = context.l10n;
  final action = title ?? l10n.completeRepair;
  final canSell = ref.read(storeProvider)?.can('sales', 'create') ?? false;
  final already = claim.money('repairCost');
  final cost = TextEditingController(text: already > 0 ? moneyInputText(already) : '');
  final taken = TextEditingController();
  final note = TextEditingController();
  var method = paymentMethods.first;
  final confirmed = await showAppSheet<bool>(
    context,
    title: action,
    subtitle: claim.str('itemName'),
    builder: (sheetContext) => StatefulBuilder(
      builder: (innerContext, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          MoneyField(controller: cost, label: l10n.repairCostYours, helperText: l10n.repairCostYoursHint),
          if (canSell) ...[
            const SizedBox(height: Insets.md),
            MoneyField(
              controller: taken,
              label: l10n.takenFromCustomer,
              helperText: l10n.leaveEmptyIfNone,
              onChanged: (_) => setState(() {}),
            ),
            if (parseMoney(taken.text) > 0) ...[
              const SizedBox(height: Insets.md),
              PaidByChips(selected: method, onSelected: (value) => setState(() => method = value)),
            ],
          ],
          const SizedBox(height: Insets.md),
          AppTextField(controller: note, label: l10n.note, maxLines: 2),
          const SizedBox(height: Insets.lg),
          FilledButton(onPressed: () => Navigator.of(sheetContext).pop(true), child: Text(action)),
        ]),
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final spent = parseMoney(cost.text);
  await postClaimAction(
    context,
    ref,
    claimId: claim.str('id'),
    action: 'repair',
    body: {
      'done': true,
      if (spent > 0) ...{'cost': jsonNumber(spent), 'bookCost': true},
      'charge': ?chargeBody(parseMoney(taken.text), method, l10n.repairMemoLine(claim.str('itemName'))),
      if (note.text.trim().isNotEmpty) 'note': note.text.trim(),
    },
    success: l10n.claimResolved,
  );
}

/// Money the customer pays on a claim, as the server takes it (`charge`); null
/// when there is none. [label] is the line on the memo it is written on.
Map<String, Object>? chargeBody(Money amount, String method, String label) => amount <= 0
    ? null
    : {
        'amount': jsonNumber(amount),
        'paymentMethod': method,
        // The server keeps 120 characters of it.
        'label': label.length > 120 ? label.substring(0, 120) : label,
      };

/// How the customer paid, as at New sale.
class PaidByChips extends StatelessWidget {
  const PaidByChips({super.key, required this.selected, required this.onSelected});
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChips<String>(
        options: paymentMethods,
        selected: selected,
        label: paymentMethodLabel,
        icon: paymentMethodIcon,
        logo: paymentMethodLogo,
        onSelected: onSelected,
      );
}

/// How much comes back and how: the fields the server takes, or null when
/// dismissed. An empty amount is the whole price (the server's default).
Future<Map<String, Object>?> askRefund(BuildContext context) async {
  final amount = TextEditingController();
  var mode = 'credit';
  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.refundClaim,
    builder: (sheetContext) => StatefulBuilder(
      builder: (innerContext, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          MoneyField(
            controller: amount,
            label: innerContext.l10n.refundAmountLabel,
            helperText: innerContext.l10n.refundAmountHint,
          ),
          const SizedBox(height: Insets.md),
          ChoiceChips<String>(
            label: (v) => v == 'cash' ? innerContext.l10n.refundInCash : innerContext.l10n.refundAsCredit,
            options: const ['credit', 'cash'],
            selected: mode,
            onSelected: (v) => setState(() => mode = v),
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: () => Navigator.of(sheetContext).pop(true),
            child: Text(innerContext.l10n.refundClaim),
          ),
        ]),
      ),
    ),
  );
  if (confirmed != true) return null;
  return {
    if (parseMoney(amount.text) > 0) 'refundAmount': jsonNumber(parseMoney(amount.text)),
    'refundMode': mode,
  };
}

Future<void> _refund(BuildContext context, WidgetRef ref, Json claim) async {
  final body = await askRefund(context);
  if (body == null || !context.mounted) return;
  await postClaimAction(
    context,
    ref,
    claimId: claim.str('id'),
    action: 'refund',
    body: body,
    success: context.l10n.claimResolved,
  );
}

/// What the customer is told when their unit is not taken. Null when dismissed
/// or left empty (which is said).
Future<String?> askRefusal(BuildContext context) async {
  final reason = TextEditingController();
  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.rejectClaim,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTextField(controller: reason, label: sheetContext.l10n.rejectReasonLabel, maxLines: 3),
        const SizedBox(height: Insets.lg),
        FilledButton(
          onPressed: () => Navigator.of(sheetContext).pop(true),
          child: Text(sheetContext.l10n.rejectClaim),
        ),
      ]),
    ),
  );
  if (confirmed != true || !context.mounted) return null;
  if (reason.text.trim().length < 3) {
    showInfo(context, context.l10n.rejectReasonLabel);
    return null;
  }
  return reason.text.trim();
}

Future<void> _reject(BuildContext context, WidgetRef ref, String id) async {
  final reason = await askRefusal(context);
  if (reason == null || !context.mounted) return;
  await postClaimAction(
    context,
    ref,
    claimId: id,
    action: 'reject',
    body: {'reason': reason},
    success: context.l10n.claimRejectedMsg,
  );
}

Future<void> _addNote(BuildContext context, WidgetRef ref, String id) async {
  final note = TextEditingController();
  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.addNote,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTextField(controller: note, label: sheetContext.l10n.note, maxLines: 3),
        const SizedBox(height: Insets.lg),
        FilledButton(onPressed: () => Navigator.of(sheetContext).pop(true), child: Text(sheetContext.l10n.add)),
      ]),
    ),
  );
  if (confirmed != true || !context.mounted || note.text.trim().isEmpty) return;
  await postClaimAction(
    context,
    ref,
    claimId: id,
    action: 'notes',
    body: {'note': note.text.trim()},
    success: context.l10n.noteAdded,
  );
}

Future<void> _delete(BuildContext context, WidgetRef ref, String id) async {
  final ok = await confirmAction(
    context,
    title: context.l10n.deleteClaimConfirm,
    message: context.l10n.deleteClaimWarning,
    confirmLabel: context.l10n.delete,
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  final done = await runTask(
    context,
    () => ref.read(apiClientProvider).delete('$claimsPath/$id'),
    success: context.l10n.claimDeleted,
  );
  if (!done || !context.mounted) return;
  ref.notifyChanged(['warranty', 'items']);
  context.pop();
}
