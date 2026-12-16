import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/sms_text.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';
import 'sms_actions.dart';
import 'sms_providers.dart';

/// "Due reminder" on a customer who owes money: text them, and see what was
/// sent before.
///
/// Hidden unless this member may send (`parties:update`), the store has the
/// reminder switched on and the server has gateway credentials — a button
/// that can only fail is worse than no button. A customer with no usable
/// phone number keeps the card but not the button, and says why.
class PartyDueSmsCard extends ConsumerWidget {
  const PartyDueSmsCard({super.key, required this.party});
  final Party party;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    if (!party.paysShop || party.balance <= 0 || !(store?.can('parties', 'update') ?? false)) {
      return const SizedBox.shrink();
    }
    final settings = ref.watch(smsSettingsProvider);
    if (!(settings.value?.canSend('due_reminder') ?? false)) return const SizedBox.shrink();

    final l10n = context.l10n;
    final recipient = smsRecipient(party.phone);
    final history = ref.watch(partySmsMessagesProvider(party.id));
    final last = history.value?.firstOrNull;

    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: SectionCard(
        title: l10n.smsDueReminderSection,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              last == null
                  ? l10n.smsNeverSent
                  : last.delivered
                      ? l10n.smsLastSent(timeAgo(last.createdAt))
                      : l10n.smsLastFailed(timeAgo(last.createdAt)),
              style: context.text.bodySmall?.copyWith(
                color: last != null && !last.delivered ? context.status.danger : context.palette.muted,
              ),
            ),
            if (last != null && !last.delivered && last.errorMessage != null) ...[
              const SizedBox(height: 2),
              Text(last.errorMessage!, style: context.text.labelSmall?.copyWith(color: context.palette.subtle)),
            ],
            const SizedBox(height: Insets.md),
            FilledButton.icon(
              onPressed: recipient.ok
                  ? () => sendSms(
                        context,
                        ref,
                        SmsTarget.dueReminder(partyId: party.id, partyName: party.name),
                      )
                  : null,
              icon: const Icon(AppIcons.sms),
              label: Text(l10n.smsSendButton),
            ),
            if (!recipient.ok) ...[
              const SizedBox(height: Insets.xs),
              Text(
                recipient.problem == PhoneProblem.missing ? l10n.smsBlockedPhoneMissing : l10n.smsBlockedPhoneInvalid,
                style: context.text.labelSmall?.copyWith(color: context.status.warning),
              ),
            ],
            if ((history.value?.length ?? 0) > 0) ...[
              const SizedBox(height: Insets.xs),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => showSmsHistorySheet(context, party: party),
                  child: Text(l10n.smsHistoryLink(history.value!.length)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Every message this party was sent, with what it cost and how it ended.
Future<void> showSmsHistorySheet(BuildContext context, {required Party party}) async {
  await showAppSheet<void>(
    context,
    title: context.l10n.smsHistoryTitle,
    subtitle: party.name,
    builder: (sheetContext) => SmsHistoryList(partyId: party.id),
  );
}

class SmsHistoryList extends ConsumerWidget {
  const SmsHistoryList({super.key, required this.partyId});
  final String partyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: ref.watch(partySmsMessagesProvider(partyId)).when(
            loading: () => const SkeletonBox(height: 120),
            error: (error, _) => ErrorView(error: error, compact: true),
            data: (rows) => rows.isEmpty
                ? Text(l10n.smsNeverSent, style: context.text.bodyMedium)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final row in rows) SmsMessageTile(message: row)],
                  ),
          ),
    );
  }
}

/// One sent message: which kind it was, when, by whom, what it said and cost.
class SmsMessageTile extends StatelessWidget {
  const SmsMessageTile({super.key, required this.message});
  final SmsMessageLog message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kindLabel = switch (message.kind) {
      'sale_due' || 'sale_due_dated' => l10n.smsEventSaleDue,
      'sale_installment' => l10n.smsEventSaleInstallment,
      'installment_due' => l10n.smsEventInstallment,
      'warranty_ready' => l10n.smsEventWarrantyReady,
      'sale_paid' => l10n.smsEventSalePaid,
      'payment_received' => l10n.smsEventPayment,
      _ => l10n.smsEventDueReminder,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.sm),
      child: AppCard(
        padding: const EdgeInsets.all(Insets.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  kindLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              StatusChip(
                message.status,
                label: switch (message.status) {
                  'sent' => l10n.smsStatusSent,
                  'simulated' => l10n.smsStatusSimulated,
                  _ => l10n.smsStatusFailed,
                },
                tone: message.delivered ? Tone.success : Tone.danger,
                dense: true,
              ),
            ]),
            const SizedBox(height: Insets.xs),
            Text(message.body, style: context.text.bodySmall),
            const SizedBox(height: Insets.xs),
            Text(
              [
                formatDateTime(message.createdAt),
                l10n.smsPartCount(message.segments),
                message.toDisplay,
                ?message.sentByName,
              ].join(' · '),
              style: context.text.labelSmall?.copyWith(color: context.palette.subtle),
            ),
            if (message.errorMessage != null) ...[
              const SizedBox(height: Insets.xs),
              Text(message.errorMessage!, style: context.text.labelSmall?.copyWith(color: context.status.danger)),
            ],
          ],
        ),
      ),
    );
  }
}
