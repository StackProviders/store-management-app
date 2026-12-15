import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/pdf/pdf_kit.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../l10n/l10n.dart';
import 'transfer_models.dart';

/// The challan that travels with the goods (plan step 5খ, ঝ১০): both shops,
/// the date and number, every product with its count and serials, the total
/// count, and room for two signatures. No prices: the person carrying it and
/// the shop receiving it see quantities only.
Future<Uint8List> buildTransferChallanPdf(Transfer transfer) async {
  final kit = await PdfKit.load();
  final l10n = currentL10n;

  pw.Widget label(String text) => kit.text(text, size: 8, bold: true, color: PdfInk.muted);
  pw.Widget headerCell(String text, {pw.TextAlign align = pw.TextAlign.left}) =>
      kit.text(text, size: 9, bold: true, color: PdfColors.white, align: align);
  pw.Widget shop(String heading, String name, {bool end = false}) => pw.Column(
        crossAxisAlignment: end ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start,
        children: [label(heading), pw.SizedBox(height: 2), kit.text(name, size: 13, bold: true, align: end ? pw.TextAlign.right : pw.TextAlign.left)],
      );
  pw.Widget signature(String text) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 5),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfInk.muted, width: 0.8))),
        child: kit.text(text, size: 9, color: PdfInk.muted, align: pw.TextAlign.center),
      );

  const colNo = 26.0;
  const colQty = 80.0;
  pw.Widget row(int index, TransferLine line) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: pw.BoxDecoration(
          color: index.isOdd ? PdfInk.stripe : null,
          border: const pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.6)),
        ),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: colNo, child: kit.text(formatNumber(index + 1), size: 9.5)),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              kit.text(line.title, size: 10, bold: true),
              if (line.serials.isNotEmpty) kit.text(line.serials.join(', '), size: 8.5, color: PdfInk.muted),
            ]),
          ),
          pw.SizedBox(width: colQty, child: kit.text(countLabel(line.quantity, line.unit), size: 10, bold: true, align: pw.TextAlign.right)),
        ]),
      );

  return kit.render(
    title: '${l10n.challan} ${transfer.number}',
    author: transfer.from.name,
    compose: (doc) => doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 26),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: kit.text(l10n.pdfPageOf(formatNumber(context.pageNumber), formatNumber(context.pagesCount)), size: 8.5, color: PdfInk.muted),
      ),
      build: (context) => [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              kit.text(transfer.from.name, size: 16, bold: true),
              pw.SizedBox(height: 3),
              kit.text(l10n.challan, size: 10, bold: true, color: PdfInk.brand),
            ]),
          ),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            kit.text(transfer.number, size: 14, bold: true),
            if (transfer.createdAt != null) kit.text(formatPrintDateTime(transfer.createdAt!), size: 9.5, color: PdfInk.muted),
          ]),
        ]),
        pw.SizedBox(height: 10),
        pw.Container(height: 1.6, color: PdfInk.brand),
        pw.SizedBox(height: 14),
        pw.Row(children: [
          pw.Expanded(child: shop(l10n.transferFrom, transfer.from.name)),
          pw.SizedBox(width: 16),
          pw.Expanded(child: shop(l10n.transferTo, transfer.to.name, end: true)),
        ]),
        pw.SizedBox(height: 16),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: const pw.BoxDecoration(color: PdfInk.brand, borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(4))),
          child: pw.Row(children: [
            pw.SizedBox(width: colNo, child: headerCell('#')),
            pw.Expanded(child: headerCell(l10n.product)),
            pw.SizedBox(width: colQty, child: headerCell(l10n.quantity, align: pw.TextAlign.right)),
          ]),
        ),
        for (var i = 0; i < transfer.lines.length; i++) row(i, transfer.lines[i]),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: pw.Row(children: [
            pw.Expanded(child: kit.text(l10n.challanTotalCount, size: 10.5, bold: true)),
            kit.text(formatQuantity(transfer.totals.quantity), size: 12, bold: true),
          ]),
        ),
        if (transfer.note != null) ...[
          pw.SizedBox(height: 6),
          label(l10n.note),
          kit.text(transfer.note!, size: 10),
        ],
        pw.SizedBox(height: 56),
        pw.Row(children: [
          pw.Expanded(child: signature(l10n.challanSentBy)),
          pw.SizedBox(width: 40),
          pw.Expanded(child: signature(l10n.challanReceivedBy)),
        ]),
      ],
    )),
  );
}
