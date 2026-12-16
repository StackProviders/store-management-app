import 'dart:math' as math;

import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

/// Cancels [sale] once the user confirms, with a reason if they give one
/// (plan answer ঘ৮). Memos are never deleted: this one stays in the list
/// marked cancelled, and the server takes its goods back into stock and puts
/// the customer's balance right. [consequences] are extra lines for the
/// sheet, such as the returns and claims that are undone with it.
///
/// Money already taken on it (plan step 4গ) was either paid back, which
/// comes out of the canceller's cash at their cash close, or left with the
/// shop as the customer's advance. A walk-in customer has no account, so
/// theirs is paid back and the sheet only says so.
///
/// What the customer's own advance paid on the memo is not part of that
/// question (NEXT_TASKS ২৩): no money was taken for it, so the server gives
/// it back to their advance and the sheet says so.
///
/// True once the memo is cancelled.
Future<bool> confirmAndCancelSale(
  BuildContext context,
  WidgetRef ref,
  Sale sale, {
  List<String> consequences = const [],
}) async {
  // A list row does not say what the advance paid; the memo itself does.
  final fromAdvance = sale.takenOnCancel > 0 && !sale.isWalkIn ? await _paidFromAdvance(ref, sale) : 0.0;
  final taken = roundMoney(sale.takenOnCancel - fromAdvance);
  if (!context.mounted) return false;
  final answer = await showAppModal<_CancelAnswer>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CancelSaleSheet(
      invoice: sale.invoiceNumber,
      consequences: consequences,
      taken: taken,
      fromAdvance: fromAdvance,
      walkIn: sale.isWalkIn,
    ),
  );
  if (answer == null || !context.mounted) return false;
  final done = await runTask(
    context,
    () => ref.read(apiClientProvider).post('/sales/${sale.id}/cancel', body: {
      if (answer.reason.isNotEmpty) 'reason': answer.reason,
      if (taken > 0) 'refunded': answer.refunded,
    }),
    success: context.l10n.saleCancelled,
  );
  if (done) ref.notifyChanged(['sales', 'items', 'parties', 'returns', 'payments', 'warranty']);
  return done;
}

/// How much of [sale] the customer's advance paid, read fresh. Nothing when
/// it cannot be read: the server still gives it back, the sheet just asks
/// about the whole amount.
Future<Money> _paidFromAdvance(WidgetRef ref, Sale sale) async {
  if (sale.paidFromAdvance > 0) return math.min(sale.paidFromAdvance, sale.takenOnCancel);
  try {
    final json = await ref.read(apiClientProvider).getJson('/sales/${sale.id}', cache: false);
    return math.min(roundMoney((json['paidFromAdvance'] as num?)?.toDouble() ?? 0), sale.takenOnCancel);
  } on Object {
    return 0;
  }
}

/// What the cancel sheet was told: the reason (empty when none), and whether
/// money taken on the memo was paid back.
typedef _CancelAnswer = ({String reason, bool refunded});

/// Pops a [_CancelAnswer] on confirm, nothing on keep.
class _CancelSaleSheet extends StatefulWidget {
  const _CancelSaleSheet({
    required this.invoice,
    required this.consequences,
    required this.taken,
    required this.fromAdvance,
    required this.walkIn,
  });

  final String invoice;
  final List<String> consequences;

  /// Money taken on the memo itself; 0 asks nothing about money.
  final Money taken;

  /// What the customer's advance paid on it: goes back there, said not asked.
  final Money fromAdvance;
  final bool walkIn;

  @override
  State<_CancelSaleSheet> createState() => _CancelSaleSheetState();
}

class _CancelSaleSheetState extends State<_CancelSaleSheet> {
  final _reason = TextEditingController();

  /// Paid back, or kept as the customer's advance. Asked, not assumed, when
  /// the customer has an account (plan answer 4গ).
  bool? _refunded;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      // Keeps the reason field above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconTile(AppIcons.warning, color: context.colors.error, size: 52),
              ),
              const SizedBox(height: Insets.lg),
              Text(l10n.cancelSaleTitle(widget.invoice), style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: Insets.sm),
              Text(
                [l10n.cancelSaleBody, ...widget.consequences].join('\n\n'),
                style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
              ),
              if (widget.fromAdvance > 0) ...[
                const SizedBox(height: Insets.lg),
                _MoneyNote(text: l10n.advanceGoesBack(formatMoney(widget.fromAdvance)), icon: AppIcons.wallet, good: true),
              ],
              if (widget.taken > 0) ...[
                const SizedBox(height: Insets.lg),
                if (widget.walkIn)
                  _MoneyNote(text: l10n.cancelWalkInRefund(formatMoney(widget.taken)))
                else ...[
                  Text(l10n.cancelMoneyQuestion(formatMoney(widget.taken)), style: context.text.titleSmall),
                  RadioGroup<bool>(
                    groupValue: _refunded,
                    onChanged: (value) => setState(() => _refunded = value),
                    child: Column(children: [
                      RadioListTile<bool>(
                        value: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.cancelRefundedYes),
                        subtitle: Text(l10n.cancelRefundedYesHint),
                      ),
                      RadioListTile<bool>(
                        value: false,
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.cancelRefundedNo),
                        subtitle: Text(l10n.cancelRefundedNoHint),
                      ),
                    ]),
                  ),
                ],
              ],
              const SizedBox(height: Insets.lg),
              AppTextField(
                controller: _reason,
                label: l10n.cancelReasonOptional,
                maxLines: 2,
                textInputAction: TextInputAction.done,
                inputFormatters: [LengthLimitingTextInputFormatter(300)],
              ),
              const SizedBox(height: Insets.xl),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError),
                // With money taken from a customer who has an account, the
                // answer about it comes first.
                onPressed: widget.taken > 0 && !widget.walkIn && _refunded == null
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        Navigator.pop<_CancelAnswer>(context, (reason: _reason.text.trim(), refunded: _refunded ?? true));
                      },
                child: Text(l10n.cancelSale),
              ),
              const SizedBox(height: Insets.sm),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.keepSale),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What happens to money without a choice (a walk-in customer's is paid
/// back, an advance goes back to the advance): said, not asked.
class _MoneyNote extends StatelessWidget {
  const _MoneyNote({required this.text, this.icon, this.good = false});
  final String text;
  final IconData? icon;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final tone = good ? context.status.success : context.status.warning;
    return Container(
      padding: const EdgeInsets.all(Insets.md),
      decoration: BoxDecoration(color: tone.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(Radii.md)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon ?? AppIcons.cash, color: tone, size: 22),
        const SizedBox(width: Insets.md),
        Expanded(child: Text(text, style: context.text.bodyMedium)),
      ]),
    );
  }
}
