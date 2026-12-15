import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/party_labels.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../catalog/custom_field_sheet.dart' show maxCustomFieldOptions;
import 'party_extra_form.dart';

/// What customers and suppliers carry beyond name and mobile, one list each
/// (plan step 2, API_CONTRACT 3.4): which fields show in the form, which a
/// sale on credit waits for, which print, and the owner's own fields.
class PartySettingsScreen extends ConsumerStatefulWidget {
  const PartySettingsScreen({super.key});

  @override
  ConsumerState<PartySettingsScreen> createState() => _PartySettingsScreenState();
}

class _PartySettingsScreenState extends ConsumerState<PartySettingsScreen> with SingleTickerProviderStateMixin {
  static const _types = ['customer', 'supplier'];
  late final TabController _tabs = TabController(length: 2, vsync: this)..addListener(() => setState(() {}));

  /// Unsaved changes; null while nothing was changed.
  PartySettings? _edited;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String get _type => _types[_tabs.index];

  void _update(List<PartyFieldSetting> fields) {
    final current = _edited ?? ref.read(storeProvider)?.partySettings ?? PartySettings.defaults;
    setState(() => _edited = current.withType(_type, fields));
  }

  Future<void> _save() async {
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).put('/stores/current/party-settings', body: _edited!.toJson()),
      success: context.l10n.settingsSaved,
    );
    if (!ok) return;
    await ref.read(storeContextProvider.notifier).reload();
    if (mounted) setState(() => _edited = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = _edited ?? ref.watch(storeProvider)?.partySettings ?? PartySettings.defaults;
    final fields = settings.forType(_type);
    final builtIn = [for (final f in fields) if (f.isBuiltIn) f];
    final custom = [for (final f in fields) if (!f.isBuiltIn) f];
    final customers = _type == 'customer';

    void replace(PartyFieldSetting old, PartyFieldSetting next) => _update([for (final f in fields) f.key == old.key ? next : f]);

    Widget tile(PartyFieldSetting field) => _FieldTile(
          field: field,
          customers: customers,
          onToggle: (on) => replace(field, field.copyWith(on: on)),
          onTap: () async {
            final edited = await _editField(context, field, taken: fields.where((f) => f.key != field.key && !f.isBuiltIn).map((f) => f.name ?? ''), customers: customers);
            if (edited == null) return;
            if (edited == _FieldEdit.delete) {
              _update([for (final f in fields) if (f.key != field.key) f]);
            } else {
              replace(field, edited.field!);
            }
          },
        );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.partySettingsTitle)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
          child: PillTabBar(
            controller: _tabs,
            labels: [l10n.customers, l10n.suppliers],
            icons: const [AppIcons.people, AppIcons.store],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 120),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
                child: Text(l10n.partySettingsHint, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              ),
              SectionLabel(l10n.partyBuiltInFields),
              for (final field in builtIn) tile(field),
              if (settings.emailOf != null)
                SwitchListTile(
                  secondary: Icon(AppIcons.mail, color: settings.asksEmail(_type) ? null : context.palette.subtle),
                  title: SettingTitle(l10n.email),
                  value: settings.asksEmail(_type),
                  onChanged: (on) => setState(() => _edited = settings.withEmail(_type, on)),
                ),
              SectionLabel(
                l10n.partyCustomFieldsCount(custom.length),
                trailing: custom.length >= PartyField.maxCustom
                    ? null
                    : TextButton.icon(
                        onPressed: () async {
                          final added = await _editField(context, null, taken: custom.map((f) => f.name ?? ''), customers: customers);
                          if (added?.field != null) _update([...fields, added!.field!]);
                        },
                        icon: const Icon(AppIcons.add),
                        label: Text(l10n.add),
                      ),
              ),
              for (final field in custom) tile(field),
            ],
          ),
        ),
      ]),
      bottomNavigationBar: _edited == null
          ? null
          : BottomActionBar(child: FilledButton(onPressed: _save, child: Text(l10n.saveSettings))),
    );
  }
}

class _FieldTile extends StatelessWidget {
  const _FieldTile({required this.field, required this.customers, required this.onToggle, required this.onTap});
  final PartyFieldSetting field;
  final bool customers;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notes = [
      if (field.type != null) partyFieldTypeLabel(l10n, field.type!),
      if (field.type == PartyFieldType.option) field.options.join(', '),
      if (!field.on) l10n.partyFieldOff,
      if (field.on && customers && field.neededForCredit) l10n.partyFieldNeededForCredit,
      if (field.on && field.canPrint && field.printOnMemo) l10n.printedOnInvoice,
    ];
    return ListTile(
      title: SettingTitle(partyFieldLabel(l10n, field)),
      subtitle: notes.isEmpty ? null : Text(notes.join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
      leading: Icon(field.holdsFiles ? AppIcons.document : (field.key == PartyField.nidNumber ? AppIcons.badge : AppIcons.edit), color: field.on ? null : context.palette.subtle),
      trailing: Switch(value: field.on, onChanged: onToggle),
      onTap: onTap,
    );
  }
}

/// What the field sheet answered: the field as edited, or delete.
class _FieldEdit {
  const _FieldEdit(this.field);
  final PartyFieldSetting? field;
  static const delete = _FieldEdit(null);
}

/// A field's settings in a sheet: for one the owner added also its name,
/// type and options. [field] null adds a new one.
Future<_FieldEdit?> _editField(BuildContext context, PartyFieldSetting? field, {required Iterable<String> taken, required bool customers}) {
  final l10n = context.l10n;
  return showAppSheet<_FieldEdit>(
    context,
    title: field == null ? l10n.newCustomField : l10n.partyEditFieldTitle(partyFieldLabel(l10n, field)),
    builder: (_) => _FieldEditor(field: field, taken: {for (final name in taken) name.trim().toLowerCase()}, customers: customers),
  );
}

class _FieldEditor extends StatefulWidget {
  const _FieldEditor({required this.field, required this.taken, required this.customers});
  final PartyFieldSetting? field;
  final Set<String> taken;
  final bool customers;

  @override
  State<_FieldEditor> createState() => _FieldEditorState();
}

class _FieldEditorState extends State<_FieldEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.field?.name ?? '');
  final _option = TextEditingController();
  late PartyFieldType _type = widget.field?.type ?? PartyFieldType.text;
  late final List<String> _options = [...?widget.field?.options];
  late bool _on = widget.field?.on ?? true;
  late bool _needed = widget.field?.neededForCredit ?? false;
  late bool _print = widget.field?.printOnMemo ?? false;
  String? _optionsError;

  bool get _builtIn => widget.field?.isBuiltIn ?? false;

  @override
  void dispose() {
    _name.dispose();
    _option.dispose();
    super.dispose();
  }

  void _addOptions() {
    setState(() {
      for (final raw in _option.text.split(',')) {
        final option = raw.trim();
        if (option.isEmpty || _options.length >= maxCustomFieldOptions) continue;
        if (_options.any((o) => o.toLowerCase() == option.toLowerCase())) continue;
        _options.add(option.substring(0, min(option.length, 40)));
      }
      _option.clear();
      _optionsError = null;
    });
  }

  /// A key for a new field: `f_` and a few letters, never reused.
  static String _newKey() {
    const letters = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return 'f_${List.generate(8, (_) => letters[random.nextInt(letters.length)]).join()}';
  }

  void _save() {
    if (_option.text.trim().isNotEmpty) _addOptions();
    if (!_builtIn) {
      final valid = _form.currentState!.validate();
      if (_type == PartyFieldType.option && _options.isEmpty) {
        setState(() => _optionsError = context.l10n.optionNeeded);
        return;
      }
      if (!valid) return;
    }
    final base = widget.field ?? PartyFieldSetting(key: _newKey());
    final printable = base.copyWith(type: _builtIn ? null : _type).canPrint;
    Navigator.pop(
      context,
      _FieldEdit(base.copyWith(
        name: _builtIn ? null : _name.text.trim(),
        type: _builtIn ? null : _type,
        options: _type == PartyFieldType.option && !_builtIn ? List.unmodifiable(_options) : const [],
        on: _on,
        neededForCredit: _needed,
        printOnMemo: printable && _print,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final printable = (widget.field ?? const PartyFieldSetting(key: 'f_new')).copyWith(type: _builtIn ? null : _type).canPrint;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.lg),
      child: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!_builtIn) ...[
            AppTextField(
              controller: _name,
              label: l10n.fieldName,
              hint: l10n.fieldNamePartyHint,
              isRequired: true,
              autofocus: widget.field == null,
              textCapitalization: TextCapitalization.words,
              validator: (v) {
                final name = v?.trim() ?? '';
                if (name.isEmpty) return l10n.required;
                if (widget.taken.contains(name.toLowerCase())) return l10n.fieldNamesUnique;
                return null;
              },
            ),
            const SizedBox(height: Insets.lg),
            LabeledField(
              label: l10n.customFieldType,
              child: Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: [
                for (final type in PartyFieldType.values)
                  ChoiceChip(
                    label: Text(partyFieldTypeLabel(l10n, type)),
                    selected: _type == type,
                    onSelected: (_) => setState(() {
                      _type = type;
                      _optionsError = null;
                    }),
                  ),
              ]),
            ),
            if (_type == PartyFieldType.option) ...[
              const SizedBox(height: Insets.lg),
              LabeledField(
                label: l10n.fieldOptions,
                isRequired: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_options.isNotEmpty) ...[
                    Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: [
                      for (final option in _options) InputChip(label: Text(option), onDeleted: () => setState(() => _options.remove(option))),
                    ]),
                    const SizedBox(height: Insets.sm),
                  ],
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: TextField(
                        controller: _option,
                        textCapitalization: TextCapitalization.words,
                        onSubmitted: (_) => _addOptions(),
                        decoration: InputDecoration(hintText: _options.isEmpty ? l10n.optionsHint : l10n.addOption, errorText: _optionsError),
                      ),
                    ),
                    const SizedBox(width: Insets.sm),
                    IconButton.filledTonal(
                      tooltip: l10n.addOption,
                      onPressed: _addOptions,
                      icon: const Icon(AppIcons.add),
                      style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
                    ),
                  ]),
                ]),
              ),
            ],
            const SizedBox(height: Insets.md),
          ],
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l10n.partyFieldShown), value: _on, onChanged: (v) => setState(() => _on = v)),
          // The server asks for it only before a sale on credit to a customer.
          if (widget.customers)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.partyFieldNeededForCredit),
              subtitle: Text(l10n.partyFieldNeededForCreditHint),
              value: _needed,
              onChanged: _on ? (v) => setState(() => _needed = v) : null,
            ),
          if (printable)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.partyFieldPrint),
              value: _print,
              onChanged: _on ? (v) => setState(() => _print = v) : null,
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.sm),
              child: Text(l10n.partyFieldNeverPrints, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ),
          const SizedBox(height: Insets.lg),
          FilledButton(onPressed: _save, child: Text(widget.field == null ? l10n.add : l10n.save)),
          if (widget.field != null && !_builtIn) ...[
            const SizedBox(height: Insets.sm),
            TextButton.icon(
              onPressed: () => Navigator.pop(context, _FieldEdit.delete),
              icon: Icon(AppIcons.delete, color: context.colors.error),
              label: Text(l10n.delete, style: TextStyle(color: context.colors.error)),
            ),
          ],
        ]),
      ),
    );
  }
}
