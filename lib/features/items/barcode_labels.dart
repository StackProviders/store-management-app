import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/pdf/invoice_pdf.dart' show InvoiceFormat, InvoiceFormatX;
import '../../core/pdf/pdf_kit.dart';
import '../../core/print/bluetooth_printer.dart' show bluetoothPrintReadyProvider;
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/premium.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../l10n/l10n.dart';
import '../printer/printer_screens.dart' show printOnBluetooth;

/// Plan step 5: barcode labels (answer ঠ১৩). From a product's page, or after
/// a purchase with copies as many as were bought: the shop, the product, its
/// size or colour, the price and a barcode. A product without a code gets one.

bool labelsOn(StoreContext? store) => store?.isOn('barcodeLabel') ?? false;

class LabelJob {
  LabelJob({required this.item, this.variantLabel, this.copies = 1});
  final Item item;
  final String? variantLabel;
  int copies;
}

/// Labels for the lines of a purchase: copies as many as were bought.
List<LabelJob> purchaseLabelJobs(Purchase purchase, CatalogState catalog) => [
  for (final line in purchase.lines)
    if (catalog.byId(line.itemId) case final item?) LabelJob(item: item, variantLabel: line.variantLabel, copies: math.max(1, line.quantity.ceil())),
];

Future<void> printLabels(BuildContext context, WidgetRef ref, List<LabelJob> jobs) async {
  if (jobs.isEmpty) return;
  final l10n = context.l10n;
  final bluetooth = ref.read(bluetoothPrintReadyProvider);
  final where = await showAppSheet<String>(
    context,
    title: l10n.printLabels,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final job in jobs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(child: Text([job.item.name, ?job.variantLabel].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis)),
                    QtyStepper(value: job.copies.toDouble(), onChanged: (v) => setSheet(() => job.copies = math.max(0, v.round()))),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => Navigator.pop(sheetContext, 'a4'), child: Text(l10n.labelsA4)),
                ),
                if (bluetooth) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(onPressed: () => Navigator.pop(sheetContext, 'bluetooth'), child: Text(l10n.labelsBluetooth)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (where == null || !context.mounted) return;
  final wanted = jobs.where((job) => job.copies > 0).toList();
  if (wanted.isEmpty) return;
  // Codes first: one without a code gets one (only for who may change products).
  final codes = <String, String>{
    for (final job in wanted)
      if (job.item.itemCode case final code? when code.isNotEmpty) job.item.id: code,
  };
  final missing = {
    for (final job in wanted)
      if (!codes.containsKey(job.item.id)) job.item.id,
  };
  if (missing.isNotEmpty && (ref.read(storeProvider)?.can('items', 'update') ?? false)) {
    final result = await runWithProgress<Json>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).post('/modules/labels/codes', body: {'itemIds': missing.toList()}) as Map),
    );
    if (result == null || !context.mounted) return;
    codes.addAll(result.obj('codes').map((key, value) => MapEntry(key, '$value')));
    ref.notifyChanged(['items']);
  }
  final shop = ref.read(storeProvider)?.name ?? '';
  Future<Uint8List> build(InvoiceFormat format) => buildLabelsPdf(shop: shop, jobs: wanted, codes: codes, format: format);
  if (where == 'bluetooth') {
    await printOnBluetooth(
      context,
      ref,
      build,
      otherWay: () => Printing.layoutPdf(name: 'labels.pdf', onLayout: (_) => build(InvoiceFormat.a4)),
    );
  } else {
    await Printing.layoutPdf(name: 'labels.pdf', onLayout: (_) => build(InvoiceFormat.a4));
  }
}

/// An A4 sheet of 3 × 8 labels, or, on a roll, the labels one under another
/// (a Bluetooth printer prints the first page only, so the roll is one page).
Future<Uint8List> buildLabelsPdf({
  required String shop,
  required List<LabelJob> jobs,
  required Map<String, String> codes,
  required InvoiceFormat format,
}) async {
  final kit = await PdfKit.load();
  final labels = [
    for (final job in jobs)
      for (var i = 0; i < job.copies; i++) job,
  ];
  pw.Widget label(LabelJob job, double width, double height) {
    final code = codes[job.item.id];
    final ean = code != null && RegExp(r'^\d{13}$').hasMatch(code);
    return pw.Container(
      width: width,
      height: height,
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          kit.text(shop, size: 6.5, color: PdfInk.muted, align: pw.TextAlign.center),
          kit.text(job.item.name, size: 8.5, bold: true, align: pw.TextAlign.center),
          if (job.variantLabel case final variant?) kit.text(variant, size: 7, align: pw.TextAlign.center),
          kit.text(formatMoney(job.item.salePrice), size: 10, bold: true, align: pw.TextAlign.center),
          if (code != null)
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(top: 2),
                child: pw.BarcodeWidget(
                  barcode: ean ? pw.Barcode.ean13() : pw.Barcode.code128(),
                  data: code,
                  drawText: true,
                  textStyle: const pw.TextStyle(fontSize: 6.5),
                ),
              ),
            ),
        ],
      ),
    );
  }

  return kit.render(
    title: 'Labels',
    author: shop,
    compose: (doc) {
      if (format.isRoll) {
        final width = format.page.width;
        const height = 34 * PdfPageFormat.mm;
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(width, height * labels.length + 8, marginAll: 0),
            build: (_) => pw.Column(
              children: [
                for (final job in labels)
                  pw.Container(
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.5)),
                    ),
                    child: label(job, width, height),
                  ),
              ],
            ),
          ),
        );
        return;
      }
      const columns = 3;
      const rows = 8;
      const margin = 10 * PdfPageFormat.mm;
      final width = (PdfPageFormat.a4.width - margin * 2) / columns;
      final height = (PdfPageFormat.a4.height - margin * 2) / rows;
      for (var start = 0; start < labels.length; start += columns * rows) {
        final page = labels.sublist(start, math.min(labels.length, start + columns * rows));
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4.copyWith(marginLeft: margin, marginRight: margin, marginTop: margin, marginBottom: margin),
            build: (_) => pw.Wrap(
              children: [
                for (final job in page)
                  pw.Container(
                    decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfInk.line, width: 0.3)),
                    child: label(job, width, height),
                  ),
              ],
            ),
          ),
        );
      }
    },
  );
}

/// "লেবেল ছাপুন" for one product (its variants each get a row).
Future<void> printItemLabels(BuildContext context, WidgetRef ref, Item item) => printLabels(context, ref, [
  if (item.variants.where((v) => v.status == 'active' && !v.unassigned).isEmpty)
    LabelJob(item: item)
  else
    for (final variant in item.variants.where((v) => v.status == 'active' && !v.unassigned)) LabelJob(item: item, variantLabel: variant.label),
]);

/// A small helper so screens need not import the catalog to make purchase jobs.
List<LabelJob> labelJobsFor(WidgetRef ref, Purchase purchase) => purchaseLabelJobs(purchase, ref.read(catalogProvider));
