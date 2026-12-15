import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import 'paddy_math.dart';

// Buying from a farmer in a paddy shop (docs/SHOP_TYPES.md, NEXT_TASKS ১৭):
// the weighing a purchase line carries, and how it reads on the bill. The
// purchase itself is the ordinary one (lib/features/purchases).

/// Gross weight, what was deducted, net weight and the amount, one under the
/// other, as the farmer's memo shows them.
class PaddyWeighSummary extends StatelessWidget {
  const PaddyWeighSummary({super.key, required this.weighed, required this.ratePerMaund, required this.maundKg, this.bags = 0});

  final PaddyWeighed weighed;
  final Money ratePerMaund;
  final double maundKg;
  final int bags;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final w = weighed;
    final parts = paddyDeductionParts(l10n, w);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      KeyValueRow(l10n.paddyGrossWeight, [l10n.paddyKgOnly(formatQuantity(w.grossKg)), if (bags > 0) l10n.paddyBagsCount(formatNumber(bags))].join(' · ')),
      if (w.deductKg > 0) KeyValueRow(l10n.paddyDeduction, ['- ${l10n.paddyKgOnly(formatQuantity(w.deductKg))}', if (parts.isNotEmpty) '($parts)'].join(' ')),
      KeyValueRow(l10n.paddyNetWeight, '${l10n.paddyKgOnly(formatQuantity(w.netKg))} · ${formatMaunds(l10n, w.netKg, maundKg)}'),
      KeyValueRow(l10n.paddyRatePerMaund, formatMoney(ratePerMaund)),
      KeyValueRow(l10n.paddyAmount, formatMoney(w.amount), emphasize: true),
    ]);
  }
}

/// What the weigh sheet answers: the new weighing, or that the line goes.
typedef PaddyWeighResult = ({PaddyWeigh? weigh, bool remove});

/// The weighing of one purchase line: gross weight, bags and the cut for
/// each, the cut per maund (and by percent once the shop switched it on),
/// and the maund rate, with the net weight and amount worked out as typed.
Future<PaddyWeighResult?> showPaddyWeighSheet(
  BuildContext context, {
  required String title,
  required PaddyWeigh initial,
  required double maundKg,
  required bool percent,
}) {
  return showAppSheet<PaddyWeighResult>(
    context,
    title: title,
    subtitle: context.l10n.paddyWeighTitle,
    builder: (_) => _WeighForm(initial: initial, maundKg: maundKg, percent: percent),
  );
}

class _WeighForm extends StatefulWidget {
  const _WeighForm({required this.initial, required this.maundKg, required this.percent});

  final PaddyWeigh initial;
  final double maundKg;
  final bool percent;

  @override
  State<_WeighForm> createState() => _WeighFormState();
}

class _WeighFormState extends State<_WeighForm> {
  late final _gross = TextEditingController(text: quantityFieldText(widget.initial.grossKg));
  late final _bags = TextEditingController(text: widget.initial.bags == 0 ? '' : '${widget.initial.bags}');
  late final _bagDeduct = TextEditingController(text: quantityFieldText(widget.initial.bagDeductKg));
  late final _maundDeduct = TextEditingController(text: quantityFieldText(widget.initial.maundDeductKg));
  late final _percent = TextEditingController(text: quantityFieldText(widget.initial.deductPercent));
  late final _rate = TextEditingController(text: moneyFieldText(widget.initial.ratePerMaund));

  PaddyWeigh get _weigh => PaddyWeigh(
        grossKg: parseQuantity(_gross.text) ?? 0,
        bags: parseWholeNumber(_bags.text) ?? 0,
        bagDeductKg: parseQuantity(_bagDeduct.text) ?? 0,
        maundDeductKg: parseQuantity(_maundDeduct.text) ?? 0,
        deductPercent: widget.percent ? (parseQuantity(_percent.text) ?? 0) : 0,
        ratePerMaund: parseMoney(_rate.text),
      );

  @override
  void dispose() {
    for (final c in [_gross, _bags, _bagDeduct, _maundDeduct, _percent, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() {
    final weigh = _weigh;
    final weighed = weigh.weighed(widget.maundKg);
    if (weigh.grossKg <= 0) return showInfo(context, context.l10n.paddyAddWeight);
    if (weighed.netKg <= 0) return showInfo(context, context.l10n.paddyNothingLeft);
    Navigator.of(context).pop((weigh: weigh, remove: false));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final weigh = _weigh;
    void changed(Object _) => setState(() {});
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.sm, Insets.xl, Insets.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QtyField(key: const Key('paddy-gross'), controller: _gross, label: l10n.paddyGrossWeight, suffixText: l10n.paddyKg, onChanged: changed, isRequired: true),
          const SizedBox(height: Insets.md),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: IntField(key: const Key('paddy-bags'), controller: _bags, label: l10n.paddyBags, onChanged: changed)),
            const SizedBox(width: Insets.md),
            Expanded(child: QtyField(key: const Key('paddy-bag-deduct'), controller: _bagDeduct, label: l10n.paddyBagDeduct, suffixText: l10n.paddyKg, onChanged: changed)),
          ]),
          const SizedBox(height: Insets.md),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: QtyField(key: const Key('paddy-maund-deduct'), controller: _maundDeduct, label: l10n.paddyMaundDeduct, suffixText: l10n.paddyKg, onChanged: changed)),
            if (widget.percent) ...[
              const SizedBox(width: Insets.md),
              Expanded(child: QtyField(key: const Key('paddy-percent'), controller: _percent, label: l10n.paddyPercentDeduct, suffixText: '%', onChanged: changed)),
            ],
          ]),
          const SizedBox(height: Insets.md),
          MoneyField(key: const Key('paddy-rate'), controller: _rate, label: l10n.paddyRatePerMaund, onChanged: changed, textInputAction: TextInputAction.done, isRequired: true),
          const SizedBox(height: Insets.md),
          AppCard(
            flat: true,
            padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.xs),
            child: PaddyWeighSummary(weighed: weigh.weighed(widget.maundKg), ratePerMaund: weigh.ratePerMaund, maundKg: widget.maundKg, bags: weigh.bags),
          ),
          const SizedBox(height: Insets.lg),
          Row(children: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop((weigh: null, remove: true)),
              style: TextButton.styleFrom(foregroundColor: context.status.danger),
              icon: const Icon(AppIcons.delete, size: 18),
              label: Text(l10n.remove),
            ),
            const Spacer(),
            FilledButton(key: const Key('paddy-weigh-done'), onPressed: _done, child: Text(l10n.done)),
          ]),
        ],
      ),
    );
  }
}

/// One weighed line on the purchase form: the variety, its weights and the
/// amount. Tapping it opens the weighing again.
class PaddyPurchaseLineCard extends StatelessWidget {
  const PaddyPurchaseLineCard({super.key, required this.name, required this.weigh, required this.maundKg, required this.onTap});

  final String name;
  final PaddyWeigh weigh;
  final double maundKg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final w = weigh.weighed(maundKg);
    final empty = weigh.grossKg <= 0;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Insets.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
          Icon(AppIcons.edit, size: 14, color: empty ? context.status.warning : context.palette.subtle),
        ]),
        if (empty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(l10n.paddyAddWeight, style: context.text.bodySmall?.copyWith(color: context.status.warning, fontWeight: FontWeight.w700)),
          )
        else
          PaddyWeighSummary(weighed: w, ratePerMaund: weigh.ratePerMaund, maundKg: maundKg, bags: weigh.bags),
      ]),
    );
  }
}
