import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import '../printer/printer_screens.dart' show printOnBluetooth;
import 'add_labels.dart' show labelListProvider;
import 'label_models.dart';
import 'label_pdf.dart';

/// Where labels go.
enum LabelTarget {
  /// The print dialog: A4, or a label printer's own roll.
  printer,

  /// A PDF to keep or send.
  pdf,

  /// This phone's Bluetooth printer, one under another on its roll.
  bluetooth,
}

/// Prints [lines]; true once they went to a printer.
Future<bool> printLabels(
  BuildContext context,
  WidgetRef ref, {
  required List<LabelLine> lines,
  required LabelSettings settings,
  required LabelTarget target,
  int from = 1,
}) async {
  if (lines.isEmpty) return false;
  final shop = ref.read(storeProvider)?.name ?? '';
  Future<Uint8List> sheets() => buildLabelSheets(shop: shop, lines: lines, settings: settings, from: from);
  switch (target) {
    case LabelTarget.printer:
      final sheet = settings.sheet;
      return Printing.layoutPdf(
        name: 'labels.pdf',
        format: PdfPageFormat(sheet.pageWidth * PdfPageFormat.mm, sheet.pageHeight * PdfPageFormat.mm),
        // The labels are laid out to the millimetre: the printer must not
        // ask for another shape.
        dynamicLayout: false,
        onLayout: (_) => sheets(),
      );
    case LabelTarget.pdf:
      final bytes = await runWithProgress(context, sheets);
      if (bytes != null) await Printing.sharePdf(bytes: bytes, filename: 'labels-${labelDay(DateTime.now())}.pdf');
      return false;
    case LabelTarget.bluetooth:
      return printOnBluetooth(
        context,
        ref,
        (format) => buildLabelRoll(shop: shop, lines: lines, settings: settings, format: format),
        otherWay: () => Printing.layoutPdf(name: 'labels.pdf', onLayout: (_) => sheets()),
      );
  }
}

/// Gives the products and sizes of [lines] that have no barcode theirs, for
/// whoever may change products, and returns the lines with them.
Future<List<LabelLine>> withCodes(WidgetRef ref, List<LabelLine> lines) async {
  final bare = [for (final line in lines) if (line.itemId != null && line.code == null) line];
  if (bare.isEmpty || !(ref.read(storeProvider)?.can('items', 'update') ?? false)) return lines;
  final json = Json.from(await ref.read(apiClientProvider).post('/labels/codes', body: {
    'itemIds': {for (final line in bare) if (line.variantId == null) line.itemId}.toList(),
    'variantIds': {for (final line in bare) ?line.variantId}.toList(),
  }) as Map);
  final codes = json.obj('codes'), variantCodes = json.obj('variantCodes');
  ref.notifyChanged(['items']);
  await ref.read(catalogProvider.notifier).sync();
  return [
    for (final line in lines)
      line.code != null ? line : line.copyWith(code: line.variantId == null ? codes.strOrNull(line.itemId ?? '') : variantCodes.strOrNull(line.variantId!)),
  ];
}

/// [labels] of [item] straight to the printer, past the list.
Future<void> printLabelsNow(BuildContext context, WidgetRef ref, Item item, List<NewLabel> labels) async {
  final prepared = await runWithProgress(context, () async {
    final settings = (await ref.read(labelListProvider.future)).settings;
    Money? priced(Money? value, bool small) =>
        value == null || !small || (item.conversionRate ?? 0) <= 0 ? value : roundMoney(value / item.conversionRate!);
    final lines = [
      for (final label in labels)
        () {
          final variant = item.variantById(label.variantId);
          return LabelLine(
            itemId: item.id,
            variantId: label.variantId,
            name: item.name,
            variantLabel: variant?.label,
            price: priced(item.salePrice, label.small),
            mrp: priced(item.mrp, label.small),
            unit: !item.hasSecondaryUnit ? null : (label.small ? item.secondaryUnit : item.unit)?.shortName,
            small: label.small,
            code: variant == null ? item.itemCode : variant.code,
            copies: label.copies,
            day: label.day,
          );
        }(),
    ];
    return (await withCodes(ref, lines), settings);
  });
  if (prepared == null || !context.mounted) return;
  final (lines, settings) = prepared;
  // A size that may not be given its own barcode still scans as its product.
  final whole = [for (final line in lines) line.code == null && item.itemCode != null ? line.copyWith(code: item.itemCode) : line];
  if (whole.every((line) => line.code == null)) showInfo(context, context.l10n.labelsNoCode);
  await printLabels(context, ref, lines: whole, settings: settings, target: LabelTarget.printer);
}
