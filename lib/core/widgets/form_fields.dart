import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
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
    this.helperText,
    this.isRequired = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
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
        keyboardType: keyboardType,
        textInputAction: maxLines > 1 ? TextInputAction.newline : textInputAction,
        maxLines: maxLines,
        autofocus: autofocus,
        enabled: enabled,
        onChanged: onChanged,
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

/// Whole-taka amount input with the ৳ prefix.
class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.onChanged,
    this.errorText,
    this.helperText,
    this.autofocus = false,
    this.enabled = true,
    this.textInputAction = TextInputAction.next,
    this.isRequired = false,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final ValueChanged<int>? onChanged;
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
        textInputAction: textInputAction,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
        onChanged: onChanged == null ? null : (value) => onChanged!(parseMoney(value)),
        style: moneyStyle(context.text.bodyLarge, weight: FontWeight.w500),
        decoration: InputDecoration(
          prefixText: '৳ ',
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
class DiscountField extends StatefulWidget {
  const DiscountField({super.key, required this.controller, required this.max, required this.onChanged, this.quickPicks = const []});

  final TextEditingController controller;
  final int max;
  final ValueChanged<int> onChanged;
  final List<(String, int)> quickPicks;

  @override
  State<DiscountField> createState() => _DiscountFieldState();
}

class _DiscountFieldState extends State<DiscountField> {
  final _focus = FocusNode();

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

  void _apply(int amount, {bool rewrite = false}) {
    final applied = amount.clamp(0, widget.max);
    if (rewrite || applied != amount) {
      final text = applied == 0 ? '' : '$applied';
      widget.controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    }
    widget.onChanged(applied);
  }

  @override
  Widget build(BuildContext context) {
    final style = moneyStyle(context.text.bodyMedium, weight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(context.l10n.discount, style: context.text.bodyMedium?.copyWith(color: context.palette.muted))),
          const SizedBox(width: Insets.md),
          SizedBox(
            width: 132,
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
              onChanged: (value) => _apply(parseMoney(value)),
              style: style,
              decoration: InputDecoration(
                isDense: true,
                hintText: '0',
                prefixText: '৳ ',
                prefixStyle: style,
                // No label here, so this only keeps the ৳ visible while empty.
                floatingLabelBehavior: FloatingLabelBehavior.always,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
        ]),
        if (_focus.hasFocus && widget.quickPicks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Insets.sm),
            child: Wrap(alignment: WrapAlignment.end, spacing: Insets.sm, runSpacing: Insets.xs, children: [
              for (final (label, amount) in widget.quickPicks) ActionChip(label: Text(label), onPressed: () => _apply(amount, rewrite: true)),
            ]),
          ),
      ]),
    );
  }
}

/// Integer input (quantities, days, stock).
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
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
        onChanged: onChanged == null ? null : (value) => onChanged!(int.tryParse(value) ?? 0),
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

/// Horizontal single-select chips (payment method, type, status…).
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({super.key, required this.options, required this.selected, required this.label, required this.onSelected, this.icon});

  final List<T> options;
  final T? selected;
  final String Function(T) label;
  final IconData Function(T)? icon;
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
                    if (icon != null) ...[
                      Icon(icon!(option), size: 18, color: option == selected ? context.colors.primary : context.palette.muted),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label(option),
                      style: context.text.labelLarge?.copyWith(
                        color: option == selected ? context.colors.onPrimaryContainer : context.colors.onSurface,
                        fontWeight: option == selected ? FontWeight.w800 : FontWeight.w600,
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
/// records may carry others (`card`, `other`) or other spellings (`nagad`,
/// `bank`); they still display through [paymentMethodLabel].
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
    'bkash' || 'nogod' => AppIcons.mobileMoney,
    'bangla_qr' => AppIcons.qrCode,
    'bank_transfer' => AppIcons.bank,
    'card' => AppIcons.card,
    _ => AppIcons.moreHoriz,
  };
}

/// Methods paid through a provider that issues a transaction ID worth keeping.
bool paymentMethodNeedsReference(String? method) =>
    const {'bkash', 'nogod', 'bangla_qr', 'bank_transfer'}.contains(normalizePaymentMethod(method));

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
    final picked = source == ImageSource.gallery
        ? await picker.pickMultiImage(limit: widget.maxPhotos - widget.urls.length)
        : [if (await picker.pickImage(source: source) case final XFile file) file];
    if (picked.isEmpty || !mounted) return;

    setState(() => _uploading += picked.length);
    final urls = [...widget.urls];
    for (final file in picked) {
      try {
        final compressed = await compressImage(File(file.path));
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

/// Re-encode to JPEG ≤1600px / quality 80 before upload (server limit is 5 MB).
Future<File> compressImage(File source, {int maxSide = 1600, int quality = 80}) async {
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
    return result == null ? source : File(result.path);
  } catch (_) {
    return source;
  }
}
