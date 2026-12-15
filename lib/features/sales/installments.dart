import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/installment_terms.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import 'sale_detail_screen.dart' show saleDetailProvider;

// Sales on installments (plan step 5, ঠ১০–ঠ১২; NEXT_TASKS ১৮).

String _frequencyLabel(AppLocalizations l10n, String frequency) => switch (frequency) {
      'daily' => l10n.freqDaily,
      'weekly' => l10n.freqWeekly,
      _ => l10n.freqMonthly,
    };

// ── Agreeing on the terms ─────────────────────────────────────────────────

/// How often, how many, the extra and the first day, and the one line that
/// says what it comes to for what is [due].
class InstallmentFields extends StatefulWidget {
  const InstallmentFields({super.key, required this.terms, required this.due, required this.onChanged});
  final InstallmentTerms terms;
  final Money due;
  final ValueChanged<InstallmentTerms> onChanged;

  @override
  State<InstallmentFields> createState() => _InstallmentFieldsState();
}

class _InstallmentFieldsState extends State<InstallmentFields> {
  late final _count = TextEditingController(text: '${widget.terms.count}');
  late final _extra = TextEditingController(text: moneyFieldText(widget.terms.extra));

  @override
  void dispose() {
    _count.dispose();
    _extra.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: widget.terms.first, firstDate: now, lastDate: DateTime(now.year + 2));
    if (picked != null) widget.onChanged(widget.terms.copyWith(firstDay: picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final terms = widget.terms;
    final plan = previewPlan(widget.due, terms.count, terms.extra, terms.percent);
    final count = formatNumber(plan.count);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceChips<String>(
          options: installmentFrequencies,
          selected: terms.frequency,
          label: (f) => _frequencyLabel(l10n, f),
          onSelected: (f) {
            final next = terms.every(f);
            if (next.count != terms.count) _count.text = '${next.count}';
            widget.onChanged(next);
          },
        ),
        const SizedBox(height: Insets.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: IntField(controller: _count, label: l10n.installmentMonths, onChanged: (v) => widget.onChanged(terms.copyWith(count: v))),
            ),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDay,
                icon: const Icon(AppIcons.calendar, size: 18),
                label: Text(l10n.firstInstallment(formatDateShort(terms.first)), textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: terms.percent
                  ? QtyField(controller: _extra, label: l10n.serviceChargeOptional, suffixText: '%', onChanged: (v) => widget.onChanged(terms.copyWith(extra: v)))
                  : MoneyField(controller: _extra, label: l10n.serviceChargeOptional, onChanged: (v) => widget.onChanged(terms.copyWith(extra: v))),
            ),
            const SizedBox(width: Insets.sm),
            ChoiceChips<bool>(
              options: const [true, false],
              selected: terms.percent,
              label: (v) => v ? '%' : '৳',
              onSelected: (v) => widget.onChanged(terms.copyWith(percent: v)),
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        if (terms.valid)
          Text(
            plan.charge > 0
                ? l10n.installmentLineMore(count, formatMoney(plan.monthly), formatMoney(plan.financed), formatMoney(plan.charge))
                : l10n.installmentPreview(count, formatMoney(plan.monthly), formatMoney(plan.financed)),
            style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: context.colors.primary),
          )
        else
          Text(
            l10n.installmentCountRange(formatNumber(InstallmentTerms.maxCount)),
            style: context.text.bodyMedium?.copyWith(color: context.colors.error),
          ),
      ],
    );
  }
}

/// "On installments" at the till, off and folded away until it is switched
/// on. While on, its dates take the place of one promised payment date.
class InstallmentSection extends StatelessWidget {
  const InstallmentSection({super.key, required this.on, required this.onToggle, required this.terms, required this.due, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onToggle;
  final InstallmentTerms terms;
  final Money due;
  final ValueChanged<InstallmentTerms> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          secondary: IconTile(AppIcons.calendar, size: 36, color: context.colors.primary),
          title: Text(l10n.installmentSwitch, style: context.text.titleSmall),
          subtitle: Text(l10n.installmentSwitchHelp, style: context.text.bodySmall),
          value: on,
          onChanged: onToggle,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: on
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                  child: InstallmentFields(terms: terms, due: due, onChanged: onChanged),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Puts the rest of [sale] on installments, from its menu.
Future<void> startInstallments(BuildContext context, WidgetRef ref, Sale sale) => showAppSheet<void>(
      context,
      title: context.l10n.onInstallments,
      subtitle: '${sale.invoiceNumber} · ${context.l10n.dueAmount(formatMoney(sale.due))}',
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: _InstallmentForm(sale: sale),
      ),
    );

class _InstallmentForm extends ConsumerStatefulWidget {
  const _InstallmentForm({required this.sale});
  final Sale sale;

  @override
  ConsumerState<_InstallmentForm> createState() => _InstallmentFormState();
}

class _InstallmentFormState extends ConsumerState<_InstallmentForm> {
  final _key = IdempotencyKey();
  var _terms = const InstallmentTerms();

  Future<void> _save() async {
    final l10n = context.l10n;
    final body = {'saleId': widget.sale.id, ..._terms.toJson(chargeLabel: l10n.serviceChargeLine)};
    final result = await runWithProgress<Json>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).post('/modules/installments', body: body, idempotencyKey: _key.forBody(body)) as Map),
    );
    if (result == null || !mounted) return;
    ref.notifyChanged(['sales', 'parties']);
    ref.invalidate(saleDetailProvider(widget.sale.id));
    final warnings = result.strList('warnings');
    Navigator.pop(context);
    // A warning only, never a refusal (ঠ১২).
    if (warnings.isNotEmpty) {
      showInfo(context, [if (warnings.contains('no_nid')) l10n.warnNoNid, if (warnings.contains('no_guarantor')) l10n.warnNoGuarantor].join(' · '));
    } else {
      showSuccess(context, l10n.installmentsStarted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyValueRow(l10n.downPayment, formatMoney(widget.sale.receivedAmount)),
        const SizedBox(height: Insets.md),
        InstallmentFields(terms: _terms, due: widget.sale.due, onChanged: (v) => setState(() => _terms = v)),
        const SizedBox(height: Insets.lg),
        FilledButton(onPressed: _terms.valid ? _save : null, child: Text(l10n.startInstallments)),
      ],
    );
  }
}
