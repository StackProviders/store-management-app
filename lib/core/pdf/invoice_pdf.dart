import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../utils/dates.dart';
import '../utils/json.dart';
import '../utils/money.dart';

enum InvoiceFormat { a4, roll80 }

class PdfFonts {
  const PdfFonts(this.base, this.bold, this.fallback, this.currency);
  final pw.Font? base;
  final pw.Font? bold;
  final List<pw.Font> fallback;
  final String currency;

  pw.ThemeData get theme => pw.ThemeData.withFont(base: base, bold: bold, fontFallback: fallback);

  /// "৳1,250" with the Noto fonts, "Tk 1,250" with the built-in fallback font.
  String money(num value) => currency == '৳' ? formatMoney(value) : 'Tk ${formatNumber(value)}';
}

PdfFonts? _cachedFonts;

/// Noto Sans (+ Bengali fallback) so "৳" and Bangla names render. Falls back
/// to the built-in font and "Tk" when offline on first use.
Future<PdfFonts> loadPdfFonts() async {
  if (_cachedFonts != null) return _cachedFonts!;
  try {
    final results = await Future.wait([
      PdfGoogleFonts.notoSansRegular(),
      PdfGoogleFonts.notoSansBold(),
      PdfGoogleFonts.notoSansBengaliRegular(),
    ]).timeout(const Duration(seconds: 8));
    return _cachedFonts = PdfFonts(results[0], results[1], [results[2]], '৳');
  } catch (_) {
    return const PdfFonts(null, null, [], 'Tk ');
  }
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

String _money(PdfFonts fonts, num value) => fonts.money(value);

/// Builds an invoice/receipt PDF from the server's InvoiceData
/// (`GET /sales/:id/invoice`, same shape as web lib/invoice-utils.ts).
Future<Uint8List> buildInvoicePdf(Json invoice, {InvoiceFormat format = InvoiceFormat.a4}) async {
  final fonts = await loadPdfFonts();
  final logo = await loadPdfLogo(invoice.strOrNull('orgLogo'));
  final theme = fonts.theme;
  final doc = pw.Document(title: invoice.str('referenceNumber'), author: invoice.str('orgName'));
  final isRoll = format == InvoiceFormat.roll80;
  final pageFormat = isRoll ? PdfPageFormat.roll80 : PdfPageFormat.a4;
  final type = invoice.str('type', 'sale');
  final title = switch (type) {
    'purchase' => 'PURCHASE',
    'sale-return' => 'SALES RETURN',
    'purchase-return' => 'PURCHASE RETURN',
    _ => 'INVOICE',
  };
  final items = invoice.objList('items');
  final paid = invoice.integer('paidAmount');
  final total = invoice.integer('total');
  final due = (total - paid).clamp(0, 1 << 62);

  pw.Widget kv(String label, String value, {bool bold = false, double size = 10}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(label, style: pw.TextStyle(fontSize: size))),
          pw.Text(value, style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : null)),
        ]),
      );

  final header = pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      if (logo != null) pw.Container(width: isRoll ? 32 : 52, height: isRoll ? 32 : 52, margin: const pw.EdgeInsets.only(right: 10), child: pw.Image(logo)),
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(invoice.str('orgName', 'Store'), style: pw.TextStyle(fontSize: isRoll ? 13 : 18, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 2),
          pw.Text(title, style: pw.TextStyle(fontSize: isRoll ? 9 : 11, color: PdfColors.grey700, letterSpacing: 1.2)),
        ]),
      ),
      if (!isRoll)
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text('#${invoice.str('referenceNumber')}', style: const pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.Text(formatDateTime(invoice.date('date'))),
          if (invoice.date('dueDate') != null) pw.Text('Due ${formatDate(invoice.date('dueDate'))}'),
        ]),
    ],
  );

  final party = pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.Text(invoice.str('partyLabel', 'Customer').toUpperCase(), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
    pw.Text(invoice.str('partyName'), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: isRoll ? 10 : 12)),
    if (invoice.strOrNull('customerPhone') != null) pw.Text(invoice.str('customerPhone'), style: pw.TextStyle(fontSize: isRoll ? 9 : 10)),
    if (invoice.strOrNull('billingAddress') != null) pw.Text(invoice.str('billingAddress'), style: pw.TextStyle(fontSize: isRoll ? 9 : 10)),
  ]);

  pw.Widget lineExtras(Json line) {
    final extras = <String>[
      if (line.strOrNull('serialNo') != null) 'S/N: ${line.str('serialNo')}',
      for (final e in line.obj('extras').entries) '${e.key}: ${e.value}',
    ];
    if (extras.isEmpty) return pw.SizedBox();
    return pw.Text(extras.join('  ·  '), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700));
  }

  final table = isRoll
      ? pw.Column(children: [
          for (final line in items)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(line.str('name'), style: const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                pw.Row(children: [
                  pw.Expanded(
                    child: pw.Text('${line.integer('quantity')}${line.strOrNull('unit') == null ? '' : ' ${line.str('unit')}'} × ${_money(fonts, line.integer('unitPrice'))}',
                        style: const pw.TextStyle(fontSize: 9)),
                  ),
                  pw.Text(_money(fonts, line.integer('total')), style: const pw.TextStyle(fontSize: 9)),
                ]),
                lineExtras(line),
              ]),
            ),
        ])
      : pw.TableHelper.fromTextArray(
          border: null,
          headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFEFF7F3)),
          headerStyle: const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
          cellStyle: const pw.TextStyle(fontSize: 10),
          cellAlignments: {0: pw.Alignment.centerLeft, 1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight, 3: pw.Alignment.centerRight},
          headers: ['Item', 'Qty', 'Price', 'Total'],
          data: [
            for (final line in items)
              [
                [
                  line.str('name'),
                  if (line.strOrNull('serialNo') != null) 'S/N: ${line.str('serialNo')}',
                  for (final e in line.obj('extras').entries) '${e.key}: ${e.value}',
                ].join('\n'),
                '${line.integer('quantity')}${line.strOrNull('unit') == null ? '' : ' ${line.str('unit')}'}',
                _money(fonts, line.integer('unitPrice')),
                _money(fonts, line.integer('total')),
              ],
          ],
        );

  final totals = pw.Container(
    width: isRoll ? double.infinity : 220,
    child: pw.Column(children: [
      kv('Subtotal', _money(fonts, invoice.integer('subtotal'))),
      if (invoice.integer('discount') > 0) kv('Discount', '- ${_money(fonts, invoice.integer('discount'))}'),
      if (invoice.integer('tax') > 0) kv('Tax', _money(fonts, invoice.integer('tax'))),
      pw.Divider(thickness: 0.6),
      kv('Total', _money(fonts, total), bold: true, size: isRoll ? 11 : 13),
      kv(type.startsWith('purchase') ? 'Paid' : 'Received', _money(fonts, paid)),
      if (due > 0) kv('Due', _money(fonts, due), bold: true),
      if (invoice.strOrNull('paymentMethod') != null) kv('Payment', pdfPaymentMethod(invoice.str('paymentMethod'))),
    ]),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: pageFormat,
      theme: theme,
      margin: isRoll ? const pw.EdgeInsets.all(10) : const pw.EdgeInsets.all(36),
      build: (context) => [
        header,
        if (isRoll) ...[
          pw.SizedBox(height: 4),
          pw.Text('#${invoice.str('referenceNumber')} · ${formatDateTime(invoice.date('date'))}', style: const pw.TextStyle(fontSize: 9)),
        ],
        pw.SizedBox(height: isRoll ? 8 : 20),
        party,
        pw.SizedBox(height: isRoll ? 8 : 16),
        table,
        pw.SizedBox(height: 10),
        isRoll ? totals : pw.Align(alignment: pw.Alignment.centerRight, child: totals),
        if (invoice.strOrNull('notes') != null) ...[
          pw.SizedBox(height: 14),
          pw.Text('Notes', style: const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
          pw.Text(invoice.str('notes'), style: const pw.TextStyle(fontSize: 9)),
        ],
        pw.SizedBox(height: 18),
        pw.Center(child: pw.Text('Thank you for your business!', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))),
      ],
    ),
  );
  return doc.save();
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

/// English payment method label for printed documents (any stored spelling).
String pdfPaymentMethod(String? method) => switch (method?.trim().toLowerCase()) {
      'bkash' => 'bKash',
      'nogod' || 'nagad' => 'Nagad',
      'bangla_qr' => 'Bangla QR',
      'bank_transfer' || 'bank' => 'Bank',
      null || '' => '—',
      final other => other[0].toUpperCase() + other.substring(1).replaceAll('_', ' '),
    };
