import 'dart:convert' show latin1;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../features/paddy/paddy_math.dart';
import '../../l10n/l10n.dart';
import '../memo_goods.dart';
import '../models/models.dart';
import '../party_labels.dart';
import '../utils/amount_words.dart';
import '../utils/dates.dart';
import '../utils/json.dart';
import '../utils/money.dart';
import '../utils/print_language.dart';
import '../widgets/form_fields.dart' show paymentMethodLabel;
import 'fallback_template.dart';
import 'pdf_kit.dart';
import 'site_invoice.dart';

export 'fallback_template.dart' show fallbackMemoTemplate;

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
/// sheet with the store's [template] (the memo pad when null), or as a roll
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
      // The templates are sheet layouts; a roll keeps its own receipt.
      final icons = format.isRoll ? null : await _MemoAssets.load();
      return kit.render(
        title: '${view.title} ${view.reference}',
        author: view.storeName,
        compose: (doc) => doc.addPage(icons == null
            ? _roll(kit, view, logo, format)
            : _memo(kit, view, logo, format, icons, template ?? fallbackMemoTemplate, fit: fit)),
      );
    });

/// Loads the logos a memo prints beside the store's numbers (WhatsApp,
/// Facebook, bKash, Nagad), once. Widget tests call it in setUpAll, on the
/// real clock, as they do [PdfKit.load]: started inside one test's fake
/// clock, a later test would wait on it forever.
Future<void> loadMemoAssets() => _MemoAssets.load();

/// What a memo's lines add up to, for its "total qty" line; null when they
/// are in different units, as 500 kg and 100 bags make no total (the owner,
/// 2026-12-15). Lines with no unit count as one unit.
Qty? invoiceTotalQuantity(Json invoice) {
  final lines = invoice.objList('items');
  if ({for (final line in lines) (line.strOrNull('unit') ?? '').trim()}.length > 1) return null;
  return roundQty(lines.fold<double>(0, (sum, line) => sum + line.qty('quantity')));
}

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

/// More lines than this do not make one page anyone can read: a site's
/// account of a whole year is sent as ordinary pages.
const _mostOnOnePage = 60;

/// [invoice]'s number (a site account's name) as a file name: without what a
/// phone refuses in one, and no longer than it takes.
String _fileName(Json invoice) {
  final name = invoice.str('referenceNumber', 'invoice').replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-').trim();
  return '${name.isEmpty ? 'invoice' : String.fromCharCodes(name.runes.take(40))}.pdf';
}

/// A PDF to send: a sheet memo on one page as tall as it is.
Future<void> shareInvoice(
  Json invoice, {
  InvoiceFormat format = InvoiceFormat.a5,
  InvoiceSettings settings = InvoiceSettings.defaults,
  MemoTemplate? template,
}) async {
  final pages = invoice.str('type') == 'site' && !format.isRoll && invoice.objList('items').length > _mostOnOnePage;
  final bytes = await buildInvoicePdf(
    invoice,
    format: pages ? InvoiceFormat.a4 : format,
    settings: settings,
    template: template,
    fit: !pages,
  );
  await Printing.sharePdf(bytes: bytes, filename: _fileName(invoice));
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
    this.dueGiven,
    this.facts = const [],
    this.money = const [],
    this.products = const [],
  });

  factory _InvoiceView.from(Json invoice, {required InvoiceSettings settings}) {
    final l10n = currentL10n;
    // A paddy shop's weighed purchase line (docs/SHOP_TYPES.md) prints as
    // maunds at the maund rate, with its weights under the name. No other
    // line carries `paddy`, and every other line prints as before.
    List<String> weights(Json line) => switch (line.objOrNull('paddy')) {
          final paddy? => paddyMemoLines(l10n, paddy),
          null => const [],
        };
    // On a site's account, which memo a line was on (NEXT_TASKS ৪৫).
    List<String> memoOf(Json line) => [
          if (line.strOrNull('memo') case final memo?) '$memo · ${formatDate(line.date('memoDate'))}',
        ];
    final lines = [
      for (final line in invoice.objList('items'))
        _Line(
          line.boolean('returned') ? l10n.siteReturnOf(line.str('name')) : line.str('name'),
          switch (line.objOrNull('paddy')) {
            final paddy? => formatMaunds(l10n, paddy.qty('netKg'), paddy.qty('maundKg', 40)),
            null => [formatQuantity(line.qty('quantity')), ?line.strOrNull('unit')].join(' '),
          },
          line.objOrNull('paddy')?.money('ratePerMaund') ?? line.money('unitPrice'),
          line.money('total'),
          [
            ...memoOf(line),
            if (line.strOrNull('serialNo') != null) '${l10n.pdfSerialNo}: ${line.str('serialNo')}',
            for (final MapEntry(:key, :value) in line.obj('extras').entries)
              if ('$value'.trim().isNotEmpty) '${key == 'Warranty' ? l10n.warranty : key}: $value',
            ...weights(line),
          ],
          serials: [
            for (final serial in (line.strOrNull('serialNo') ?? '').split(RegExp(r'[,\n]')))
              if (serial.trim().isNotEmpty) serial.trim(),
          ],
          warranty: line.obj('extras').strOrNull('Warranty'),
          warrantyDays: line.intOrNull('warrantyDays'),
          extras: [
            ...memoOf(line),
            for (final MapEntry(:key, :value) in line.obj('extras').entries)
              if (key != 'Warranty' && '$value'.trim().isNotEmpty) '$key: $value',
            ...weights(line),
          ],
        ),
    ];
    final method = invoice.strOrNull('paymentMethod');
    final site = invoice.objOrNull('site');
    final products = site?.objList('products') ?? const <Json>[];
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
      totalQuantity: invoiceTotalQuantity(invoice),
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
      dueGiven: invoice.moneyOrNull('due'),
      facts: [
        if (site?.date('from') case final from?) l10n.pdfSiteDates(formatDate(from), formatDate(site?.date('to') ?? from)),
        // For some days only: the paper never passes for the whole account.
        if (site?.moneyOrNull('wholeDue') case final whole? when whole > 0 && whole != invoice.money('due'))
          l10n.siteWholeDue(formatMoney(whole)),
        if (site?.money('credit') case final credit? when credit > 0) l10n.siteCredit(formatMoney(credit)),
      ],
      money: [for (final row in site?.objList('money') ?? const <Json>[]) SiteMoney.fromJson(row)],
      // Each product once already is its own total.
      products: [
        if (products.length < lines.length)
          for (final row in products)
            (
              name: row.str('name'),
              quantity: [formatQuantity(row.qty('left')), ?row.strOrNull('unit')].join(' '),
              amount: row.money('amount'),
            ),
      ],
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
  /// What the lines add up to; null when they are in different units.
  final Qty? totalQuantity;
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

  /// What is still owed when the server works it out: a site's account, where
  /// money may have been paid back for goods that were returned.
  final Money? dueGiven;

  /// What a site's account says beside its totals: its dates, and money that
  /// is not in them.
  final List<String> facts;

  /// On a site's account: when the money came, and what each product adds up to.
  final List<SiteMoney> money;
  final List<({String name, String quantity, Money amount})> products;

  bool get isPurchase => type.startsWith('purchase');

  /// A site's whole account rather than one sale: named by its site, with no
  /// number and nothing to scan.
  bool get isSite => type == 'site';
  String get numberLabel => isSite ? currentL10n.site : currentL10n.pdfInvoiceNo;

  Money get due => dueGiven ?? roundMoney((total - paid).clamp(0, total));

  /// Returns have no payment status of their own.
  bool get showStatus => type == 'sale' || type == 'purchase';

  String get title {
    final l10n = currentL10n;
    return switch (type) {
      'site' => l10n.pdfSiteTitle,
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
      !isSite && settings.showBarcode && reference.isNotEmpty && RegExp(r'^[\x20-\x7E]+$').hasMatch(reference);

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
      kit.text('${v.numberLabel}: ${v.reference}', size: base, bold: true, align: pw.TextAlign.center),
      kit.text(formatPrintDateTime(v.date), size: base, align: pw.TextAlign.center),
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
      if (v.settings.showTotalQuantity && v.totalQuantity != null)
        kit.text('${l10n.pdfTotalQty}: ${formatQuantity(v.totalQuantity!)}', size: tiny + 0.5),
      if (v.notes != null) ...[pw.SizedBox(height: 4), kit.text(v.notes!, size: tiny + 0.5)],
      for (final fact in v.facts) kit.text(fact, size: tiny + 0.5),
      for (final (title, rows) in [
        (l10n.pdfSitePayments, [for (final row in v.money) ('${formatDate(row.date)} · ${row.label(l10n)}', row.amount)]),
        (l10n.pdfSiteProducts, [for (final row in v.products) ('${row.name} · ${row.quantity}', row.amount)]),
      ])
        if (rows.isNotEmpty) ...[
          dashed(),
          kit.text(title, size: tiny + 0.5, bold: true),
          for (final (label, amount) in rows)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 2),
              child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Expanded(child: kit.text(label, size: tiny + 0.5)),
                pw.SizedBox(width: 4),
                kit.text(formatMoney(amount), size: tiny + 0.5),
              ]),
            ),
        ],
      dashed(),
      if (v.showStatus && v.settings.showPaymentStatusStamp)
        kit.text(v.caps(v.status.$1), size: narrow ? 9.5 : 10.5, bold: true, letterSpacing: v.tracking, align: pw.TextAlign.center),
      for (final note in v.footerNotes) ...[
        pw.SizedBox(height: 4),
        kit.text(note, size: tiny, align: pw.TextAlign.center),
      ],
      if (!v.isPurchase) ...[pw.SizedBox(height: 4), kit.text(l10n.pdfThanksShopping, size: base, align: pw.TextAlign.center)],
      if (v.settings.madeWith case final line? when line.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        kit.text(line, size: tiny - 0.5, align: pw.TextAlign.center),
      ],
    ]),
  );
}
