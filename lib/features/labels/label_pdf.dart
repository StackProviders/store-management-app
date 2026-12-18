import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/pdf/invoice_pdf.dart' show InvoiceFormat, InvoiceFormatX;
import '../../core/pdf/pdf_kit.dart';
import '../../core/utils/money.dart';
import '../../l10n/l10n.dart';
import 'label_models.dart';

/// Labels on paper (NEXT_TASKS ৫৮): every label of a sheet the same size, the
/// bars as tall on each however long a name is, one product after another
/// without a gap, page after page.

const _mm = PdfPageFormat.mm;

/// The bars [code] is printed as: EAN-13 when it is one, else Code 128. A
/// 13-digit code whose last digit does not fit the rest (typed by hand) is
/// not an EAN-13, and printing it as one fails.
pw.Barcode labelBarcode(String code) {
  final ean = pw.Barcode.ean13();
  return RegExp(r'^\d{13}$').hasMatch(code) && ean.isValid(code) ? ean : pw.Barcode.code128();
}

/// How wide [code] is in bars' widths, without the white beside it.
int _modules(String code) {
  if (labelBarcode(code).name == pw.Barcode.ean13().name) return 95;
  // Code 128 writes digits two to a symbol.
  final symbols = RegExp(r'^\d+$').hasMatch(code) ? (code.length / 2).ceil() + (code.length.isOdd ? 1 : 0) : code.length;
  return (symbols + 3) * 11 + 2;
}

/// The white a reader needs on each side, in bars' widths.
const _quiet = 9;

/// The width of one bar of [code] on a label [width] mm wide.
double _bar(String code, double width) => math.min(0.35, (width - 1) / (_modules(code) + _quiet * 2));

/// Too fine to read off paper once it is this small (a long code on a small label).
/// GS1's least for an EAN-13 at a till is 0.264 mm a bar; Code 128 reads finer.
bool labelTooSmall(String? code, LabelSheet sheet) =>
    code != null && (_bar(code, sheet.width) < (_modules(code) == 95 ? 0.25 : 0.19) || sheet.height < 15);

/// A code a label can carry: what Code 128 has signs for.
bool labelCodeOk(String code) => RegExp(r'^[\x20-\x7E]+$').hasMatch(code);

class _LabelPainter {
  _LabelPainter(this.kit, this.settings, this.shop, {required this.width, required this.height})
      : k = math.min(height / 27.7, width / 48).clamp(0.6, 1.25);

  final PdfKit kit;
  final LabelSettings settings;
  final String shop;

  /// Of the label, in mm.
  final double width;
  final double height;

  /// Type sizes against the sheet of 30.
  final double k;

  double get _pad => 1.2 * _mm;
  double get _room => width * _mm - _pad * 2;

  /// One line of text, a little smaller when it would not fit, and cut when
  /// that is not enough. As tall as any other line of its size, so the bars
  /// under it keep theirs.
  pw.Widget _line(String text, double size, {bool bold = false, PdfColor color = PdfColors.black, double? room}) {
    final space = room ?? _room;
    final most = math.max(6, (space / (size * k * 0.42)).floor());
    final letters = text.characters;
    final shown = letters.length > most ? '${letters.take(most - 1).toString().trimRight()}…' : text;
    return pw.ConstrainedBox(
      constraints: pw.BoxConstraints(maxWidth: space, minHeight: size * k * 1.4, maxHeight: size * k * 1.4),
      child: pw.FittedBox(fit: pw.BoxFit.scaleDown, child: kit.text(shown, size: size * k, bold: bold, color: color)),
    );
  }

  pw.Widget paint(LabelLine line) {
    final l10n = currentL10n;
    final code = switch (line.code) {
      final code? when labelCodeOk(code) => code,
      _ => null,
    };
    final price = settings.showPrice && line.price != null ? line.price : null;
    final mrp = settings.showMrp && line.mrp != null ? line.mrp : null;
    final per = line.unit == null ? '' : ' / ${line.unit}';
    final variant = settings.showVariant ? line.variantLabel : null;
    final day = settings.showDate && line.day != null ? _shortDay(line.day!) : null;

    final bar = code == null ? 0.0 : _bar(code, width) * _mm;
    final barsWidth = code == null ? 0.0 : _modules(code) * bar;
    // The day stands at the side of the bars, clear of the white they need;
    // on a narrow label it goes above them.
    final side = (width * _mm - barsWidth) / 2 - _quiet * bar;
    final atSide = code != null && side >= 3.2 * _mm;

    final facts = [
      if (variant != null && variant.isNotEmpty) _line(variant, 7.5, room: _room * (price == null ? 1 : 0.5)),
      if (mrp != null) _line('${l10n.mrp} ${formatMoney(mrp)}$per', 7, room: _room * (price == null ? 0.7 : 0.45)),
      if (price != null) _line('${formatMoney(price)}$per', 10, bold: true, room: _room * 0.55),
      if (day != null && !atSide) _line(day, 5.5, room: _room * 0.3),
    ];

    final number = settings.showNumber && code != null;
    return pw.Container(
      width: width * _mm,
      height: height * _mm,
      padding: pw.EdgeInsets.symmetric(horizontal: _pad, vertical: 1.3 * _mm),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          if (settings.showShop && shop.isNotEmpty) _line(shop, 6, color: PdfColors.grey800),
          if (settings.showName) _line(line.name, 8.5, bold: true),
          if (facts.isNotEmpty)
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                for (final (i, fact) in facts.indexed) ...[if (i > 0) pw.SizedBox(width: 5 * k), fact],
              ],
            ),
          if (code != null)
            pw.Flexible(
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(top: 0.8 * _mm),
                child: pw.ConstrainedBox(
                  constraints: pw.BoxConstraints(maxHeight: math.min(17, height * 0.62) * _mm),
                  child: pw.Stack(alignment: pw.Alignment.center, children: [
                    // As wide as the label, for the day to stand at its edge.
                    pw.SizedBox(width: _room, child: pw.Center(child: _bars(code, barsWidth, number: number))),
                    if (day != null && atSide)
                      pw.Positioned(
                        right: 0,
                        bottom: 0,
                        top: 0,
                        child: pw.Center(child: pw.Transform.rotateBox(angle: math.pi / 2, child: kit.text(day, size: 5.5 * k, color: PdfColors.grey800))),
                      ),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The bars, and the number under them set by hand: the barcode library's
  /// own number changes how wide the bars come out.
  pw.Widget _bars(String code, double barsWidth, {required bool number}) {
    final ean = labelBarcode(code).name == pw.Barcode.ean13().name;
    final size = 6.5 * k;
    final digits = ean ? '${code[0]} ${code.substring(1, 7)} ${code.substring(7)}' : code;
    return pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
      pw.Flexible(
        child: pw.BarcodeWidget(barcode: labelBarcode(code), data: code, width: barsWidth, height: 17 * _mm, drawText: false),
      ),
      if (number) ...[
        pw.SizedBox(height: 0.8 * k),
        pw.ConstrainedBox(
          constraints: pw.BoxConstraints(maxWidth: _room),
          child: pw.FittedBox(
            fit: pw.BoxFit.scaleDown,
            child: kit.text(digits, size: size, letterSpacing: ean ? 0.9 * k : 0.3),
          ),
        ),
      ],
    ]);
  }
}

/// "2026-12-18" → "18-12-26".
String _shortDay(String day) {
  final parts = day.split('-');
  return parts.length == 3 && parts[0].length == 4 ? '${parts[2]}-${parts[1]}-${parts[0].substring(2)}' : day;
}

/// The lines to cut along, and a small pair of scissors beside them.
pw.Widget _cutLines(LabelSheet sheet) => pw.CustomPaint(
      size: PdfPoint(sheet.pageWidth * _mm, sheet.pageHeight * _mm),
      painter: (canvas, size) {
        // From the bottom of the page up.
        double y(double mm) => size.y - mm * _mm;
        final gridWidth = sheet.columns * sheet.width + (sheet.columns - 1) * sheet.gapX;
        final gridHeight = sheet.rows * sheet.height;
        canvas
          ..setStrokeColor(PdfColors.grey600)
          ..setLineWidth(0.45)
          ..setLineDashPattern([2.4, 2]);
        for (var row = 0; row <= sheet.rows; row++) {
          final at = y(sheet.top + row * sheet.height);
          canvas
            ..moveTo(sheet.left * _mm, at)
            ..lineTo((sheet.left + gridWidth) * _mm, at)
            ..strokePath();
        }
        final edges = sheet.gapX == 0
            ? [for (var column = 0; column <= sheet.columns; column++) column * sheet.width]
            : [for (var column = 0; column < sheet.columns; column++) ...[column * (sheet.width + sheet.gapX), column * (sheet.width + sheet.gapX) + sheet.width]];
        for (final edge in edges) {
          canvas
            ..moveTo((sheet.left + edge) * _mm, y(sheet.top))
            ..lineTo((sheet.left + edge) * _mm, y(sheet.top + gridHeight))
            ..strokePath();
        }
        canvas.setLineDashPattern();
      },
    );

const _scissors = '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><g fill="none" stroke="#757575" stroke-width="1.8" '
    'stroke-linecap="round"><circle cx="6" cy="7" r="3"/><circle cx="6" cy="17" r="3"/><path d="M8.6 8.6L20 18"/><path d="M8.6 15.4L20 6"/></g></svg>';

/// The PDF of [lines] as [settings] has them. [from]: the place the first
/// label goes on a sheet whose first stickers are used already (1 is the
/// first). [onlyPage] draws just that page (from 1), for a preview.
Future<Uint8List> buildLabelSheets({
  required String shop,
  required List<LabelLine> lines,
  required LabelSettings settings,
  int from = 1,
  int? onlyPage,
}) async {
  final kit = await PdfKit.load();
  final sheet = settings.sheet;
  final total = lines.fold(0, (sum, line) => sum + line.copies);
  final pages = sheet.pages(total, from: from);
  final painter = _LabelPainter(kit, settings, shop, width: sheet.width, height: sheet.height);

  /// The line of the label at [place] (from 0, the used ones before it too).
  final ends = <int>[];
  for (final line in lines) {
    ends.add((ends.lastOrNull ?? from - 1) + line.copies);
  }
  LabelLine? at(int place) {
    if (place < from - 1) return null;
    final i = ends.indexWhere((end) => place < end);
    return i < 0 ? null : lines[i];
  }

  return kit.render(
    title: 'Labels',
    author: shop,
    compose: (doc) {
      // The same label again is the same widget's drawing: one a line.
      for (var page = 0; page < pages; page++) {
        if (onlyPage != null && page != onlyPage - 1) continue;
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(sheet.pageWidth * _mm, sheet.pageHeight * _mm, marginAll: 0),
            build: (_) => pw.Stack(children: [
              if (settings.cutLines && !settings.paper.isRoll) ...[
                _cutLines(sheet),
                if (sheet.left >= 5)
                  pw.Positioned(left: (sheet.left - 4.6) * _mm, top: (sheet.top - 1.9) * _mm, child: pw.SvgImage(svg: _scissors, width: 3.8 * _mm, height: 3.8 * _mm)),
              ],
              for (var place = 0; place < sheet.perPage; place++)
                if (at(page * sheet.perPage + place) case final line?)
                  pw.Positioned(
                    left: (sheet.left + (place % sheet.columns) * (sheet.width + sheet.gapX)) * _mm,
                    top: (sheet.top + (place ~/ sheet.columns) * sheet.height) * _mm,
                    child: painter.paint(line),
                  ),
            ]),
          ),
        );
      }
    },
  );
}

/// The labels one under another on a receipt printer's roll. Such a printer
/// prints the first page only, so the roll is one page.
Future<Uint8List> buildLabelRoll({
  required String shop,
  required List<LabelLine> lines,
  required LabelSettings settings,
  required InvoiceFormat format,
}) async {
  final kit = await PdfKit.load();
  final width = format.page.width / _mm;
  const height = 30.0;
  final painter = _LabelPainter(kit, settings, shop, width: width, height: height);
  final total = lines.fold(0, (sum, line) => sum + line.copies);
  return kit.render(
    title: 'Labels',
    author: shop,
    compose: (doc) => doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(format.page.width, (height * total + 3) * _mm, marginAll: 0),
        build: (_) => pw.Column(children: [
          for (final line in lines)
            for (var i = 0; i < line.copies; i++)
              pw.Container(
                decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 0.5, style: pw.BorderStyle.dashed))),
                child: painter.paint(line),
              ),
        ]),
      ),
    ),
  );
}
