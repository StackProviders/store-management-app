import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pickers.dart' show pickItems;
import '../../core/widgets/premium.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../l10n/l10n.dart';
import 'label_models.dart';
import 'label_pdf.dart' show labelCodeOk;
import 'label_print.dart';

/// Putting labels on the shop's list (NEXT_TASKS ৫৮): from a product, from a
/// purchase, or typed by hand.

/// "Barcode labels" is on in More features.
bool labelsOn(StoreContext? store) => store?.isOn('barcodeLabel') ?? false;

/// `GET /labels`: what waits to be printed, and how a label looks.
final labelListProvider = FutureProvider.autoDispose<LabelList>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => (c['labels'] ?? 0) + (c['items'] ?? 0) + (c['store'] ?? 0)));
  return LabelList.fromJson(await ref.read(apiClientProvider).getJson('/labels'));
});

/// Puts [labels] on the list; true once they are there. Says so with a way to
/// the list, except on the list's own page ([quiet]).
Future<bool> addLabels(BuildContext context, WidgetRef ref, List<NewLabel> labels, {bool quiet = false}) =>
    addLabelsWith(context, ProviderScope.containerOf(context, listen: false), labels, quiet: quiet);

/// [addLabels] for a page that may be gone by the time it is asked.
Future<bool> addLabelsWith(BuildContext context, ProviderContainer container, List<NewLabel> labels, {bool quiet = false}) async {
  if (labels.isEmpty) return false;
  final l10n = context.l10n;
  final api = container.read(apiClientProvider);
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  final ok = await runTask(context, () async {
    // The server takes 200 lines at a time.
    for (var start = 0; start < labels.length; start += 200) {
      final body = {
        'lines': [for (final label in labels.sublist(start, math.min(start + 200, labels.length))) label.toJson()],
      };
      await api.create('/labels/lines', body, idempotencyKey: ApiClient.newIdempotencyKey());
    }
  });
  if (!ok) return false;
  container.read(changesProvider.notifier).bump(['labels', 'items']);
  // A product or a size may have got its barcode just now.
  await container.read(catalogProvider.notifier).sync();
  if (!quiet) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        // One with a button stays until it is tapped unless told otherwise.
        persist: false,
        content: Text(l10n.labelsAdded(formatNumber(labelCount(labels)))),
        action: SnackBarAction(label: l10n.labelsOpen, onPressed: () => router.push('/labels')),
      ));
  }
  return true;
}

/// How many labels each of [rows] (a product's sizes, or null for the product
/// itself) gets by what is in stock; 0 where that says nothing. [small]: the
/// labels are for the smaller of its two units.
List<int> _stockCopies(Item item, List<ItemVariant?> rows, {required bool small}) => [
      for (final row in rows)
        if (!item.tracksStock) 0 else _labelsFor(item, row?.stock ?? item.currentStock, small: small),
    ];

int _labelsFor(Item item, num stock, {required bool small}) {
  final count = item.hasSecondaryUnit && !small ? stock / item.conversionRate! : stock;
  return count <= 0 ? 0 : math.min(count.ceil(), LabelLine.maxCopies);
}

List<ItemVariant?> _labelRows(Item item) => item.sellableVariants.isEmpty ? [null] : item.sellableVariants;

/// For pieces, not boxes, of a product kept in two units.
bool _labelsSmall(Item item) => item.hasSecondaryUnit && labelsBySmallUnit(small: item.secondaryUnit, rate: item.conversionRate);

/// Labels for everything [item] has in stock, each size by itself; one of
/// each where nothing is.
List<NewLabel> stockLabels(Item item, {DateTime? now}) {
  final rows = _labelRows(item);
  final small = _labelsSmall(item);
  final copies = _stockCopies(item, rows, small: small);
  final none = copies.every((count) => count == 0);
  return [
    for (final (i, row) in rows.indexed)
      if (none || copies[i] > 0) NewLabel(itemId: item.id, variantId: row?.id, small: small, copies: none ? 1 : copies[i], day: labelDay(now ?? DateTime.now())),
  ];
}

/// Products ticked in the catalog, onto the list: of one it asks how many, of
/// several as many as are in stock, to be changed on the list.
Future<void> pickLabelItems(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final items = await pickItems(context, type: 'product', title: l10n.labelsAddItem, confirm: (count) => count == 0 ? l10n.labelsPickItems : l10n.labelsAddItems(formatNumber(count)));
  if (items == null || items.isEmpty || !context.mounted) return;
  if (items.length == 1) return showItemLabels(context, ref, items.single, onList: true);
  await addLabels(context, ref, [for (final item in items) ...stockLabels(item)], quiet: true);
}

/// How many labels of [item], each of its sizes by itself: to the list, or
/// straight to the printer.
Future<void> showItemLabels(BuildContext context, WidgetRef ref, Item item, {bool onList = false}) async {
  final result = await showAppSheet<(List<NewLabel>, bool)>(
    context,
    title: context.l10n.labelsTitle,
    subtitle: item.name,
    builder: (_) => _ItemLabels(item: item, onList: onList),
  );
  if (result == null || !context.mounted) return;
  final (labels, now) = result;
  if (now) {
    await printLabelsNow(context, ref, item, labels);
  } else {
    await addLabels(context, ref, labels, quiet: onList);
  }
}

class _ItemLabels extends StatefulWidget {
  const _ItemLabels({required this.item, required this.onList});
  final Item item;
  final bool onList;

  @override
  State<_ItemLabels> createState() => _ItemLabelsState();
}

class _ItemLabelsState extends State<_ItemLabels> {
  Item get _item => widget.item;

  late final List<ItemVariant?> _rows = _labelRows(_item);

  /// Of a product kept in two units: labels for pieces, not boxes.
  late bool _small = _labelsSmall(_item);
  late List<int> _copies = _byStock();

  /// As many as are in stock, one where that says nothing.
  List<int> _byStock() => [for (final count in _stockCopies(_item, _rows, small: _small)) count == 0 && _rows.length == 1 ? 1 : count];

  List<NewLabel> get _labels => [
        for (final (i, row) in _rows.indexed)
          if (_copies[i] > 0)
            NewLabel(itemId: _item.id, variantId: row?.id, small: _item.hasSecondaryUnit && _small, copies: _copies[i], day: labelDay(DateTime.now())),
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final total = labelCount(_labels);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_item.hasSecondaryUnit) ...[
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(l10n.labelForEach(_item.secondaryUnit!.shortName))),
              ButtonSegment(value: false, label: Text(l10n.labelForEach(_item.unit?.shortName ?? ''))),
            ],
            selected: {_small},
            onSelectionChanged: (picked) => setState(() {
              _small = picked.first;
              _copies = _byStock();
            }),
          ),
          const SizedBox(height: Insets.md),
        ],
        for (final (i, row) in _rows.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Insets.sm),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(row?.label ?? l10n.labelsHowMany, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                  if (_item.tracksStock)
                    Text(
                      l10n.stockQuantity(stockAmount(_item, row?.stock ?? _item.currentStock)),
                      style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                    ),
                ]),
              ),
              QtyStepper(
                value: _copies[i].toDouble(),
                min: _rows.length == 1 ? 1 : 0,
                onChanged: (value) => setState(() => _copies[i] = value.ceil().clamp(0, LabelLine.maxCopies)),
              ),
            ]),
          ),
        const SizedBox(height: Insets.md),
        FilledButton.icon(
          icon: const Icon(AppIcons.add),
          label: Text(l10n.labelsAdd(formatNumber(total))),
          onPressed: total == 0 ? null : () => Navigator.of(context).pop((_labels, false)),
        ),
        if (!widget.onList) ...[
          const SizedBox(height: Insets.sm),
          OutlinedButton.icon(
            icon: const Icon(AppIcons.print),
            label: Text(l10n.labelsPrintNow),
            onPressed: total == 0 ? null : () => Navigator.of(context).pop((_labels, true)),
          ),
          const SizedBox(height: Insets.sm),
          Text(l10n.labelsAddHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        ],
      ]),
    );
  }
}

/// A label for something that is not one of the shop's products: its name,
/// price and code typed here. Without a code it gets one.
Future<void> showTypedLabel(BuildContext context, WidgetRef ref) async {
  final label = await showAppSheet<NewLabel>(context, title: context.l10n.labelsTyped, subtitle: context.l10n.labelsTypedHelp, builder: (_) => const _TypedLabel());
  if (label != null && context.mounted) await addLabels(context, ref, [label], quiet: true);
}

class _TypedLabel extends StatefulWidget {
  const _TypedLabel();

  @override
  State<_TypedLabel> createState() => _TypedLabelState();
}

class _TypedLabelState extends State<_TypedLabel> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _code = TextEditingController();
  int _copies = 1;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final code = _code.text.trim();
    final codeOk = code.isEmpty || (code.length <= 40 && labelCodeOk(code));
    final ready = _name.text.trim().isNotEmpty && codeOk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTextField(controller: _name, label: l10n.name, autofocus: true, onChanged: (_) => setState(() {})),
        const SizedBox(height: Insets.md),
        MoneyField(controller: _price, label: l10n.salePrice),
        const SizedBox(height: Insets.md),
        AppTextField(
          controller: _code,
          label: l10n.itemCodeBarcode,
          hint: l10n.labelsCodeHint,
          errorText: codeOk ? null : l10n.labelsCodeBad,
          textCapitalization: TextCapitalization.none,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: Insets.md),
        Row(children: [
          Expanded(child: Text(l10n.labelsHowMany, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600))),
          QtyStepper(value: _copies.toDouble(), onChanged: (value) => setState(() => _copies = value.ceil().clamp(1, LabelLine.maxCopies))),
        ]),
        const SizedBox(height: Insets.lg),
        FilledButton.icon(
          icon: const Icon(AppIcons.add),
          label: Text(l10n.labelsAdd(formatNumber(_copies))),
          onPressed: !ready
              ? null
              : () {
                  final name = _name.text.trim();
                  final price = parseMoney(_price.text);
                  Navigator.of(context).pop(NewLabel(
                    name: name.length > 120 ? name.substring(0, 120) : name,
                    price: _price.text.trim().isEmpty ? null : price,
                    code: code.isEmpty ? null : code,
                    copies: _copies,
                    day: labelDay(DateTime.now()),
                  ));
                },
        ),
      ]),
    );
  }
}

/// One of the last purchases, for its goods' labels.
Future<void> showPurchaseLabels(BuildContext context, WidgetRef ref) async {
  final api = ref.read(apiClientProvider);
  final page = await runWithProgress(context, () => api.getPage('/purchases', Purchase.fromJson, query: {'limit': 30}));
  if (page == null || !context.mounted) return;
  final purchases = [for (final purchase in page.items) if (!purchase.isDraft) purchase];
  if (purchases.isEmpty) return showInfo(context, context.l10n.labelsNoPurchase);
  final picked = await showAppSheet<Purchase>(
    context,
    title: context.l10n.labelsFromPurchase,
    builder: (sheet) => Column(children: [
      for (final purchase in purchases)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: Insets.xl),
          title: Text(purchase.partyName, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text([?purchase.referenceNumber, formatDateShort(purchase.date), ?purchase.firstItemName].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: const Icon(AppIcons.chevronRight, size: 18),
          onTap: () => Navigator.of(sheet).pop(purchase),
        ),
      const SizedBox(height: Insets.lg),
    ]),
  );
  if (picked == null || !context.mounted) return;
  final whole = await runWithProgress(context, () async => Purchase.fromJson(await api.getJson('/purchases/${picked.id}')));
  if (whole == null || !context.mounted) return;
  final labels = purchaseLabels(whole);
  if (labels.isEmpty) return showInfo(context, context.l10n.labelsNoPurchase);
  await addLabels(context, ref, labels, quiet: true);
}
