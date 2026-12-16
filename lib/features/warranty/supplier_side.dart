import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../app/theme.dart';
import '../../core/pdf/documents_pdf.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pickers.dart';
import '../../l10n/l10n.dart';
import '../printer/printer_screens.dart' show sendPdfOnWhatsApp;
import 'claim_screens.dart' show claimChanges;
import 'warranty_stock_screens.dart' show showWarrantyStockSheet;

/// The supplier's half of warranty (NEXT_TASKS ৪৪, step 2): faulty units go out
/// a supplier at a time, with a list on paper, and what the supplier did with
/// each is written down on one page ([SettleUnitsScreen]).

const _unitsPath = '/warranty/stock';

/// How many units `POST /warranty/stock/send` takes at once.
const _perSend = 50;

/// A shop with more than this on its way round has other problems than scrolling.
const _mostRows = 500;

/// The page for writing down what a supplier did.
String settlePath({String? supplierId, String? unitId}) => Uri(
      path: '/warranty/received',
      queryParameters: {'supplier': ?supplierId, 'unit': ?unitId},
    ).toString();

/// What a supplier did with a faulty unit, by the names the server uses.
enum SupplierOutcome {
  replaced,
  repaired,
  credited,
  refused;

  static SupplierOutcome? of(String? name) => values.where((o) => o.name == name).firstOrNull;

  String label(AppLocalizations l10n) => switch (this) {
        SupplierOutcome.replaced => l10n.outcomeReplaced,
        SupplierOutcome.repaired => l10n.outcomeRepaired,
        SupplierOutcome.credited => l10n.outcomeCredited,
        SupplierOutcome.refused => l10n.outcomeRefused,
      };

  IconData get icon => switch (this) {
        SupplierOutcome.replaced => AppIcons.swap,
        SupplierOutcome.repaired => AppIcons.build,
        SupplierOutcome.credited => AppIcons.cash,
        SupplierOutcome.refused => AppIcons.xCircle,
      };

  Tone get tone => this == SupplierOutcome.refused ? Tone.danger : Tone.success;
}

/// Every row of `GET /warranty/stock` with one status. Whole, not by the page:
/// the rows are shown in a card per supplier, which a page would cut in two.
final supplierRowsProvider =
    FutureProvider.autoDispose.family<List<Json>, ({String status, String? supplierId})>((ref, scope) async {
  ref.watch(changesProvider.select(
    (c) => const ['warranty', 'items', 'returns', 'purchases'].fold(0, (sum, key) => sum + (c[key] ?? 0)),
  ));
  final api = ref.read(apiClientProvider);
  final rows = <Json>[];
  while (rows.length < _mostRows) {
    final page = await api.getPage(_unitsPath, (j) => j, query: {
      'status': scope.status,
      'supplierPartyId': ?scope.supplierId,
      'offset': rows.length,
      'limit': 100,
    });
    rows.addAll(page.items);
    if (page.items.isEmpty || !page.hasMore) break;
  }
  return rows;
});

typedef SupplierRef = ({String id, String? name});

/// One supplier's share of a pile. [supplier] is null for units nobody knows
/// the supplier of.
typedef SupplierPile = ({SupplierRef? supplier, List<Json> rows});

/// [rows] by supplier, in the order the server put them (what needs doing
/// first), with the unknown ones last.
List<SupplierPile> pilesBySupplier(List<Json> rows, SupplierRef? Function(Json row) supplierOf) {
  final piles = <String?, SupplierPile>{};
  for (final row in rows) {
    final supplier = supplierOf(row);
    piles.putIfAbsent(supplier?.id, () => (supplier: supplier, rows: <Json>[])).rows.add(row);
  }
  final unknown = piles.remove(null);
  return [...piles.values, ?unknown];
}

String unitTitle(Json row) {
  final quantity = row.qty('quantity', 1);
  return quantity > 1 ? '${row.str('itemName')} × ${formatQuantity(quantity)}' : row.str('itemName');
}

Qty _unitsIn(Iterable<Json> rows) => rows.fold<Qty>(0, (sum, row) => sum + row.qty('quantity', 1));

// ── To send ────────────────────────────────────────────────────────────────

/// Faulty units in the shop, in a card per supplier they were bought from. All
/// are ticked: the usual day is to hand the whole lot over.
class ToSendPile extends ConsumerStatefulWidget {
  const ToSendPile({super.key});

  @override
  ConsumerState<ToSendPile> createState() => _ToSendPileState();
}

class _ToSendPileState extends ConsumerState<ToSendPile> {
  static const _scope = (status: 'pending', supplierId: null);

  /// Rows left for another day.
  final _kept = <String>{};

  /// Who a card goes to when it is not who the server suggested.
  final _instead = <String?, SupplierRef>{};

  Future<void> _change(SupplierRef? suggested) async {
    final picked = await pickParty(context, type: 'supplier', title: context.l10n.pickSupplier);
    if (picked == null || !mounted) return;
    setState(() => _instead[suggested?.id] = (id: picked.id, name: picked.name));
  }

  /// [units] will never go: off the list, so it shows only what is to be done.
  Future<void> _drop(List<Json> units) async {
    final l10n = context.l10n;
    final yes = await confirmAction(
      context,
      title: l10n.wontSendTitle(formatQuantity(_unitsIn(units))),
      message: l10n.wontSendHint,
      confirmLabel: l10n.wontSend,
    );
    if (!yes || !mounted) return;
    await keepUnits(context, ref, [for (final unit in units) unit.str('claimId')], keep: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final maySend = ref.watch(storeProvider)?.can('warranty', 'update') ?? false;
    return _Pile(
      scope: _scope,
      supplierOf: (row) => switch (row.objOrNull('suggestedSupplier')) {
        final supplier? => (id: supplier.str('id'), name: supplier.strOrNull('name')),
        null => null,
      },
      empty: EmptyState(icon: AppIcons.stockBox, title: l10n.noUnitsToSend, message: l10n.noUnitsToSendHint),
      card: (pile) {
        final to = _instead[pile.supplier?.id] ?? pile.supplier;
        final going = [for (final row in pile.rows) if (!_kept.contains(row.str('id'))) row];
        final count = _unitsIn(going);
        // A customer who waits for the supplier's unit needs theirs sent.
        final droppable = [for (final row in going) if (!row.boolean('customerWaiting') && row.strOrNull('claimId') != null) row];
        return _SupplierCard(
          title: to?.name ?? l10n.supplierNotKnown,
          subtitle: to == null ? l10n.supplierNotKnownHint : null,
          action: maySend
              ? TextButton(
                  onPressed: () => _change(pile.supplier),
                  child: Text(to == null ? l10n.pickSupplier : l10n.changeSupplier),
                )
              : null,
          rows: [
            for (final row in pile.rows)
              _UnitLine(
                row: row,
                state: [
                  '${l10n.inHandSince}: ${formatDateShort(row.date('since'))}',
                  if (row.boolean('customerWaiting') && row.strOrNull('customerName') != null)
                    l10n.waitingFor(row.str('customerName')),
                ].join(' · '),
                ticked: maySend ? !_kept.contains(row.str('id')) : null,
                onTick: () => setState(() => _kept.remove(row.str('id')) || _kept.add(row.str('id'))),
              ),
          ],
          button: maySend
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FilledButton.icon(
                    onPressed: going.isEmpty
                        ? null
                        : () async {
                            final sent = await sendUnitsSheet(context, ref, going, to: to);
                            // Chosen for this lot, not for the next one.
                            if (sent && mounted) setState(() => _instead.remove(pile.supplier?.id));
                          },
                    icon: const Icon(AppIcons.purchase, size: 18),
                    label: Text(going.length > 1 ? l10n.sendCountTogether(formatQuantity(count)) : l10n.sendToSupplier),
                  ),
                  if (droppable.isNotEmpty) TextButton(onPressed: () => _drop(droppable), child: Text(l10n.wontSend)),
                ])
              : null,
        );
      },
    );
  }
}

// ── At the supplier ────────────────────────────────────────────────────────

/// Units suppliers have now, in a card per supplier with one button: write
/// down what came back.
class AtSupplierPile extends ConsumerWidget {
  const AtSupplierPile({super.key});

  static const _scope = (status: 'sent', supplierId: null);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final maySettle = ref.watch(storeProvider)?.can('purchase', 'create') ?? false;
    return _Pile(
      scope: _scope,
      supplierOf: (row) => switch (row.strOrNull('supplierPartyId')) {
        final id? => (id: id, name: row.strOrNull('supplierName')),
        null => null,
      },
      empty: EmptyState(icon: AppIcons.purchase, title: l10n.nothingAtSuppliers),
      card: (pile) {
        final late = pile.rows.where((row) => row.boolean('overdue'));
        final settleable = pile.rows.where((row) => row.boolean('canSettle')).toList();
        final name = pile.supplier?.name ?? l10n.supplierNotKnown;
        return _SupplierCard(
          title: name,
          subtitle: [
            l10n.withThemCount(formatQuantity(_unitsIn(pile.rows))),
            if (late.isNotEmpty) l10n.lateCount(formatQuantity(_unitsIn(late))),
          ].join(' · '),
          alarm: late.isNotEmpty,
          action: IconButton(
            tooltip: l10n.goodsList,
            icon: const Icon(AppIcons.print, size: 20),
            onPressed: () => showUnitsList(context, title: l10n.goodsList, units: pile.rows, supplier: pile.supplier),
          ),
          rows: [
            for (final row in pile.rows)
              _UnitLine(
                row: row,
                late: row.boolean('overdue'),
                state: row.boolean('overdue')
                    ? l10n.daysLate(row.integer('daysOverdue'))
                    : row.date('expectedAt') != null
                        ? l10n.expectedOn(formatDateShort(row.date('expectedAt')))
                        : l10n.sentOn(formatDateShort(row.date('sentAt') ?? row.date('since'))),
              ),
          ],
          button: maySettle && settleable.isNotEmpty
              ? FilledButton.icon(
                  onPressed: () => context.push(
                    settlePath(
                      supplierId: pile.supplier?.id,
                      // With no supplier to open the page on, one unit is.
                      unitId: pile.supplier == null || pile.rows.length == 1 ? unitKeyOf(settleable.first) : null,
                    ),
                  ),
                  icon: const Icon(AppIcons.returnIn, size: 18),
                  label: Text(l10n.writeWhatCame),
                )
              : null,
        );
      },
    );
  }
}

/// The document a row's unit is settled through: its claim, or the return it
/// went out on when no customer is behind it.
String unitKeyOf(Json row) => row.strOrNull('claimId') ?? row.str('purchaseReturnId');

// ── Pieces both piles share ────────────────────────────────────────────────

class _Pile extends ConsumerWidget {
  const _Pile({required this.scope, required this.supplierOf, required this.card, required this.empty});
  final ({String status, String? supplierId}) scope;
  final SupplierRef? Function(Json row) supplierOf;
  final Widget Function(SupplierPile pile) card;
  final Widget empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(supplierRowsProvider(scope));
    Future<void> reload() => ref.refresh(supplierRowsProvider(scope).future);
    // A list already on screen stays there while a change reloads it.
    final known = rows.value;
    if (known == null) {
      return AsyncValueView<List<Json>>(value: rows, onRetry: reload, data: (_) => const SizedBox.shrink());
    }
    final piles = pilesBySupplier(known, supplierOf);
    return RefreshIndicator(
      onRefresh: reload,
      child: piles.isEmpty
          ? ListView(children: [empty])
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 120),
              itemCount: piles.length,
              separatorBuilder: (_, _) => const SizedBox(height: Insets.md),
              itemBuilder: (_, index) => card(piles[index]),
            ),
    );
  }
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({
    required this.title,
    required this.rows,
    this.subtitle,
    this.alarm = false,
    this.action,
    this.button,
  });
  final String title;
  final String? subtitle;

  /// Something in it is late.
  final bool alarm;
  final Widget? action;
  final List<Widget> rows;
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.sm, Insets.xs),
          child: LayoutBuilder(
            builder: (context, box) => Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: context.text.bodySmall?.copyWith(
                        color: alarm ? context.status.danger : null,
                        fontWeight: alarm ? FontWeight.w700 : null,
                      ),
                    ),
                ]),
              ),
              // Wide words at large text must leave room for the name.
              if (action != null)
                ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45), child: action),
            ]),
          ),
        ),
        const Divider(height: 1),
        ...rows,
        if (button != null)
          Padding(padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm), child: button),
      ]),
    );
  }
}

/// One unit in a supplier's card. With a tick, tapping the row ticks it and the
/// arrow opens the unit; without, the row opens it.
class _UnitLine extends ConsumerWidget {
  const _UnitLine({required this.row, required this.state, this.late = false, this.ticked, this.onTick});
  final Json row;
  final String state;
  final bool late;
  final bool? ticked;
  final VoidCallback? onTick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() => showWarrantyStockSheet(context, ref, row);
    final tickable = ticked != null;
    return InkWell(
      onTap: tickable ? onTick : open,
      child: Padding(
        padding: EdgeInsets.only(left: tickable ? Insets.xs : Insets.lg, right: Insets.xs),
        child: Row(children: [
          if (tickable) Checkbox(value: ticked, onChanged: (_) => onTick?.call()),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.sm),
              child: UnitWords(row: row, state: state, late: late),
            ),
          ),
          IconButton(
            tooltip: context.l10n.details,
            icon: Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
            onPressed: open,
          ),
        ]),
      ),
    );
  }
}

/// What a unit is, its serial, and where it stands: the same three lines on
/// the piles and on the settle page.
class UnitWords extends StatelessWidget {
  const UnitWords({super.key, required this.row, this.state, this.late = false});
  final Json row;
  final String? state;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final detail = [row.strOrNull('serialNo'), row.strOrNull('issue')].nonNulls.join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(unitTitle(row), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      if (detail.isNotEmpty) Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
      if (state != null)
        Text(
          state!,
          style: context.text.labelMedium?.copyWith(
            color: late ? context.status.danger : context.palette.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
    ]);
  }
}

/// Write down that the shop will not send these units to a supplier, or, with
/// [keep] false, that they are to be sent after all.
Future<void> keepUnits(BuildContext context, WidgetRef ref, List<String> claimIds, {required bool keep}) async {
  var done = 0;
  final ok = await runTask(context, () async {
    while (done < claimIds.length) {
      final some = claimIds.skip(done).take(_perSend).toList();
      await ref.read(apiClientProvider).create('$_unitsPath/keep', {'claimIds': some, 'keep': keep});
      done += some.length;
    }
  });
  if (done > 0) ref.notifyChanged(claimChanges);
  if (ok && keep && context.mounted) showSuccess(context, context.l10n.wontSendDone);
}

// ── Sending ────────────────────────────────────────────────────────────────

/// Send [units] to a supplier in one go, then offer the list that travels with
/// them. A unit is a row of the register or a claim. [to] is who the shop
/// bought them from, when that is known; it can be changed here. Returns
/// whether they went.
Future<bool> sendUnitsSheet(BuildContext context, WidgetRef ref, List<Json> units, {SupplierRef? to}) async {
  final l10n = context.l10n;
  Future<SupplierRef?> pick(BuildContext from) async {
    final party = await pickParty(from, type: 'supplier', title: l10n.pickSupplier);
    return party == null ? null : (id: party.id, name: party.name);
  }

  final first = to ?? await pick(context);
  if (first == null || !context.mounted) return false;
  var supplier = first;
  final slip = TextEditingController();
  DateTime? expected;

  final confirmed = await showAppSheet<bool>(
    context,
    title: l10n.sendToSupplier,
    subtitle: units.length == 1 ? unitTitle(units.single) : l10n.sendCountTogether(formatQuantity(_unitsIn(units))),
    builder: (sheetContext) => StatefulBuilder(
      builder: (innerContext, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(
                supplier.name ?? l10n.supplier,
                style: innerContext.text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              onPressed: () async {
                final picked = await pick(innerContext);
                if (picked != null) setState(() => supplier = picked);
              },
              child: Text(l10n.changeSupplier),
            ),
          ]),
          const SizedBox(height: Insets.sm),
          DateField(
            label: l10n.expectedBack,
            value: expected,
            clearable: true,
            firstDate: DateTime.now().subtract(const Duration(days: 1)),
            onChanged: (value) => setState(() => expected = value),
          ),
          const SizedBox(height: Insets.md),
          AppTextField(controller: slip, label: l10n.supplierSlipNo, helperText: l10n.emptyIfNoNumber),
          const SizedBox(height: Insets.lg),
          FilledButton.icon(
            onPressed: () => Navigator.of(sheetContext).pop(true),
            icon: const Icon(AppIcons.purchase),
            label: Text(l10n.sendToSupplier),
          ),
        ]),
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return false;

  final ids = [for (final unit in units) unit.strOrNull('claimId') ?? unit.str('id')];
  final slipNo = slip.text.trim();
  var sent = 0;
  final ok = await runTask(context, () async {
    while (sent < ids.length) {
      final some = ids.skip(sent).take(_perSend).toList();
      await ref.read(apiClientProvider).create('$_unitsPath/send', {
        'supplierPartyId': supplier.id,
        'claimIds': some,
        if (slipNo.isNotEmpty) 'supplierClaimRef': slipNo,
        if (expected != null) 'expectedAt': expected!.toUtc().toIso8601String(),
      });
      sent += some.length;
    }
  });
  if (sent > 0) ref.notifyChanged(claimChanges);
  if (!ok || !context.mounted) return ok;
  await showUnitsList(
    context,
    title: l10n.sentCountTo(formatQuantity(_unitsIn(units)), supplier.name ?? l10n.supplier),
    hint: l10n.giveListWithGoods,
    units: units,
    supplier: supplier,
    slipNo: slipNo,
  );
  return true;
}

/// The list of goods on its way out: WhatsApp, print or share.
Future<void> showUnitsList(
  BuildContext context, {
  required String title,
  required List<Json> units,
  required SupplierRef? supplier,
  String? hint,
  String slipNo = '',
}) =>
    showAppSheet<void>(
      context,
      title: title,
      subtitle: hint,
      // Its own ref: the row it was opened from may be gone by now.
      builder: (_) => Consumer(builder: (context, ref, _) {
        final l10n = context.l10n;
        final file = 'warranty-${pdfFileSlug(supplier?.name ?? 'list')}.pdf';
        Future<Uint8List> build() {
          final store = ref.read(storeProvider);
          return buildWarrantyGoodsPdf(
            units,
            storeName: store?.name ?? 'Store',
            storeLogo: store?.logo,
            supplierName: supplier?.name,
            slipNo: slipNo.isEmpty ? units.map((u) => u.strOrNull('supplierClaimRef')).nonNulls.toSet().join(', ') : slipNo,
          );
        }

        Future<String?> phone() async {
          if (supplier == null) return null;
          try {
            return (await ref.read(apiClientProvider).getJson('/parties/${supplier.id}')).strOrNull('phone');
          } catch (_) {
            // WhatsApp then asks who to send it to.
            return null;
          }
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.lg),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FilledButton.icon(
              onPressed: () async {
                final number = await phone();
                if (!context.mounted) return;
                await sendPdfOnWhatsApp(context, ref, build: build, filename: file, phone: number);
              },
              icon: const Icon(AppIcons.whatsapp),
              label: Text(l10n.whatsApp),
            ),
            const SizedBox(height: Insets.sm),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Printing.layoutPdf(name: file, onLayout: (_) => build()),
                  icon: const Icon(AppIcons.print, size: 18),
                  label: Text(l10n.print),
                ),
              ),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final bytes = await runWithProgress(context, build);
                    if (bytes != null) await sharePdfBytes(bytes, file);
                  },
                  icon: const Icon(AppIcons.share, size: 18),
                  label: Text(l10n.share),
                ),
              ),
            ]),
          ]),
        );
      }),
    );

// ── Taking a step back ─────────────────────────────────────────────────────

/// Undo the last thing written about the unit on [row]: what the supplier did,
/// or that it was sent.
Future<void> undoSupplierStep(BuildContext context, WidgetRef ref, Json row) async {
  final l10n = context.l10n;
  final settled = row.str('status') == 'completed';
  final sure = await confirmAction(
    context,
    title: settled ? l10n.undoSupplierSaid : l10n.undoSent,
    message: settled ? l10n.undoSupplierSaidHint : l10n.undoSentHint,
  );
  if (!sure || !context.mounted) return;
  final claimId = row.strOrNull('claimId');
  final ok = await runTask(
    context,
    () => ref.read(apiClientProvider).create('$_unitsPath/undo', {
      if (claimId != null) 'claimId': claimId else 'purchaseReturnId': row.str('purchaseReturnId'),
    }),
    success: l10n.takenBack,
  );
  if (ok) ref.notifyChanged(claimChanges);
}
