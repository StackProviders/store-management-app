import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../l10n/l10n.dart';
import '../utils/amount_words.dart';
import '../utils/dates.dart';
import '../utils/json.dart';
import '../utils/money.dart';
import '../widgets/form_fields.dart' show paymentMethodLabel;
import 'pdf_kit.dart';

enum InvoiceFormat { a4, roll80 }

/// Store logo for document headers; null when offline or missing.
Future<pw.ImageProvider?> loadPdfLogo(String? url) async {
  if (url == null || url.isEmpty) return null;
  try {
    return await networkImage(url).timeout(const Duration(seconds: 6));
  } catch (_) {
    return null;
  }
}

/// Builds an invoice/receipt PDF from the server's InvoiceData
/// (`GET /sales/:id/invoice`, same shape as web lib/invoice-utils.ts), in the
/// app's language: A4 for printing and sharing, or an 80 mm thermal receipt.
Future<Uint8List> buildInvoicePdf(Json invoice, {InvoiceFormat format = InvoiceFormat.a4}) async {
  final kit = await PdfKit.load();
  final logo = await loadPdfLogo(invoice.strOrNull('orgLogo'));
  final view = _InvoiceView.from(invoice);
  return kit.render(
    title: '${view.title} ${view.reference}',
    author: view.storeName,
    compose: (doc) => doc.addPage(format == InvoiceFormat.roll80 ? _roll(kit, view, logo) : _a4(kit, view, logo)),
  );
}

Future<void> printInvoice(Json invoice, {InvoiceFormat format = InvoiceFormat.a4}) => Printing.layoutPdf(
      name: invoice.str('referenceNumber', 'invoice'),
      format: format == InvoiceFormat.roll80 ? PdfPageFormat.roll80 : PdfPageFormat.a4,
      onLayout: (_) => buildInvoicePdf(invoice, format: format),
    );

Future<void> shareInvoice(Json invoice, {InvoiceFormat format = InvoiceFormat.a4}) async {
  final bytes = await buildInvoicePdf(invoice, format: format);
  await Printing.sharePdf(bytes: bytes, filename: '${invoice.str('referenceNumber', 'invoice')}.pdf');
}

/// One item line, ready to print.
class _Line {
  const _Line(this.name, this.quantity, this.rate, this.amount, this.details);
  final String name;
  final String quantity;
  final int rate;
  final int amount;
  final List<String> details;
}

/// The invoice JSON with its labels in the app's language.
class _InvoiceView {
  _InvoiceView._({
    required this.bangla,
    required this.type,
    required this.reference,
    required this.storeName,
    required this.date,
    required this.dueDate,
    required this.partyName,
    required this.phone,
    required this.address,
    required this.lines,
    required this.totalQuantity,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.total,
    required this.paid,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.notes,
  });

  factory _InvoiceView.from(Json invoice) {
    final l10n = currentL10n;
    final lines = [
      for (final line in invoice.objList('items'))
        _Line(
          line.str('name'),
          [formatNumber(line.integer('quantity')), ?line.strOrNull('unit')].join(' '),
          line.integer('unitPrice'),
          line.integer('total'),
          [
            if (line.strOrNull('serialNo') != null) '${l10n.pdfSerialNo}: ${line.str('serialNo')}',
            for (final MapEntry(:key, :value) in line.obj('extras').entries)
              if ('$value'.trim().isNotEmpty) '${key == 'Warranty' ? l10n.warranty : key}: $value',
          ],
        ),
    ];
    final method = invoice.strOrNull('paymentMethod');
    return _InvoiceView._(
      bangla: l10n.localeName.startsWith('bn'),
      type: invoice.str('type', 'sale'),
      reference: invoice.str('referenceNumber'),
      storeName: invoice.str('orgName', 'Store'),
      date: invoice.date('date'),
      dueDate: invoice.date('dueDate'),
      partyName: invoice.str('partyName', '—'),
      phone: invoice.strOrNull('customerPhone'),
      address: invoice.strOrNull('billingAddress'),
      lines: lines,
      totalQuantity: invoice.objList('items').fold(0, (sum, line) => sum + line.integer('quantity')),
      subtotal: invoice.integer('subtotal'),
      discount: invoice.integer('discount'),
      tax: invoice.integer('tax'),
      total: invoice.integer('total'),
      paid: invoice.integer('paidAmount'),
      paymentStatus: invoice.str('paymentStatus'),
      paymentMethod: method == null ? null : paymentMethodLabel(method),
      notes: invoice.strOrNull('notes'),
    );
  }

  final bool bangla;
  final String type;
  final String reference;
  final String storeName;
  final DateTime? date;
  final DateTime? dueDate;
  final String partyName;
  final String? phone;
  final String? address;
  final List<_Line> lines;
  final int totalQuantity;
  final int subtotal;
  final int discount;
  final int tax;
  final int total;
  final int paid;
  final String paymentStatus;
  final String? paymentMethod;
  final String? notes;

  bool get isPurchase => type.startsWith('purchase');
  int get due => (total - paid).clamp(0, total);

  /// Returns have no payment status of their own.
  bool get showStatus => type == 'sale' || type == 'purchase';

  String get title {
    final l10n = currentL10n;
    return switch (type) {
      'purchase' => l10n.pdfPurchaseTitle,
      'sale-return' => l10n.pdfSalesReturnTitle,
      'purchase-return' => l10n.pdfPurchaseReturnTitle,
      _ => l10n.pdfInvoiceTitle,
    };
  }

  String get partyLabel => isPurchase ? currentL10n.supplier : currentL10n.customer;
  String get paidLabel => isPurchase ? currentL10n.pdfPaidAmount : currentL10n.pdfReceivedAmount;
  String get amountInWordsLine => currentL10n.pdfTakaOnly(amountInWords(total, bangla: bangla));

  (String, PdfColor) get status {
    final l10n = currentL10n;
    return switch (paymentStatus) {
      'paid' => (l10n.statusPaid, PdfInk.success),
      'partial' => (l10n.statusPartial, PdfInk.warning),
      _ => (l10n.statusUnpaid, PdfInk.danger),
    };
  }

  /// Small capitals read well in English; Bangla has no case.
  String caps(String value) => bangla ? value : value.toUpperCase();
  double get tracking => bangla ? 0 : 1.4;

  /// Code 128 only carries printable ASCII.
  bool get hasBarcode => reference.isNotEmpty && RegExp(r'^[\x20-\x7E]+$').hasMatch(reference);
}

// ── A4 ─────────────────────────────────────────────────────────────────────

const _colNo = 26.0;
const _colQty = 58.0;
const _colRate = 80.0;
const _colAmount = 88.0;

pw.MultiPage _a4(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo) {
  final l10n = currentL10n;
  return pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 26),
    header: (context) => context.pageNumber == 1
        ? pw.SizedBox()
        : pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 12),
            child: pw.Row(children: [
              pw.Expanded(child: kit.text(v.storeName, size: 9, bold: true, color: PdfInk.muted)),
              kit.text('${v.title} · ${v.reference}', size: 9, color: PdfInk.muted),
            ]),
          ),
    footer: (context) => pw.Column(children: [
      pw.Container(height: 0.6, color: PdfInk.line),
      pw.SizedBox(height: 6),
      pw.Row(children: [
        pw.Expanded(child: kit.text(v.isPurchase ? v.storeName : l10n.pdfThanksShopping, size: 8.5, color: PdfInk.muted)),
        kit.text(l10n.pdfPageOf(formatNumber(context.pageNumber), formatNumber(context.pagesCount)), size: 8.5, color: PdfInk.muted),
      ]),
    ]),
    build: (context) => [
      _a4Header(kit, v, logo),
      pw.SizedBox(height: 14),
      pw.Container(height: 2, color: PdfInk.brand),
      pw.SizedBox(height: 14),
      _a4Party(kit, v),
      pw.SizedBox(height: 16),
      _tableHeader(kit),
      for (var i = 0; i < v.lines.length; i++) _tableRow(kit, i, v.lines[i]),
      pw.SizedBox(height: 14),
      _a4Summary(kit, v),
      if (v.notes != null) ...[
        pw.SizedBox(height: 14),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfInk.line, width: 0.8), borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            kit.text(v.caps(l10n.notes), size: 8, bold: true, color: PdfInk.muted, letterSpacing: v.tracking / 2),
            pw.SizedBox(height: 3),
            kit.text(v.notes!, size: 9.5),
          ]),
        ),
      ],
      pw.SizedBox(height: 56),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        _signature(kit, v.isPurchase ? l10n.pdfSupplierSignature : l10n.pdfCustomerSignature),
        _signature(kit, l10n.pdfAuthorizedSignature),
      ]),
    ],
  );
}

pw.Widget _a4Header(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo) {
  final l10n = currentL10n;
  pw.Widget meta(String label, String value, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2),
        child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
          kit.text(label, size: 9, color: PdfInk.muted),
          pw.SizedBox(width: 6),
          kit.text(value, size: 9.5, bold: bold),
        ]),
      );
  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    if (logo != null) pw.Container(width: 54, height: 54, margin: const pw.EdgeInsets.only(right: 12), child: pw.Image(logo, fit: pw.BoxFit.contain)),
    pw.Expanded(
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        kit.text(v.storeName, size: 20, bold: true, color: PdfInk.text),
        pw.SizedBox(height: 4),
        kit.text(v.title, size: 10.5, bold: true, color: PdfInk.brand, letterSpacing: v.tracking),
      ]),
    ),
    pw.SizedBox(width: 16),
    pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
      if (v.hasBarcode) ...[
        pw.BarcodeWidget(barcode: pw.Barcode.code128(), data: v.reference, width: 150, height: 32, drawText: false),
        pw.SizedBox(height: 6),
      ],
      meta(l10n.pdfInvoiceNo, v.reference, bold: true),
      meta(l10n.date, formatDateTime(v.date)),
      if (v.dueDate != null) meta(l10n.pdfDueDate, formatDate(v.dueDate)),
    ]),
  ]);
}

pw.Widget _a4Party(PdfKit kit, _InvoiceView v) {
  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: pw.BoxDecoration(color: PdfInk.brandTint, borderRadius: pw.BorderRadius.circular(6)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          kit.text(v.caps(v.partyLabel), size: 8, bold: true, color: PdfInk.brand, letterSpacing: v.tracking / 2),
          pw.SizedBox(height: 3),
          kit.text(v.partyName, size: 12.5, bold: true),
          if (v.phone != null) ...[pw.SizedBox(height: 2), kit.text(v.phone!, size: 9.5)],
          if (v.address != null) ...[pw.SizedBox(height: 1), kit.text(v.address!, size: 9.5, color: PdfInk.muted)],
        ]),
      ),
    ),
    if (v.showStatus) ...[pw.SizedBox(width: 20), pw.Padding(padding: const pw.EdgeInsets.only(top: 8, right: 6), child: _stamp(kit, v))],
  ]);
}

/// The payment status as a rubber stamp, like the web invoice.
pw.Widget _stamp(PdfKit kit, _InvoiceView v) {
  final (label, color) = v.status;
  return pw.Transform.rotate(
    angle: -0.07,
    child: pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: color, width: 1.8), borderRadius: pw.BorderRadius.circular(5)),
      child: kit.text(v.caps(label), size: 13, bold: true, color: color, letterSpacing: v.tracking),
    ),
  );
}

pw.Widget _tableHeader(PdfKit kit) {
  final l10n = currentL10n;
  pw.Widget cell(String text, {pw.TextAlign align = pw.TextAlign.left}) => kit.text(text, size: 9, bold: true, color: PdfColors.white, align: align);
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    decoration: const pw.BoxDecoration(color: PdfInk.brand, borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(4))),
    child: pw.Row(children: [
      pw.SizedBox(width: _colNo, child: cell('#')),
      pw.Expanded(child: cell(l10n.pdfDescription)),
      pw.SizedBox(width: _colQty, child: cell(l10n.pdfQty, align: pw.TextAlign.right)),
      pw.SizedBox(width: _colRate, child: cell(l10n.pdfRate, align: pw.TextAlign.right)),
      pw.SizedBox(width: _colAmount, child: cell(l10n.pdfLineAmount, align: pw.TextAlign.right)),
    ]),
  );
}

pw.Widget _tableRow(PdfKit kit, int index, _Line line) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    decoration: pw.BoxDecoration(
      color: index.isOdd ? PdfInk.stripe : null,
      border: const pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.6)),
    ),
    child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.SizedBox(width: _colNo, child: kit.text(formatNumber(index + 1), size: 9.5, color: PdfInk.muted)),
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          kit.text(line.name, size: 10, bold: true),
          for (final detail in line.details) pw.Padding(padding: const pw.EdgeInsets.only(top: 1.5), child: kit.text(detail, size: 8.5, color: PdfInk.muted)),
        ]),
      ),
      pw.SizedBox(width: _colQty, child: kit.text(line.quantity, size: 9.5, align: pw.TextAlign.right)),
      pw.SizedBox(width: _colRate, child: kit.text(formatMoney(line.rate), size: 9.5, align: pw.TextAlign.right)),
      pw.SizedBox(width: _colAmount, child: kit.text(formatMoney(line.amount), size: 10, bold: true, align: pw.TextAlign.right)),
    ]),
  );
}

pw.Widget _a4Summary(PdfKit kit, _InvoiceView v) {
  final l10n = currentL10n;
  pw.Widget labelled(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          kit.text(v.caps(label), size: 8, bold: true, color: PdfInk.muted, letterSpacing: v.tracking / 2),
          pw.SizedBox(height: 2),
          kit.text(value, size: 10),
        ]),
      );
  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.Expanded(
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        labelled(l10n.pdfInWords, v.amountInWordsLine),
        if (v.paymentMethod != null) labelled(l10n.pdfPaymentMethod, v.paymentMethod!),
        labelled(l10n.pdfTotalQty, formatNumber(v.totalQuantity)),
      ]),
    ),
    pw.SizedBox(width: 24),
    pw.SizedBox(width: 236, child: _totals(kit, v, compact: false)),
  ]);
}

pw.Widget _totals(PdfKit kit, _InvoiceView v, {required bool compact}) {
  final l10n = currentL10n;
  final size = compact ? 9.5 : 10.0;
  final totalColor = compact ? PdfInk.text : PdfColors.white;
  // Thermal printers print grey and red faint or dithered: the receipt stays black.
  pw.Widget row(String label, String value, {bool bold = false, PdfColor color = PdfInk.text}) => pw.Padding(
        padding: pw.EdgeInsets.symmetric(horizontal: compact ? 0 : 10, vertical: 3),
        child: pw.Row(children: [
          pw.Expanded(child: kit.text(label, size: size, color: compact ? PdfColors.black : (bold ? color : PdfInk.muted), bold: bold)),
          kit.text(value, size: size, bold: bold, color: compact ? PdfColors.black : color),
        ]),
      );
  final totalRow = pw.Row(children: [
    pw.Expanded(child: kit.text(l10n.pdfGrandTotal, size: compact ? 11 : 11.5, bold: true, color: totalColor)),
    kit.text(formatMoney(v.total), size: compact ? 12 : 13.5, bold: true, color: totalColor),
  ]);
  return pw.Column(children: [
    row(l10n.subtotal, formatMoney(v.subtotal)),
    if (v.discount > 0) row(l10n.discount, '- ${formatMoney(v.discount)}'),
    if (v.tax > 0) row(l10n.tax, formatMoney(v.tax)),
    pw.SizedBox(height: 4),
    if (compact)
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        decoration: const pw.BoxDecoration(border: pw.Border.symmetric(horizontal: pw.BorderSide(width: 0.8))),
        child: totalRow,
      )
    else
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: pw.BoxDecoration(color: PdfInk.brand, borderRadius: pw.BorderRadius.circular(4)),
        child: totalRow,
      ),
    pw.SizedBox(height: 4),
    row(v.paidLabel, formatMoney(v.paid)),
    if (v.due > 0) row(l10n.due, formatMoney(v.due), bold: true, color: PdfInk.danger),
  ]);
}

pw.Widget _signature(PdfKit kit, String label) => pw.Container(
      width: 170,
      padding: const pw.EdgeInsets.only(top: 5),
      decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfInk.muted, width: 0.8))),
      child: kit.text(label, size: 9, color: PdfInk.muted, align: pw.TextAlign.center),
    );

// ── 80 mm receipt ──────────────────────────────────────────────────────────

/// One page as long as the receipt: a paper roll has no page breaks (and
/// MultiPage can't lay out on an endless page).
pw.Page _roll(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo) {
  final l10n = currentL10n;
  pw.Widget dashed() => pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(width: 0.7, style: pw.BorderStyle.dashed))),
      );
  return pw.Page(
    pageFormat: PdfPageFormat.roll80,
    margin: const pw.EdgeInsets.fromLTRB(10, 12, 10, 14),
    build: (context) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      if (logo != null)
        pw.Center(child: pw.Container(width: 40, height: 40, margin: const pw.EdgeInsets.only(bottom: 4), child: pw.Image(logo, fit: pw.BoxFit.contain))),
      kit.text(v.storeName, size: 14, bold: true, align: pw.TextAlign.center),
      pw.SizedBox(height: 2),
      kit.text(v.title, size: 9, bold: true, letterSpacing: v.tracking, align: pw.TextAlign.center),
      pw.SizedBox(height: 6),
      kit.text('${l10n.pdfInvoiceNo}: ${v.reference}', size: 9, bold: true, align: pw.TextAlign.center),
      kit.text(formatDateTime(v.date), size: 9, align: pw.TextAlign.center),
      if (v.hasBarcode)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 5),
          child: pw.Center(child: pw.BarcodeWidget(barcode: pw.Barcode.code128(), data: v.reference, width: 160, height: 26, drawText: false)),
        ),
      dashed(),
      kit.text(v.caps(v.partyLabel), size: 7.5, bold: true, letterSpacing: v.tracking / 2),
      kit.text(v.partyName, size: 10, bold: true),
      if (v.phone != null) kit.text(v.phone!, size: 9),
      if (v.address != null) kit.text(v.address!, size: 9),
      dashed(),
      pw.Row(children: [
        pw.Expanded(child: kit.text(l10n.pdfDescription, size: 8.5, bold: true)),
        kit.text(l10n.pdfLineAmount, size: 8.5, bold: true),
      ]),
      pw.SizedBox(height: 2),
      for (final line in v.lines)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            kit.text(line.name, size: 9.5, bold: true),
            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(child: kit.text('${line.quantity} × ${formatMoney(line.rate)}', size: 9)),
              kit.text(formatMoney(line.amount), size: 9.5, bold: true),
            ]),
            for (final detail in line.details) kit.text(detail, size: 8),
          ]),
        ),
      dashed(),
      _totals(kit, v, compact: true),
      pw.SizedBox(height: 6),
      kit.text('${l10n.pdfInWords}: ${v.amountInWordsLine}', size: 8.5),
      if (v.paymentMethod != null) kit.text('${l10n.pdfPaymentMethod}: ${v.paymentMethod}', size: 8.5),
      if (v.notes != null) ...[pw.SizedBox(height: 4), kit.text(v.notes!, size: 8.5)],
      dashed(),
      if (v.showStatus) kit.text(v.caps(v.status.$1), size: 10.5, bold: true, letterSpacing: v.tracking, align: pw.TextAlign.center),
      if (!v.isPurchase) ...[pw.SizedBox(height: 4), kit.text(l10n.pdfThanksShopping, size: 9, align: pw.TextAlign.center)],
    ]),
  );
}
