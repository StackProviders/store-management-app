import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Fonts and text for the app's PDFs (invoices, receipts, statements).
///
/// The pdf package has no OpenType shaping for Indic scripts: Bangla
/// conjuncts (ক্ষ, ন্ত) fall apart and vowel signs such as ি print after
/// their consonant instead of before it. So text that needs shaping is laid
/// out and drawn by Flutter's own text engine (the one the app's screens use)
/// at print resolution and placed in the page as an image. Everything else,
/// including numbers, ৳ and Bangla digits, stays crisp, searchable vector
/// text. Fonts are bundled (Noto Sans Bengali, Bangla + Latin), so documents look
/// the same offline.
///
/// Build documents with [render]: it lays the document out once to learn
/// which Bangla runs appear at which widths, draws those, then builds the
/// final file.
class PdfKit {
  PdfKit._(this._regular, this._bold, this._symbols);

  final pw.Font _regular;
  final pw.Font _bold;
  final pw.Font _symbols;

  /// Font family of the shaped text; the same font as the vector text.
  static const _family = 'NotoSansBengali';

  /// Headings on the memo templates; always shaped, so Latin and digits in
  /// them match the Bangla.
  static const _serifFamily = 'NotoSerifBengali';

  /// Raster scale: 6 px per point ≈ 432 dpi, sharp on printers and when a
  /// PDF is zoomed in on a phone.
  static const _scale = 6.0;

  static Future<(pw.Font, pw.Font, pw.Font)>? _fonts;

  static Future<PdfKit> load() async {
    try {
      final (regular, bold, symbols) = await (_fonts ??= _loadFonts());
      return PdfKit._(regular, bold, symbols);
    } catch (_) {
      _fonts = null;
      rethrow;
    }
  }

  static Future<(pw.Font, pw.Font, pw.Font)> _loadFonts() async {
    Future<pw.Font> font(String name) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$name.ttf'));
    return (await font('NotoSansBengali-Regular'), await font('NotoSansBengali-Bold'), await font('PlusJakartaSans-Regular'));
  }

  pw.ThemeData get theme => pw.ThemeData.withFont(base: _regular, bold: _bold, fontFallback: [_symbols]);

  // Laid-out text that still has to be drawn, and the drawings, by text + style + width.
  final _pending = <String, (_TextSpec, double)>{};
  final _rasters = <String, _Raster>{};
  final _images = Expando<Map<String, PdfImage>>();
  bool _finalPass = false;

  /// A run of text in a PDF: vector text, or shaped by Flutter when it has
  /// Bangla. Alignment applies within the space the parent gives it.
  ///
  /// [serif] sets it in the memo templates' heading font; [stroke] draws
  /// only the letters' outline, that wide (a watermark that spends no ink
  /// inside the letters).
  pw.Widget text(
    String text, {
    double size = 10,
    bool bold = false,
    PdfColor color = PdfColors.black,
    pw.TextAlign align = pw.TextAlign.left,
    int? maxLines,
    double letterSpacing = 0,
    bool serif = false,
    double? stroke,
  }) {
    final style = pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color, letterSpacing: letterSpacing);
    final vector = pw.Text(text, style: style, textAlign: align, maxLines: maxLines, overflow: maxLines == null ? null : pw.TextOverflow.clip);
    final widget = needsShaping(text) || serif || stroke != null
        ? _ShapedText(this, _TextSpec(text, size, bold, color, align, maxLines, letterSpacing, serif, stroke), vector)
        : vector;
    return switch (align) {
      pw.TextAlign.right => pw.Align(alignment: pw.Alignment.centerRight, child: widget),
      pw.TextAlign.center => pw.Align(alignment: pw.Alignment.center, child: widget),
      _ => widget,
    };
  }

  /// Builds a PDF with [compose], which adds the pages to the document it is
  /// given (it runs once or twice, so it must not have side effects).
  Future<Uint8List> render({required String title, String? author, required void Function(pw.Document doc) compose}) async {
    _finalPass = false;
    _pending.clear();
    final probe = pw.Document(title: title, author: author, theme: theme);
    compose(probe);
    final first = await probe.save();
    if (_pending.isEmpty) return first;
    await _drawPending();
    _finalPass = true;
    final doc = pw.Document(title: title, author: author, theme: theme);
    compose(doc);
    return doc.save();
  }

  ui.Paragraph _paragraph(_TextSpec spec, double width) {
    final family = spec.serif ? _serifFamily : _family;
    final weight = spec.bold ? ui.FontWeight.w700 : (spec.serif ? ui.FontWeight.w500 : ui.FontWeight.w400);
    // The serif is a variable font: its weight is an axis, not a file.
    final variations = spec.serif ? [ui.FontVariation.weight(spec.bold ? 700 : 500)] : null;
    final stroke = spec.stroke;
    final builder = ui.ParagraphBuilder(ui.ParagraphStyle(
      textAlign: switch (spec.align) {
        pw.TextAlign.right => ui.TextAlign.right,
        pw.TextAlign.center => ui.TextAlign.center,
        pw.TextAlign.justify => ui.TextAlign.justify,
        _ => ui.TextAlign.left,
      },
      textDirection: ui.TextDirection.ltr,
      maxLines: spec.maxLines,
      ellipsis: spec.maxLines == null ? null : '…',
      fontFamily: family,
      fontSize: spec.size,
      fontWeight: weight,
    ))
      ..pushStyle(ui.TextStyle(
        color: stroke == null ? ui.Color(spec.color.toInt()) : null,
        foreground: stroke == null
            ? null
            : (ui.Paint()
              ..style = ui.PaintingStyle.stroke
              ..strokeWidth = stroke
              ..color = ui.Color(spec.color.toInt())),
        fontFamily: family,
        fontSize: spec.size,
        fontWeight: weight,
        fontVariations: variations,
        letterSpacing: spec.letterSpacing,
      ))
      ..addText(spec.text);
    return builder.build()..layout(ui.ParagraphConstraints(width: width));
  }

  /// Size of [spec] laid out in [maxWidth]: as wide as its longest line.
  (double, double) _measure(_TextSpec spec, double maxWidth) {
    final paragraph = _paragraph(spec, maxWidth);
    final size = (math.min(maxWidth, paragraph.longestLine.ceilToDouble() + 1), paragraph.height.ceilToDouble());
    paragraph.dispose();
    return size;
  }

  Future<void> _drawPending() async {
    for (final MapEntry(:key, value: (spec, maxWidth)) in _pending.entries) {
      final (width, height) = _measure(spec, maxWidth);
      final pixelWidth = math.max(1, (width * _scale).ceil());
      final pixelHeight = math.max(1, (height * _scale).ceil());
      final paragraph = _paragraph(spec, width);
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
        ..scale(_scale)
        ..drawParagraph(paragraph, ui.Offset.zero);
      final picture = recorder.endRecording();
      final image = await picture.toImage(pixelWidth, pixelHeight);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      picture.dispose();
      image.dispose();
      paragraph.dispose();
      if (bytes != null) _rasters[key] = _Raster(width, height, pixelWidth, pixelHeight, bytes.buffer.asUint8List());
    }
    _pending.clear();
  }

  PdfImage _imageFor(PdfDocument document, String key, _Raster raster) {
    final images = _images[document] ??= {};
    return images[key] ??= PdfImage(document, image: raster.rgba, width: raster.pixelWidth, height: raster.pixelHeight);
  }
}

/// Print palette: the brand green and inks that stay legible in black and
/// white (thermal printers, photocopies).
abstract final class PdfInk {
  static const brand = PdfColor.fromInt(0xFF047857);
  static const brandTint = PdfColor.fromInt(0xFFECFDF5);
  static const text = PdfColor.fromInt(0xFF0F172A);
  static const muted = PdfColor.fromInt(0xFF64748B);
  static const line = PdfColor.fromInt(0xFFE2E8F0);
  static const stripe = PdfColor.fromInt(0xFFF8FAFC);
  static const success = PdfColor.fromInt(0xFF047857);
  static const warning = PdfColor.fromInt(0xFFB45309);
  static const danger = PdfColor.fromInt(0xFFB91C1C);
}

/// Text the pdf package would print wrong: Bengali (and other Indic) letters.
/// Digits, ৳ and the danda are standalone glyphs and stay vector text.
@visibleForTesting
bool needsShaping(String text) {
  for (final rune in text.runes) {
    if (rune < 0x0900 || rune > 0x0DFF) continue;
    if (rune >= 0x09E6 && rune <= 0x09EF) continue; // ০–৯
    if (rune == 0x09F2 || rune == 0x09F3 || rune == 0x0964 || rune == 0x0965) continue; // ৲ ৳ । ॥
    return true;
  }
  return false;
}

class _TextSpec {
  const _TextSpec(this.text, this.size, this.bold, this.color, this.align, this.maxLines, this.letterSpacing, this.serif, this.stroke);
  final String text;
  final double size;
  final bool bold;
  final PdfColor color;
  final pw.TextAlign align;
  final int? maxLines;
  final double letterSpacing;
  final bool serif;
  final double? stroke;

  String key(double maxWidth) =>
      '$size|$bold|${color.toInt()}|${align.index}|$maxLines|$letterSpacing|$serif|$stroke|${maxWidth.toStringAsFixed(2)}|$text';
}

class _Raster {
  const _Raster(this.width, this.height, this.pixelWidth, this.pixelHeight, this.rgba);
  final double width;
  final double height;
  final int pixelWidth;
  final int pixelHeight;
  final Uint8List rgba;
}

/// Shaped text: sized by Flutter's layout, painted from its drawing. Should
/// a drawing be missing in the final pass, the vector text stands in.
class _ShapedText extends pw.Widget {
  _ShapedText(this.kit, this.spec, this.fallback);

  final PdfKit kit;
  final _TextSpec spec;
  final pw.Widget fallback;
  String? _key;
  _Raster? _raster;
  bool _useFallback = false;

  @override
  void layout(pw.Context context, pw.BoxConstraints constraints, {bool parentUsesSize = false}) {
    final maxWidth = constraints.hasBoundedWidth ? constraints.maxWidth : 1000.0;
    final key = _key = spec.key(maxWidth);
    final raster = _raster = kit._rasters[key];
    _useFallback = raster == null && kit._finalPass;
    if (_useFallback) {
      fallback.layout(context, constraints, parentUsesSize: parentUsesSize);
      box = fallback.box;
      return;
    }
    final (width, height) = raster == null ? kit._measure(spec, maxWidth) : (raster.width, raster.height);
    if (raster == null) kit._pending[key] = (spec, maxWidth);
    box = PdfRect.fromPoints(PdfPoint.zero, constraints.constrain(PdfPoint(width, height)));
  }

  @override
  void paint(pw.Context context) {
    super.paint(context);
    if (_useFallback) {
      fallback.box = box;
      fallback.paint(context);
      return;
    }
    final raster = _raster;
    if (raster == null) return;
    // Always at its own size: a parent that forces a wider box (Expanded,
    // stretch) must not stretch the text. Placed at the top, aligned like
    // the text itself.
    final rect = box!;
    final x = switch (spec.align) {
      pw.TextAlign.right => rect.right - raster.width,
      pw.TextAlign.center => rect.left + (rect.width - raster.width) / 2,
      _ => rect.left,
    };
    context.canvas.drawImage(kit._imageFor(context.document, _key!, raster), x, rect.top - raster.height, raster.width, raster.height);
  }
}
