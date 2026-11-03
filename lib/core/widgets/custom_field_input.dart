import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../models/models.dart';
import 'form_fields.dart';

/// How a custom field type reads in a list: "Text", "Number", "Option".
String customFieldTypeLabel(BuildContext context, CustomFieldType type) => switch (type) {
      CustomFieldType.text => context.l10n.fieldTypeText,
      CustomFieldType.number => context.l10n.fieldTypeNumber,
      CustomFieldType.option => context.l10n.fieldTypeOption,
    };

/// What to save for a custom field from the text in its input: an option
/// spelled as the setting spells it (or nothing, when it is none of them),
/// a number with Bangla digits as ASCII, or the text trimmed. The server
/// checks the same rules, so this only keeps a save from being refused.
String customFieldValue(CustomFieldSetting field, String text) {
  final value = text.trim();
  return switch (field.type) {
    CustomFieldType.option => field.optionFor(value) ?? '',
    CustomFieldType.number => value.replaceAllMapped(RegExp('[০-৯]'), (m) => '${m[0]!.codeUnitAt(0) - 0x09E6}'),
    CustomFieldType.text => value,
  };
}

/// The input a custom field's type calls for, over a text [controller]:
/// free text, a number, or one of the field's options (or none).
///
/// A value saved before the field became an option, and not among its
/// choices, is named under the dropdown; [customFieldValue] drops it on
/// save unless one of the options is picked.
class CustomFieldInput extends StatelessWidget {
  const CustomFieldInput({super.key, required this.field, required this.controller});

  final CustomFieldSetting field;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return switch (field.type) {
      CustomFieldType.text => AppTextField(controller: controller, label: field.name),
      CustomFieldType.number => AppTextField(
          controller: controller,
          label: field.name,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9০-৯.\-]'))],
          validator: (v) {
            final value = customFieldValue(field, v ?? '');
            return value.isEmpty || RegExp(r'^-?\d+(\.\d+)?$').hasMatch(value) ? null : context.l10n.enterNumber;
          },
        ),
      CustomFieldType.option => ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final typed = value.text.trim();
            final option = field.optionFor(typed);
            return AppDropdownField<String>(
              label: field.name,
              value: option ?? '',
              helperText: typed.isNotEmpty && option == null ? context.l10n.notAnOption(typed) : null,
              items: [
                DropdownMenuItem(value: '', child: Text('—', style: TextStyle(color: context.palette.muted))),
                for (final choice in field.options) DropdownMenuItem(value: choice, child: Text(choice)),
              ],
              onChanged: (choice) => controller.text = choice ?? '',
            );
          },
        ),
    };
  }
}
