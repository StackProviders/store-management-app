import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/models.dart';
import '../utils/dates.dart';
import '../utils/json.dart';
import 'invoice_pdf.dart';

String _method(String? method) => switch (method) {
      'bkash' => 'bKash',
      'nogod' => 'Nagad',
      'bank_transfer' => 'Bank transfer',
      null || '' => '—',
      _ => method[0].toUpperCase() + method.substring(1).replaceAll('_', ' '),
    };

pw.Widget _header(PdfFonts fonts, {required String storeName, pw.ImageProvider? logo, required String title, required String subtitle}) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      if (logo != null) pw.Container(width: 44, height: 44, margin: const pw.EdgeInsets.only(right: 10), child: pw.Image(logo)),
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(storeName, style: const pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 2),
          pw.Text(title, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700, letterSpacing: 1.2)),
        ]),
      ),
      pw.Text(subtitle, style: const pw.TextStyle(fontSize: 10)),
    ],
  );
}

pw.Widget _kv(String label, String value, {bool bold = false, double size = 10}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(children: [
        pw.Expanded(child: pw.Text(label, style: pw.TextStyle(fontSize: size, color: PdfColors.grey800))),
        pw.Text(value, style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : null)),
      ]),
    );

/// Money receipt for one payment in or out (FEATURES.md §8 "share receipt PDF").
Future<Uint8List> buildPaymentReceiptPdf(Payment payment, {required String storeName, String? storeLogo}) async {
  final fonts = await loadPdfFonts();
  final logo = await loadPdfLogo(storeLogo);
  final doc = pw.Document(title: 'Receipt ${payment.receiptNo ?? payment.id}', author: storeName);
  final received = payment.isIn;
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    theme: fonts.theme,
    margin: const pw.EdgeInsets.all(28),
    build: (context) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _header(fonts, storeName: storeName, logo: logo, title: received ? 'MONEY RECEIPT' : 'PAYMENT VOUCHER', subtitle: formatDate(payment.paymentDate)),
        pw.SizedBox(height: 24),
        pw.Text(received ? 'Received from' : 'Paid to', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        pw.Text(payment.partyName ?? 'Party', style: const pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        if (payment.partyPhone != null) pw.Text(payment.partyPhone!, style: const pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 18),
        pw.Container(
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(color: const PdfColor.fromInt(0xFFEFF7F3), borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Row(children: [
            pw.Expanded(child: pw.Text('Amount', style: const pw.TextStyle(fontSize: 11))),
            pw.Text(fonts.money(payment.amount), style: const pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          ]),
        ),
        pw.SizedBox(height: 14),
        _kv('Method', _method(payment.paymentMethod)),
        if (payment.receiptNo != null) _kv('Receipt no.', payment.receiptNo!),
        if (payment.referenceNumber != null) _kv('Reference', payment.referenceNumber!),
        if (payment.description != null) _kv('Note', payment.description!),
        pw.Spacer(),
        pw.Divider(thickness: 0.5),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('Thank you!', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.Text('Authorised signature', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        ]),
      ],
    ),
  ));
  return doc.save();
}

/// One row of a party statement (from `GET /parties/:id/transactions`).
class StatementRow {
  const StatementRow({required this.date, required this.type, required this.reference, required this.amount, this.status});
  final DateTime? date;
  final String type;
  final String reference;
  final int amount;
  final String? status;

  factory StatementRow.fromJson(Json json) => StatementRow(
        date: json.date('date'),
        type: json.str('type'),
        reference: json.str('reference', '—'),
        amount: json.integer('amount'),
        status: json.strOrNull('status'),
      );

  String get typeLabel => switch (type) {
        'sale' => 'Sale',
        'purchase' => 'Purchase',
        'payment' => 'Payment',
        'expense' => 'Expense',
        'return' => 'Return',
        _ => type,
      };
}

/// Account statement: recent activity plus the current balance, for sharing
/// with a customer or supplier (FEATURES.md §5 "share statement (PDF)").
Future<Uint8List> buildPartyStatementPdf(Party party, List<StatementRow> rows, {required String storeName, String? storeLogo}) async {
  final fonts = await loadPdfFonts();
  final logo = await loadPdfLogo(storeLogo);
  final doc = pw.Document(title: 'Statement ${party.name}', author: storeName);
  final balanceLabel = party.balance == 0
      ? 'Balance'
      : party.balance > 0
          ? (party.isCustomer ? 'Balance due to us' : 'Balance we owe')
          : 'Advance balance';
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    theme: fonts.theme,
    margin: const pw.EdgeInsets.all(36),
    build: (context) => [
      _header(fonts, storeName: storeName, logo: logo, title: 'ACCOUNT STATEMENT', subtitle: formatDate(DateTime.now())),
      pw.SizedBox(height: 22),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(party.isCustomer ? 'CUSTOMER' : 'SUPPLIER', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
            pw.Text(party.name, style: const pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            if (party.phone != null) pw.Text(party.phone!, style: const pw.TextStyle(fontSize: 10)),
            if (party.address != null) pw.Text(party.address!, style: const pw.TextStyle(fontSize: 10)),
          ]),
        ),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text(balanceLabel.toUpperCase(), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          pw.Text(fonts.money(party.balance.abs()), style: const pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        ]),
      ]),
      pw.SizedBox(height: 18),
      if (rows.isEmpty)
        pw.Text('No transactions yet.', style: const pw.TextStyle(fontSize: 10))
      else
        pw.TableHelper.fromTextArray(
          border: null,
          headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFEFF7F3)),
          headerStyle: const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
          cellStyle: const pw.TextStyle(fontSize: 10),
          cellAlignments: {0: pw.Alignment.centerLeft, 1: pw.Alignment.centerLeft, 2: pw.Alignment.centerLeft, 3: pw.Alignment.centerLeft, 4: pw.Alignment.centerRight},
          headers: ['Date', 'Type', 'Reference', 'Status', 'Amount'],
          data: [
            for (final row in rows)
              [formatDate(row.date), row.typeLabel, row.reference, row.status == null ? '' : row.status!.replaceAll('_', ' '), fonts.money(row.amount)],
          ],
        ),
      pw.SizedBox(height: 16),
      pw.Text(
        'Shows the most recent activity. The balance is the current balance on ${formatDateTime(DateTime.now())}.',
        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
      ),
    ],
  ));
  return doc.save();
}

Future<void> sharePdfBytes(Uint8List bytes, String filename) => Printing.sharePdf(bytes: bytes, filename: filename);

/// File-name-safe slug ("Rahim Store" → "rahim-store").
String pdfFileSlug(String value) {
  final slug = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? 'document' : slug;
}
