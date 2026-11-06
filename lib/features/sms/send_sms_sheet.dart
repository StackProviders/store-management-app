import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/sms_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import 'sms_providers.dart';

/// Preview and confirm before a message goes to a customer.
///
/// The text comes from the server (`GET …/preview`), because the server is
/// what renders and sends it. The sender may edit it, and the counter under
/// the field says what the gateway will charge for: an SMS is 160 GSM
/// characters a part, or 70 once any Bangla is in it.
///
/// Returns the recorded [SmsMessageLog] when one was sent.
Future<SmsMessageLog?> showSendSmsSheet(BuildContext context, {required SmsTarget target}) {
  return showAppSheet<SmsMessageLog>(
    context,
    title: switch (target.kind) {
      'sale_due' || 'sale_paid' => context.l10n.smsSaleTitle,
      'payment_received' => context.l10n.smsPaymentTitle,
      _ => context.l10n.smsSendTitle,
    },
    subtitle: target.partyName,
    builder: (sheetContext) => SendSmsSheetBody(target: target),
  );
}

class SendSmsSheetBody extends ConsumerStatefulWidget {
  const SendSmsSheetBody({super.key, required this.target});
  final SmsTarget target;

  @override
  ConsumerState<SendSmsSheetBody> createState() => _SendSmsSheetBodyState();
}

class _SendSmsSheetBodyState extends ConsumerState<SendSmsSheetBody> {
  final _body = TextEditingController();
  final _key = IdempotencyKey();

  /// Which template is shown. Null until the server says what the store's
  /// default is, so the first load does not fetch the wrong language.
  String? _language;

  /// The preview this text was adopted from, so a language switch replaces
  /// the text but a rebuild does not throw away an edit.
  String? _adoptedFor;
  bool _sending = false;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  void _adopt(SmsPreview preview) {
    _adoptedFor = preview.language;
    _body.text = preview.body;
  }

  Future<void> _send(SmsPreview preview) async {
    final text = _body.text.trim();
    if (text.isEmpty) return;
    final payload = {'language': preview.language, 'body': text};
    setState(() => _sending = true);
    final sent = await runWithProgress<SmsMessageLog>(
      context,
      () async => SmsMessageLog.fromJson(
        Json.from(
          await ref.read(apiClientProvider).create(
                widget.target.sendPath,
                payload,
                idempotencyKey: _key.forBody(payload),
              ) as Map,
        ),
      ),
    );
    if (mounted) setState(() => _sending = false);
    if (sent == null || !mounted) return;
    ref.notifyChanged(['parties']);
    Navigator.pop(context, sent);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(smsSettingsProvider);
    final language = _language ?? settings.value?.defaultLanguage;
    final key = (path: widget.target.previewPath, language: language);
    final preview = ref.watch(smsPreviewProvider(key));

    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: AsyncValueView<SmsPreview>(
        value: preview,
        loading: const Padding(padding: EdgeInsets.only(bottom: Insets.xl), child: SkeletonBox(height: 220)),
        onRetry: () => ref.invalidate(smsPreviewProvider(key)),
        data: (data) {
          if (_adoptedFor != data.language) _adopt(data);
          if (!data.canSend) return _Blocked(target: widget.target, reason: data.reason);
          // Both templates worded means the language switch is worth showing.
          final both = (settings.value?.template(data.kind, 'en').isNotEmpty ?? false) &&
              (settings.value?.template(data.kind, 'bn').isNotEmpty ?? false);
          return _Composer(
            preview: data,
            controller: _body,
            sending: _sending,
            canPickLanguage: both,
            onLanguage: (value) => setState(() => _language = value),
            onChanged: () => setState(() {}),
            onSend: () => _send(data),
          );
        },
      ),
    );
  }
}

/// The editable message plus the counter that says what it will cost.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.preview,
    required this.controller,
    required this.sending,
    required this.canPickLanguage,
    required this.onLanguage,
    required this.onChanged,
    required this.onSend,
  });

  final SmsPreview preview;
  final TextEditingController controller;
  final bool sending;
  final bool canPickLanguage;
  final ValueChanged<String> onLanguage;
  final VoidCallback onChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final measured = measureSms(controller.text);
    final empty = controller.text.trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(AppIcons.call, size: 15, color: context.palette.muted),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: Text(
                    l10n.smsTo(preview.toDisplay ?? ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall,
                  ),
                ),
              ]),
              const SizedBox(height: 2),
              Text(
                preview.kind == 'sale_paid'
                    ? l10n.smsPaidLine
                    : l10n.smsDueLine(formatMoney(preview.due)),
                style: context.text.bodySmall?.copyWith(color: context.palette.muted),
              ),
            ],
          ),
        ),
        if (canPickLanguage) ...[
          const SizedBox(height: Insets.md),
          PillSegments<String>(
            expand: true,
            segments: const [('en', 'English'), ('bn', 'বাংলা')],
            selected: preview.language,
            onChanged: sending ? (_) {} : onLanguage,
          ),
        ],
        const SizedBox(height: Insets.md),
        AppTextField(
          controller: controller,
          label: l10n.smsMessageLabel,
          maxLines: 5,
          enabled: !sending,
          textInputAction: TextInputAction.newline,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: Insets.sm),
        SmsCostLine(measured: measured),
        const SizedBox(height: Insets.lg),
        GradientButton(
          onPressed: sending || empty ? null : onSend,
          icon: AppIcons.sms,
          label: l10n.smsSendButton,
        ),
      ],
    );
  }
}

/// What this message costs, in the words the gateway bills by: how many
/// characters of this part are used, how many parts, and — when something
/// pushed it into unicode — which character did it.
class SmsCostLine extends StatelessWidget {
  const SmsCostLine({super.key, required this.measured});
  final SmsMeasurement measured;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final parts = measured.segments;
    final color = parts > 1 ? context.status.warning : context.palette.muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: Insets.sm,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.smsCharacterCount(measured.characters, measured.charactersPerSegment),
              style: context.text.labelMedium?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w600),
            ),
            Text(
              l10n.smsPartCount(parts),
              style: context.text.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
            if (measured.isUnicode)
              StatusChip('unicode', label: l10n.smsUnicodeBadge, tone: Tone.info, dense: true),
          ],
        ),
        if (measured.isUnicode && measured.unicodeTrigger != null) ...[
          const SizedBox(height: 4),
          Text(
            l10n.smsUnicodeBecause(measured.unicodeTrigger!),
            style: context.text.labelSmall?.copyWith(color: context.palette.subtle),
          ),
        ],
      ],
    );
  }
}

/// Why this message cannot go out, and the one thing that fixes it.
class _Blocked extends StatelessWidget {
  const _Blocked({required this.target, required this.reason});
  final SmsTarget target;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (message, action) = switch (reason) {
      'phone_missing' => (l10n.smsBlockedPhoneMissing, 'edit'),
      'phone_invalid' => (l10n.smsBlockedPhoneInvalid, 'edit'),
      'no_due' => (l10n.smsBlockedNoDue, null),
      'not_customer' => (l10n.smsBlockedNotCustomer, null),
      'disabled' => (l10n.smsBlockedDisabled, 'settings'),
      'event_off' => (l10n.smsBlockedEventOff, 'settings'),
      _ => (l10n.smsBlockedNotConfigured, null),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Row(children: [
              IconTile(AppIcons.info, color: context.status.warning, size: 38),
              const SizedBox(width: Insets.md),
              Expanded(child: Text(message, style: context.text.bodyMedium)),
            ]),
          ),
          if (action != null) ...[
            const SizedBox(height: Insets.md),
            FilledButton.tonalIcon(
              onPressed: () {
                Navigator.pop(context);
                context.push(action == 'edit' ? '/parties/${target.partyId}/edit' : '/sms-settings');
              },
              icon: Icon(action == 'edit' ? AppIcons.edit : AppIcons.settings),
              label: Text(action == 'edit' ? l10n.smsAddPhoneAction : l10n.smsOpenSettingsAction),
            ),
          ],
        ],
      ),
    );
  }
}
