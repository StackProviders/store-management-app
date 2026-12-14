import 'dart:convert' show latin1;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../l10n/l10n.dart';
import '../models/models.dart';
import '../party_labels.dart';
import '../utils/amount_words.dart';
import '../utils/dates.dart';
import '../utils/json.dart';
import '../utils/money.dart';
import '../utils/print_language.dart';
import '../widgets/form_fields.dart' show paymentMethodLabel;
import 'pdf_kit.dart';

part 'invoice_templates.dart';

/// The papers an invoice can be printed on. A5 is the medium sheet most
/// counters use; the rolls are thermal receipt printers
/// (docs/INVOICE_PLAN.md).
enum InvoiceFormat { a4, a5, roll80, roll58 }

extension InvoiceFormatX on InvoiceFormat {
  bool get isRoll => this == InvoiceFormat.roll80 || this == InvoiceFormat.roll58;

  PdfPageFormat get page => switch (this) {
        InvoiceFormat.a4 => PdfPageFormat.a4,
        InvoiceFormat.a5 => PdfPageFormat.a5,
        InvoiceFormat.roll80 => PdfPageFormat.roll80,
        InvoiceFormat.roll58 => PdfPageFormat.roll57,
      };

  /// The paper this store prints on by default.
  static InvoiceFormat of(InvoicePaper paper) => switch (paper) {
        InvoicePaper.a4 => InvoiceFormat.a4,
        InvoicePaper.a5 => InvoiceFormat.a5,
        InvoicePaper.roll80 => InvoiceFormat.roll80,
        InvoicePaper.roll58 => InvoiceFormat.roll58,
      };
}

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
/// (`GET /sales/:id/invoice`, same shape as web lib/invoice-utils.ts): on a
/// sheet with the store's [template] (classic when null), or as a roll
/// receipt. The memo's own words follow the store's `language` (the app's
/// when it says so).
///
/// [fit]: a sheet memo on one page as tall as the memo itself, for a PDF
/// that is sent rather than printed (NEXT_TASKS §৬, auto size).
Future<Uint8List> buildInvoicePdf(
  Json invoice, {
  InvoiceFormat format = InvoiceFormat.a5,
  InvoiceSettings settings = InvoiceSettings.defaults,
  MemoTemplate? template,
  bool fit = false,
}) =>
    inPrintLanguage(settings.language == MemoLanguage.app ? null : settings.language.wire, () async {
      final kit = await PdfKit.load();
      final view = _InvoiceView.from(invoice, settings: settings);
      final logo = settings.showLogo ? await loadPdfLogo(invoice.strOrNull('orgLogo')) : null;
      // The templates are sheet layouts; a roll keeps its own.
      final drawn = format.isRoll ? null : template;
      final icons = drawn == null ? null : await _MemoAssets.load();
      final sheetFit = fit && !format.isRoll;
      return kit.render(
        title: '${view.title} ${view.reference}',
        author: view.storeName,
        compose: (doc) => doc.addPage(format.isRoll
            ? _roll(kit, view, logo, format)
            : drawn != null && icons != null
                ? _memo(kit, view, logo, format, icons, drawn, fit: sheetFit)
                : _sheet(kit, view, logo, format, fit: sheetFit)),
      );
    });

/// How many pages a sheet memo takes on [format]: a memo that overflows A5
/// prints on A4 when the printer has it (NEXT_TASKS §৬, auto size).
Future<int> invoicePageCount(Json invoice, {required InvoiceFormat format, required InvoiceSettings settings, MemoTemplate? template}) async {
  final bytes = await buildInvoicePdf(invoice, format: format, settings: settings, template: template);
  return RegExp(r'/Type\s*/Page[^s]').allMatches(latin1.decode(bytes, allowInvalid: true)).length;
}

/// The paper a sheet memo starts on in the print dialog: [preferred], or
/// A4 when it would run over an A5 page.
Future<InvoiceFormat> fittedSheetFormat(Json invoice, InvoiceFormat preferred, InvoiceSettings settings, MemoTemplate? template) async {
  if (preferred != InvoiceFormat.a5) return preferred;
  final pages = await invoicePageCount(invoice, format: InvoiceFormat.a5, settings: settings, template: template);
  return pages > 1 ? InvoiceFormat.a4 : InvoiceFormat.a5;
}

Future<void> printInvoice(
  Json invoice, {
  InvoiceFormat format = InvoiceFormat.a5,
  InvoiceSettings settings = InvoiceSettings.defaults,
  MemoTemplate? template,
}) async {
  final paper = format.isRoll ? format : await fittedSheetFormat(invoice, format, settings, template);
  await Printing.layoutPdf(
    name: invoice.str('referenceNumber', 'invoice'),
    format: paper.page,
    // The print dialog may change the paper: lay out on what it chose.
    onLayout: (page) => buildInvoicePdf(
      invoice,
      format: format.isRoll ? format : (page.width > PdfPageFormat.a5.width + 1 ? InvoiceFormat.a4 : InvoiceFormat.a5),
      settings: settings,
      template: template,
    ),
  );
}

/// A PDF to send: a sheet memo on one page as tall as it is.
Future<void> shareInvoice(
  Json invoice, {
  InvoiceFormat format = InvoiceFormat.a5,
  InvoiceSettings settings = InvoiceSettings.defaults,
  MemoTemplate? template,
}) async {
  final bytes = await buildInvoicePdf(invoice, format: format, settings: settings, template: template, fit: true);
  await Printing.sharePdf(bytes: bytes, filename: '${invoice.str('referenceNumber', 'invoice')}.pdf');
}

/// One item line, ready to print.
class _Line {
  const _Line(
    this.name,
    this.quantity,
    this.rate,
    this.amount,
    this.details, {
    this.serials = const [],
    this.warranty,
    this.warrantyDays,
    this.extras = const [],
  });
  final String name;
  final String quantity;
  final Money rate;
  final Money amount;

  /// Serial, warranty and custom fields as one list (the classic layout).
  final List<String> details;

  /// The same, apart, for the templates.
  final List<String> serials;
  final String? warranty;
  final int? warrantyDays;
  final List<String> extras;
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
    required this.partyLines,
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
    required this.settings,
    required this.checkUrl,
  });

  factory _InvoiceView.from(Json invoice, {required InvoiceSettings settings}) {
    final l10n = currentL10n;
    final lines = [
      for (final line in invoice.objList('items'))
        _Line(
          line.str('name'),
          [formatQuantity(line.qty('quantity')), ?line.strOrNull('unit')].join(' '),
          line.money('unitPrice'),
          line.money('total'),
          [
            if (line.strOrNull('serialNo') != null) '${l10n.pdfSerialNo}: ${line.str('serialNo')}',
            for (final MapEntry(:key, :value) in line.obj('extras').entries)
              if ('$value'.trim().isNotEmpty) '${key == 'Warranty' ? l10n.warranty : key}: $value',
          ],
          serials: [
            for (final serial in (line.strOrNull('serialNo') ?? '').split(RegExp(r'[,\n]')))
              if (serial.trim().isNotEmpty) serial.trim(),
          ],
          warranty: line.obj('extras').strOrNull('Warranty'),
          warrantyDays: line.intOrNull('warrantyDays'),
          extras: [
            for (final MapEntry(:key, :value) in line.obj('extras').entries)
              if (key != 'Warranty' && '$value'.trim().isNotEmpty) '$key: $value',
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
      partyLines: [
        for (final field in invoice.objList('partyPrintFields').map(PartyPrintField.fromJson))
          if (field.value.trim().isNotEmpty)
            '${partyFieldLabel(l10n, PartyFieldSetting(key: field.key, name: field.name))}: ${field.value}',
      ],
      lines: lines,
      totalQuantity: roundQty(invoice.objList('items').fold<double>(0, (sum, line) => sum + line.qty('quantity'))),
      subtotal: invoice.money('subtotal'),
      discount: invoice.money('discount'),
      tax: invoice.money('tax'),
      total: invoice.money('total'),
      paid: invoice.money('paidAmount'),
      paymentStatus: invoice.str('paymentStatus'),
      paymentMethod: method == null ? null : paymentMethodLabel(method),
      notes: invoice.strOrNull('notes'),
      settings: settings,
      checkUrl: invoice.strOrNull('checkUrl'),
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

  /// The party's details the owner prints under their name: "Father's
  /// name: Abdul Hamid" (API_CONTRACT 3.4). Never the NID or papers.
  final List<String> partyLines;
  final List<_Line> lines;
  final Qty totalQuantity;
  final Money subtotal;
  final Money discount;
  final Money tax;
  final Money total;
  final Money paid;
  final String paymentStatus;
  final String? paymentMethod;
  final String? notes;
  final InvoiceSettings settings;

  /// The public memo check the QR opens; the server sends it only while the
  /// store has the check on.
  final String? checkUrl;

  bool get isPurchase => type.startsWith('purchase');
  Money get due => roundMoney((total - paid).clamp(0, total));

  /// Returns have no payment status of their own.
  bool get showStatus => type == 'sale' || type == 'purchase';

  String get title {
    final l10n = currentL10n;
    return switch (type) {
      'purchase' => l10n.pdfPurchaseTitle,
      'sale-return' => l10n.pdfSalesReturnTitle,
      'purchase-return' => l10n.pdfPurchaseReturnTitle,
      // Only a sale is a cash memo; a purchase bill or a return keeps its
      // own name whatever the store calls its sales documents.
      _ => switch (settings.documentTitle) {
          InvoiceDocumentTitle.cashMemo => l10n.pdfCashMemoTitle,
          InvoiceDocumentTitle.both => '${l10n.pdfInvoiceTitle} / ${l10n.pdfCashMemoTitle}',
          InvoiceDocumentTitle.invoice => l10n.pdfInvoiceTitle,
        },
    };
  }

  String get partyLabel => isPurchase ? currentL10n.supplier : currentL10n.customer;
  String get paidLabel => isPurchase ? currentL10n.pdfPaidAmount : currentL10n.pdfReceivedAmount;
  String get amountInWordsLine => moneyInWords(total, bangla: bangla, l10n: currentL10n);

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
  bool get hasBarcode =>
      settings.showBarcode && reference.isNotEmpty && RegExp(r'^[\x20-\x7E]+$').hasMatch(reference);

  /// The store's own contact line under its name, when there is one to print.
  String? get storeContact {
    final parts = [settings.storePhone.trim(), settings.storeAddress.trim()].where((p) => p.isNotEmpty);
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Free text the store prints on every document (terms, a returns policy).
  List<String> get footerNotes => [
        if (settings.termsNote.trim().isNotEmpty) settings.termsNote.trim(),
        if (settings.footerNote.trim().isNotEmpty) settings.footerNote.trim(),
      ];
}

// -- Sheet: A4 and the A5 medium invoice ------------------------------------

/// What differs between the full sheet and the medium one.
///
/// The A5 invoice is a tighter layout rather than a shrunken A4: narrower
/// number columns, smaller margins, and type sized so a line's serial and
/// warranty still read at arm's length on half a page.
class _Sheet {
  const _Sheet({
    required this.margin,
    required this.storeName,
    required this.title,
    required this.body,
    required this.small,
    required this.micro,
    required this.colNo,
    required this.colQty,
    required this.colRate,
    required this.colAmount,
    required this.logo,
    required this.gap,
    required this.totals,
    required this.barcode,
    required this.signatureGap,
  });

  final pw.EdgeInsets margin;
  final double storeName;
  final double title;
  final double body;
  final double small;
  final double micro;
  final double colNo;
  final double colQty;
  final double colRate;
  final double colAmount;
  final double logo;
  final double gap;
  final double totals;
  final double barcode;
  final double signatureGap;

  static const a4 = _Sheet(
    margin: pw.EdgeInsets.fromLTRB(36, 32, 36, 26),
    storeName: 20,
    title: 10.5,
    body: 10,
    small: 9.5,
    micro: 8,
    colNo: 26,
    colQty: 58,
    colRate: 80,
    colAmount: 88,
    logo: 54,
    gap: 14,
    totals: 236,
    barcode: 150,
    signatureGap: 56,
  );

  static const a5 = _Sheet(
    margin: pw.EdgeInsets.fromLTRB(24, 20, 24, 16),
    storeName: 15,
    title: 8.5,
    body: 8.5,
    small: 8,
    micro: 7,
    colNo: 18,
    colQty: 44,
    colRate: 58,
    colAmount: 66,
    logo: 40,
    gap: 10,
    totals: 184,
    barcode: 108,
    signatureGap: 34,
  );
}

pw.Page _sheet(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, InvoiceFormat format, {bool fit = false}) {
  final l10n = currentL10n;
  final m = format == InvoiceFormat.a5 ? _Sheet.a5 : _Sheet.a4;
  final body = _sheetBody(kit, v, logo, m);
  if (fit) {
    // One page as tall as the memo: no page numbers, the thank-you under it.
    return pw.Page(
      pageFormat: PdfPageFormat(format.page.width, double.infinity),
      margin: m.margin,
      build: (context) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        ...body,
        pw.SizedBox(height: m.gap),
        pw.Container(height: 0.6, color: PdfInk.line),
        pw.SizedBox(height: 6),
        kit.text(v.isPurchase ? v.storeName : l10n.pdfThanksShopping, size: m.micro + 0.5, color: PdfInk.muted),
      ]),
    );
  }
  return pw.MultiPage(
    pageFormat: format.page,
    margin: m.margin,
    header: (context) => context.pageNumber == 1
        ? pw.SizedBox()
        : pw.Padding(
            padding: pw.EdgeInsets.only(bottom: m.gap - 2),
            child: pw.Row(children: [
              pw.Expanded(child: kit.text(v.storeName, size: m.micro + 1, bold: true, color: PdfInk.muted)),
              kit.text('${v.title} - ${v.reference}', size: m.micro + 1, color: PdfInk.muted),
            ]),
          ),
    footer: (context) => pw.Column(children: [
      pw.Container(height: 0.6, color: PdfInk.line),
      pw.SizedBox(height: 6),
      pw.Row(children: [
        pw.Expanded(child: kit.text(v.isPurchase ? v.storeName : l10n.pdfThanksShopping, size: m.micro + 0.5, color: PdfInk.muted)),
        kit.text(l10n.pdfPageOf(formatNumber(context.pageNumber), formatNumber(context.pagesCount)), size: m.micro + 0.5, color: PdfInk.muted),
      ]),
    ]),
    build: (context) => body,
  );
}

List<pw.Widget> _sheetBody(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, _Sheet m) {
  final l10n = currentL10n;
  return [
      _sheetHeader(kit, v, logo, m),
      pw.SizedBox(height: m.gap),
      pw.Container(height: 2, color: PdfInk.brand),
      pw.SizedBox(height: m.gap),
      _sheetParty(kit, v, m),
      pw.SizedBox(height: m.gap + 2),
      _tableHeader(kit, m),
      for (var i = 0; i < v.lines.length; i++) _tableRow(kit, i, v.lines[i], m),
      pw.SizedBox(height: m.gap),
      _sheetSummary(kit, v, m),
      if (v.notes != null) ...[
        pw.SizedBox(height: m.gap),
        _noteBox(kit, v, m, l10n.notes, v.notes!),
      ],
      for (final note in v.footerNotes) ...[
        pw.SizedBox(height: m.gap - 4),
        _noteBox(kit, v, m, l10n.pdfTerms, note),
      ],
      if (v.settings.showSignatures) ...[
        pw.SizedBox(height: m.signatureGap),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          _signature(kit, v.isPurchase ? l10n.pdfSupplierSignature : l10n.pdfCustomerSignature),
          _signature(kit, l10n.pdfAuthorizedSignature),
        ]),
      ],
    ];
}

/// Free text the store prints on every document (terms, a thank-you note).
pw.Widget _noteBox(PdfKit kit, _InvoiceView v, _Sheet m, String label, String body) => pw.Container(
      width: double.infinity,
      padding: pw.EdgeInsets.all(m.gap - 4),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfInk.line, width: 0.8), borderRadius: pw.BorderRadius.circular(6)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        kit.text(v.caps(label), size: m.micro, bold: true, color: PdfInk.muted, letterSpacing: v.tracking / 2),
        pw.SizedBox(height: 3),
        kit.text(body, size: m.small),
      ]),
    );

pw.Widget _sheetHeader(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, _Sheet m) {
  final l10n = currentL10n;
  pw.Widget meta(String label, String value, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2),
        child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
          kit.text(label, size: m.micro + 1, color: PdfInk.muted),
          pw.SizedBox(width: 6),
          kit.text(value, size: m.small, bold: bold),
        ]),
      );
  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    if (logo != null)
      pw.Container(width: m.logo, height: m.logo, margin: const pw.EdgeInsets.only(right: 12), child: pw.Image(logo, fit: pw.BoxFit.contain)),
    pw.Expanded(
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        kit.text(v.storeName, size: m.storeName, bold: true, color: PdfInk.text),
        if (v.storeContact != null) ...[
          pw.SizedBox(height: 2),
          kit.text(v.storeContact!, size: m.micro + 1, color: PdfInk.muted),
        ],
        pw.SizedBox(height: 4),
        kit.text(v.title, size: m.title, bold: true, color: PdfInk.brand, letterSpacing: v.tracking),
      ]),
    ),
    pw.SizedBox(width: 16),
    pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
      if (v.hasBarcode) ...[
        pw.BarcodeWidget(barcode: pw.Barcode.code128(), data: v.reference, width: m.barcode, height: m.logo * 0.6, drawText: false),
        pw.SizedBox(height: 6),
      ],
      meta(l10n.pdfInvoiceNo, v.reference, bold: true),
      meta(l10n.date, formatDateTime(v.date)),
      if (v.dueDate != null) meta(l10n.pdfDueDate, formatDate(v.dueDate)),
    ]),
  ]);
}

pw.Widget _sheetParty(PdfKit kit, _InvoiceView v, _Sheet m) {
  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.Expanded(
      child: pw.Container(
        padding: pw.EdgeInsets.fromLTRB(12, m.gap - 5, 12, m.gap - 4),
        decoration: pw.BoxDecoration(color: PdfInk.brandTint, borderRadius: pw.BorderRadius.circular(6)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          kit.text(v.caps(v.partyLabel), size: m.micro, bold: true, color: PdfInk.brand, letterSpacing: v.tracking / 2),
          pw.SizedBox(height: 3),
          kit.text(v.partyName, size: m.body + 2.5, bold: true),
          if (v.phone != null) ...[pw.SizedBox(height: 2), kit.text(v.phone!, size: m.small)],
          if (v.address != null) ...[pw.SizedBox(height: 1), kit.text(v.address!, size: m.small, color: PdfInk.muted)],
          for (final line in v.partyLines) ...[pw.SizedBox(height: 1), kit.text(line, size: m.small)],
        ]),
      ),
    ),
    if (v.showStatus && v.settings.showPaymentStatusStamp) ...[
      pw.SizedBox(width: 20),
      pw.Padding(padding: const pw.EdgeInsets.only(top: 8, right: 6), child: _stamp(kit, v, m)),
    ],
  ]);
}

/// The payment status as a rubber stamp, like the web invoice.
pw.Widget _stamp(PdfKit kit, _InvoiceView v, _Sheet m) {
  final (label, color) = v.status;
  return pw.Transform.rotate(
    angle: -0.07,
    child: pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: m.gap, vertical: 5),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: color, width: 1.8), borderRadius: pw.BorderRadius.circular(5)),
      child: kit.text(v.caps(label), size: m.body + 3, bold: true, color: color, letterSpacing: v.tracking),
    ),
  );
}

pw.Widget _tableHeader(PdfKit kit, _Sheet m) {
  final l10n = currentL10n;
  pw.Widget cell(String text, {pw.TextAlign align = pw.TextAlign.left}) =>
      kit.text(text, size: m.micro + 1, bold: true, color: PdfColors.white, align: align);
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    decoration: const pw.BoxDecoration(color: PdfInk.brand, borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(4))),
    child: pw.Row(children: [
      pw.SizedBox(width: m.colNo, child: cell('#')),
      pw.Expanded(child: cell(l10n.pdfDescription)),
      pw.SizedBox(width: m.colQty, child: cell(l10n.pdfQty, align: pw.TextAlign.right)),
      pw.SizedBox(width: m.colRate, child: cell(l10n.pdfRate, align: pw.TextAlign.right)),
      pw.SizedBox(width: m.colAmount, child: cell(l10n.pdfLineAmount, align: pw.TextAlign.right)),
    ]),
  );
}

pw.Widget _tableRow(PdfKit kit, int index, _Line line, _Sheet m) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    decoration: pw.BoxDecoration(
      color: index.isOdd ? PdfInk.stripe : null,
      border: const pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.6)),
    ),
    child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.SizedBox(width: m.colNo, child: kit.text(formatNumber(index + 1), size: m.small, color: PdfInk.muted)),
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          kit.text(line.name, size: m.body, bold: true),
          for (final detail in line.details)
            pw.Padding(padding: const pw.EdgeInsets.only(top: 1.5), child: kit.text(detail, size: m.micro + 0.5, color: PdfInk.muted)),
        ]),
      ),
      pw.SizedBox(width: m.colQty, child: kit.text(line.quantity, size: m.small, align: pw.TextAlign.right)),
      pw.SizedBox(width: m.colRate, child: kit.text(formatMoney(line.rate), size: m.small, align: pw.TextAlign.right)),
      pw.SizedBox(width: m.colAmount, child: kit.text(formatMoney(line.amount), size: m.body, bold: true, align: pw.TextAlign.right)),
    ]),
  );
}

pw.Widget _sheetSummary(PdfKit kit, _InvoiceView v, _Sheet m) {
  final l10n = currentL10n;
  pw.Widget labelled(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          kit.text(v.caps(label), size: m.micro, bold: true, color: PdfInk.muted, letterSpacing: v.tracking / 2),
          pw.SizedBox(height: 2),
          kit.text(value, size: m.body),
        ]),
      );
  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.Expanded(
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        if (v.settings.showAmountInWords) labelled(l10n.pdfInWords, v.amountInWordsLine),
        if (v.paymentMethod != null) labelled(l10n.pdfPaymentMethod, v.paymentMethod!),
        if (v.settings.showTotalQuantity) labelled(l10n.pdfTotalQty, formatQuantity(v.totalQuantity)),
      ]),
    ),
    pw.SizedBox(width: 24),
    pw.SizedBox(width: m.totals, child: _totals(kit, v, compact: false)),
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

// -- Thermal roll: 80 mm and 58 mm ------------------------------------------

/// One page as long as the receipt: a paper roll has no page breaks (and
/// MultiPage can't lay out on an endless page).
///
/// 58 mm is a little over half the width of 80 mm, so it drops the barcode
/// and the customer's address and shrinks the type rather than wrapping
/// every line. Thermal heads print grey and colour faint, so a roll stays
/// black throughout.
pw.Page _roll(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, InvoiceFormat format) {
  final l10n = currentL10n;
  final narrow = format == InvoiceFormat.roll58;
  final base = narrow ? 8.0 : 9.0;
  final name = narrow ? 8.5 : 9.5;
  final tiny = narrow ? 7.0 : 8.0;
  pw.Widget dashed() => pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(width: 0.7, style: pw.BorderStyle.dashed))),
      );
  return pw.Page(
    pageFormat: format.page,
    margin: narrow ? const pw.EdgeInsets.fromLTRB(6, 10, 6, 12) : const pw.EdgeInsets.fromLTRB(10, 12, 10, 14),
    build: (context) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      if (logo != null)
        pw.Center(
          child: pw.Container(
            width: narrow ? 32 : 40,
            height: narrow ? 32 : 40,
            margin: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Image(logo, fit: pw.BoxFit.contain),
          ),
        ),
      kit.text(v.storeName, size: narrow ? 11.5 : 14, bold: true, align: pw.TextAlign.center),
      if (v.storeContact != null) ...[
        pw.SizedBox(height: 1),
        kit.text(v.storeContact!, size: tiny, align: pw.TextAlign.center),
      ],
      pw.SizedBox(height: 2),
      kit.text(v.title, size: base, bold: true, letterSpacing: v.tracking, align: pw.TextAlign.center),
      pw.SizedBox(height: 6),
      kit.text('${l10n.pdfInvoiceNo}: ${v.reference}', size: base, bold: true, align: pw.TextAlign.center),
      kit.text(formatDateTime(v.date), size: base, align: pw.TextAlign.center),
      // A Code 128 of a useful length does not fit 58 mm legibly.
      if (v.hasBarcode && !narrow)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 5),
          child: pw.Center(child: pw.BarcodeWidget(barcode: pw.Barcode.code128(), data: v.reference, width: 160, height: 26, drawText: false)),
        ),
      dashed(),
      kit.text(v.caps(v.partyLabel), size: tiny - 0.5, bold: true, letterSpacing: v.tracking / 2),
      kit.text(v.partyName, size: name, bold: true),
      if (v.phone != null) kit.text(v.phone!, size: base),
      if (v.address != null && !narrow) kit.text(v.address!, size: base),
      for (final line in v.partyLines) kit.text(line, size: base),
      dashed(),
      pw.Row(children: [
        pw.Expanded(child: kit.text(l10n.pdfDescription, size: tiny + 0.5, bold: true)),
        kit.text(l10n.pdfLineAmount, size: tiny + 0.5, bold: true),
      ]),
      pw.SizedBox(height: 2),
      for (final line in v.lines)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            kit.text(line.name, size: name, bold: true),
            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(child: kit.text('${line.quantity} × ${formatMoney(line.rate)}', size: base)),
              kit.text(formatMoney(line.amount), size: name, bold: true),
            ]),
            for (final detail in line.details) kit.text(detail, size: tiny),
          ]),
        ),
      dashed(),
      _totals(kit, v, compact: true),
      pw.SizedBox(height: 6),
      if (v.settings.showAmountInWords) kit.text('${l10n.pdfInWords}: ${v.amountInWordsLine}', size: tiny + 0.5),
      if (v.paymentMethod != null) kit.text('${l10n.pdfPaymentMethod}: ${v.paymentMethod}', size: tiny + 0.5),
      if (v.settings.showTotalQuantity) kit.text('${l10n.pdfTotalQty}: ${formatQuantity(v.totalQuantity)}', size: tiny + 0.5),
      if (v.notes != null) ...[pw.SizedBox(height: 4), kit.text(v.notes!, size: tiny + 0.5)],
      dashed(),
      if (v.showStatus && v.settings.showPaymentStatusStamp)
        kit.text(v.caps(v.status.$1), size: narrow ? 9.5 : 10.5, bold: true, letterSpacing: v.tracking, align: pw.TextAlign.center),
      for (final note in v.footerNotes) ...[
        pw.SizedBox(height: 4),
        kit.text(note, size: tiny, align: pw.TextAlign.center),
      ],
      if (!v.isPurchase) ...[pw.SizedBox(height: 4), kit.text(l10n.pdfThanksShopping, size: base, align: pw.TextAlign.center)],
    ]),
  );
}
