import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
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
/// True once the memo is cancelled.
Future<bool> confirmAndCancelSale(
  BuildContext context,
  WidgetRef ref,
  Sale sale, {
  List<String> consequences = const [],
}) async {
  final reason = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CancelSaleSheet(invoice: sale.invoiceNumber, consequences: consequences),
  );
  if (reason == null || !context.mounted) return false;
  final done = await runTask(
    context,
    () => ref.read(apiClientProvider).post('/sales/${sale.id}/cancel', body: {if (reason.isNotEmpty) 'reason': reason}),
    success: context.l10n.saleCancelled,
  );
  if (done) ref.notifyChanged(['sales', 'items', 'parties', 'returns', 'payments', 'warranty']);
  return done;
}

/// Pops the reason typed (empty when none) on confirm, nothing on keep.
class _CancelSaleSheet extends StatefulWidget {
  const _CancelSaleSheet({required this.invoice, required this.consequences});

  final String invoice;
  final List<String> consequences;

  @override
  State<_CancelSaleSheet> createState() => _CancelSaleSheetState();
}

class _CancelSaleSheetState extends State<_CancelSaleSheet> {
  final _reason = TextEditingController();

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
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  Navigator.pop(context, _reason.text.trim());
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
