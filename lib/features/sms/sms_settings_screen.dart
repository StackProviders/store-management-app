import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/sms_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../l10n/l10n.dart';
import 'send_sms_sheet.dart';
import 'sms_providers.dart';

/// Every customer SMS this store sends, in one place: a master switch, a
/// switch per message, and the wording of each (`GET/PUT /sms/settings`,
/// API_CONTRACT §15).
///
/// Everyone who may send can read this; only an owner or manager may change
/// it (server: `organization:update`). While the master switch is off the
/// per-message switches are visibly disabled rather than quietly doing
/// nothing. The example under each template is rendered on the phone with the
/// same sample the server previews with, so the owner watches the length —
/// and so the cost — change as they type.
class SmsSettingsScreen extends ConsumerStatefulWidget {
  const SmsSettingsScreen({super.key});

  @override
  ConsumerState<SmsSettingsScreen> createState() => _SmsSettingsScreenState();
}

class _SmsSettingsScreenState extends ConsumerState<SmsSettingsScreen> with UnsavedChangesGuard {
  /// The edited copy; null until the server's settings arrive.
  SmsSettings? _draft;

  /// One controller per template field (`saleDueBn`), created as needed.
  final _controllers = <String, TextEditingController>{};
  Map<String, String> _errors = {};

  /// Which message's wording is open. Collapsed by default: the panel is for
  /// turning things on and off, and editing is the rarer job.
  String? _expanded;

  @override
  Object? formFingerprint() => _draft == null ? null : _current.toJson();

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(String field, String initial) =>
      _controllers.putIfAbsent(field, () => TextEditingController(text: initial));

  void _adopt(SmsSettings settings) {
    _draft = settings;
    for (final entry in settings.templates.entries) {
      final controller = _controllers[entry.key];
      if (controller == null) {
        _controllers[entry.key] = TextEditingController(text: entry.value);
      } else {
        controller.text = entry.value;
      }
    }
    rememberPristine();
  }

  /// The draft with whatever is in the text fields folded back in.
  SmsSettings get _current {
    var settings = _draft!;
    for (final entry in _controllers.entries) {
      settings = settings.copyWith(templates: {...settings.templates, entry.key: entry.value.text});
    }
    return settings;
  }

  Future<void> _save() async {
    setState(() => _errors = {});
    final body = _current.toJson();
    final saved = await runWithProgress<SmsSettings>(
      context,
      () async => SmsSettings.fromJson(
        Map<String, dynamic>.from(await ref.read(apiClientProvider).put('/sms/settings', body: body) as Map),
      ),
      success: context.l10n.settingsSaved,
      onFieldErrors: (errors) => setState(() => _errors = errors),
    );
    if (saved == null || !mounted) return;
    markSaved();
    setState(() => _adopt(saved));
  }

  /// The name of the moment a switch covers.
  String _eventLabel(AppLocalizations l10n, String event) => switch (event) {
        'saleDue' => l10n.smsEventSaleDue,
        'salePaid' => l10n.smsEventSalePaid,
        'dueToday' => l10n.smsEventDueToday,
        'paymentReceived' => l10n.smsEventPayment,
        'installmentDue' => l10n.smsEventInstallment,
        'warrantyReady' => l10n.smsEventWarrantyReady,
        _ => l10n.smsEventDueReminder,
      };

  /// The name of one wording within it. Only a sale left unpaid has more than one.
  String _kindLabel(AppLocalizations l10n, String kind) => switch (kind) {
        'sale_due_dated' => l10n.smsEventSaleDueDated,
        'sale_installment' => l10n.smsEventSaleInstallment,
        'payment_due_today' => l10n.smsEventDueToday,
        'sale_due' => l10n.smsEventSaleDue,
        'sale_paid' => l10n.smsEventSalePaid,
        'payment_received' => l10n.smsEventPayment,
        'installment_due' => l10n.smsEventInstallment,
        'warranty_ready' => l10n.smsEventWarrantyReady,
        _ => l10n.smsEventDueReminder,
      };

  String _eventHelp(AppLocalizations l10n, String event) => switch (event) {
        'saleDue' => l10n.smsEventSaleDueHelp,
        'salePaid' => l10n.smsEventSalePaidHelp,
        'dueToday' => l10n.smsEventDueTodayHelp,
        'paymentReceived' => l10n.smsEventPaymentHelp,
        'installmentDue' => l10n.smsEventInstallmentHelp,
        'warrantyReady' => l10n.smsEventWarrantyReadyHelp,
        _ => l10n.smsEventDueReminderHelp,
      };

  IconData _eventIcon(String event) => switch (event) {
        'saleDue' => AppIcons.receipt,
        'salePaid' => AppIcons.checkCircle,
        'dueToday' => AppIcons.event,
        'paymentReceived' => AppIcons.moneyIn,
        'installmentDue' => AppIcons.calendar,
        'warrantyReady' => AppIcons.shieldStar,
        _ => AppIcons.due,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(smsSettingsProvider);
    final store = ref.watch(storeProvider);
    final canEdit = store?.can('organization', 'update') ?? false;
    // Adopt the server's copy once; a later refresh must not discard edits.
    if (_draft == null && async.hasValue) _adopt(async.value!);
    final draft = _draft;

    return guardPop(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.smsSettingsTitle)),
        bottomNavigationBar: draft == null || !canEdit
            ? null
            : BottomActionBar(
                child: FilledButton(
                  onPressed: hasUnsavedChanges ? _save : null,
                  child: Text(l10n.saveSettings),
                ),
              ),
        body: draft == null
            ? AsyncValueView<SmsSettings>(
                value: async,
                onRetry: () => ref.invalidate(smsSettingsProvider),
                data: (_) => const SizedBox.shrink(),
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: Insets.xxl),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                    child: Text(
                      l10n.smsSettingsHelp,
                      style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
                    ),
                  ),
                  if (!draft.configured)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                      child: AppCard(
                        child: Row(children: [
                          IconTile(AppIcons.warning, color: context.status.warning, size: 38),
                          const SizedBox(width: Insets.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.smsNotConfiguredTitle, style: context.text.titleSmall),
                                const SizedBox(height: 2),
                                Text(l10n.smsNotConfiguredBody, style: context.text.bodySmall),
                              ],
                            ),
                          ),
                        ]),
                      ),
                    ),

                  // The master switch, on its own, above everything it governs.
                  SettingsSection(
                    children: [
                      SettingsSwitchRow(
                        icon: AppIcons.sms,
                        iconColor: context.colors.primary,
                        title: l10n.smsEnabledLabel,
                        subtitle: l10n.smsEnabledHelp,
                        value: draft.enabled,
                        onChanged: canEdit ? (v) => setState(() => _draft = _current.copyWith(enabled: v)) : null,
                      ),
                      SettingsRow(
                        icon: AppIcons.language,
                        iconColor: context.status.info,
                        title: l10n.smsDefaultLanguage,
                        subtitle: draft.defaultLanguage == 'bn' ? 'বাংলা' : 'English',
                        onTap: !canEdit
                            ? null
                            : () async {
                                final picked = await pickOption<String>(
                                  context,
                                  title: l10n.smsDefaultLanguage,
                                  options: const ['bn', 'en'],
                                  label: (code) => code == 'bn' ? 'বাংলা' : 'English',
                                  selected: draft.defaultLanguage,
                                );
                                if (picked != null) {
                                  setState(() => _draft = _current.copyWith(defaultLanguage: picked));
                                }
                              },
                      ),
                    ],
                  ),

                  SectionLabel(l10n.smsEventsSection),
                  if (!draft.enabled)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
                      child: Text(
                        l10n.smsEventsDisabledNote,
                        style: context.text.bodySmall?.copyWith(color: context.status.warning),
                      ),
                    ),
                  // One card per moment in the shop's day. A sale left
                  // unpaid has its wordings under one switch (with or
                  // without a promised payment date, or on installments).
                  // Installments' only where the shop sells on them, and
                  // warranty's only where it gives one.
                  for (final (event, kinds) in draft.eventGroups)
                    if (switch (event) {
                      'installmentDue' => store?.isOn('emi') ?? false,
                      'warrantyReady' => store?.itemSettings.warrantyEnabled ?? false,
                      _ => true,
                    }) SmsEventCard(
                      kind: event,
                      title: _eventLabel(l10n, event),
                      help: _eventHelp(l10n, event),
                      icon: _eventIcon(event),
                      // Off at the master switch: the switch reads as
                      // disabled rather than lying about what it does.
                      on: draft.eventOn(kinds.first),
                      masterOn: draft.enabled,
                      canEdit: canEdit,
                      expanded: _expanded == event,
                      onToggle: (v) => setState(() => _draft = _current.withEvent(kinds.first, v)),
                      onExpand: () => setState(() => _expanded = _expanded == event ? null : event),
                      editors: [
                        for (final kind in kinds)
                          if (kind != 'sale_installment' || (store?.isOn('emi') ?? false))
                          for (final (language, name) in const [('en', 'English'), ('bn', 'বাংলা')])
                            SmsTemplateEditor(
                              language: language,
                              title: kinds.length > 1
                                  ? '${_kindLabel(l10n, kind)} · ${l10n.smsTemplateFor(name)}'
                                  : l10n.smsTemplateFor(name),
                              controller: _controller(
                                SmsSettings.templateField(kind, language),
                                draft.template(kind, language),
                              ),
                              placeholders: draft.placeholdersFor(kind),
                              maxLength: draft.templateMaxLength,
                              // The server names the field it rejected.
                              error: _errors['templates.${SmsSettings.templateField(kind, language)}'],
                              enabled: canEdit,
                              storeName: store?.name ?? '',
                              storePhone: store?.invoiceSettings.storePhone ?? '',
                              onChanged: () => setState(() {}),
                            ),
                      ],
                    ),
                ],
              ),
      ),
    );
  }
}

/// One message: what it is, its switch, and its wording behind a disclosure.
class SmsEventCard extends StatelessWidget {
  const SmsEventCard({
    super.key,
    required this.kind,
    required this.title,
    required this.help,
    required this.icon,
    required this.on,
    required this.masterOn,
    required this.canEdit,
    required this.expanded,
    required this.onToggle,
    required this.onExpand,
    required this.editors,
  });

  final String kind;
  final String title;
  final String help;
  final IconData icon;
  final bool on;

  /// The store's master switch. Off disables this row's switch.
  final bool masterOn;
  final bool canEdit;
  final bool expanded;
  final ValueChanged<bool> onToggle;
  final VoidCallback onExpand;
  final List<Widget> editors;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final live = masterOn && on;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: Insets.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsSwitchRow(
              icon: icon,
              iconColor: live ? context.colors.primary : context.palette.muted,
              title: title,
              subtitle: help,
              value: on,
              onChanged: canEdit && masterOn ? onToggle : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.sm, Insets.xs),
              child: Row(children: [
                Expanded(
                  child: Text(
                    expanded ? l10n.smsHideWording : l10n.smsEditWording,
                    style: context.text.labelMedium?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: onExpand,
                  tooltip: expanded ? l10n.smsHideWording : l10n.smsEditWording,
                  icon: Icon(expanded ? AppIcons.expandLess : AppIcons.expandMore, size: 20),
                ),
              ]),
            ),
            if (expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: editors),
              ),
          ],
        ),
      ),
    );
  }
}

/// One template: the text, chips that insert a placeholder at the cursor, and
/// the example the customer would receive with its part count.
class SmsTemplateEditor extends StatelessWidget {
  const SmsTemplateEditor({
    super.key,
    required this.language,
    required this.title,
    required this.controller,
    required this.placeholders,
    required this.maxLength,
    required this.enabled,
    required this.storeName,
    required this.storePhone,
    required this.onChanged,
    this.error,
  });

  final String language;
  final String title;
  final TextEditingController controller;
  final List<String> placeholders;
  final int maxLength;
  final bool enabled;
  final String storeName;
  final String storePhone;
  final VoidCallback onChanged;
  final String? error;

  String _placeholderLabel(AppLocalizations l10n, String key) => switch (key) {
        'store' => l10n.smsPlaceholderStore,
        'name' => l10n.smsPlaceholderName,
        'total' => l10n.smsPlaceholderTotal,
        'received' => l10n.smsPlaceholderReceived,
        'due' => l10n.smsPlaceholderDue,
        'invoice' => l10n.smsPlaceholderInvoice,
        'reference' => l10n.smsPlaceholderReference,
        'date' => l10n.smsPlaceholderDate,
        'storePhone' => l10n.smsPlaceholderStorePhone,
        'payDate' => l10n.smsPlaceholderPayDate,
        'count' => l10n.smsPlaceholderCount,
        'each' => l10n.smsPlaceholderEach,
        'every' => l10n.installmentHowOften,
        'item' => l10n.smsPlaceholderItem,
        'claim' => l10n.smsPlaceholderClaim,
        _ => key,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final example = smsSampleBody(controller.text, language, storeName: storeName, storePhone: storePhone);
    final measured = measureSms(example);
    return Padding(
      padding: const EdgeInsets.only(top: Insets.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: context.text.labelMedium?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Insets.xs),
          AppTextField(
            controller: controller,
            label: l10n.smsMessageLabel,
            maxLines: 4,
            enabled: enabled,
            errorText: error,
            textInputAction: TextInputAction.newline,
            onChanged: (_) => onChanged(),
          ),
          const SizedBox(height: Insets.sm),
          Text(l10n.smsInsertHint, style: context.text.labelSmall?.copyWith(color: context.palette.subtle)),
          const SizedBox(height: Insets.xs),
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.xs,
            children: [
              for (final key in placeholders)
                Tooltip(
                  message: _placeholderLabel(l10n, key),
                  child: InfoPill(
                    label: '{$key}',
                    icon: AppIcons.add,
                    onTap: !enabled
                        ? null
                        : () {
                            insertSmsPlaceholder(controller, key);
                            onChanged();
                          },
                  ),
                ),
            ],
          ),
          const SizedBox(height: Insets.md),
          Text(
            l10n.smsExampleLabel,
            style: context.text.labelMedium?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Insets.xs),
          Text(example, style: context.text.bodyMedium),
          const SizedBox(height: Insets.sm),
          SmsCostLine(measured: measured, bangla: language == 'bn'),
          if (controller.text.length > maxLength) ...[
            const SizedBox(height: Insets.xs),
            Text(
              l10n.smsTooLong(maxLength),
              style: context.text.labelSmall?.copyWith(color: context.status.danger),
            ),
          ],
        ],
      ),
    );
  }
}
