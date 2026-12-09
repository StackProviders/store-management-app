import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/barcode.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/scanner.dart';
import '../../core/widgets/serial_sheet.dart';
import '../../core/widgets/variant_picker.dart';
import '../../l10n/l10n.dart';
import 'serial_picker.dart';

/// Add or remove stock with a reason. [item] is the item **detail**, so its
/// serials are the ones the sheet offers.
///
/// For a serial-tracked item one serial is one unit, so the serials decide the
/// quantity. Adding scans the new units in; reducing picks from the units on
/// the shelf, because the server only takes back a serial it holds unsold
/// (`assertSerialsRemovable`) — a typed or guessed one is a failed save.
Future<void> showStockAdjustment(BuildContext context, WidgetRef ref, Item item) {
  return showAppSheet<void>(
    context,
    title: context.l10n.adjustStock,
    subtitle: context.l10n.nowInStock(item.name, stockAmount(item, item.currentStock)),
    scrollable: false,
    builder: (_) => StockAdjustSheet(item: item),
  );
}

class StockAdjustSheet extends ConsumerStatefulWidget {
  const StockAdjustSheet({super.key, required this.item});
  final Item item;

  @override
  ConsumerState<StockAdjustSheet> createState() => _StockAdjustSheetState();
}

class _StockAdjustSheetState extends ConsumerState<StockAdjustSheet> {
  final _qty = TextEditingController(text: '1');
  final _reason = TextEditingController();
  late final TextEditingController _price;
  final _serials = <String>[];
  final _key = IdempotencyKey();

  String _mode = 'add';
  late bool _showCost;

  /// The combination being adjusted, for an item counted by option: stock
  /// moves into or out of one combination at a time, and new serials join it
  /// (docs/VARIANT_STOCK_PLAN.md).
  String? _variantId;

  Item get _item => widget.item;
  bool get _reducing => _mode == 'reduce';
  bool get _tracksSerials => _item.serialNoTracking;

  /// Units on the shelf that carry a serial — what a reduction can pick from.
  /// For an item counted by option only the chosen combination's units: a
  /// serial of another one would be refused.
  List<String> get _inStock =>
      _item.serialsOf(_item.countsByOption ? _variantId : null).map((s) => s.serialNo).toList();

  /// What the side of the sheet being used counts against.
  Qty get _stockHere => _item.countsByOption ? _item.stockOf(_variantId) : _item.currentStock;

  /// For an item kept in two units (kg and gm) the amount is typed in the
  /// primary one unless the shop switches ("1.5" kg), and sent in the unit
  /// stock is counted in (1500 gm) — the same as the item form's stock boxes.
  bool _inPrimary = true;

  /// The exact count behind text the sheet wrote itself — "All", or the
  /// amount retyped on a unit switch — which the primary unit may only hold
  /// rounded: all of 1,500.5 gm shows as 1.501 kg but still means 1,500.5 gm.
  ({String text, bool primary, Qty count})? _held;

  /// How many of the counting unit make one primary unit, when the amount can
  /// be typed in either; null for an item kept in one unit, or counted by
  /// serial (one serial is one of the counting unit).
  Qty? get _rate => _item.hasSecondaryUnit && !_tracksSerials ? _item.conversionRate : null;

  bool get _typingPrimary => _inPrimary && _rate != null;

  /// May be a fraction of the unit stock is counted in (2.5 kg).
  Qty get _quantity {
    if (_tracksSerials) return _serials.length.toDouble();
    final held = _held;
    if (held != null && held.text == _qty.text && held.primary == _typingPrimary) return held.count;
    return toCountingUnit(parseQuantity(_qty.text) ?? 0, inPrimary: _typingPrimary, rate: _rate);
  }

  /// Puts [count] (in the counting unit) in the box, in the unit being typed.
  void _showCount(Qty count) {
    final rate = _rate;
    final text = quantityInputText(_typingPrimary && rate != null ? toPrimaryUnit(count, rate) : count);
    _qty.text = text;
    _held = (text: text, primary: _typingPrimary, count: count);
  }

  void _switchUnit(bool primary) {
    if (primary == _inPrimary) return;
    final count = _quantity;
    setState(() {
      _inPrimary = primary;
      if (parseQuantity(_qty.text) != null) _showCount(count);
    });
  }

  @override
  void initState() {
    super.initState();
    // Hidden on this device: no cost box, so the stock comes in at the
    // item's own cost, as it does for a role that never sees it.
    _showCost = ref.read(showCostProvider);
    _price = TextEditingController(text: _showCost ? moneyInputText(_item.purchasePrice ?? 0) : '');
  }

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    _price.dispose();
    super.dispose();
  }

  void _setMode(String mode) {
    // Serials picked to remove mean nothing to an addition (and the other way
    // round), so switching sides starts the list again.
    setState(() {
      _mode = mode;
      if (_tracksSerials) _serials.clear();
    });
  }

  /// The whole shelf, to tick or scan: the units this item still has.
  Future<void> _chooseSerials() async {
    final picked = await pickSerials(
      context,
      _item,
      selected: _serials,
      title: context.l10n.serialsToRemove,
      actionLabel: context.l10n.removeSerialsCount,
      variantId: _item.countsByOption ? _variantId : null,
    );
    if (picked == null || !mounted) return;
    setState(() => _serials
      ..clear()
      ..addAll(picked));
  }

  /// Scan the units off the shelf. Only a serial this item still holds counts,
  /// so a wrong box beeps nothing instead of failing at save time.
  Future<void> _scanToRemove() async {
    await scanContinuous(context, title: context.l10n.scanSerialsToRemove, onScan: (code) {
      final match = _inStock.firstWhere((s) => serialMatchesScan(s, code), orElse: () => '');
      if (match.isEmpty) {
        return ScanOutcome.rejected(ScanReject.notForThisItem, message: context.l10n.serialNotForThisItem(code));
      }
      if (_serials.contains(match)) {
        return ScanOutcome.rejected(ScanReject.alreadyAdded, message: context.l10n.serialAlreadyAdded(match));
      }
      setState(() => _serials.add(match));
      return const ScanOutcome.accepted();
    });
  }

  Future<void> _scanNewSerials() async {
    await scanContinuous(context, title: context.l10n.scanSerials, onScan: (code) {
      if (_serials.contains(code)) {
        return ScanOutcome.rejected(ScanReject.alreadyAdded, message: context.l10n.serialAlreadyAdded(code));
      }
      setState(() => _serials.add(code));
      return const ScanOutcome.accepted();
    });
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final quantity = _quantity;
    if (quantity <= 0) {
      showInfo(context, _tracksSerials ? l10n.pickSerialsToAdjust : l10n.enterQuantity);
      return;
    }
    if (_item.countsByOption && _variantId == null) {
      showInfo(context, l10n.chooseCombinationFirst);
      return;
    }
    final body = {
      'mode': _mode,
      'quantity': jsonQty(quantity),
      if (_variantId != null) 'variantId': _variantId,
      if (_reason.text.trim().isNotEmpty) 'reason': _reason.text.trim(),
      if (_mode == 'add' && _price.text.isNotEmpty) 'pricePerUnit': jsonNumber(parseMoney(_price.text)),
      if (_serials.isNotEmpty) 'serialNumbers': [..._serials],
    };
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).create('/items/${_item.id}/stock-adjustments', body, idempotencyKey: _key.forBody(body)),
      success: l10n.stockUpdated,
    );
    if (!ok) return;
    ref.notifyChanged(['items']);
    await ref.read(catalogProvider.notifier).sync();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'add', label: Text(l10n.addStock), icon: const Icon(AppIcons.add)),
                    ButtonSegment(value: 'reduce', label: Text(l10n.reduceStock), icon: const Icon(AppIcons.remove)),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => _setMode(s.first),
                ),
                const SizedBox(height: Insets.lg),
                if (_item.countsByOption) ...[
                  VariantPicker(
                    item: _item,
                    selectedId: _variantId,
                    storeFields: ref.read(storeProvider)?.itemSettings.customFields ?? const [],
                    onSelected: (variant) => setState(() {
                      _variantId = variant?.id;
                      // Serials picked from another combination are not on
                      // this one's shelf.
                      if (_tracksSerials) _serials.clear();
                    }),
                  ),
                  const SizedBox(height: Insets.lg),
                ],
                if (_tracksSerials)
                  _reducing ? _removeSerials(context) : _addSerials(context)
                else
                  _quantityField(context),
                if (_mode == 'add' && _showCost) ...[
                  const SizedBox(height: Insets.md),
                  MoneyField(controller: _price, label: l10n.costPerUnit),
                ],
                const SizedBox(height: Insets.md),
                AppTextField(
                  controller: _reason,
                  label: l10n.reason,
                  hint: _reducing ? l10n.reduceStockReasonHint : l10n.addStockReasonHint,
                ),
              ],
            ),
          ),
        ),
        BottomActionBar(
          child: FilledButton(
            onPressed: _save,
            child: Text(_reducing ? l10n.reduceStockAction : l10n.addStockAction),
          ),
        ),
      ],
    );
  }

  /// Reducing a serial-tracked item: the shelf itself, to tick or scan.
  Widget _removeSerials(BuildContext context) {
    final l10n = context.l10n;
    final stock = _inStock.length;
    return SectionCard(
      padding: const EdgeInsets.all(Insets.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: _chooseSerials,
              icon: const Icon(AppIcons.items, size: 18),
              label: Text(stock > 0 ? l10n.chooseFromStock(stock) : l10n.chooseSerials),
            ),
          ),
          const SizedBox(width: Insets.sm),
          IconButton.filledTonal(
            tooltip: l10n.scanSerialsToRemove,
            onPressed: stock > 0 ? _scanToRemove : null,
            icon: const Icon(AppIcons.scan),
          ),
        ]),
        if (_serials.isEmpty) ...[
          const SizedBox(height: Insets.sm),
          Text(
            stock > 0 ? l10n.pickUnitsLeavingShelf : l10n.noSerialsInStock,
            style: context.text.bodySmall?.copyWith(color: context.palette.muted),
          ),
        ] else ...[
          const SizedBox(height: Insets.md),
          SerialSummaryRow(
            count: _serials.length,
            onTap: () => showSerialSheet(
              context,
              title: widget.item.name,
              serials: _serials,
              onChanged: () => setState(() {}),
              onScan: _scanToRemove,
              // Typing over one would name a unit that is not on the shelf.
              allowEdit: false,
            ),
          ),
          const SizedBox(height: Insets.sm),
          Row(children: [
            Expanded(
              child: Text(
                l10n.serialsSelectedOf(_serials.length, stock),
                style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(onPressed: () => setState(_serials.clear), child: Text(l10n.clear)),
          ]),
        ],
      ]),
    );
  }

  /// Adding to a serial-tracked item: the new units are scanned in, since they
  /// are not on the shelf yet.
  Widget _addSerials(BuildContext context) {
    final l10n = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_serials.isNotEmpty) ...[
        SerialSummaryRow(
          count: _serials.length,
          onTap: () => showSerialSheet(
            context,
            title: widget.item.name,
            serials: _serials,
            onChanged: () => setState(() {}),
            onScan: _scanNewSerials,
          ),
        ),
        const SizedBox(height: Insets.sm),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: ActionChip(
          avatar: const Icon(AppIcons.scan, size: 18),
          label: Text(l10n.scanNewSerials),
          onPressed: _scanNewSerials,
        ),
      ),
      const SizedBox(height: Insets.sm),
      Text(l10n.serialsEqualQuantity(_serials.length), style: context.text.bodySmall),
    ]);
  }

  /// Items counted by the piece: the number, and one tap to clear the shelf.
  Widget _quantityField(BuildContext context) {
    final l10n = context.l10n;
    final stock = _stockHere;
    final over = _reducing && _quantity > stock;
    final variant = _item.variantById(_variantId);
    final rate = _rate;
    final primaryUnit = _item.unit?.shortName;
    final countingUnit = _item.stockUnit?.shortName;
    final canSwitch = rate != null && primaryUnit != null && countingUnit != null;
    final quantity = _quantity;
    // Typed in kg: "= 1,500 gm", what moves. Typed in gm: "≈ 1.5 kg".
    final helper = quantity <= 0
        ? null
        : _typingPrimary
            ? '= ${exactStockAmount(_item, quantity)}'
            : stockInPrimaryUnits(_item, quantity);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (canSwitch) ...[
        Row(children: [
          Expanded(child: Text(l10n.enterStockIn, style: context.text.bodyMedium?.copyWith(color: context.palette.muted))),
          StockUnitSwitch(primaryUnit: primaryUnit, secondaryUnit: countingUnit, primarySelected: _inPrimary, onChanged: _switchUnit),
        ]),
        const SizedBox(height: Insets.sm),
      ],
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: QtyField(
            controller: _qty,
            label: l10n.quantity,
            suffixText: canSwitch && _typingPrimary ? primaryUnit : countingUnit,
            helperText: helper,
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (_reducing && stock > 0) ...[
          const SizedBox(width: Insets.sm),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton(
              onPressed: () => setState(() => _showCount(stock)),
              child: Text(l10n.allCount(_typingPrimary && rate != null ? toPrimaryUnit(stock, rate) : stock)),
            ),
          ),
        ],
      ]),
      if (over) ...[
        const SizedBox(height: Insets.xs),
        Row(children: [
          Icon(AppIcons.warning, size: 15, color: context.status.warning),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              variant == null
                  ? l10n.onlyInStock(stockAmount(_item, stock))
                  : l10n.onlyCombinationInStock(stockAmount(_item, stock), variant.label),
              style: context.text.bodySmall?.copyWith(color: context.status.warning),
            ),
          ),
        ]),
      ],
    ]);
  }
}
