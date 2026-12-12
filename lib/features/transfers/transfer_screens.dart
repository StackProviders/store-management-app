import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/pdf/documents_pdf.dart' show pdfFileSlug, sharePdfBytes;
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import 'challan_pdf.dart';
import 'transfer_models.dart';

// The pages of plan step 5খ (answers ঝ২–ঝ৬, ঝ১০): the list with what is on
// the way at the top, a challan with its counts, counting goods in, and the
// owner's cancel and settle.

/// Money on these pages shows when the server sent it (the role sees cost)
/// and this device doesn't hide cost (ছ২).
bool _showCost(WidgetRef ref, Money? value) => value != null && ref.watch(showCostProvider);

/// After stock moved: this shop's lists and Home follow, and the catalog
/// picks up the new counts.
void _stockMoved(WidgetRef ref) {
  ref.notifyChanged(['items']);
  unawaited(ref.read(catalogProvider.notifier).sync());
}

// ── List ──────────────────────────────────────────────────────────────────

/// "আরও" → "মাল পাঠানো" (ঝ২): what is on the way first, then earlier
/// challans; all of the group's for the owner, this shop's for anyone else.
class TransfersScreen extends ConsumerStatefulWidget {
  const TransfersScreen({super.key});

  @override
  ConsumerState<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends ConsumerState<TransfersScreen> {
  String _box = 'all';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pending = ref.watch(transferListProvider((box: _box, status: 'pending')));
    final done = ref.watch(transferListProvider((box: _box, status: 'done')));
    final canSend = pending.value?.canSend ?? false;
    final empty = (pending.value?.transfers.isEmpty ?? false) && (done.value?.transfers.isEmpty ?? false);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.transfers)),
      floatingActionButton: canSend
          ? FloatingActionButton.extended(
              heroTag: 'new-transfer',
              onPressed: () => context.push('/transfers/new'),
              icon: const Icon(AppIcons.add),
              label: Text(l10n.newTransfer),
            )
          : null,
      body: Column(
        children: [
          FilterBar(
            children: [
              for (final (box, label) in [('all', l10n.transfersBoxAll), ('in', l10n.transfersBoxIn), ('out', l10n.transfersBoxOut)])
                FilterPill(label: label, active: _box == box, chevron: false, onTap: () => setState(() => _box = box)),
            ],
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(transferListProvider((box: _box, status: 'done')));
                return ref.refresh(transferListProvider((box: _box, status: 'pending')).future);
              },
              child: empty
                  ? ListView(
                      children: [
                        const SizedBox(height: Insets.xxl),
                        EmptyState(icon: AppIcons.transport, title: l10n.noTransfers, message: l10n.noTransfersHint),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, 96),
                      children: [
                        _section(
                          context,
                          pending,
                          // Nothing on the way says so below; no "0 challans, ৳0".
                          title: (page) => page.onTheWayCount == 0
                              ? l10n.transferOnTheWay
                              : _showCost(ref, page.onTheWayValue)
                              ? l10n.onTheWaySummary(formatNumber(page.onTheWayCount), formatMoney(page.onTheWayValue!))
                              : l10n.onTheWayCount(formatNumber(page.onTheWayCount)),
                          retry: () => ref.invalidate(transferListProvider((box: _box, status: 'pending'))),
                          emptyText: l10n.nothingOnTheWay,
                        ),
                        _section(
                          context,
                          done,
                          title: (_) => l10n.earlierTransfers,
                          retry: () => ref.invalidate(transferListProvider((box: _box, status: 'done'))),
                          emptyText: null,
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(
    BuildContext context,
    AsyncValue<TransferPage> value, {
    required String Function(TransferPage) title,
    required VoidCallback retry,
    required String? emptyText,
  }) {
    return value.when(
      skipLoadingOnReload: true,
      loading: () => const Padding(
        padding: EdgeInsets.only(top: Insets.lg),
        child: SkeletonBox(height: 120),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.only(top: Insets.lg),
        child: ErrorView(error: e, compact: true, onRetry: retry),
      ),
      data: (page) {
        if (page.transfers.isEmpty && emptyText == null) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionLabel(title(page), padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
            if (page.transfers.isEmpty)
              AppCard(child: Text(emptyText!, style: context.text.bodyMedium))
            else
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                child: Column(
                  children: [
                    for (final (i, row) in page.transfers.indexed) ...[
                      if (i > 0) Divider(height: 1, indent: 70, endIndent: 14, color: context.palette.hairline),
                      TransferTile(row: row),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One challan in a list: its number and shops, when, how much, and what is
/// still on the way.
class TransferTile extends ConsumerWidget {
  const TransferTile({super.key, required this.row});
  final TransferRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final inbound = row.direction == TransferDirection.inbound;
    return AppListRow(
      onTap: () => context.push('/transfers/${row.id}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: IconTile(inbound ? AppIcons.inbox : AppIcons.transport, color: inbound ? context.status.success : context.status.info, size: 42),
      title: Text('${row.number} · ${row.from.name} → ${row.to.name}', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [l10n.transferProductsQty(formatNumber(row.products), formatQuantity(row.quantity)), if (row.createdAt != null) timeAgo(row.createdAt!)].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          StatusChip(row.status.wire, label: row.status.label(l10n), tone: row.status.tone, dense: true),
          if (row.status == TransferStatus.short) ...[
            const SizedBox(height: 2),
            Text(l10n.transferPendingQty(formatQuantity(row.pending)), style: context.text.labelSmall?.copyWith(color: context.status.warning)),
          ] else if (_showCost(ref, row.value)) ...[
            const SizedBox(height: 2),
            Text(formatMoney(row.value!), style: context.text.labelSmall),
          ],
        ],
      ),
    );
  }
}

// ── A challan ─────────────────────────────────────────────────────────────

class TransferDetailScreen extends ConsumerWidget {
  const TransferDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final value = ref.watch(transferProvider(id));
    final transfer = value.value;
    return DetailScaffold(
      title: transfer?.number ?? l10n.challan,
      actions: [
        if (transfer != null) ...[
          TonalIconButton(tooltip: l10n.printChallan, icon: AppIcons.print, onPressed: () => _printChallan(context, transfer)),
          const SizedBox(width: Insets.sm),
          TonalIconButton(tooltip: l10n.shareChallan, icon: AppIcons.share, onPressed: () => _shareChallan(context, transfer)),
        ],
      ],
      bottomBar: transfer == null ? null : _ActionBar(transfer: transfer),
      body: AsyncValueView<Transfer>(
        value: value,
        onRetry: () => ref.invalidate(transferProvider(id)),
        data: (transfer) => RefreshIndicator(
          onRefresh: () => ref.refresh(transferProvider(id).future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              _Header(transfer: transfer),
              const SizedBox(height: Insets.md),
              for (final line in transfer.lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.sm),
                  child: _LineCard(transfer: transfer, line: line),
                ),
              _TotalsCard(transfer: transfer),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.transfer});
  final Transfer transfer;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = transfer;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(t.number, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ),
              StatusChip(t.status.wire, label: t.status.label(l10n), tone: t.status.tone),
            ],
          ),
          const SizedBox(height: Insets.md),
          Row(
            children: [
              Expanded(
                child: _Shop(label: l10n.transferFrom, name: t.from.name),
              ),
              Icon(AppIcons.arrowForward, color: context.palette.muted),
              Expanded(
                child: _Shop(label: l10n.transferTo, name: t.to.name, end: true),
              ),
            ],
          ),
          Divider(height: Insets.xl, color: context.palette.hairline),
          if (t.createdAt != null) KeyValueRow(l10n.transferSentOn, _when(t.createdAt!, t.createdByName)),
          if (t.receivedAt != null) KeyValueRow(l10n.transferReceivedOn, _when(t.receivedAt!, t.receivedByName)),
          if (t.canceledAt != null) KeyValueRow(l10n.transferCanceledOn, _when(t.canceledAt!, t.canceledByName)),
          if (t.settledAs != null && t.settledAt != null)
            KeyValueRow(t.settledAs == 'lost' ? l10n.settledLost : l10n.settledReturn, formatDateTime(t.settledAt!)),
          if (t.note != null) KeyValueRow(l10n.note, t.note!),
          if (t.status == TransferStatus.short)
            Padding(
              padding: const EdgeInsets.only(top: Insets.sm),
              child: InfoPill(icon: AppIcons.warning, label: l10n.transferPendingQty(formatQuantity(t.totals.pending)), color: context.status.warning),
            ),
        ],
      ),
    );
  }

  String _when(DateTime at, String? name) => [formatDateTime(at), if (name != null && name.isNotEmpty) name].join(' · ');
}

class _Shop extends StatelessWidget {
  const _Shop({required this.label, required this.name, this.end = false});
  final String label;
  final String name;
  final bool end;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: end ? TextAlign.end : TextAlign.start, style: context.text.titleSmall),
      ],
    );
  }
}

class _LineCard extends ConsumerWidget {
  const _LineCard({required this.transfer, required this.line});
  final Transfer transfer;
  final TransferLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final counts = <(String, Qty, Color?)>[
      (l10n.transferSentQty, line.quantity, null),
      if (transfer.status != TransferStatus.canceled) (l10n.transferArrivedQty, line.received, context.status.success),
      if (line.pending > 0 && transfer.status.pending) (l10n.transferOnTheWay, line.pending, context.status.warning),
      if (line.returned > 0) (l10n.transferReturnedQty, line.returned, null),
      if (line.lost > 0) (l10n.transferLostQty, line.lost, context.status.danger),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(line.title, style: context.text.titleSmall)),
              if (_showCost(ref, line.value)) Text(formatMoney(line.value!), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          if (line.createdItem)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l10n.transferNewProduct(transfer.to.name), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ),
          const SizedBox(height: Insets.sm),
          Wrap(
            spacing: Insets.lg,
            runSpacing: Insets.xs,
            children: [
              for (final (label, qty, color) in counts)
                Text(
                  '$label ${countLabel(qty, line.unit)}',
                  style: context.text.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          if (line.serials.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            Wrap(
              spacing: Insets.xs,
              runSpacing: Insets.xs,
              children: [for (final serial in line.serials) CopyOnHold(text: serial, child: _SerialChip(serial: serial, state: _serialState(line, serial)))],
            ),
          ],
        ],
      ),
    );
  }

  TransferStatus? _serialState(TransferLine line, String serial) {
    if (line.receivedSerials.contains(serial)) return TransferStatus.received;
    if (line.pendingSerials.contains(serial)) return transfer.status == TransferStatus.canceled ? null : TransferStatus.onTheWay;
    if (line.lostSerials.contains(serial)) return TransferStatus.canceled;
    return null;
  }
}

class _SerialChip extends StatelessWidget {
  const _SerialChip({required this.serial, required this.state});
  final String serial;
  final TransferStatus? state;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      TransferStatus.received => context.status.success,
      TransferStatus.onTheWay => context.status.warning,
      TransferStatus.canceled => context.status.danger,
      _ => context.palette.muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
      child: Text(
        serial,
        style: context.text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _TotalsCard extends ConsumerWidget {
  const _TotalsCard({required this.transfer});
  final Transfer transfer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final totals = transfer.totals;
    final cost = _showCost(ref, totals.value);
    return SectionCard(
      title: l10n.total,
      child: Column(
        children: [
          KeyValueRow(l10n.transferSentQty, formatQuantity(totals.quantity)),
          if (transfer.status != TransferStatus.canceled) KeyValueRow(l10n.transferArrivedQty, formatQuantity(totals.received)),
          if (totals.pending > 0 && transfer.status.pending) KeyValueRow(l10n.transferOnTheWay, formatQuantity(totals.pending)),
          if (totals.returned > 0) KeyValueRow(l10n.transferReturnedQty, formatQuantity(totals.returned)),
          if (totals.lost > 0) KeyValueRow(l10n.transferLostQty, formatQuantity(totals.lost)),
          if (cost) ...[
            Divider(color: context.palette.hairline),
            KeyValueRow(l10n.transferValue, formatMoney(totals.value!), emphasize: true),
            if ((totals.lostValue ?? 0) > 0) KeyValueRow(l10n.transferLossValue, formatMoney(totals.lostValue!)),
          ],
        ],
      ),
    );
  }
}

/// What this person may do now: count the goods in, cancel, or settle what
/// didn't arrive. Nothing for anyone else.
class _ActionBar extends ConsumerWidget {
  const _ActionBar({required this.transfer});
  final Transfer transfer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = transfer;
    if (!t.canReceive && !t.canCancel && !t.canSettle) return const SizedBox.shrink();
    return BottomActionBar(
      child: Row(
        children: [
          if (t.canCancel)
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: context.status.danger),
                onPressed: () => _cancel(context, ref, t),
                child: Text(l10n.cancelTransfer),
              ),
            ),
          if (t.canSettle) ...[
            if (t.canCancel) const SizedBox(width: Insets.sm),
            Expanded(
              child: OutlinedButton(onPressed: () => _settle(context, ref, t), child: Text(l10n.settleRest)),
            ),
          ],
          if (t.canReceive) ...[
            if (t.canCancel || t.canSettle) const SizedBox(width: Insets.sm),
            Expanded(
              child: FilledButton(onPressed: () => context.push('/transfers/${t.id}/receive'), child: Text(l10n.receiveGoods)),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _cancel(BuildContext context, WidgetRef ref, Transfer transfer) async {
  final l10n = context.l10n;
  final ok = await confirmAction(
    context,
    title: l10n.cancelTransferTitle(transfer.number),
    message: l10n.cancelTransferBody(transfer.from.name),
    confirmLabel: l10n.cancelTransfer,
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  final done = await runTask(context, () => ref.read(apiClientProvider).post('/transfers/${transfer.id}/cancel'), success: l10n.transferCanceledMsg);
  if (done) _stockMoved(ref);
}

/// What didn't arrive (ঝ৫): it arrived later (the receiving shop counts it
/// in), it goes back to the sending shop's stock, or it was lost there.
Future<void> _settle(BuildContext context, WidgetRef ref, Transfer transfer) async {
  final l10n = context.l10n;
  final pending = formatQuantity(transfer.totals.pending);
  final choice = await pickOption<String>(
    context,
    title: l10n.settleRestTitle(pending),
    options: const ['later', 'return', 'lost'],
    label: (String option) => switch (option) {
      'later' => l10n.settleLater,
      'return' => l10n.settleReturn(transfer.from.name),
      _ => l10n.settleLost,
    },
    icon: (String option) => switch (option) {
      'later' => AppIcons.inbox,
      'return' => AppIcons.returns,
      _ => AppIcons.warning,
    },
    destructive: (String option) => option == 'lost',
  );
  if (choice == null || !context.mounted) return;
  if (choice == 'later') {
    if (transfer.canReceive) {
      unawaited(context.push('/transfers/${transfer.id}/receive'));
    } else {
      showInfo(context, l10n.settleLaterHint(transfer.to.name));
    }
    return;
  }
  final lost = choice == 'lost';
  final ok = await confirmAction(
    context,
    title: lost ? l10n.settleLostTitle(pending) : l10n.settleReturnTitle(pending, transfer.from.name),
    message: lost ? l10n.settleLostHint(transfer.from.name) : l10n.settleReturnHint,
    confirmLabel: lost ? l10n.settleLost : l10n.settleReturn(transfer.from.name),
    destructive: lost,
  );
  if (!ok || !context.mounted) return;
  final done = await runTask(
    context,
    () => ref.read(apiClientProvider).post('/transfers/${transfer.id}/settle', body: {'action': choice}),
    success: choice == 'lost' ? l10n.settledLost : l10n.settledReturn,
  );
  if (done) _stockMoved(ref);
}

// ── The challan on paper (ঝ১০) ────────────────────────────────────────────

Future<Uint8List> _challan(Transfer transfer) => buildTransferChallanPdf(transfer);

String _challanFile(Transfer transfer) => 'challan-${pdfFileSlug(transfer.from.name)}-${transfer.id.substring(transfer.id.length - 6)}.pdf';

Future<void> _shareChallan(BuildContext context, Transfer transfer) async {
  final bytes = await runWithProgress(context, () => _challan(transfer));
  if (bytes != null) await sharePdfBytes(bytes, _challanFile(transfer));
}

Future<void> _printChallan(BuildContext context, Transfer transfer) => Printing.layoutPdf(name: _challanFile(transfer), onLayout: (_) => _challan(transfer));

// ── Counting goods in (ঝ৪) ────────────────────────────────────────────────

/// The receiving shop counts what arrived. Every count starts at what is on
/// the way, so "সব পেয়েছি" is one tap; a shop that got fewer lowers the
/// count, or unticks the units that didn't come.
class ReceiveTransferScreen extends ConsumerWidget {
  const ReceiveTransferScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(transferProvider(id));
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.receiveGoods)),
      body: AsyncValueView<Transfer>(
        value: value,
        onRetry: () => ref.invalidate(transferProvider(id)),
        data: (transfer) => _ReceiveForm(key: ValueKey(transfer.id), transfer: transfer),
      ),
    );
  }
}

class _ReceiveForm extends ConsumerStatefulWidget {
  const _ReceiveForm({super.key, required this.transfer});
  final Transfer transfer;

  @override
  ConsumerState<_ReceiveForm> createState() => _ReceiveFormState();
}

class _ReceiveFormState extends ConsumerState<_ReceiveForm> {
  late final List<TransferLine> _lines = widget.transfer.lines.where((line) => line.pending > 0).toList();
  late final Map<int, Qty> _counts = {
    for (final line in _lines)
      if (!line.serialTracked) line.index: line.pending,
  };
  late final Map<int, Set<String>> _ticked = {
    for (final line in _lines)
      if (line.serialTracked) line.index: {...line.pendingSerials},
  };

  Qty _arrived(TransferLine line) => line.serialTracked ? (_ticked[line.index]?.length ?? 0).toDouble() : (_counts[line.index] ?? 0);

  Qty get _total => _lines.fold<Qty>(0, (sum, line) => sum + _arrived(line));
  Qty get _missing => _lines.fold<Qty>(0, (sum, line) => sum + (line.pending - _arrived(line)));
  bool get _all => _missing <= 0;

  Future<void> _scan() async {
    final l10n = context.l10n;
    await scanContinuous(
      context,
      title: l10n.tickSerials,
      onScan: (code) {
        final wanted = code.trim().toLowerCase();
        for (final line in _lines.where((line) => line.serialTracked)) {
          for (final serial in line.pendingSerials) {
            if (serial.toLowerCase() == wanted) {
              setState(() => _ticked[line.index]!.add(serial));
              return ScanOutcome.accepted(message: serial);
            }
          }
        }
        return ScanOutcome.rejected(ScanReject.notForThisItem, message: l10n.serialNotOnTransfer(code.trim()));
      },
    );
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    if (_total <= 0) {
      showError(context, l10n.receiveNothing);
      return;
    }
    if (!_all) {
      final ok = await confirmAction(
        context,
        title: l10n.receiveShortTitle,
        message: l10n.receiveShortBody(formatQuantity(_missing)),
        confirmLabel: l10n.receiveSome(formatQuantity(_total)),
      );
      if (!ok || !mounted) return;
    }
    // Everything still on the way arrived: the body says nothing more.
    final body = _all
        ? const <String, dynamic>{}
        : {
            'lines': [
              for (final line in _lines)
                line.serialTracked
                    ? {
                        'index': line.index,
                        'serials': [..._ticked[line.index]!],
                      }
                    : {'index': line.index, 'quantity': _counts[line.index]},
            ],
          };
    final saved = await runWithProgress(
      context,
      () => ref.read(apiClientProvider).post('/transfers/${widget.transfer.id}/receive', body: body),
      success: l10n.receivedMsg,
    );
    if (saved == null || !mounted) return;
    _stockMoved(ref);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasSerials = _lines.any((line) => line.serialTracked);
    if (_lines.isEmpty) return EmptyState(icon: AppIcons.checkCircle, title: l10n.nothingOnTheWay);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              Text('${widget.transfer.number} · ${widget.transfer.from.name} → ${widget.transfer.to.name}', style: context.text.titleSmall),
              const SizedBox(height: Insets.xs),
              Text(l10n.receiveHint, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              if (hasSerials) ...[
                const SizedBox(height: Insets.md),
                OutlinedButton.icon(onPressed: _scan, icon: const Icon(AppIcons.scan), label: Text(l10n.tickSerials)),
              ],
              const SizedBox(height: Insets.md),
              for (final line in _lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.sm),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(line.title, style: context.text.titleSmall)),
                            Text(
                              l10n.receiveOfSent(formatQuantity(_arrived(line)), formatQuantity(line.pending)),
                              style: context.text.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: _arrived(line) < line.pending ? context.status.warning : context.status.success,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Insets.sm),
                        if (line.serialTracked)
                          for (final serial in line.pendingSerials)
                            CopyOnHold(
                              text: serial,
                              child: CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                controlAffinity: ListTileControlAffinity.leading,
                                value: _ticked[line.index]!.contains(serial),
                                title: Text(serial),
                                onChanged: (on) => setState(() => on == true ? _ticked[line.index]!.add(serial) : _ticked[line.index]!.remove(serial)),
                              ),
                            )
                        else
                          Align(
                            alignment: Alignment.centerRight,
                            child: QtyStepper(
                              value: _counts[line.index]!,
                              onChanged: (value) => setState(() => _counts[line.index] = value.clamp(0, line.pending).toDouble()),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        BottomActionBar(
          child: FilledButton(onPressed: _submit, child: Text(_all ? l10n.receiveAll : l10n.receiveSome(formatQuantity(_total)))),
        ),
      ],
    );
  }
}
