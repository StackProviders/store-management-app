import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../item_variants.dart';
import '../models/models.dart';
import '../utils/money.dart';
import 'common.dart';

/// Picks which combination of an item's option fields a line is for — the
/// Color, or the Color and Size, of the units being sold, bought or adjusted
/// (docs/VARIANT_STOCK_PLAN.md).
///
/// One row of chips per field, each chip carrying what that choice holds on
/// the shelf, so the shop picks "Green · 7" rather than reading a list. The
/// choice is only reported once every field has one: a combination is the
/// whole thing or nothing.
class VariantPicker extends StatefulWidget {
  const VariantPicker({
    super.key,
    required this.item,
    required this.selectedId,
    required this.onSelected,
    this.showStock = true,
    this.storeFields = const [],
  });

  final Item item;
  final String? selectedId;
  final ValueChanged<ItemVariant?> onSelected;

  /// Shows what each choice holds. Off where stock is not the point (buying).
  final bool showStock;

  /// The store's own option fields, so the choices stay in the order the
  /// settings offer them.
  final List<CustomFieldSetting> storeFields;

  @override
  State<VariantPicker> createState() => _VariantPickerState();
}

class _VariantPickerState extends State<VariantPicker> {
  late Map<String, String> _picked = _optionsOf(widget.selectedId);

  Map<String, String> _optionsOf(String? variantId) =>
      Map.of(widget.item.variantById(variantId)?.options ?? const {});

  @override
  void didUpdateWidget(VariantPicker old) {
    super.didUpdateWidget(old);
    // A serial scanned at the till picks the combination for us: follow it.
    if (old.selectedId != widget.selectedId && widget.selectedId != _resolved()?.id) {
      _picked = _optionsOf(widget.selectedId);
    }
  }

  ItemVariant? _resolved() {
    if (_picked.length < widget.item.variantFields.length) return null;
    return widget.item.variantWithOptions(_picked);
  }

  /// What this choice holds, given the other fields already picked: the chip's
  /// own number for a single field, the row's total for the rest.
  Qty _stockFor(String field, String option) {
    var total = 0.0;
    for (final variant in widget.item.sellableVariants) {
      if (variant.option(field) != option) continue;
      final matchesRest = _picked.entries
          .where((e) => e.key != field)
          .every((e) => variant.option(e.key) == e.value);
      if (matchesRest) total += variant.stock;
    }
    return roundQty(total);
  }

  List<String> _optionsFor(String field) => widget.item.optionsFor(
        field,
        storeOptions: widget.storeFields.where((f) => f.name == field).firstOrNull?.options ?? const [],
      );

  void _pick(String field, String option) {
    setState(() {
      if (_picked[field] == option) {
        _picked.remove(field);
      } else {
        _picked[field] = option;
      }
    });
    widget.onSelected(_resolved());
  }

  @override
  Widget build(BuildContext context) {
    final fields = widget.item.variantFields;
    if (fields.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final field in fields) ...[
          Text(
            field,
            style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: context.palette.muted),
          ),
          const SizedBox(height: Insets.xs),
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.sm,
            children: [
              for (final option in _optionsFor(field))
                _OptionChip(
                  label: option,
                  stock: widget.showStock ? _stockFor(field, option) : null,
                  selected: _picked[field] == option,
                  onTap: () => _pick(field, option),
                ),
            ],
          ),
          if (field != fields.last) const SizedBox(height: Insets.md),
        ],
      ],
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({required this.label, required this.selected, required this.onTap, this.stock});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Qty? stock;

  @override
  Widget build(BuildContext context) {
    final empty = stock != null && stock! <= 0;
    final border = selected ? context.colors.primary : context.palette.hairline;
    return Semantics(
      selected: selected,
      button: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? context.colors.primaryContainer : context.palette.card,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: border, width: selected ? 1.6 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: context.text.labelLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? context.colors.onPrimaryContainer : context.colors.onSurface,
                ),
              ),
              if (stock != null) ...[
                const SizedBox(width: 6),
                Text(
                  formatQuantity(stock!),
                  style: context.text.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: empty ? context.status.warning : context.palette.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for one combination in a sheet and returns it — for the places that
/// need it before anything else can happen: a serial being scanned in, a line
/// added at the till, a stock adjustment.
Future<ItemVariant?> pickVariant(
  BuildContext context,
  Item item, {
  String? selectedId,
  String? title,
  String? subtitle,
  bool showStock = true,
  List<CustomFieldSetting> storeFields = const [],
}) {
  return showAppSheet<ItemVariant>(
    context,
    title: title ?? context.l10n.chooseCombination(variantFieldList(item.variantFields)),
    subtitle: subtitle ?? item.name,
    builder: (sheetContext) => _VariantPickSheet(
      item: item,
      selectedId: selectedId,
      showStock: showStock,
      storeFields: storeFields,
    ),
  );
}

class _VariantPickSheet extends StatefulWidget {
  const _VariantPickSheet({
    required this.item,
    required this.selectedId,
    required this.showStock,
    required this.storeFields,
  });

  final Item item;
  final String? selectedId;
  final bool showStock;
  final List<CustomFieldSetting> storeFields;

  @override
  State<_VariantPickSheet> createState() => _VariantPickSheetState();
}

class _VariantPickSheetState extends State<_VariantPickSheet> {
  ItemVariant? _picked;

  @override
  void initState() {
    super.initState();
    _picked = widget.item.variantById(widget.selectedId);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VariantPicker(
            item: widget.item,
            selectedId: _picked?.id,
            showStock: widget.showStock,
            storeFields: widget.storeFields,
            onSelected: (variant) => setState(() => _picked = variant),
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: _picked == null ? null : () => Navigator.pop(context, _picked),
            child: Text(_picked == null
                ? context.l10n.chooseCombination(variantFieldList(widget.item.variantFields))
                : context.l10n.useCombination(_picked!.label)),
          ),
        ],
      ),
    );
  }
}

/// The combination a line carries, as a small badge next to its name.
class VariantBadge extends StatelessWidget {
  const VariantBadge(this.label, {super.key, this.dense = false});

  final String label;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 8, vertical: dense ? 1 : 3),
      decoration: BoxDecoration(
        color: context.colors.secondaryContainer,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Text(
        label,
        style: (dense ? context.text.labelSmall : context.text.labelMedium)?.copyWith(
          fontWeight: FontWeight.w700,
          color: context.colors.onSecondaryContainer,
        ),
      ),
    );
  }
}
