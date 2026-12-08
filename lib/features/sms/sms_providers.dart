import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/providers.dart';

/// `GET /sms/settings` — which customer messages this store sends, how each is
/// worded, and whether the server has gateway credentials (API_CONTRACT §15).
final smsSettingsProvider = FutureProvider.autoDispose<SmsSettings>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['store'] ?? 0));
  return SmsSettings.fromJson(await ref.read(apiClientProvider).getJson('/sms/settings'));
});

/// What the server would send, and what it would cost
/// (`GET /sms/parties|sales|payments/:id/preview`).
///
/// The language is part of the key, so switching English / বাংলা in the sheet
/// fetches that template's resolved text rather than guessing at it on the
/// phone. [path] is the target's preview path ([SmsTarget]).
final smsPreviewProvider =
    FutureProvider.autoDispose.family<SmsPreview, ({String path, String? language})>((ref, args) async {
  ref.watch(changesProvider.select((c) => (c['parties'] ?? 0) + (c['store'] ?? 0) + (c['sales'] ?? 0) + (c['payments'] ?? 0)));
  return SmsPreview.fromJson(
    await ref.read(apiClientProvider).getJson(args.path, query: {'language': ?args.language}),
  );
});

/// `GET /sms/parties/:id/messages` — every message this party was sent,
/// newest first. The party screen reads the first row as "last sent".
final partySmsMessagesProvider =
    FutureProvider.autoDispose.family<List<SmsMessageLog>, String>((ref, partyId) async {
  ref.watch(changesProvider.select((c) => c['parties'] ?? 0));
  final rows = await ref.read(apiClientProvider).getList('/sms/parties/$partyId/messages', query: {'limit': 20});
  return rows.map(SmsMessageLog.fromJson).toList();
});

/// What a message is about: where to preview it and where to send it.
///
/// A due reminder is about a customer's running balance; the other two are
/// about one saved transaction, and are sent from their own request after it
/// is committed, so a gateway failure can never touch a sale or a payment.
class SmsTarget {
  const SmsTarget({
    required this.kind,
    required this.partyId,
    required this.partyName,
    required this.previewPath,
    required this.sendPath,
  });

  /// A customer's outstanding balance, chased from their page.
  factory SmsTarget.dueReminder({required String partyId, required String partyName}) => SmsTarget(
        kind: 'due_reminder',
        partyId: partyId,
        partyName: partyName,
        previewPath: '/sms/parties/$partyId/preview',
        sendPath: '/sms/parties/$partyId/due-reminder',
      );

  /// One saved invoice. [kind] is this app's expectation — `sale_due` when it
  /// left a balance, `sale_paid` when it did not — used to decide whether to
  /// offer the message at all. The server decides for real and says so in the
  /// preview.
  factory SmsTarget.sale({
    required String saleId,
    required String partyId,
    required String partyName,
    required bool paidInFull,
  }) =>
      SmsTarget(
        kind: paidInFull ? 'sale_paid' : 'sale_due',
        partyId: partyId,
        partyName: partyName,
        previewPath: '/sms/sales/$saleId/preview',
        sendPath: '/sms/sales/$saleId/notify',
      );

  /// The day a customer promised to settle a memo: sent only when someone in
  /// the shop taps Send on that day's notification (plan answer ঘ১০).
  factory SmsTarget.dueToday({
    required String saleId,
    required String partyId,
    required String partyName,
  }) =>
      SmsTarget(
        kind: 'payment_due_today',
        partyId: partyId,
        partyName: partyName,
        previewPath: '/sms/sales/$saleId/due-today/preview',
        sendPath: '/sms/sales/$saleId/due-today',
      );

  /// Money just collected from a customer.
  factory SmsTarget.payment({
    required String paymentId,
    required String partyId,
    required String partyName,
  }) =>
      SmsTarget(
        kind: 'payment_received',
        partyId: partyId,
        partyName: partyName,
        previewPath: '/sms/payments/$paymentId/preview',
        sendPath: '/sms/payments/$paymentId/notify',
      );

  final String kind;
  final String partyId;
  final String partyName;
  final String previewPath;
  final String sendPath;

  bool get isTransaction => kind != 'due_reminder';
}
