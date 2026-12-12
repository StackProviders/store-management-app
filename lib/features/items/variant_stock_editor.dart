import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/item_variants.dart';
import '../../core/models/models.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart';

/// What the item form holds about counting this item's stock by option, and
/// the write it builds from it (docs/VARIANT_STOCK_PLAN.md).
///
/// The shop picks the option fields to count by (Color, or Color and Size),
/// then the choices this item actually comes in; the combinations are every
/// pairing of those. Stock is typed in only when it is being shared out —
/// turning counting on, or re-cutting by other fields. After that it moves
/// through documents like any other stock, and a new combination starts at 0.
class VariantStockDraft {
  /// The option fields to count by, in the order they were picked.
  final List<String> fields = [];

  /// Field name to the options this item comes in.
  final Map<String, Set<String>> chosen = {};

  /// Combination key to the stock typed for it, while sharing out.
  final Map<String, Qty> stock = {};

  /// Lower-cased serial number to the combination key that unit is.
  final Map<String, String> serialKeys = {};

  /// What the item was counted by when the form opened, so the form knows
  /// whether the stock is being shared out again.
  List<String> savedFields = const [];

  /// The combinations on record, for reading their stock back.
  List<ItemVariant> saved = const [];

  bool get on => fields.isNotEmpty;

  /// True when the item was counted by option before this edit.
  bool get wasOn => savedFields.isNotEmpty;

  /// Every combination the item comes in, in field order.
  List<Map<String, String>> get combinations => variantCombinationsOf(fields, chosen);

  /// Sharing out: counting is starting, or the fields it counts by changed.
  /// The stock on hand has to be placed across the combinations by hand,
  /// because no document can say where it was.
  bool get sharingOut =>
      on &&
      (savedFields.length != fields.length ||
          savedFields.indexed.any((e) => e.$2.toLowerCase() != fields[e.$1].toLowerCase()));

  ItemVariant? savedFor(String key) =>
      saved.where((v) => variantKeyOf(fields, v.options) == key).firstOrNull;

  /// What one combination holds right now: the number being typed while
  /// sharing out, else what the server has for it (0 for a new one).
  Qty stockFor(String key) => sharingOut ? (stock[key] ?? 0) : (savedFor(key)?.stock ?? 0);

  /// The units typed in so far, while sharing out.
  Qty get placed => roundQty(combinations.fold<double>(0, (sum, options) => sum + (stock[variantKeyOf(fields, options)] ?? 0)));

  /// Serials with no combination yet — nothing saves until every unit in
  /// stock says which one it is.
  List<String> serialsWithout(List<String> serials) {
    final keys = combinations.map((options) => variantKeyOf(fields, options)).toSet();
    return serials.where((s) => !keys.contains(serialKeys[s.toLowerCase()])).toList();
  }

  /// Fills the draft from an item being edited.
  void loadFrom(Item item) {
    fields
      ..clear()
      ..addAll(item.variantFields);
    savedFields = [...item.variantFields];
    saved = [...item.variants];
    chosen.clear();
    stock.clear();
    serialKeys.clear();
    for (final field in item.variantFields) {
      chosen[field] = {
        for (final variant in item.sellableVariants) ?variant.option(field),
      };
    }
    for (final variant in item.sellableVariants) {
      stock[variantKeyOf(item.variantFields, variant.options)] = variant.stock;
    }
    for (final serial in item.serialNumbers) {
      final variant = item.variantById(serial.variantId);
      if (variant != null) serialKeys[serial.serialNo.toLowerCase()] = variantKeyOf(item.variantFields, variant.options);
    }
  }

  /// Fills the draft from an item being duplicated: its options, none of its
  /// combinations' ids, stock or serials, so the copy starts as a new item.
  void copyFrom(Item item) {
    loadFrom(item);
    savedFields = const [];
    saved = const [];
    stock.clear();
    serialKeys.clear();
  }

  /// Turning a field on or off. The order fields are picked in is the order
  /// their options read in a label ("Green / M").
  void toggleField(String field) {
    if (fields.remove(field)) {
      chosen.remove(field);
    } else if (fields.length < maxVariantFields) {
      fields.add(field);
    }
    _forgetStaleStock();
  }

  void toggleOption(String field, String option) {
    final options = chosen.putIfAbsent(field, () => <String>{});
    if (!options.remove(option)) options.add(option);
    _forgetStaleStock();
  }

  /// Stock and serial choices for combinations the item no longer comes in
  /// mean nothing, and would otherwise come back if the option is re-picked
  /// with a different stock on the shelf.
  void _forgetStaleStock() {
    final keys = combinations.map((options) => variantKeyOf(fields, options)).toSet();
    stock.removeWhere((key, _) => !keys.contains(key));
    serialKeys.removeWhere((_, key) => !keys.contains(key));
  }

  Map<String, String>? optionsForKey(String key) =>
      combinations.where((options) => variantKeyOf(fields, options) == key).firstOrNull;

  String labelForSerial(String serial) {
    final options = optionsForKey(serialKeys[serial.toLowerCase()] ?? '');
    return options == null ? '' : variantLabelOf(fields, options);
  }

  /// What the item write sends. `variantFields: []` stops counting by option;
  /// null means this item never had anything to do with it.
  Json? payload() {
    if (!on) return wasOn ? {'variantFields': <String>[]} : null;
    return {
      'variantFields': fields,
      'variants': [
        for (final options in combinations)
          {'options': options, 'stock': jsonQty(stockFor(variantKeyOf(fields, options)))},
      ],
    };
  }

  /// The serial list for the write: each unit says which combination it is.
  List<Json> serialPayload(List<String> serials) => [
        for (final serial in serials)
          {
            'serialNo': serial,
            'options': ?optionsForKey(serialKeys[serial.toLowerCase()] ?? ''),
          },
      ];
}

/// The item form's "Count stock by option" card.
class VariantStockEditor extends StatefulWidget {
  const VariantStockEditor({
    super.key,
    required this.draft,
    required this.optionFields,
    required this.serialTracking,
    required this.serials,
    required this.stockOnHand,
    required this.onChanged,
    this.stockUnit,
    this.locked = false,
  });

  final VariantStockDraft draft;

  /// The store's option custom fields — the only ones stock may be split by.
  final List<CustomFieldSetting> optionFields;
  final bool serialTracking;

  /// The serials the form holds, so each can be given its combination.
  final List<String> serials;

  /// What the item holds today: what sharing out has to add up to.
  final Qty stockOnHand;
  final VoidCallback onChanged;
  final String? stockUnit;

  /// The store's plan doesn't count stock by option: an item already counted
  /// that way keeps its fields, but no field can be added (the server
  /// refuses it, API_CONTRACT 17.2).
  final bool locked;

  @override
  State<VariantStockEditor> createState() => _VariantStockEditorState();
}

class _VariantStockEditorState extends State<VariantStockEditor> {
  final _controllers = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  VariantStockDraft get _draft => widget.draft;

  TextEditingController _controller(String key) => _controllers.putIfAbsent(
        key,
        () => TextEditingController(text: quantityInputText(_draft.stock[key] ?? 0)),
      );

  void _change(VoidCallback mutate) {
    setState(() {
      mutate();
      // A combination the item no longer comes in takes its stock box with
      // it, so re-picking an option never shows a number the draft dropped.
      final keys = _draft.combinations.map((options) => variantKeyOf(_draft.fields, options)).toSet();
      for (final key in _controllers.keys.toList()) {
        if (!keys.contains(key)) _controllers.remove(key)?.dispose();
      }
    });
    widget.onChanged();
  }

  /// Which combination a serial is, over the combinations in the draft (they
  /// have no ids yet, so this cannot use the item's own picker).
  Future<void> _assignSerial(String serial) async {
    final picked = await showAppSheet<Map<String, String>>(
      context,
      title: context.l10n.chooseCombination(variantFieldList(_draft.fields)),
      subtitle: serial,
      builder: (_) => _DraftCombinationSheet(draft: _draft, selected: _draft.serialKeys[serial.toLowerCase()]),
    );
    if (picked == null) return;
    _change(() => _draft.serialKeys[serial.toLowerCase()] = variantKeyOf(_draft.fields, picked));
  }

  /// Every unit still without a combination, given the same one in a row —
  /// the usual case: a box of one colour scanned in together.
  Future<void> _assignRemaining() async {
    final pending = _draft.serialsWithout(widget.serials);
    if (pending.isEmpty) return;
    final picked = await showAppSheet<Map<String, String>>(
      context,
      title: context.l10n.serialCombinationsTitle,
      subtitle: context.l10n.serialsNeedCombination(pending.length),
      builder: (_) => _DraftCombinationSheet(draft: _draft, selected: null),
    );
    if (picked == null) return;
    final key = variantKeyOf(_draft.fields, picked);
    _change(() {
      for (final serial in pending) {
        _draft.serialKeys[serial.toLowerCase()] = key;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (widget.optionFields.isEmpty) {
      return SectionCard(
        title: l10n.countStockByOption,
        child: Text(l10n.needOptionFieldFirst, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
      );
    }

    return SectionCard(
      title: l10n.countStockByOption,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.countStockByOptionHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.sm,
            children: [
              for (final field in widget.optionFields)
                FilterChip(
                  label: Text(field.name),
                  selected: _draft.fields.contains(field.name),
                  onSelected: (_) {
                    if (widget.locked && !_draft.fields.contains(field.name) && !_draft.savedFields.contains(field.name)) {
                      showPlanUpgradeSheet(context, feature: PlanFeature.variants);
                      return;
                    }
                    _change(() => _draft.toggleField(field.name));
                  },
                ),
            ],
          ),
          if (_draft.on) ...[
            const SizedBox(height: Insets.lg),
            for (final field in _draft.fields) ...[
              Text(
                l10n.optionsItemComesIn(field),
                style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: Insets.xs),
              Wrap(
                spacing: Insets.sm,
                runSpacing: Insets.sm,
                children: [
                  for (final option in widget.optionFields.firstWhere((f) => f.name == field).options)
                    FilterChip(
                      label: Text(option),
                      selected: _draft.chosen[field]?.contains(option) ?? false,
                      onSelected: (_) => _change(() => _draft.toggleOption(field, option)),
                    ),
                ],
              ),
              const SizedBox(height: Insets.md),
            ],
            _combinations(context),
            if (widget.serialTracking && widget.serials.isNotEmpty) ...[
              const SizedBox(height: Insets.lg),
              _serials(context),
            ],
          ],
        ],
      ),
    );
  }

  Widget _combinations(BuildContext context) {
    final l10n = context.l10n;
    final combinations = _draft.combinations;
    if (combinations.isEmpty) {
      return Text(
        l10n.chooseCombination(variantFieldList(_draft.fields)),
        style: context.text.bodySmall?.copyWith(color: context.status.warning, fontWeight: FontWeight.w600),
      );
    }
    // Stock is typed in only while it is being shared out; afterwards it is
    // what documents have left in each combination.
    final editable = _draft.sharingOut && !widget.serialTracking;
    final left = roundQty(widget.stockOnHand - _draft.placed);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.combinationsCount(combinations.length), style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: Insets.sm),
        for (final options in combinations) ...[
          _CombinationRow(
            label: variantLabelOf(_draft.fields, options),
            controller: editable ? _controller(variantKeyOf(_draft.fields, options)) : null,
            stock: _draft.stockFor(variantKeyOf(_draft.fields, options)),
            serialCount: widget.serialTracking
                ? widget.serials.where((s) => _draft.serialKeys[s.toLowerCase()] == variantKeyOf(_draft.fields, options)).length
                : null,
            stockUnit: widget.stockUnit,
            onStock: (value) => _change(() => _draft.stock[variantKeyOf(_draft.fields, options)] = value),
          ),
          const SizedBox(height: Insets.sm),
        ],
        if (editable && widget.stockOnHand > 0) ...[
          Text(l10n.shareOutStock(widget.stockOnHand), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
          const SizedBox(height: Insets.xs),
          Row(children: [
            Icon(
              left == 0 ? AppIcons.check : AppIcons.warning,
              size: 15,
              color: left == 0 ? context.status.success : context.status.warning,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                left == 0
                    ? l10n.allStockPlaced
                    : left > 0
                        ? l10n.stockLeftToPlace(left)
                        : l10n.stockOverPlaced(-left),
                style: context.text.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: left == 0 ? context.status.success : context.status.warning,
                ),
              ),
            ),
          ]),
        ],
      ],
    );
  }

  Widget _serials(BuildContext context) {
    final l10n = context.l10n;
    final pending = _draft.serialsWithout(widget.serials);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Text(l10n.serialCombinationsTitle, style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (pending.isNotEmpty && _draft.combinations.isNotEmpty)
            TextButton(onPressed: _assignRemaining, child: Text(l10n.chooseCombination(variantFieldList(_draft.fields)))),
        ]),
        if (pending.isNotEmpty)
          Text(
            l10n.serialsNeedCombination(pending.length),
            style: context.text.bodySmall?.copyWith(color: context.status.warning, fontWeight: FontWeight.w600),
          ),
        const SizedBox(height: Insets.sm),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final serial in widget.serials)
              ActionChip(
                label: Text(
                  _draft.labelForSerial(serial).isEmpty ? serial : '$serial · ${_draft.labelForSerial(serial)}',
                ),
                avatar: Icon(
                  _draft.labelForSerial(serial).isEmpty ? AppIcons.warning : AppIcons.check,
                  size: 16,
                  color: _draft.labelForSerial(serial).isEmpty ? context.status.warning : context.status.success,
                ),
                onPressed: _draft.combinations.isEmpty ? null : () => _assignSerial(serial),
              ),
          ],
        ),
      ],
    );
  }
}

class _CombinationRow extends StatelessWidget {
  const _CombinationRow({
    required this.label,
    required this.controller,
    required this.stock,
    required this.serialCount,
    required this.onStock,
    this.stockUnit,
  });

  final String label;

  /// Null when stock is not typed here: it moves through documents, or it is
  /// the serials this combination holds.
  final TextEditingController? controller;
  final Qty stock;
  final int? serialCount;
  final ValueChanged<Qty> onStock;
  final String? stockUnit;

  @override
  Widget build(BuildContext context) {
    final shown = serialCount ?? stock;
    final field = controller;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(label, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: Insets.sm),
        if (field != null)
          SizedBox(
            width: 108,
            child: QtyField(
              controller: field,
              label: context.l10n.stock,
              suffixText: stockUnit,
              onChanged: onStock,
            ),
          )
        else
          Text(
            formatQuantity(shown),
            style: context.text.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: shown > 0 ? context.colors.onSurface : context.palette.muted,
            ),
          ),
      ],
    );
  }
}

/// One combination out of the draft's own, for a serial that needs one.
class _DraftCombinationSheet extends StatefulWidget {
  const _DraftCombinationSheet({required this.draft, required this.selected});

  final VariantStockDraft draft;
  final String? selected;

  @override
  State<_DraftCombinationSheet> createState() => _DraftCombinationSheetState();
}

class _DraftCombinationSheetState extends State<_DraftCombinationSheet> {
  String? _key;

  @override
  void initState() {
    super.initState();
    _key = widget.selected;
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.sm,
            children: [
              for (final options in draft.combinations)
                ChoiceChip(
                  label: Text(variantLabelOf(draft.fields, options)),
                  selected: _key == variantKeyOf(draft.fields, options),
                  onSelected: (_) => setState(() => _key = variantKeyOf(draft.fields, options)),
                ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: _key == null
                ? null
                : () => Navigator.pop(context, draft.optionsForKey(_key!)),
            child: Text(context.l10n.save),
          ),
        ],
      ),
    );
  }
}
