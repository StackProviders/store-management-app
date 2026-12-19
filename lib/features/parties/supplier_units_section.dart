import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import '../warranty/supplier_side.dart' show settlePath;

final supplierUnitsProvider = FutureProvider.autoDispose.family<Json, String>((ref, partyId) {
  ref.watch(changesProvider.select((c) => (c['returns'] ?? 0) + (c['warranty'] ?? 0) + (c['purchases'] ?? 0)));
  return ref.read(apiClientProvider).getJson('/purchase-returns/suppliers/$partyId');
});

/// The supplier side of the warranty loop on a supplier's page
/// (RETURNS_WARRANTY_PLAN.md §3.4): the units with them now, late ones first,
/// and how reliably they send replacements back. The server decides what is
/// late and what the rate is. A supplier that never had a replacement gets no
/// section, so an ordinary supplier's page stays short. It is this supplier's
/// share of Warranty stock, so a store with warranty off gets none either.
class SupplierUnitsSection extends ConsumerWidget {
  const SupplierUnitsSection({super.key, required this.partyId});
  final String partyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(warrantyProvider)) return const SizedBox.shrink();
    Widget section(Widget body) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionLabel(context.l10n.withThisSupplier, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
          body,
        ]);
    return ref.watch(supplierUnitsProvider(partyId)).when(
          // Most suppliers get no section at all: don't flash a placeholder.
          loading: () => const SizedBox.shrink(),
          error: (e, _) => section(ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(supplierUnitsProvider(partyId)))),
          data: (data) {
            final units = data.objList('units');
            if (units.isEmpty && data.integer('dueBack') == 0) return const SizedBox.shrink();
            return section(_SupplierUnitsCard(partyId: partyId, data: data, units: units));
          },
        );
  }
}

class _SupplierUnitsCard extends ConsumerWidget {
  const _SupplierUnitsCard({required this.partyId, required this.data, required this.units});
  final String partyId;
  final Json data;
  final List<Json> units;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final overdue = data.integer('overdue');
    final rate = data.intOrNull('recoveryRate');
    final canOpenClaims = ref.watch(storeProvider)?.can('warranty', 'read') ?? false;
    return SectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _Figure(value: formatNumber(data.integer('withSupplier')), label: l10n.unitsAtSupplier)),
          Expanded(child: _Figure(value: formatNumber(overdue), label: l10n.overdueLabel, color: overdue > 0 ? context.status.danger : null)),
          Expanded(child: _Figure(value: rate == null ? '—' : '${formatNumber(rate)}%', label: l10n.recoveryRate)),
        ]),
        const SizedBox(height: Insets.sm),
        Text(
          rate == null
              ? l10n.nothingDueBackYet
              : l10n.recoveredOfDue(formatNumber(data.integer('recovered')), formatNumber(data.integer('dueBack'))),
          style: context.text.bodySmall,
        ),
        const SizedBox(height: Insets.sm),
        const Divider(height: 1),
        if (units.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Insets.md),
            child: Text(l10n.nothingWithSupplier),
          )
        else ...[
          for (final unit in units) _UnitTile(unit: unit, canOpenClaim: canOpenClaims),
          if (ref.watch(storeProvider)?.can('purchase', 'create') ?? false) ...[
            const SizedBox(height: Insets.sm),
            FilledButton.icon(
              onPressed: () => context.push(settlePath(supplierId: partyId)),
              icon: const Icon(AppIcons.returnIn, size: 18),
              label: Text(l10n.writeWhatCame),
            ),
          ],
        ],
      ]),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label, this.color});
  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: color)),
      Text(label, maxLines: 2, style: context.text.labelSmall?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w600)),
    ]);
  }
}

/// One unit at the supplier. Opens the customer's claim when there is one (it
/// links on to the return), else the return.
class _UnitTile extends StatelessWidget {
  const _UnitTile({required this.unit, required this.canOpenClaim});
  final Json unit;
  final bool canOpenClaim;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final quantity = unit.qty('quantity', 1);
    final late = unit.boolean('overdue');
    final expected = unit.date('expectedAt');
    final claimId = unit.strOrNull('claimId');
    final returnId = unit.strOrNull('purchaseReturnId');
    final route = claimId != null && canOpenClaim
        ? '/warranty/claims/$claimId'
        : (returnId != null ? '/purchase-returns/$returnId' : null);
    final who = [
      unit.strOrNull('claimNumber') ?? unit.strOrNull('referenceNumber'),
      unit.strOrNull('customerName'),
      if (unit.strOrNull('serialNo') != null) context.l10n.serialNo(unit.str('serialNo')),
    ].whereType<String>().join(' · ');
    final when = [
      l10n.sentOn(formatDate(unit.date('sentAt'))),
      expected == null ? l10n.noExpectedDate : l10n.expectedOn(formatDate(expected)),
    ].join(' · ');
    return CopyOnHold(
      text: unit.strOrNull('serialNo'),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: IconTile(
          claimId != null ? AppIcons.warranty : AppIcons.returns,
          color: late ? context.status.danger : context.status.info,
          size: 38,
        ),
        // The late chip sits on the title line so the details keep the full width.
        title: Row(children: [
          Expanded(
            child: Text(
              quantity > 1 ? '${unit.str('itemName')} × ${formatQuantity(quantity)}' : unit.str('itemName'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (late) ...[
            const SizedBox(width: Insets.sm),
            StatusChip('overdue', label: l10n.daysLate(unit.integer('daysOverdue', 1)), tone: Tone.danger, dense: true),
          ],
        ]),
        subtitle: Text([if (who.isNotEmpty) who, when].join('\n')),
        isThreeLine: who.isNotEmpty,
        onTap: route == null ? null : () => context.push(route),
      ),
    );
  }
}
