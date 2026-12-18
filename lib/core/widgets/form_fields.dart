import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../device_caps.dart';
import '../providers.dart';
import '../utils/dates.dart';
import '../utils/digit_input.dart';
import '../utils/money.dart';
import 'feedback.dart';
import 'premium.dart';

/// A field's label, always visible above it.
///
/// Material's floating label is compact, but it moves while you type, it
/// notches the outline, and it renders at a different size and colour on a
/// disabled field — two dropdowns side by side did not line up because of it
/// (docs/UI_REDESIGN.md C6). A label that stays put is also still readable
/// once the field has something in it, which is what matters at a counter.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child, this.isRequired = false, this.trailing});

  final String label;
  final Widget child;

  /// Marks the field with the same `*` the server rejects it for.
  final bool isRequired;

  /// A small action beside the label ("Manage units", "Scan").
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w700),
                ),
              ),
              if (isRequired)
                Text(' *', style: context.text.labelMedium?.copyWith(color: context.status.danger, fontWeight: FontWeight.w800)),
              if (trailing != null) ...[const Spacer(), trailing!],
            ],
          ),
        ),
        child,
      ],
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.validator,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.maxLines = 1,
    this.prefixIcon,
    this.suffix,
    this.errorText,
    this.autofocus = false,
    this.enabled = true,
    this.textCapitalization = TextCapitalization.sentences,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.helperText,
    this.isRequired = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;

  /// Enter on a computer, the keyboard's Done on a phone.
  final VoidCallback? onSubmitted;
  final int maxLines;
  final IconData? prefixIcon;
  final Widget? suffix;
  final String? errorText;
  final bool autofocus;
  final bool enabled;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final String? helperText;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: label,
      isRequired: isRequired,
      child: TextFormField(
        controller: controller,
        validator: validator,
        // Once a submit has flagged the field, typing re-checks it, so the
        // error clears as soon as the value is fixed.
        autovalidateMode: AutovalidateMode.onUserInteraction,
        keyboardType: keyboardType,
        textInputAction: maxLines > 1 ? TextInputAction.newline : textInputAction,
        maxLines: maxLines,
        autofocus: autofocus,
        enabled: enabled,
        onChanged: onChanged,
        onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        textCapitalization: textCapitalization,
        inputFormatters: inputFormatters,
        decoration: InputDecoration(
          hintText: hint,
          helperText: helperText,
          errorText: errorText,
          prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
          suffixIcon: suffix,
        ),
      ),
    );
  }
}

/// Single-choice dropdown with the same label treatment as every other field.
class AppDropdownField<T> extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.isRequired = false,
    this.trailing,
    this.helperText,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;

  /// Null disables the field (it keeps its label and height either way).
  final ValueChanged<T?>? onChanged;
  final bool isRequired;
  final Widget? trailing;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: label,
      isRequired: isRequired,
      trailing: trailing,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        icon: const Icon(AppIcons.expandMore, size: 16),
        items: items,
        onChanged: onChanged,
        decoration: InputDecoration(helperText: helperText),
      ),
    );
  }
}

/// Amount input with the ৳ prefix, to the paisa (৳42.50).
class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.errorText,
    this.helperText,
    this.autofocus = false,
    this.enabled = true,
    this.textInputAction = TextInputAction.next,
    this.isRequired = false,
    this.perUnit,
  });

  final TextEditingController controller;
  final String label;

  /// The unit the price is for, "/ Box" at the end of the field.
  final String? perUnit;
  final String? Function(String?)? validator;
  final ValueChanged<Money>? onChanged;

  /// Enter on a computer, the keyboard's Done on a phone.
  final VoidCallback? onSubmitted;
  final String? errorText;
  final String? helperText;
  final bool autofocus;
  final bool enabled;
  final TextInputAction textInputAction;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: label,
      isRequired: isRequired,
      child: TextFormField(
        controller: controller,
        autofocus: autofocus,
        enabled: enabled,
        validator: validator,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        textInputAction: textInputAction,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [DigitsInputFormatter.money, LengthLimitingTextInputFormatter(14)],
        onChanged: onChanged == null ? null : (value) => onChanged!(parseMoney(value)),
        style: moneyStyle(context.text.bodyLarge, weight: FontWeight.w500),
        decoration: InputDecoration(
          prefixText: '৳ ',
          suffixText: perUnit == null ? null : '/ $perUnit',
          // No label inside any more, so the taka sign has to be shown
          // unconditionally rather than only while the field has focus.
          floatingLabelBehavior: FloatingLabelBehavior.always,
          hintText: '0',
          errorText: errorText,
          helperText: helperText,
        ),
      ),
    );
  }
}

/// Discount typed in place on a totals card: label on the left, amount on the
/// right. Amounts over [max] snap back to it. [quickPicks] (label, amount)
/// show under the field while it has focus.
///
/// With [onPercentChanged], a small ৳ / % switch sits beside the field. In %
/// the field takes a percentage of [max] (0 to 100), the amount it comes to
/// shows under the label, and [percentPicks] offer the usual ones (picking
/// one switches to % by itself). The caller keeps the percentage, so the
/// amount follows the subtotal as the cart changes.
class DiscountField extends StatefulWidget {
  const DiscountField({
    super.key,
    required this.controller,
    required this.max,
    required this.onChanged,
    this.quickPicks = const [],
    this.percent,
    this.onPercentChanged,
    this.percentPicks = const [],
  });

  final TextEditingController controller;
  final Money max;

  /// The discount in taka, while it is typed in taka.
  final ValueChanged<Money> onChanged;
  final List<(String, Money)> quickPicks;

  /// The percentage off while the field is in %; null while in taka.
  final int? percent;

  /// The new percentage, or null on going back to taka. Without it there
  /// is no switch and the field is taka only.
  final ValueChanged<int?>? onPercentChanged;
  final List<int> percentPicks;

  @override
  State<DiscountField> createState() => _DiscountFieldState();
}

class _DiscountFieldState extends State<DiscountField> {
  final _focus = FocusNode();

  bool get _inPercent => widget.percent != null;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _write(String text) {
    widget.controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }

  void _apply(Money amount, {bool rewrite = false}) {
    final applied = roundMoney(amount.clamp(0, widget.max));
    if (rewrite || applied != amount) _write(applied == 0 ? '' : moneyInputText(applied));
    widget.onChanged(applied);
  }

  void _applyPercent(int percent, {bool rewrite = false}) {
    final applied = percent.clamp(0, 100);
    if (rewrite || applied != percent) _write(applied == 0 ? '' : '$applied');
    widget.onPercentChanged!(applied);
  }

  /// Keeps the discount across the switch where it can be kept exactly: a
  /// percentage becomes its taka amount, and a taka amount becomes a
  /// percentage only when it is a whole one (৳5,065 of ৳50,650 is 10%).
  void _switchTo({required bool percent}) {
    if (percent == _inPercent) return;
    unawaited(HapticFeedback.selectionClick());
    if (percent) {
      final amount = roundMoney(parseMoney(widget.controller.text).clamp(0, widget.max));
      final share = widget.max > 0 ? roundTo(amount * 100 / widget.max, 6) : 0.0;
      final whole = share == share.truncateToDouble() && percentOf(widget.max, share) == amount ? share.toInt() : 0;
      _applyPercent(whole, rewrite: true);
    } else {
      final amount = percentOf(widget.max, widget.percent!);
      widget.onPercentChanged!(null);
      _apply(amount, rewrite: true);
    }
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final style = moneyStyle(context.text.bodyMedium, weight: FontWeight.w600);
    final inPercent = _inPercent;
    final canSwitch = widget.onPercentChanged != null;
    final amountOff = inPercent ? percentOf(widget.max, widget.percent!) : 0.0;
    final percentPicks = canSwitch ? widget.percentPicks : const <int>[];
    final quickPicks = inPercent ? const <(String, Money)>[] : widget.quickPicks;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.l10n.discount, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
                // What the percentage comes to, as the cart stands now.
                if (amountOff > 0)
                  Text('−${formatMoney(amountOff)}', style: moneyStyle(context.text.bodySmall, weight: FontWeight.w600).copyWith(color: context.status.success)),
              ],
            ),
          ),
          const SizedBox(width: Insets.sm),
          if (canSwitch) ...[
            _DiscountModeSwitch(percent: inPercent, onChanged: (percent) => _switchTo(percent: percent)),
            const SizedBox(width: Insets.sm),
          ],
          SizedBox(
            width: canSwitch ? 112 : 132,
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              keyboardType: inPercent ? TextInputType.number : const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              inputFormatters: [
                inPercent ? DigitsInputFormatter.whole : DigitsInputFormatter.money,
                LengthLimitingTextInputFormatter(inPercent ? 3 : 14),
              ],
              onChanged: (value) => inPercent ? _applyPercent(parseWholeNumber(value) ?? 0) : _apply(parseMoney(value)),
              style: style,
              decoration: InputDecoration(
                isDense: true,
                hintText: '0',
                prefixText: inPercent ? null : '৳ ',
                prefixStyle: style,
                suffixText: inPercent ? '%' : null,
                suffixStyle: style,
                // No label here, so this only keeps the ৳ visible while empty.
                floatingLabelBehavior: FloatingLabelBehavior.always,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
        ]),
        if (_focus.hasFocus && (percentPicks.isNotEmpty || quickPicks.isNotEmpty))
          Padding(
            padding: const EdgeInsets.only(top: Insets.sm),
            child: Wrap(alignment: WrapAlignment.end, spacing: Insets.sm, runSpacing: Insets.xs, children: [
              for (final pick in percentPicks)
                ChoiceChip(
                  label: Text('${formatNumber(pick)}%'),
                  selected: widget.percent == pick,
                  showCheckmark: false,
                  onSelected: (_) => _applyPercent(pick, rewrite: true),
                ),
              for (final (label, amount) in quickPicks) ActionChip(label: Text(label), onPressed: () => _apply(amount, rewrite: true)),
            ]),
          ),
      ]),
    );
  }
}

/// Two small segments, ৳ and %, for how a discount is typed.
class _DiscountModeSwitch extends StatelessWidget {
  const _DiscountModeSwitch({required this.percent, required this.onChanged});
  final bool percent;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget segment(String glyph, {required bool value, required String label}) {
      final selected = percent == value;
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onChanged(value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: ShapeDecoration(shape: const StadiumBorder(), color: selected ? context.colors.primary : Colors.transparent),
                child: Text(
                  glyph,
                  style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w800, color: selected ? context.colors.onPrimary : context.palette.muted),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // A fixed little control: very large text would push the field off the row.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: ShapeDecoration(
          shape: StadiumBorder(side: BorderSide(color: context.palette.hairline)),
          color: context.palette.field,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          segment('৳', value: false, label: context.l10n.discountInTaka),
          segment('%', value: true, label: context.l10n.discountInPercent),
        ]),
      ),
    );
  }
}

/// Which of an item's two units a stock figure is typed in: "kg | gm", the
/// primary unit first. Same look as the discount's ৳ / % switch.
class StockUnitSwitch extends StatelessWidget {
  const StockUnitSwitch({
    super.key,
    required this.primaryUnit,
    required this.secondaryUnit,
    required this.primarySelected,
    required this.onChanged,
  });

  final String primaryUnit;
  final String secondaryUnit;
  final bool primarySelected;

  /// True for the primary unit.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget segment(String unit, {required bool primary}) {
      final selected = primarySelected == primary;
      return Semantics(
        button: true,
        selected: selected,
        label: unit,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: selected
                ? null
                : () {
                    unawaited(HapticFeedback.selectionClick());
                    onChanged(primary);
                  },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 32),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: ShapeDecoration(shape: const StadiumBorder(), color: selected ? context.colors.primary : Colors.transparent),
              child: Text(
                unit,
                style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w800, color: selected ? context.colors.onPrimary : context.palette.muted),
              ),
            ),
          ),
        ),
      );
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: ShapeDecoration(
          shape: StadiumBorder(side: BorderSide(color: context.palette.hairline)),
          color: context.palette.field,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          segment(primaryUnit, primary: true),
          segment(secondaryUnit, primary: false),
        ]),
      ),
    );
  }
}

/// Quantity or stock input, to a thousandth (1.5 kg, 0.25 kg).
class QtyField extends StatelessWidget {
  const QtyField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.onChanged,
    this.suffixText,
    this.helperText,
    this.enabled = true,
    this.isRequired = false,
    this.beside,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final ValueChanged<Qty>? onChanged;
  final String? suffixText;
  final String? helperText;
  final bool enabled;
  final bool isRequired;

  /// What stands on the box's right, with its own gap: the "All" button. It
  /// takes the box's own height, so the two are on one line; the helper text
  /// goes under both. Where the button comes and goes pass an empty box
  /// instead of null, so the field keeps its focus.
  final Widget? beside;

  @override
  Widget build(BuildContext context) {
    final beside = this.beside;
    final helper = helperText;
    final field = TextFormField(
      controller: controller,
      enabled: enabled,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [DigitsInputFormatter.quantity, LengthLimitingTextInputFormatter(13)],
      onChanged: onChanged == null ? null : (value) => onChanged!(parseQuantity(value) ?? 0),
      decoration: InputDecoration(
        hintText: '0',
        suffixText: suffixText,
        helperText: beside == null ? helper : null,
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
    );
    return LabeledField(
      label: label,
      isRequired: isRequired,
      child: beside == null
          ? field
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [Expanded(child: field), beside],
                  ),
                ),
                if (helper != null)
                  Padding(
                    // Where the box would write it itself.
                    padding: const EdgeInsets.fromLTRB(20, 4, 16, 0),
                    child: Text(helper, style: context.text.bodySmall),
                  ),
              ],
            ),
    );
  }
}

/// Whole-number input (days, counts, a tax rate).
class IntField extends StatelessWidget {
  const IntField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.onChanged,
    this.suffixText,
    this.helperText,
    this.enabled = true,
    this.isRequired = false,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final ValueChanged<int>? onChanged;
  final String? suffixText;
  final String? helperText;
  final bool enabled;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: label,
      isRequired: isRequired,
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        validator: validator,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        keyboardType: TextInputType.number,
        inputFormatters: [DigitsInputFormatter.whole, LengthLimitingTextInputFormatter(9)],
        onChanged: onChanged == null ? null : (value) => onChanged!(parseWholeNumber(value) ?? 0),
        decoration: InputDecoration(
          hintText: '0',
          suffixText: suffixText,
          helperText: helperText,
          floatingLabelBehavior: FloatingLabelBehavior.always,
        ),
      ),
    );
  }
}

String? requiredText(String? value, [String? message]) =>
    (value == null || value.trim().isEmpty) ? (message ?? currentL10n.required) : null;

String? optionalEmail(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim()) ? null : currentL10n.invalidEmail;
}

/// Tap-to-pick date field.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.firstDate, this.lastDate, this.clearable = false});

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: label,
      child: InkWell(
        borderRadius: Radii.field,
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: value ?? DateTime.now(),
            firstDate: firstDate ?? DateTime(2015),
            lastDate: lastDate ?? DateTime(DateTime.now().year + 30),
          );
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            prefixIcon: const Icon(AppIcons.event),
            suffixIcon: clearable && value != null
                ? IconButton(icon: const Icon(AppIcons.close), onPressed: () => onChanged(null))
                : null,
          ),
          child: Text(
            value == null ? context.l10n.selectDate : formatDate(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: value == null ? TextStyle(color: context.palette.subtle) : null,
          ),
        ),
      ),
    );
  }
}

/// A moment in the **store's** timezone: the date on the left, the time on
/// the right, each opening its own picker.
///
/// [value] is UTC, as everything else that crosses the API is; what the user
/// picks and reads is the shop's wall clock (`core/utils/dates.dart`), so a
/// promised "12:00" means noon in the shop even on a phone set elsewhere.
class DateTimeField extends StatelessWidget {
  const DateTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.enabled = true,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final wall = storeWallClock(value);
    return LabeledField(
      label: label,
      child: Row(children: [
        Expanded(
          flex: 3,
          child: _Slot(
            icon: AppIcons.event,
            text: formatDate(wall),
            enabled: enabled,
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: wall,
                firstDate: firstDate == null ? DateTime(2015) : storeWallClock(firstDate!),
                lastDate: lastDate == null ? DateTime(DateTime.now().year + 5) : storeWallClock(lastDate!),
              );
              if (picked == null) return;
              onChanged(fromStoreWallClock(DateTime.utc(picked.year, picked.month, picked.day, wall.hour, wall.minute)));
            },
          ),
        ),
        const SizedBox(width: Insets.sm),
        Expanded(
          flex: 2,
          child: _Slot(
            icon: AppIcons.timer,
            text: formatTime(wall),
            enabled: enabled,
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: wall.hour, minute: wall.minute),
              );
              if (picked == null) return;
              onChanged(fromStoreWallClock(DateTime.utc(wall.year, wall.month, wall.day, picked.hour, picked.minute)));
            },
          ),
        ),
      ]),
    );
  }
}

/// One tappable half of a [DateTimeField].
class _Slot extends StatelessWidget {
  const _Slot({required this.icon, required this.text, required this.enabled, required this.onTap});
  final IconData icon;
  final String text;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: Radii.field,
        onTap: enabled ? onTap : null,
        child: InputDecorator(
          decoration: InputDecoration(prefixIcon: Icon(icon), enabled: enabled),
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
}

/// Horizontal single-select chips (payment method, type, status…).
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({super.key, required this.options, required this.selected, required this.label, required this.onSelected, this.icon, this.logo});

  final List<T> options;
  final T? selected;
  final String Function(T) label;
  final IconData Function(T)? icon;

  /// An asset image shown in place of [icon] when it gives one (a brand's mark).
  final String? Function(T)? logo;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: Insets.sm,
      runSpacing: Insets.sm,
      children: [
        for (final option in options)
          Semantics(
            selected: option == selected,
            button: true,
            child: Pressable(
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(option);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: option == selected ? context.colors.primaryContainer : context.palette.card,
                  borderRadius: BorderRadius.circular(Radii.md),
                  border: Border.all(
                    color: option == selected ? context.colors.primary : context.palette.hairline,
                    width: option == selected ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (logo?.call(option) case final asset?) ...[
                      Image.asset(asset, width: 18, height: 18, excludeFromSemantics: true),
                      const SizedBox(width: 8),
                    ] else if (icon != null) ...[
                      Icon(icon!(option), size: 18, color: option == selected ? context.colors.primary : context.palette.muted),
                      const SizedBox(width: 8),
                    ],
                    // Wraps rather than run off a narrow phone at large text.
                    Flexible(
                      child: Text(
                        label(option),
                        style: context.text.labelLarge?.copyWith(
                          color: option == selected ? context.colors.onPrimaryContainer : context.colors.onSurface,
                          fontWeight: option == selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Payment methods offered when money comes in or goes out, in the shop's
/// order (the server keeps the same list in `lib/payment-methods.ts`). Older
/// records may carry others (`card`, `other`, `rocket`, no longer offered
/// since NEXT_TASKS ৮) or other spellings (`nagad`, `bank`); they still
/// display through [paymentMethodLabel].
const paymentMethods = ['cash', 'bkash', 'nogod', 'bangla_qr', 'bank_transfer'];

const _paymentMethodAliases = {'nagad': 'nogod', 'bank': 'bank_transfer', 'banglaqr': 'bangla_qr'};

/// The canonical value of a stored or picked method (`nagad` → `nogod`).
String normalizePaymentMethod(String? method) {
  final key = (method ?? '').trim().toLowerCase();
  return _paymentMethodAliases[key] ?? key;
}

String paymentMethodLabel(String? method) {
  final l10n = currentL10n;
  final key = normalizePaymentMethod(method);
  return switch (key) {
    'cash' => l10n.methodCash,
    'bkash' => l10n.methodBkash,
    'nogod' => l10n.methodNagad,
    'rocket' => l10n.methodRocket,
    'bangla_qr' => l10n.methodBanglaQr,
    'bank_transfer' => l10n.methodBank,
    'card' => l10n.methodCard,
    'other' => l10n.methodOther,
    '' => '—',
    _ => key.replaceAll('_', ' ').replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase()),
  };
}

IconData paymentMethodIcon(String method) {
  return switch (normalizePaymentMethod(method)) {
    'cash' => AppIcons.cash,
    'bkash' || 'nogod' || 'rocket' => AppIcons.mobileMoney,
    'bangla_qr' => AppIcons.qrCode,
    'bank_transfer' => AppIcons.bank,
    'card' => AppIcons.card,
    _ => AppIcons.moreHoriz,
  };
}

/// The brand's own mark for a method, where the app has it (assets/payment/SOURCES.md).
String? paymentMethodLogo(String method) => switch (normalizePaymentMethod(method)) {
      'nogod' => 'assets/payment/nagad.png',
      'bkash' => 'assets/payment/bkash.png',
      _ => null,
    };

/// Methods paid through a provider that issues a transaction ID worth keeping.
bool paymentMethodNeedsReference(String? method) =>
    const {'bkash', 'nogod', 'rocket', 'bangla_qr', 'bank_transfer'}.contains(normalizePaymentMethod(method));

/// Lets the user pick photos (camera/gallery), compresses them to ≤1600px and
/// uploads to `/uploads` with [purpose]. Holds the resulting URLs.
class PhotoPickerField extends ConsumerStatefulWidget {
  const PhotoPickerField({
    super.key,
    required this.urls,
    required this.onChanged,
    required this.purpose,
    this.maxPhotos = 6,
    this.label,
  });

  final List<String> urls;
  final ValueChanged<List<String>> onChanged;
  final String purpose;
  final int maxPhotos;
  final String? label;

  @override
  ConsumerState<PhotoPickerField> createState() => _PhotoPickerFieldState();
}

class _PhotoPickerFieldState extends ConsumerState<PhotoPickerField> {
  int _uploading = 0;

  Future<void> _add() async {
    final sources = DeviceCaps.photoSources;
    final source = sources.length == 1
        ? sources.single
        : await pickOption<ImageSource>(
            context,
            title: context.l10n.addPhoto,
            options: sources,
            label: (s) => s == ImageSource.camera ? context.l10n.takePhoto : context.l10n.chooseFromGallery,
            icon: (s) => s == ImageSource.camera ? AppIcons.camera : AppIcons.gallery,
          );
    if (source == null) return;
    final picker = ImagePicker();
    // [compressImage] needs a file on disk, which the browser doesn't have, so
    // there the picker scales the photo down instead.
    final maxSide = kIsWeb ? _uploadMaxSide.toDouble() : null;
    final quality = kIsWeb ? _uploadQuality : null;
    final picked = source == ImageSource.gallery
        ? await picker.pickMultiImage(limit: widget.maxPhotos - widget.urls.length, maxWidth: maxSide, maxHeight: maxSide, imageQuality: quality)
        : [if (await picker.pickImage(source: source, maxWidth: maxSide, maxHeight: maxSide, imageQuality: quality) case final XFile file) file];
    if (picked.isEmpty || !mounted) return;

    setState(() => _uploading += picked.length);
    final urls = [...widget.urls];
    for (final file in picked) {
      try {
        final compressed = await compressImage(file);
        final url = await ref.read(apiClientProvider).uploadFile(compressed, purpose: widget.purpose);
        urls.add(url);
        widget.onChanged([...urls]);
      } catch (error) {
        if (mounted) showError(context, error);
      } finally {
        if (mounted) setState(() => _uploading--);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = widget.urls.length + _uploading < widget.maxPhotos;
    return LabeledField(
      label: widget.label ?? context.l10n.photos,
      child: SizedBox(
        height: 88,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final (index, url) in widget.urls.indexed)
              Padding(
                padding: const EdgeInsets.only(right: Insets.sm),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(imageUrl: url, width: 88, height: 88, fit: BoxFit.cover, memCacheWidth: 240),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: InkWell(
                        onTap: () => widget.onChanged([...widget.urls]..removeAt(index)),
                        child: Container(
                          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                          padding: const EdgeInsets.all(3),
                          child: const Icon(AppIcons.close, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                    if (index == 0 && widget.maxPhotos > 1)
                      Positioned(
                        left: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                          child: Text(context.l10n.cover, style: const TextStyle(color: Colors.white, fontSize: 10)),
                        ),
                      ),
                  ],
                ),
              ),
            for (var i = 0; i < _uploading; i++)
              Padding(
                padding: const EdgeInsets.only(right: Insets.sm),
                child: Container(
                  width: 88,
                  height: 88,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: context.colors.surfaceContainerHighest),
                  child: const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
                ),
              ),
            if (canAdd)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _add,
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.colors.outlineVariant),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(AppIcons.addPhoto, color: context.colors.primary),
                      const SizedBox(height: 4),
                      Text(context.l10n.add, style: context.text.labelSmall),
                    ],
                  ),
                ),
              ),
          ],
        ),
    ),
    );
  }
}

const _uploadMaxSide = 1600;
const _uploadQuality = 80;

/// Re-encode to JPEG ≤1600px / quality 80 before upload (server limit is 5 MB).
///
/// The browser build returns [source] as it is: there is no file to re-encode,
/// and its picker already scaled the photo ([PhotoPickerField]).
Future<XFile> compressImage(XFile source, {int maxSide = _uploadMaxSide, int quality = _uploadQuality}) async {
  if (kIsWeb) return source;
  try {
    final dir = await getTemporaryDirectory();
    final target = '${dir.path}${Platform.pathSeparator}up_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final result = await FlutterImageCompress.compressAndGetFile(
      source.path,
      target,
      minWidth: maxSide,
      minHeight: maxSide,
      quality: quality,
      format: CompressFormat.jpeg,
    );
    return result == null ? source : XFile(result.path);
  } catch (_) {
    return source;
  }
}
