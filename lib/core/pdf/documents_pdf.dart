import 'dart:typed_data';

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
import '../widgets/common.dart' show statusLabel;
import '../widgets/form_fields.dart' show paymentMethodLabel;
import 'invoice_pdf.dart' show InvoiceFormat, InvoiceFormatX, loadPdfLogo;
import 'pdf_kit.dart';

bool get _bangla => currentL10n.localeName.startsWith('bn');
String _caps(String value) => _bangla ? value : value.toUpperCase();
double get _tracking => _bangla ? 0 : 1.4;

pw.Widget _header(PdfKit kit, {required String storeName, pw.ImageProvider? logo, required String title, required String subtitle}) {
  return pw.Column(children: [
    pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (logo != null) pw.Container(width: 44, height: 44, margin: const pw.EdgeInsets.only(right: 10), child: pw.Image(logo, fit: pw.BoxFit.contain)),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            kit.text(storeName, size: 16, bold: true),
            pw.SizedBox(height: 3),
            kit.text(title, size: 10, bold: true, color: PdfInk.brand, letterSpacing: _tracking),
          ]),
        ),
        pw.SizedBox(width: 12),
        kit.text(subtitle, size: 10, color: PdfInk.muted),
      ],
    ),
    pw.SizedBox(height: 10),
    pw.Container(height: 1.6, color: PdfInk.brand),
  ]);
}

pw.Widget _kv(PdfKit kit, String label, String value, {bool bold = false, double size = 10}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.SizedBox(width: 110, child: kit.text(label, size: size, color: PdfInk.muted)),
        pw.Expanded(child: kit.text(value, size: size, bold: bold)),
      ]),
    );

/// Money receipt for one payment in or out (FEATURES.md §8 "share receipt PDF"):
/// half a sheet (A5), or a 58/80 mm roll for a receipt printer (plan step 4ঘ).
Future<Uint8List> buildPaymentReceiptPdf(
  Payment payment, {
  required String storeName,
  String? storeLogo,
  String? storeContact,
  InvoiceFormat format = InvoiceFormat.a5,
}) async {
  final kit = await PdfKit.load();
  final logo = await loadPdfLogo(storeLogo);
  final l10n = currentL10n;
  final received = payment.isIn;
  final title = received ? l10n.pdfMoneyReceipt : l10n.pdfPaymentVoucher;
  if (format.isRoll) {
    return kit.render(
      title: '$title ${payment.receiptNo ?? payment.id}',
      author: storeName,
      compose: (doc) => doc.addPage(_receiptRoll(kit, payment, storeName: storeName, storeContact: storeContact, logo: logo, title: title, format: format)),
    );
  }
  return kit.render(
    title: '$title ${payment.receiptNo ?? payment.id}',
    author: storeName,
    compose: (doc) => doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(28),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _header(kit, storeName: storeName, logo: logo, title: title, subtitle: formatDate(payment.paymentDate)),
          pw.SizedBox(height: 20),
          kit.text(_caps(received ? l10n.pdfReceivedFrom : l10n.pdfPaidTo), size: 8, bold: true, color: PdfInk.muted, letterSpacing: _tracking / 2),
          pw.SizedBox(height: 2),
          kit.text(payment.partyName ?? '—', size: 13, bold: true),
          if (payment.partyPhone != null) kit.text(payment.partyPhone!, size: 10),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(color: PdfInk.brandTint, borderRadius: pw.BorderRadius.circular(6)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Row(children: [
                pw.Expanded(child: kit.text(l10n.amount, size: 11)),
                kit.text(formatMoney(payment.amount), size: 18, bold: true, color: PdfInk.brand),
              ]),
              pw.SizedBox(height: 4),
              kit.text('${l10n.pdfInWords}: ${moneyInWords(payment.amount, bangla: _bangla, l10n: l10n)}', size: 9, color: PdfInk.muted),
            ]),
          ),
          pw.SizedBox(height: 12),
          _kv(kit, l10n.method, paymentMethodLabel(payment.paymentMethod)),
          if (payment.receiptNo != null) _kv(kit, l10n.receiptNo, payment.receiptNo!),
          if (payment.referenceNumber != null) _kv(kit, l10n.reference, payment.referenceNumber!),
          if (payment.description != null) _kv(kit, l10n.notes, payment.description!),
          pw.Spacer(),
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Expanded(child: kit.text(l10n.pdfThanks, size: 9, color: PdfInk.muted)),
            pw.Container(
              width: 150,
              padding: const pw.EdgeInsets.only(top: 5),
              decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfInk.muted, width: 0.8))),
              child: kit.text(l10n.pdfAuthorizedSignature, size: 9, color: PdfInk.muted, align: pw.TextAlign.center),
            ),
          ]),
        ],
      ),
    )),
  );
}

/// The money receipt on a thermal roll: black only, one column, the amount
/// large, as the memo's roll is laid out (invoice_pdf.dart `_roll`).
pw.Page _receiptRoll(
  PdfKit kit,
  Payment payment, {
  required String storeName,
  String? storeContact,
  pw.ImageProvider? logo,
  required String title,
  required InvoiceFormat format,
}) {
  final l10n = currentL10n;
  final narrow = format == InvoiceFormat.roll58;
  final base = narrow ? 8.0 : 9.0;
  final tiny = narrow ? 7.0 : 8.0;
  pw.Widget dashed() => pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(width: 0.7, style: pw.BorderStyle.dashed))),
      );
  pw.Widget row(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: kit.text(label, size: base)),
          pw.SizedBox(width: 6),
          kit.text(value, size: base, bold: true),
        ]),
      );
  return pw.Page(
    pageFormat: format.page,
    margin: narrow ? const pw.EdgeInsets.fromLTRB(6, 10, 6, 12) : const pw.EdgeInsets.fromLTRB(10, 12, 10, 14),
    build: (context) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      if (logo != null)
        pw.Center(
          child: pw.Container(
            width: narrow ? 32 : 40,
            height: narrow ? 32 : 40,
            margin: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Image(logo, fit: pw.BoxFit.contain),
          ),
        ),
      kit.text(storeName, size: narrow ? 11.5 : 14, bold: true, align: pw.TextAlign.center),
      if (storeContact != null) kit.text(storeContact, size: tiny, align: pw.TextAlign.center),
      pw.SizedBox(height: 2),
      kit.text(_caps(title), size: base, bold: true, letterSpacing: _tracking, align: pw.TextAlign.center),
      kit.text(formatDate(payment.paymentDate), size: base, align: pw.TextAlign.center),
      if (payment.receiptNo != null) kit.text('${l10n.receiptNo}: ${payment.receiptNo}', size: base, align: pw.TextAlign.center),
      dashed(),
      kit.text(_caps(payment.isIn ? l10n.pdfReceivedFrom : l10n.pdfPaidTo), size: tiny - 0.5, bold: true, letterSpacing: _tracking / 2),
      kit.text(payment.partyName ?? '—', size: base + 0.5, bold: true),
      if (payment.partyPhone != null) kit.text(payment.partyPhone!, size: base),
      dashed(),
      pw.Row(children: [
        pw.Expanded(child: kit.text(l10n.amount, size: base + 1, bold: true)),
        kit.text(formatMoney(payment.amount), size: narrow ? 13 : 15, bold: true),
      ]),
      pw.SizedBox(height: 3),
      kit.text('${l10n.pdfInWords}: ${moneyInWords(payment.amount, bangla: _bangla, l10n: l10n)}', size: tiny + 0.5),
      pw.SizedBox(height: 4),
      row(l10n.method, paymentMethodLabel(payment.paymentMethod)),
      if (payment.referenceNumber != null) row(l10n.reference, payment.referenceNumber!),
      if (payment.description != null) ...[pw.SizedBox(height: 3), kit.text(payment.description!, size: tiny + 0.5)],
      dashed(),
      kit.text(l10n.pdfThanks, size: base, align: pw.TextAlign.center),
    ]),
  );
}

/// A short page to see that the printer prints, and prints Bangla, at the
/// width it was set to (App settings → Printer → Test print).
Future<Uint8List> buildTestPrintPdf({required String storeName, required String printerName, required InvoiceFormat format}) async {
  final kit = await PdfKit.load();
  final l10n = currentL10n;
  final narrow = format == InvoiceFormat.roll58;
  final base = narrow ? 8.0 : 9.0;
  return kit.render(
    title: l10n.printerTestTitle,
    author: storeName,
    compose: (doc) => doc.addPage(pw.Page(
      pageFormat: format.page,
      margin: narrow ? const pw.EdgeInsets.fromLTRB(6, 10, 6, 12) : const pw.EdgeInsets.fromLTRB(10, 12, 10, 14),
      build: (context) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        kit.text(storeName, size: narrow ? 11.5 : 14, bold: true, align: pw.TextAlign.center),
        pw.SizedBox(height: 2),
        kit.text(l10n.printerTestTitle, size: base + 1, bold: true, align: pw.TextAlign.center),
        pw.SizedBox(height: 6),
        // Edge to edge, to see that nothing is cut off at the sides.
        pw.Container(height: 3, color: PdfColors.black),
        pw.SizedBox(height: 6),
        kit.text(l10n.printerTestBangla, size: base + 1),
        kit.text('0123456789 · ০১২৩৪৫৬৭৮৯ · ${formatMoney(1250)}', size: base),
        pw.SizedBox(height: 4),
        kit.text('${l10n.printer}: $printerName', size: base),
        kit.text('${l10n.printerPaper}: ${narrow ? l10n.paper58 : l10n.paper80}', size: base),
        kit.text(formatPrintDateTime(DateTime.now()), size: base),
        pw.SizedBox(height: 6),
        pw.Container(height: 3, color: PdfColors.black),
      ]),
    )),
  );
}

/// One row of a party statement (from `GET /parties/:id/transactions`).
class StatementRow {
  const StatementRow({required this.date, required this.type, required this.reference, required this.amount, this.status});
  final DateTime? date;
  final String type;
  final String reference;
  final Money amount;
  final String? status;

  factory StatementRow.fromJson(Json json) => StatementRow(
        date: json.date('date'),
        type: json.str('type'),
        reference: json.str('reference', '—'),
        amount: json.money('amount'),
        status: json.strOrNull('status'),
      );

  String get typeLabel {
    final l10n = currentL10n;
    return switch (type) {
      'sale' => l10n.sale,
      'purchase' => l10n.purchase,
      'payment' => l10n.payment,
      'expense' => l10n.expense,
      'return' => l10n.pdfReturn,
      _ => type,
    };
  }
}

const _colDate = 78.0;
const _colType = 70.0;
const _colStatus = 76.0;
const _colAmount = 92.0;

/// Account statement: recent activity plus the current balance, for sharing
/// with a customer or supplier (FEATURES.md §5 "share statement (PDF)").
Future<Uint8List> buildPartyStatementPdf(
  Party party,
  List<StatementRow> rows, {
  required String storeName,
  String? storeLogo,
  List<PartyFieldSetting> partyFields = const [],
}) async {
  final kit = await PdfKit.load();
  final logo = await loadPdfLogo(storeLogo);
  final l10n = currentL10n;
  // The details the owner prints under the party's name, as on a memo
  // (API_CONTRACT 3.4). Never the NID or papers.
  final partyLines = [
    for (final field in partyFields)
      if (field.on && field.printOnMemo)
        if (party.extra.printValue(field) case final value?) '${partyFieldLabel(l10n, field)}: $value',
  ];
  final balanceLabel = !party.hasDue && !party.inAdvance
      ? l10n.balance
      : party.hasDue || party.bothWays
          ? (party.paysShop ? l10n.pdfBalanceDueToUs : l10n.pdfBalanceWeOwe)
          : l10n.pdfAdvanceBalance;
  final now = DateTime.now();

  pw.Widget headerCell(String text, {pw.TextAlign align = pw.TextAlign.left}) => kit.text(text, size: 9, bold: true, color: PdfColors.white, align: align);
  pw.Widget row(int index, StatementRow row) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: pw.BoxDecoration(
          color: index.isOdd ? PdfInk.stripe : null,
          border: const pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.6)),
        ),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: _colDate, child: kit.text(formatDate(row.date), size: 9.5)),
          pw.SizedBox(width: _colType, child: kit.text(row.typeLabel, size: 9.5)),
          pw.Expanded(child: kit.text(row.reference, size: 9.5)),
          pw.SizedBox(width: _colStatus, child: kit.text(row.status == null ? '' : statusLabel(row.status!), size: 9, color: PdfInk.muted)),
          pw.SizedBox(width: _colAmount, child: kit.text(formatMoney(row.amount), size: 9.5, bold: true, align: pw.TextAlign.right)),
        ]),
      );

  return kit.render(
    title: '${l10n.pdfAccountStatement} ${party.name}',
    author: storeName,
    compose: (doc) => doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 26),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: kit.text(l10n.pdfPageOf(formatNumber(context.pageNumber), formatNumber(context.pagesCount)), size: 8.5, color: PdfInk.muted),
      ),
      build: (context) => [
        _header(kit, storeName: storeName, logo: logo, title: l10n.pdfAccountStatement, subtitle: formatDate(now)),
        pw.SizedBox(height: 18),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              kit.text(_caps(party.isCustomer ? l10n.customer : l10n.supplier), size: 8, bold: true, color: PdfInk.muted, letterSpacing: _tracking / 2),
              pw.SizedBox(height: 2),
              kit.text(party.name, size: 13, bold: true),
              if (party.phone != null) kit.text(party.phone!, size: 10),
              if (party.address != null) kit.text(party.address!, size: 10, color: PdfInk.muted),
              for (final line in partyLines) kit.text(line, size: 10),
            ]),
          ),
          pw.SizedBox(width: 16),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            kit.text(_caps(balanceLabel), size: 8, bold: true, color: PdfInk.muted, letterSpacing: _tracking / 2),
            pw.SizedBox(height: 2),
            kit.text(formatMoney(party.due.abs()), size: 18, bold: true, color: party.hasDue ? PdfInk.danger : PdfInk.brand),
          ]),
        ]),
        pw.SizedBox(height: 16),
        if (rows.isEmpty)
          kit.text(l10n.noTransactionsYet, size: 10, color: PdfInk.muted)
        else ...[
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: const pw.BoxDecoration(color: PdfInk.brand, borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(4))),
            child: pw.Row(children: [
              pw.SizedBox(width: _colDate, child: headerCell(l10n.date)),
              pw.SizedBox(width: _colType, child: headerCell(l10n.type)),
              pw.Expanded(child: headerCell(l10n.reference)),
              pw.SizedBox(width: _colStatus, child: headerCell(l10n.status)),
              pw.SizedBox(width: _colAmount, child: headerCell(l10n.amount, align: pw.TextAlign.right)),
            ]),
          ),
          for (var i = 0; i < rows.length; i++) row(i, rows[i]),
        ],
        pw.SizedBox(height: 14),
        kit.text(l10n.pdfStatementNote(formatPrintDateTime(now)), size: 8, color: PdfInk.muted),
      ],
    )),
  );
}

/// The customer's paper for a warranty claim (RETURNS_WARRANTY_PLAN.md D2): a
/// claim slip while the shop has the unit, and a handover slip once a
/// replacement went out. A free replacement has no invoice, so this is the
/// document the customer keeps. [claim] is `GET /warranty/claims/:id`.
Future<Uint8List> buildClaimSlipPdf(Json claim, {required String storeName, String? storeLogo}) async {
  final kit = await PdfKit.load();
  final logo = await loadPdfLogo(storeLogo);
  final l10n = currentL10n;
  final handedOver = claim.date('handedOverAt') != null;
  final title = handedOver ? l10n.pdfHandoverSlipTitle : l10n.pdfClaimSlipTitle;
  final serial = claim.strOrNull('serialNo');
  final replacementSerial = claim.strOrNull('replacementSerialNo');
  final override = claim.strOrNull('coverageOverrideReason');
  final promised = claim.date('promisedDate');

  pw.Widget label(String text) => kit.text(_caps(text), size: 8, bold: true, color: PdfInk.muted, letterSpacing: _tracking / 2);

  pw.Widget unitBox(String heading, List<pw.Widget> rows, {bool tinted = false}) => pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: tinted ? PdfInk.brandTint : null,
          border: tinted ? null : pw.Border.all(color: PdfInk.line),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [label(heading), pw.SizedBox(height: 4), ...rows]),
      );

  return kit.render(
    title: '$title ${claim.str('claimNumber')}',
    author: storeName,
    compose: (doc) => doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(28),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _header(kit, storeName: storeName, logo: logo, title: title, subtitle: claim.str('claimNumber')),
          pw.SizedBox(height: 16),
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                label(l10n.customer),
                pw.SizedBox(height: 2),
                kit.text(claim.str('customerName', '—'), size: 12, bold: true),
                if (claim.strOrNull('customerPhone') != null) kit.text(claim.str('customerPhone'), size: 10),
              ]),
            ),
            pw.SizedBox(width: 12),
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
              label(l10n.date),
              pw.SizedBox(height: 2),
              kit.text(formatDate(claim.date(handedOver ? 'handedOverAt' : 'createdAt')), size: 10),
            ]),
          ]),
          pw.SizedBox(height: 14),
          unitBox(l10n.pdfUnitReceived, [
            kit.text(claim.str('itemName'), size: 11, bold: true),
            if (serial != null) _kv(kit, l10n.pdfSerialNo, serial),
            _kv(kit, l10n.invoice, '${claim.str('invoiceNumber')} · ${formatDate(claim.date('soldAt'))}'),
            _kv(kit, l10n.problemReported, claim.str('issue')),
            if (claim.strOrNull('accessories') != null) _kv(kit, l10n.accessories, claim.str('accessories')),
            _kv(kit, l10n.coverage, [
              statusLabel(claim.str('coverage', 'none')),
              if (claim.integer('warrantyDays') > 0) '${l10n.expires} ${formatDate(claim.date('expiryDate'))}',
            ].join(' · ')),
            if (override != null) _kv(kit, l10n.acceptOutsideWarranty, override),
          ]),
          pw.SizedBox(height: 10),
          if (handedOver)
            unitBox(l10n.pdfUnitHandedOver, tinted: true, [
              kit.text(claim.str('replacementItemName', claim.str('itemName')), size: 11, bold: true),
              if (replacementSerial != null) _kv(kit, l10n.pdfSerialNo, replacementSerial),
              if (claim.date('replacementExpiryDate') != null)
                _kv(kit, l10n.pdfWarrantyUntil, formatDate(claim.date('replacementExpiryDate')), bold: true),
            ])
          else ...[
            _kv(kit, l10n.status, statusLabel(claim.str('status'))),
            if (promised != null && claim.str('status') != 'resolved') _kv(kit, l10n.promisedDate, formatDate(promised)),
          ],
          pw.Spacer(),
          kit.text(handedOver ? l10n.pdfHandoverNote : l10n.pdfClaimSlipNote, size: 9, color: PdfInk.muted),
          pw.SizedBox(height: 28),
          pw.Row(children: [
            pw.Expanded(child: _signature(kit, l10n.pdfCustomerSignature)),
            pw.SizedBox(width: 40),
            pw.Expanded(child: _signature(kit, l10n.pdfAuthorizedSignature)),
          ]),
        ],
      ),
    )),
  );
}

/// The list that goes to a supplier with faulty goods (NEXT_TASKS ৪৪, step 2):
/// what each unit is, its serial and what is wrong with it, with room for both
/// signatures. [units] are rows of `GET /warranty/stock`, or claims.
Future<Uint8List> buildWarrantyGoodsPdf(
  List<Json> units, {
  required String storeName,
  String? storeLogo,
  String? supplierName,
  String slipNo = '',
}) async {
  final kit = await PdfKit.load();
  final logo = await loadPdfLogo(storeLogo);
  final l10n = currentL10n;
  const colNo = 26.0;
  const colIssue = 150.0;
  const colQty = 56.0;

  pw.Widget headerCell(String text, {pw.TextAlign align = pw.TextAlign.left}) =>
      kit.text(text, size: 9, bold: true, color: PdfColors.white, align: align);
  pw.Widget row(int index, Json unit) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: pw.BoxDecoration(
          color: index.isOdd ? PdfInk.stripe : null,
          border: const pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.6)),
        ),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: colNo, child: kit.text(formatNumber(index + 1), size: 9.5)),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              kit.text(unit.str('itemName'), size: 10, bold: true),
              if (unit.strOrNull('serialNo') case final serial?)
                kit.text('${l10n.pdfSerialNo} $serial', size: 9),
              // The shop's own number for it, to find it again by.
              if (unit.strOrNull('claimNumber') case final number?) kit.text(number, size: 8.5, color: PdfInk.muted),
            ]),
          ),
          pw.SizedBox(width: 8),
          pw.SizedBox(width: colIssue, child: kit.text(unit.str('issue', '—'), size: 9.5)),
          pw.SizedBox(
            width: colQty,
            child: kit.text(formatQuantity(unit.qty('quantity', 1)), size: 10, bold: true, align: pw.TextAlign.right),
          ),
        ]),
      );

  return kit.render(
    title: [l10n.pdfWarrantyGoods, ?supplierName].join(' '),
    author: storeName,
    compose: (doc) => doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 26),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: kit.text(l10n.pdfPageOf(formatNumber(context.pageNumber), formatNumber(context.pagesCount)), size: 8.5, color: PdfInk.muted),
      ),
      build: (context) => [
        _header(kit, storeName: storeName, logo: logo, title: l10n.pdfWarrantyGoods, subtitle: formatDate(DateTime.now())),
        pw.SizedBox(height: 16),
        if (supplierName != null) _kv(kit, l10n.supplier, supplierName, bold: true, size: 11),
        if (slipNo.isNotEmpty) _kv(kit, l10n.supplierSlipNo, slipNo),
        pw.SizedBox(height: 12),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: const pw.BoxDecoration(color: PdfInk.brand, borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(4))),
          child: pw.Row(children: [
            pw.SizedBox(width: colNo, child: headerCell('#')),
            pw.Expanded(child: headerCell(l10n.product)),
            pw.SizedBox(width: 8),
            pw.SizedBox(width: colIssue, child: headerCell(l10n.pdfProblem)),
            pw.SizedBox(width: colQty, child: headerCell(l10n.quantity, align: pw.TextAlign.right)),
          ]),
        ),
        for (var i = 0; i < units.length; i++) row(i, units[i]),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: pw.Row(children: [
            pw.Expanded(child: kit.text(l10n.challanTotalCount, size: 10.5, bold: true)),
            kit.text(formatQuantity(units.fold<Qty>(0, (sum, unit) => sum + unit.qty('quantity', 1))), size: 12, bold: true),
          ]),
        ),
        pw.SizedBox(height: 56),
        pw.Row(children: [
          pw.Expanded(child: _signature(kit, l10n.challanSentBy)),
          pw.SizedBox(width: 40),
          pw.Expanded(child: _signature(kit, l10n.challanReceivedBy)),
        ]),
      ],
    )),
  );
}

/// The customer's paper for an exchange (RETURNS_WARRANTY_PLAN.md §3.2): what
/// came back, what went out instead, and how the difference was settled.
/// [ret] is `GET /sales-returns/:id` of a return whose `type` is `exchange`;
/// every amount on it is the server's, nothing is recomputed here.
Future<Uint8List> buildExchangeSlipPdf(Json ret, {required String storeName, String? storeLogo}) async {
  final kit = await PdfKit.load();
  final logo = await loadPdfLogo(storeLogo);
  final l10n = currentL10n;
  final sale = ret.obj('sale');
  final exchange = ret.obj('exchangeSale');
  final title = l10n.pdfExchangeSlipTitle;
  final difference = ret.money('exchangeDifference');
  final collected = exchange.money('receivedAmount');
  final leftOnAccount = difference - collected;
  final hasParty = sale.strOrNull('partyId') != null;
  final phone = sale.strOrNull('customerPhone');

  pw.Widget label(String text) => kit.text(_caps(text), size: 8, bold: true, color: PdfInk.muted, letterSpacing: _tracking / 2);

  pw.Widget sectionHead(String heading) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 4),
        margin: const pw.EdgeInsets.only(top: 10),
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfInk.brand, width: 0.8))),
        child: pw.Row(children: [
          pw.Expanded(child: kit.text(_caps(heading), size: 8.5, bold: true, color: PdfInk.brand, letterSpacing: _tracking / 2)),
          pw.SizedBox(width: 36, child: kit.text(l10n.pdfQty, size: 8, color: PdfInk.muted, align: pw.TextAlign.right)),
          pw.SizedBox(width: 78, child: kit.text(l10n.pdfLineAmount, size: 8, color: PdfInk.muted, align: pw.TextAlign.right)),
        ]),
      );

  pw.Widget line(String name, List<String> details, Qty quantity, Money amount) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.6))),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              kit.text(name, size: 10),
              if (details.isNotEmpty) kit.text(details.join(' · '), size: 8.5, color: PdfInk.muted),
            ]),
          ),
          pw.SizedBox(width: 36, child: kit.text(formatQuantity(quantity), size: 10, align: pw.TextAlign.right)),
          pw.SizedBox(width: 78, child: kit.text(formatMoney(amount), size: 10, align: pw.TextAlign.right)),
        ]),
      );

  pw.Widget total(String text, Money amount) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 5),
        child: pw.Row(children: [
          pw.Expanded(child: kit.text(text, size: 10, bold: true, align: pw.TextAlign.right)),
          pw.SizedBox(width: 78, child: kit.text(formatMoney(amount), size: 10, bold: true, align: pw.TextAlign.right)),
        ]),
      );

  final settlement = difference > 0
      ? l10n.customerPays
      : difference < 0
          ? l10n.storeOwes
          : l10n.pdfEvenExchange;

  return kit.render(
    title: '$title ${exchange.str('invoiceNumber', sale.str('invoiceNumber'))}',
    author: storeName,
    compose: (doc) => doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 24),
      build: (context) => [
        _header(kit, storeName: storeName, logo: logo, title: title, subtitle: formatDate(ret.date('returnDate'))),
        pw.SizedBox(height: 10),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              label(l10n.customer),
              pw.SizedBox(height: 2),
              kit.text(sale.strOrNull('partyName') ?? sale.strOrNull('billingName') ?? '—', size: 12, bold: true),
              if (phone != null) kit.text(phone, size: 10),
            ]),
          ),
          pw.SizedBox(width: 12),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            label(l10n.pdfOriginalInvoice),
            kit.text(sale.str('invoiceNumber', '—'), size: 10),
            if (exchange.strOrNull('invoiceNumber') != null) ...[
              pw.SizedBox(height: 4),
              label(l10n.exchangeInvoice),
              kit.text(exchange.str('invoiceNumber'), size: 10, bold: true),
            ],
          ]),
        ]),
        sectionHead(l10n.pdfItemsReturned),
        for (final item in ret.objList('items'))
          line(
            item.obj('item').str('name', item.str('itemName', l10n.item)),
            [
              if (item.strOrNull('serialNo') != null) '${l10n.pdfSerialNo} ${item.str('serialNo')}',
              if (item.strOrNull('condition') != null) statusLabel(item.str('condition')),
            ],
            item.qty('quantity'),
            item.money('refundAmount'),
          ),
        total(l10n.creditForReturn, ret.money('totalRefundAmount')),
        sectionHead(l10n.pdfItemsTaken),
        for (final item in exchange.objList('items'))
          line(
            item.str('itemName', l10n.item),
            [
              '${formatMoney(item.money('price'))}${item.strOrNull('unit') == null ? '' : ' / ${item.str('unit')}'}',
              if (item.strOrNull('serialNo') != null) '${l10n.pdfSerialNo} ${item.str('serialNo')}',
              if (item.strOrNull('warrantyLabel') != null) '${l10n.warranty}: ${item.str('warrantyLabel')}',
            ],
            item.qty('quantity'),
            item.money('total'),
          ),
        total(l10n.newGoods, exchange.money('total')),
        pw.SizedBox(height: 10),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: pw.BoxDecoration(color: PdfInk.brandTint, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
            pw.Row(children: [
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  label(l10n.exchangeDifferenceLabel),
                  kit.text(settlement, size: 11, bold: true),
                ]),
              ),
              if (difference != 0) kit.text(formatMoney(difference.abs()), size: 16, bold: true, color: PdfInk.brand),
            ]),
            if (difference > 0) ...[
              pw.SizedBox(height: 4),
              _kv(kit, l10n.collectedNow, [
                formatMoney(collected),
                if (collected > 0 && exchange.strOrNull('paymentMethod') != null) paymentMethodLabel(exchange.str('paymentMethod')),
              ].join(' · ')),
              if (leftOnAccount > 0) _kv(kit, l10n.pdfLeftOnAccount, formatMoney(leftOnAccount), bold: true),
            ],
            if (difference < 0 && hasParty) ...[
              pw.SizedBox(height: 6),
              kit.text(l10n.pdfKeptAsCredit, size: 9, color: PdfInk.muted),
            ],
          ]),
        ),
        pw.SizedBox(height: 8),
        kit.text(l10n.pdfExchangeSlipNote, size: 9, color: PdfInk.muted),
        pw.SizedBox(height: 26),
        pw.Row(children: [
          pw.Expanded(child: _signature(kit, l10n.pdfCustomerSignature)),
          pw.SizedBox(width: 40),
          pw.Expanded(child: _signature(kit, l10n.pdfAuthorizedSignature)),
        ]),
      ],
    )),
  );
}

pw.Widget _signature(PdfKit kit, String label) => pw.Container(
      padding: const pw.EdgeInsets.only(top: 5),
      decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfInk.muted, width: 0.8))),
      child: kit.text(label, size: 9, color: PdfInk.muted, align: pw.TextAlign.center),
    );

Future<void> sharePdfBytes(Uint8List bytes, String filename) => Printing.sharePdf(bytes: bytes, filename: filename);

/// File-name-safe slug ("Rahim Store" → "rahim-store").
String pdfFileSlug(String value) {
  final slug = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? 'document' : slug;
}
