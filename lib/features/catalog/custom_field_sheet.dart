import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/widgets/custom_field_input.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/premium.dart';
import '../../l10n/l10n.dart';

/// The most options one field may have (the server's limit too).
const maxCustomFieldOptions = 50;

/// Add or edit one custom field: its name, how its value is typed, and for
/// an option field the choices (Color: Green, Red, White…). [taken] are the
/// other fields' names, which a name must not repeat. Null when dismissed.
Future<CustomFieldSetting?> editCustomField(BuildContext context, {CustomFieldSetting? field, required Iterable<String> taken}) {
  return showAppSheet<CustomFieldSetting>(
    context,
    title: field == null ? context.l10n.newCustomField : context.l10n.editCustomField,
    builder: (_) => _CustomFieldEditor(field: field, taken: {for (final name in taken) name.trim().toLowerCase()}),
  );
}

class _CustomFieldEditor extends StatefulWidget {
  const _CustomFieldEditor({required this.field, required this.taken});
  final CustomFieldSetting? field;
  final Set<String> taken;

  @override
  State<_CustomFieldEditor> createState() => _CustomFieldEditorState();
}

class _CustomFieldEditorState extends State<_CustomFieldEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.field?.name ?? '');
  final _option = TextEditingController();
  late CustomFieldType _type = widget.field?.type ?? CustomFieldType.text;
  late final List<String> _options = [...?widget.field?.options];
  String? _optionsError;

  @override
  void dispose() {
    _name.dispose();
    _option.dispose();
    super.dispose();
  }

  /// Adds what was typed; a comma-separated list adds several at once.
  void _addOptions() {
    setState(() {
      for (final raw in _option.text.split(',')) {
        final option = raw.trim();
        if (option.isEmpty || _options.length >= maxCustomFieldOptions) continue;
        if (_options.any((o) => o.toLowerCase() == option.toLowerCase())) continue;
        _options.add(option.length > 40 ? option.substring(0, 40) : option);
      }
      _option.clear();
      _optionsError = null;
    });
  }

  void _save() {
    if (_option.text.trim().isNotEmpty) _addOptions();
    final valid = _form.currentState!.validate();
    final isOption = _type == CustomFieldType.option;
    if (isOption && _options.isEmpty) {
      setState(() => _optionsError = context.l10n.optionNeeded);
      return;
    }
    if (!valid) return;
    Navigator.pop(
      context,
      CustomFieldSetting(
        name: _name.text.trim(),
        printInInvoice: widget.field?.printInInvoice ?? false,
        type: _type,
        options: isOption ? List.unmodifiable(_options) : const [],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isOption = _type == CustomFieldType.option;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.lg),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _name,
              label: l10n.fieldName,
              hint: l10n.fieldNameHint,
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
              child: SegmentedButton<CustomFieldType>(
                showSelectedIcon: false,
                segments: [
                  for (final type in CustomFieldType.values) ButtonSegment(value: type, label: Text(customFieldTypeLabel(context, type))),
                ],
                selected: {_type},
                onSelectionChanged: (selection) => setState(() {
                  _type = selection.first;
                  _optionsError = null;
                }),
              ),
            ),
            if (isOption) ...[
              const SizedBox(height: Insets.lg),
              LabeledField(
                label: l10n.fieldOptions,
                isRequired: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_options.isNotEmpty) ...[
                      Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: [
                        for (final option in _options)
                          InputChip(
                            label: Text(option),
                            onDeleted: () => setState(() => _options.remove(option)),
                            deleteButtonTooltipMessage: l10n.removeOption(option),
                          ),
                      ]),
                      const SizedBox(height: Insets.sm),
                    ],
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: TextField(
                          controller: _option,
                          autofocus: widget.field != null && widget.field!.type != CustomFieldType.option,
                          enabled: _options.length < maxCustomFieldOptions,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _addOptions(),
                          decoration: InputDecoration(
                            hintText: _options.isEmpty ? l10n.optionsHint : l10n.addOption,
                            errorText: _optionsError,
                          ),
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
                  ],
                ),
              ),
            ],
            const SizedBox(height: Insets.xl),
            FilledButton(onPressed: _save, child: Text(widget.field == null ? l10n.add : l10n.save)),
          ],
        ),
      ),
    );
  }
}
