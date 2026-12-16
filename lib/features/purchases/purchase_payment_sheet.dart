import 'dart:math' as math;

import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

/// What was settled with the supplier in [PurchasePaymentSheet].
class PurchasePaymentResult {
  const PurchasePaymentResult({required this.paid, required this.method, this.fromAdvance = 0});

  /// Paid now, never more than the bill: change the supplier hands back is
  /// not a payment.
  final Money paid;

  /// How it was paid (`cash`, `bkash`… — `paymentMethods`).
  final String method;

  /// Paid from what the shop had already given this supplier, on top of
  /// [paid] (NEXT_TASKS ২৩). Sent as `useAdvance`.
  final Money fromAdvance;
}

/// "Pay supplier": the last step of receiving stock, laid out like the sale
/// checkout. The bill is taken as paid in full unless the shop says
/// otherwise, because most stock is paid for on delivery; what is left
/// unpaid is spelled out before anything is saved.
Future<PurchasePaymentResult?> showPurchasePayment(
  BuildContext context, {
  required Money total,
  required Money initialPaid,
  required String initialMethod,
  required bool hasSupplier,
  required String actionLabel,
  Money advance = 0,
  bool fromCustomer = false,
}) {
  return showAppModal<PurchasePaymentResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => PurchasePaymentSheet(
      total: total,
      initialPaid: initialPaid,
      initialMethod: initialMethod,
      hasSupplier: hasSupplier,
      actionLabel: actionLabel,
      advance: advance,
      fromCustomer: fromCustomer,
    ),
  );
}

class PurchasePaymentSheet extends StatefulWidget {
  const PurchasePaymentSheet({
    super.key,
    required this.total,
    required this.initialPaid,
    required this.initialMethod,
    required this.hasSupplier,
    required this.actionLabel,
    this.advance = 0,
    this.fromCustomer = false,
  });

  final Money total;
  final Money initialPaid;
  final String initialMethod;

  /// Without a supplier, what is left unpaid lands on no one's account.
  final bool hasSupplier;

  /// "Receive stock" for a new purchase, "Save" for an edit.
  final String actionLabel;

  /// What this bill can be paid from the money already given to the
  /// supplier (`GET /parties/:id/advance`); 0 shows nothing.
  final Money advance;

  /// Bought from a customer rather than a supplier (NEXT_TASKS ৩২): only the
  /// words change.
  final bool fromCustomer;

  @override
  State<PurchasePaymentSheet> createState() => _PurchasePaymentSheetState();
}

class _PurchasePaymentSheetState extends State<PurchasePaymentSheet> {
  late String _method = normalizePaymentMethod(widget.initialMethod).isEmpty ? 'cash' : normalizePaymentMethod(widget.initialMethod);
  /// The shop paid ahead for this: on unless it is turned off, as at the till.
  late bool _useAdvance = widget.advance > 0;
  Money get _fromAdvance => _useAdvance ? math.min(widget.advance, widget.total) : 0;

  /// What is left to hand over once the advance has paid its part.
  Money get _toPay => roundMoney(widget.total - _fromAdvance);

  late final _paid = TextEditingController(text: moneyFieldText(math.min(widget.initialPaid, _toPay)));

  @override
  void dispose() {
    _paid.dispose();
    super.dispose();
  }

  void _setPaid(Money value) => setState(() => _paid.text = moneyFieldText(value));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paid = parseMoney(_paid.text);
    final toPay = _toPay;
    final back = roundMoney(paid - toPay);
    final owed = roundMoney(toPay - paid);
    return Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(context).bottom + Insets.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.fromCustomer ? l10n.payCustomer : l10n.paySupplier, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: Insets.md),
            HeroCard(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md + 2),
              radius: Radii.lg,
              child: Row(children: [
                Text(l10n.total, style: context.text.labelLarge?.copyWith(color: Colors.white.withValues(alpha: 0.8))),
                const Spacer(),
                MoneyText(widget.total, style: context.text.headlineSmall?.copyWith(color: Colors.white), weight: FontWeight.w800),
              ]),
            ),
            if (widget.advance > 0) ...[
              const SizedBox(height: Insets.md),
              AdvanceCard(
                held: widget.advance,
                used: _fromAdvance,
                on: _useAdvance,
                onChanged: (v) => setState(() {
                  _useAdvance = v;
                  _paid.text = moneyFieldText(_toPay);
                }),
              ),
            ],
            const SizedBox(height: Insets.lg),
            ChoiceChips<String>(
              options: paymentMethods,
              selected: _method,
              label: paymentMethodLabel,
              icon: paymentMethodIcon,
              logo: paymentMethodLogo,
              onSelected: (v) => setState(() => _method = v),
            ),
            const SizedBox(height: Insets.lg),
            MoneyField(controller: _paid, label: l10n.paidNow, onChanged: (_) => setState(() {})),
            const SizedBox(height: Insets.sm),
            Wrap(spacing: Insets.sm, children: [
              ActionChip(label: Text(l10n.paidInFull), onPressed: () => _setPaid(toPay)),
              ActionChip(label: Text(l10n.statusUnpaid), onPressed: () => _setPaid(0)),
            ]),
            const SizedBox(height: Insets.md),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: back > 0
                  ? CheckoutNote(
                      key: const ValueKey('back'),
                      icon: AppIcons.coins,
                      color: context.status.success,
                      text: widget.fromCustomer ? l10n.changeBackFromCustomer(formatMoney(back)) : l10n.changeBackFromSupplier(formatMoney(back)),
                    )
                  : owed > 0
                      ? CheckoutNote(
                          key: ValueKey('owed$owed'),
                          icon: AppIcons.due,
                          color: paid > 0 ? context.status.warning : context.status.danger,
                          text: !widget.hasSupplier
                              ? l10n.addSupplierToTrackDue(formatMoney(owed))
                              : widget.fromCustomer
                                  ? l10n.owedToCustomer(formatMoney(owed))
                                  : l10n.owedToSupplier(formatMoney(owed)),
                        )
                      : const SizedBox.shrink(),
            ),
            const SizedBox(height: Insets.xl),
            GradientButton(
              onPressed: () => Navigator.pop(
                context,
                PurchasePaymentResult(paid: roundMoney(paid.clamp(0, toPay)), method: _method, fromAdvance: _fromAdvance),
              ),
              icon: AppIcons.check,
              label: widget.actionLabel,
            ),
          ],
        ),
      ),
    );
  }
}
