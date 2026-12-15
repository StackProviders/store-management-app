import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/installment_terms.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import 'installments.dart' show installmentFrequencyLabel, installmentMonthsLabel;

/// How the shop sells on installments (NEXT_TASKS ২৬): every how many days,
/// and the times to pay in that the till offers. Each change is kept at once.
class InstallmentSettingsScreen extends ConsumerStatefulWidget {
  const InstallmentSettingsScreen({super.key});

  /// Shown to whoever may change the shop, where it sells on installments and
  /// the server keeps these settings.
  static bool availableIn(StoreContext? store) =>
      store != null && store.installmentSettings != null && store.isOn('emi') && store.can('organization', 'update');

  @override
  ConsumerState<InstallmentSettingsScreen> createState() => _InstallmentSettingsScreenState();
}

class _InstallmentSettingsScreenState extends ConsumerState<InstallmentSettingsScreen> {
  /// The months there are to pick from.
  static const _months = [1, 2, 3, 4, 6, 9, 12, 18, 24, 36];

  /// What was just changed, until the shop is read again.
  InstallmentSettings? _edited;

  Future<void> _save(InstallmentSettings next) async {
    if (next.offered.isEmpty || next.months.isEmpty) return showInfo(context, context.l10n.installmentKeepOne);
    setState(() => _edited = next);
    await runTask(context, () async {
      await ref.read(apiClientProvider).put('/stores/current/installment-settings', body: next.toJson());
      await ref.read(storeContextProvider.notifier).reload();
    }, success: context.l10n.settingsSaved);
    if (mounted) setState(() => _edited = null);
  }

  Future<void> _add(InstallmentSettings settings) async {
    final l10n = context.l10n;
    final days = await showAppSheet<int>(
      context,
      title: l10n.installmentAddKind,
      subtitle: l10n.installmentAddKindHelp,
      builder: (_) => _DaysForm(settings: settings),
    );
    if (days == null || !mounted) return;
    // "Every 7 days" is the weekly one.
    final id = days == 7 ? 'weekly' : 'every-$days';
    await _save(InstallmentSettings(kinds: {...settings.kinds, id: true}, months: settings.months));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final settings = _edited ?? store?.installmentSettings ?? InstallmentSettings.defaults;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.installmentSettingsTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Insets.xxl),
        children: [
          SettingsSection(
            title: l10n.installmentHowOften,
            children: [
              for (final kind in settings.kinds.entries)
                SettingsRow(
                  icon: AppIcons.calendar,
                  title: installmentFrequencyLabel(l10n, kind.key),
                  onTap: () => _toggle(settings, kind.key),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (!installmentFrequencies.contains(kind.key))
                      IconButton(
                        tooltip: l10n.delete,
                        icon: const Icon(AppIcons.delete),
                        onPressed: () => _save(InstallmentSettings(kinds: {...settings.kinds}..remove(kind.key), months: settings.months)),
                      ),
                    Switch(value: kind.value, onChanged: (_) => _toggle(settings, kind.key)),
                  ]),
                ),
              SettingsRow(icon: AppIcons.add, title: l10n.installmentAddKind, onTap: () => _add(settings)),
            ],
          ),
          _help(l10n.installmentKindsHelp),
          SettingsSection(
            title: l10n.installmentOver,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.sm),
                child: Wrap(
                  spacing: Insets.sm,
                  runSpacing: Insets.xs,
                  children: [
                    for (final m in {..._months, ...settings.months}.toList()..sort())
                      FilterChip(
                        label: Text(installmentMonthsLabel(l10n, m)),
                        selected: settings.months.contains(m),
                        onSelected: (on) => _save(InstallmentSettings(
                          kinds: settings.kinds,
                          months: [for (final other in settings.months) if (other != m) other, if (on) m]..sort(),
                        )),
                      ),
                  ],
                ),
              ),
            ],
          ),
          _help(l10n.installmentMonthsHelp),
          if (store?.can('parties', 'update') ?? false)
            SettingsSection(children: [
              SettingsRow(icon: AppIcons.sms, title: l10n.installmentReminderRow, onTap: () => context.push('/sms-settings')),
            ]),
        ],
      ),
    );
  }

  Future<void> _toggle(InstallmentSettings settings, String id) =>
      _save(InstallmentSettings(kinds: {...settings.kinds, id: !settings.kinds[id]!}, months: settings.months));

  Widget _help(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.sm, Insets.xl, 0),
        child: Text(text, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
      );
}

class _DaysForm extends StatefulWidget {
  const _DaysForm({required this.settings});
  final InstallmentSettings settings;

  @override
  State<_DaysForm> createState() => _DaysFormState();
}

class _DaysFormState extends State<_DaysForm> {
  final _form = GlobalKey<FormState>();
  final _days = TextEditingController(text: '15');

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  String? _problem(String? text) {
    final l10n = context.l10n;
    final days = int.tryParse(toWesternDigits(text ?? '')) ?? 0;
    if (days < everyDaysMin || days > everyDaysMax) return l10n.installmentDaysRange(formatNumber(everyDaysMin), formatNumber(everyDaysMax));
    return widget.settings.kinds[days == 7 ? 'weekly' : 'every-$days'] == null ? null : l10n.installmentKindTaken;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IntField(controller: _days, label: l10n.installmentDaysLabel, validator: _problem),
            const SizedBox(height: Insets.lg),
            FilledButton(
              onPressed: () {
                if (_form.currentState!.validate()) Navigator.pop(context, int.parse(toWesternDigits(_days.text)));
              },
              child: Text(l10n.add),
            ),
          ],
        ),
      ),
    );
  }
}
