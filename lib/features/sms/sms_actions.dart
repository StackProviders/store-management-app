import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/sms_text.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import 'send_sms_sheet.dart';
import 'sms_providers.dart';

/// Opens the preview sheet for [target] and reports the outcome.
///
/// The one entry point: the party card, the parties list, the sale success
/// sheet and the payment form all come through here, so a message is always
/// previewed and confirmed before it is sent and always reported the same way.
Future<SmsMessageLog?> sendSms(BuildContext context, WidgetRef ref, SmsTarget target) async {
  final sent = await showSendSmsSheet(context, target: target);
  if (sent == null || !context.mounted) return null;
  // A send in the server's dry-run mode is recorded but never left the
  // server; saying "sent" would be a lie.
  showSuccess(context, sent.status == 'simulated' ? context.l10n.smsSimulated : context.l10n.smsSent);
  return sent;
}

/// Whether this store would text a customer about [kind] right now.
///
/// Checked before offering the action, so the shop owner is never shown a
/// button whose only outcome is an explanation. It *awaits* the settings
/// rather than reading whatever is cached: the POS has never watched them, so
/// a synchronous read there is always empty and the message would never be
/// offered after a sale. A settings request that fails answers false — the
/// sale is already saved, and this is not the place to raise it.
Future<bool> smsAvailable(WidgetRef ref, {required String kind, required String? phone}) async {
  if (!smsRecipient(phone).ok) return false;
  try {
    return (await ref.read(smsSettingsProvider.future)).canSend(kind);
  } catch (_) {
    return false;
  }
}

/// Sends the message the store already worded, with no preview step.
///
/// For the switch at the counter: the cashier opted in *before* confirming,
/// so stopping them again to approve the text would be rude. The server
/// renders it from the store's template, as it does for the preview.
///
/// Returns true when it went. A failure is reported with the gateway's own
/// reason and nothing else happens — the sale or payment is already saved,
/// and this was only a message about it.
Future<bool> sendSmsNow(BuildContext context, WidgetRef ref, SmsTarget target) async {
  final sent = await runWithProgress<SmsMessageLog>(
    context,
    () async => SmsMessageLog.fromJson(
      Json.from(
        await ref.read(apiClientProvider).create(
              target.sendPath,
              const <String, dynamic>{},
              idempotencyKey: ApiClient.newIdempotencyKey(),
            ) as Map,
      ),
    ),
  );
  if (sent == null || !context.mounted) return false;
  ref.notifyChanged(['parties']);
  showSuccess(context, sent.status == 'simulated' ? context.l10n.smsSimulated : context.l10n.smsSent);
  return true;
}

/// After a sale or a payment is saved: offer to tell the customer.
///
/// Best-effort and after the fact. The transaction is already committed, this
/// is a separate request, and dismissing the sheet changes nothing — so a
/// gateway that is down or an SMS balance that has run out can never fail or
/// undo the work at the counter.
Future<void> offerTransactionSms(
  BuildContext context,
  WidgetRef ref, {
  required SmsTarget target,
  required String? phone,
}) async {
  if (!await smsAvailable(ref, kind: target.kind, phone: phone)) return;
  if (!context.mounted) return;
  await sendSms(context, ref, target);
}
