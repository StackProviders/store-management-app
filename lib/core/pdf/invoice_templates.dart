part of 'invoice_pdf.dart';

// -- Memo templates (NEXT_TASKS §৬) -------------------------------------------
//
// Ink-saving memos for sheet paper: lines and letters in one ink colour, no
// filled bands, only an 8% tint behind the table head and the total. The
// payment status is an outlined watermark. Sizes are set for A5 and grow
// for A4.

/// The logos printed beside a store's numbers and links, loaded once.
class _MemoAssets {
  const _MemoAssets(this.whatsapp, this.facebook, this.bkash, this.nagad);

  final String whatsapp;
  final String facebook;
  final pw.MemoryImage bkash;
  final pw.MemoryImage nagad;

  static Future<_MemoAssets>? _loading;

  static Future<_MemoAssets> load() async {
    try {
      return await (_loading ??= _load());
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  static Future<_MemoAssets> _load() async {
    Future<pw.MemoryImage> png(String name) async =>
        pw.MemoryImage((await rootBundle.load('assets/payment/$name.png')).buffer.asUint8List());
    return _MemoAssets(
      await rootBundle.loadString('assets/brand/whatsapp.svg'),
      await rootBundle.loadString('assets/brand/facebook.svg'),
      await png('bkash'),
      await png('nagad'),
    );
  }
}

/// Each template's own ink, when the store has not picked one.
const _templateInk = {
  InvoiceTemplate.memoPad: PdfColor.fromInt(0xFF1D4F91),
  InvoiceTemplate.warranty: PdfColor.fromInt(0xFF0F6E56),
  InvoiceTemplate.showroom: PdfColor.fromInt(0xFF7A1F2B),
};

PdfColor _accent(InvoiceSettings settings) {
  final hex = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(settings.accentColor)?.group(1);
  if (hex != null) return PdfColor.fromInt(0xFF000000 | int.parse(hex, radix: 16));
  return _templateInk[settings.template] ?? PdfInk.brand;
}

/// [color] faded towards white: [amount] 0.08 is the table head's tint.
PdfColor _fade(PdfColor color, double amount) =>
    PdfColor(1 - amount * (1 - color.red), 1 - amount * (1 - color.green), 1 - amount * (1 - color.blue));

String _hex(PdfColor color) => '#${(color.toInt() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// A brand mark (one path, no colour of its own) in the brand's colour.
String _brandSvg(String svg, String color) => svg.replaceFirst('<path ', '<path fill="$color" ');

/// Outline icons in the template's ink: a handset and a globe.
String _lineSvg(String body, PdfColor ink) =>
    '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><g fill="none" stroke="${_hex(ink)}" stroke-width="2" '
    'stroke-linecap="round" stroke-linejoin="round">$body</g></svg>';
const _phoneIcon = '<path d="M5 4h4l2 5l-2.5 1.5a11 11 0 0 0 5 5l1.5 -2.5l5 2v4a2 2 0 0 1 -2 2a16 16 0 0 1 -15 -15a2 2 0 0 1 2 -2"/>';
const _globeIcon = '<circle cx="12" cy="12" r="9"/><path d="M3.6 9h16.8M3.6 15h16.8M11.5 3a17 17 0 0 0 0 18M12.5 3a17 17 0 0 1 0 18"/>';

/// The memo pad's corner flourish, one per corner.
String _cornerSvg(PdfColor ink, {required bool right, required bool bottom}) {
  final path = switch ((right, bottom)) {
    (false, false) => 'M2 24V10a8 8 0 0 1 8-8h14',
    (true, false) => 'M24 24V10a8 8 0 0 0-8-8H2',
    (false, true) => 'M2 2V16a8 8 0 0 0 8 8h14',
    (true, true) => 'M24 2V16a8 8 0 0 1-8 8H2',
  };
  final cx = right ? 16 : 10;
  final cy = bottom ? 16 : 10;
  return '<svg viewBox="0 0 26 26" xmlns="http://www.w3.org/2000/svg"><g fill="none" stroke="${_hex(ink)}" stroke-width="1.3">'
      '<path d="$path"/><circle cx="$cx" cy="$cy" r="2.4"/></g></svg>';
}

/// "https://www.facebook.com/rahim.shop/" → "rahim.shop".
String _facebookPage(String value) => value
    .trim()
    .replaceFirst(RegExp(r'^https?://', caseSensitive: false), '')
    .replaceFirst(RegExp(r'^(www\.|m\.|web\.)?(facebook|fb)\.com/', caseSensitive: false), '')
    .replaceFirst(RegExp(r'^@'), '')
    .replaceFirst(RegExp(r'/+$'), '');

/// "https://rahim.com.bd/" → "rahim.com.bd".
String _bareUrl(String value) =>
    value.trim().replaceFirst(RegExp(r'^https?://', caseSensitive: false), '').replaceFirst(RegExp(r'/+$'), '');

/// Sizes of one template on one paper.
class _Tm {
  _Tm(InvoiceFormat format, this.ink) : k = format == InvoiceFormat.a4 ? 1.3 : 1.0;

  /// 1 on A5; A4 is about 1.4 times as wide, and its type a little less so.
  final double k;
  final PdfColor ink;

  PdfColor get tint => _fade(ink, 0.08);
  double get body => 8.5 * k;
  double get small => 7.5 * k;
  double get micro => 6.5 * k;
  double get gap => 7 * k;
  double get icon => 8.5 * k;
  double get qr => 48 * k;
  double get logo => 44 * k;
  pw.EdgeInsets get cell => pw.EdgeInsets.symmetric(horizontal: 4 * k, vertical: 3 * k);
}

pw.MultiPage _memo(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, InvoiceFormat format, _MemoAssets icons) {
  final l10n = currentL10n;
  final t = _Tm(format, _accent(v.settings));
  final template = v.settings.template;
  final framed = template == InvoiceTemplate.memoPad;
  pw.Widget corner({required bool right, required bool bottom}) => pw.Positioned(
        left: right ? null : 12 * t.k,
        right: right ? 12 * t.k : null,
        top: bottom ? null : 12 * t.k,
        bottom: bottom ? 12 * t.k : null,
        child: pw.SvgImage(svg: _cornerSvg(t.ink, right: right, bottom: bottom), width: 22 * t.k, height: 22 * t.k),
      );
  return pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: format.page,
      margin: pw.EdgeInsets.all((framed ? 26 : 22) * t.k),
      buildBackground: (context) => pw.FullPage(
        ignoreMargins: true,
        child: pw.Stack(alignment: pw.Alignment.center, children: [
          if (framed) ...[
            pw.Positioned(
              left: 9 * t.k,
              top: 9 * t.k,
              right: 9 * t.k,
              bottom: 9 * t.k,
              child: pw.Container(decoration: pw.BoxDecoration(border: pw.Border.all(color: t.ink, width: 1.2))),
            ),
            pw.Positioned(
              left: 13 * t.k,
              top: 13 * t.k,
              right: 13 * t.k,
              bottom: 13 * t.k,
              child: pw.Container(decoration: pw.BoxDecoration(border: pw.Border.all(color: t.ink, width: 0.5))),
            ),
            corner(right: false, bottom: false),
            corner(right: true, bottom: false),
            corner(right: false, bottom: true),
            corner(right: true, bottom: true),
          ],
          if (v.showStatus && v.settings.showPaymentStatusStamp) _watermark(kit, v, t),
        ]),
      ),
    ),
    header: (context) => context.pageNumber == 1
        ? pw.SizedBox()
        : pw.Padding(
            padding: pw.EdgeInsets.only(bottom: t.gap),
            child: pw.Row(children: [
              pw.Expanded(child: kit.text(v.storeName, size: t.small, bold: true, color: t.ink)),
              kit.text('${v.title} · ${v.reference}', size: t.small, color: PdfInk.muted),
            ]),
          ),
    // Only a memo that ran over a page says which page this is.
    footer: (context) => context.pagesCount == 1
        ? pw.SizedBox()
        : kit.text(l10n.pdfPageOf(formatNumber(context.pageNumber), formatNumber(context.pagesCount)),
            size: t.micro, color: PdfInk.muted, align: pw.TextAlign.right),
    build: (context) => switch (template) {
      InvoiceTemplate.warranty => _warrantyMemo(kit, v, logo, t, icons),
      InvoiceTemplate.showroom => _showroomMemo(kit, v, logo, t, icons),
      _ => _memoPad(kit, v, logo, t, icons),
    },
  );
}

/// The payment status behind the page, in outline only.
pw.Widget _watermark(PdfKit kit, _InvoiceView v, _Tm t) {
  final (label, color) = v.status;
  final faded = _fade(color, 0.3);
  return pw.Transform.rotate(
    angle: 0.28,
    child: pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: 16 * t.k, vertical: 2 * t.k),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: faded, width: 1.6), borderRadius: pw.BorderRadius.circular(12 * t.k)),
      child: kit.text(v.caps(label), size: 46 * t.k, serif: true, stroke: 1.1, color: faded),
    ),
  );
}

/// The store's numbers (once each, with the services they take) and links.
List<pw.Widget> _contactItems(PdfKit kit, _InvoiceView v, _Tm t, _MemoAssets a) {
  final s = v.settings;
  final icons = s.showContactIcons;
  final phones = s.phones.isNotEmpty ? s.phones : [if (s.storePhone.trim().isNotEmpty) InvoicePhone(s.storePhone.trim())];
  final gap = pw.SizedBox(width: 2.5 * t.k);
  pw.Widget svg(String svg) => pw.SvgImage(svg: svg, width: t.icon, height: t.icon);
  pw.Widget png(pw.ImageProvider image) => pw.Image(image, width: t.icon, height: t.icon);
  pw.Widget item(List<pw.Widget> children) =>
      pw.Row(mainAxisSize: pw.MainAxisSize.min, crossAxisAlignment: pw.CrossAxisAlignment.center, children: children);
  final page = _facebookPage(s.facebook);
  return [
    for (final phone in phones)
      item([
        if (icons) ...[svg(_lineSvg(_phoneIcon, t.ink)), gap],
        kit.text(phone.number, size: t.small),
        if (icons && phone.whatsapp) ...[gap, svg(_brandSvg(a.whatsapp, '#25D366'))],
        if (icons && phone.bkash) ...[gap, png(a.bkash)],
        if (icons && phone.nagad) ...[gap, png(a.nagad)],
      ]),
    if (page.isNotEmpty)
      item([
        if (icons) ...[svg(_brandSvg(a.facebook, '#0866FF')), gap],
        kit.text(icons ? '/$page' : 'facebook.com/$page', size: t.small),
      ]),
    if (s.website.trim().isNotEmpty)
      item([
        if (icons) ...[svg(_lineSvg(_globeIcon, t.ink)), gap],
        kit.text(_bareUrl(s.website), size: t.small),
      ]),
  ];
}

/// The QR to the public memo check, when the store has it on.
pw.Widget? _checkQr(PdfKit kit, _InvoiceView v, _Tm t) {
  final url = v.checkUrl;
  if (!v.settings.showVerifyQr || url == null || url.isEmpty) return null;
  return pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
    pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: url, width: t.qr, height: t.qr),
    pw.SizedBox(width: 5 * t.k),
    pw.SizedBox(width: 62 * t.k, child: kit.text(currentL10n.pdfScanToCheck, size: t.micro, color: PdfInk.muted)),
  ]);
}

String _dateOnly(DateTime? date) => formatDate(date);

/// "1 year · until 14/12/2027", for a line with a warranty.
String? _warrantyText(_InvoiceView v, _Line line) {
  final label = line.warranty;
  if (label == null || label.trim().isEmpty) return null;
  final days = line.warrantyDays;
  final date = v.date;
  if (days == null || days <= 0 || date == null) return label;
  return '$label · ${currentL10n.pdfValidUntil(_dateOnly(date.add(Duration(days: days))))}';
}

/// Serial, warranty and custom fields of a line on one muted line.
String _lineNote(_InvoiceView v, _Line line, {bool warranty = true}) => [
      if (line.serials.isNotEmpty) '${currentL10n.pdfSerialNo} ${line.serials.join(', ')}',
      if (warranty) ?_warrantyText(v, line),
      ...line.extras,
    ].join(' · ');

pw.Widget _cellText(PdfKit kit, String text, double size, {bool bold = false, PdfColor color = PdfInk.text, pw.TextAlign align = pw.TextAlign.left}) =>
    kit.text(text, size: size, bold: bold, color: color, align: align);

/// Subtotal down to what is still owed, in a thin box; the total on a tint.
pw.Widget _memoTotals(PdfKit kit, _InvoiceView v, _Tm t) {
  final l10n = currentL10n;
  pw.Widget row(String label, String value, {bool total = false}) => pw.Container(
        color: total ? t.tint : null,
        padding: pw.EdgeInsets.symmetric(horizontal: 6 * t.k, vertical: (total ? 3.5 : 2.5) * t.k),
        child: pw.Row(children: [
          pw.Expanded(child: kit.text(label, size: total ? t.body : t.small, bold: total, color: total ? t.ink : PdfInk.text)),
          kit.text(value, size: total ? t.body + 1 : t.small, bold: total, color: total ? t.ink : PdfInk.text),
        ]),
      );
  return pw.Container(
    decoration: pw.BoxDecoration(border: pw.Border.all(color: t.ink, width: 0.8), borderRadius: pw.BorderRadius.circular(4 * t.k)),
    padding: pw.EdgeInsets.symmetric(vertical: 2 * t.k),
    child: pw.Column(children: [
      row(l10n.subtotal, formatMoney(v.subtotal)),
      if (v.discount > 0) row(l10n.discount, '- ${formatMoney(v.discount)}'),
      if (v.tax > 0) row(l10n.tax, formatMoney(v.tax)),
      row(l10n.pdfGrandTotal, formatMoney(v.total), total: true),
      row(v.paidLabel, formatMoney(v.paid)),
      if (v.due > 0) row(l10n.due, formatMoney(v.due)),
    ]),
  );
}

pw.Widget _memoSignatures(PdfKit kit, _InvoiceView v, _Tm t, {pw.Widget? middle}) {
  final l10n = currentL10n;
  pw.Widget line(String label) => pw.Container(
        width: 105 * t.k,
        padding: pw.EdgeInsets.only(top: 3 * t.k),
        decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: t.ink, width: 0.8))),
        child: kit.text(label, size: t.small, align: pw.TextAlign.center),
      );
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    crossAxisAlignment: pw.CrossAxisAlignment.end,
    children: [
      line(v.isPurchase ? l10n.pdfSupplierSignature : l10n.pdfCustomerSignature),
      ?middle,
      line(l10n.pdfAuthorizedSignature),
    ],
  );
}

/// A logo in a frame of the template's ink; nothing when there is none.
pw.Widget? _framedLogo(pw.ImageProvider? logo, _Tm t, {required bool round}) {
  if (logo == null) return null;
  return pw.Container(
    width: t.logo,
    height: t.logo,
    padding: pw.EdgeInsets.all(3 * t.k),
    decoration: pw.BoxDecoration(
      shape: round ? pw.BoxShape.circle : pw.BoxShape.rectangle,
      borderRadius: round ? null : pw.BorderRadius.circular(7 * t.k),
      border: pw.Border.all(color: t.ink, width: 1.2),
    ),
    child: round ? pw.ClipOval(child: pw.Image(logo, fit: pw.BoxFit.contain)) : pw.Image(logo, fit: pw.BoxFit.contain),
  );
}

pw.Widget? _barcode(_InvoiceView v, _Tm t) => v.hasBarcode
    ? pw.BarcodeWidget(barcode: pw.Barcode.code128(), data: v.reference, width: 90 * t.k, height: 16 * t.k, drawText: false)
    : null;

/// Words, the sale's own note and the total count, under the table.
List<pw.Widget> _memoFacts(PdfKit kit, _InvoiceView v, _Tm t) {
  final l10n = currentL10n;
  return [
    if (v.settings.showAmountInWords) kit.text('${l10n.pdfInWords}: ${v.amountInWordsLine}', size: t.small),
    if (v.settings.showTotalQuantity) kit.text('${l10n.pdfTotalQty}: ${formatQuantity(v.totalQuantity)}', size: t.small, color: PdfInk.muted),
    if (v.notes != null) kit.text('${l10n.notes}: ${v.notes}', size: t.small, color: PdfInk.muted),
  ];
}

// -- ই-১ Memo pad ---------------------------------------------------------------

List<pw.Widget> _memoPad(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, _Tm t, _MemoAssets icons) {
  final l10n = currentL10n;
  final s = v.settings;
  final side = 96 * t.k;
  final contacts = _contactItems(kit, v, t, icons);
  final band = [s.tagline.trim(), s.storeAddress.trim()].where((part) => part.isNotEmpty).join(' · ');
  final qr = _checkQr(kit, v, t);
  final barcode = _barcode(v, t);
  pw.Widget dotted(String label, String value) => pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        kit.text('$label:', size: t.body),
        pw.SizedBox(width: 4 * t.k),
        pw.Expanded(
          child: pw.Container(
            padding: pw.EdgeInsets.only(left: 2 * t.k, bottom: 1),
            decoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: PdfInk.muted, width: 0.6, style: pw.BorderStyle.dotted))),
            child: kit.text(value, size: t.body),
          ),
        ),
      ]);
  (String, String) takaPaisa(Money amount) {
    final paisa = (roundMoney(amount) * 100).round().abs();
    return (formatNumber(paisa ~/ 100), '${formatNumber(paisa % 100 ~/ 10)}${formatNumber(paisa % 10)}');
  }

  pw.Widget head(String text, {pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(padding: t.cell, child: _cellText(kit, text, t.small, bold: true, color: t.ink, align: align));
  pw.Widget cell(pw.Widget child) => pw.Padding(padding: t.cell, child: child);
  final phone = s.showCustomerPhone ? v.phone : null;
  final address = s.showCustomerAddress ? v.address : null;

  return [
    if (s.topLine.trim().isNotEmpty) kit.text(s.topLine.trim(), size: t.small, color: t.ink, align: pw.TextAlign.center),
    pw.SizedBox(height: 3 * t.k),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
      pw.SizedBox(width: side, child: pw.Align(alignment: pw.Alignment.centerLeft, child: _framedLogo(logo, t, round: true))),
      pw.Expanded(
        child: pw.Column(children: [
          kit.text(v.storeName, size: 21 * t.k, serif: true, color: t.ink, align: pw.TextAlign.center),
          if (s.proprietor.trim().isNotEmpty)
            kit.text('— ${l10n.pdfProprietor(s.proprietor.trim())} —', size: t.small, color: t.ink, align: pw.TextAlign.center),
        ]),
      ),
      pw.SizedBox(
        width: side,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [for (final item in contacts) pw.Padding(padding: pw.EdgeInsets.only(bottom: 2 * t.k), child: item)],
        ),
      ),
    ]),
    if (band.isNotEmpty)
      pw.Container(
        margin: pw.EdgeInsets.only(top: 5 * t.k),
        padding: pw.EdgeInsets.symmetric(vertical: 2 * t.k),
        decoration: pw.BoxDecoration(border: pw.Border.symmetric(horizontal: pw.BorderSide(color: t.ink, width: 0.7))),
        child: kit.text(band, size: t.small, align: pw.TextAlign.center),
      ),
    pw.SizedBox(height: t.gap),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Row(mainAxisSize: pw.MainAxisSize.min, crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            kit.text('${l10n.pdfMemoNo} ', size: t.body),
            kit.text(v.reference, size: 12 * t.k, serif: true, color: PdfInk.danger),
          ]),
          if (barcode != null) pw.Padding(padding: pw.EdgeInsets.only(top: 2 * t.k), child: barcode),
        ]),
      ),
      pw.Container(
        padding: pw.EdgeInsets.symmetric(horizontal: 12 * t.k, vertical: 1.5 * t.k),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: t.ink, width: 1), borderRadius: pw.BorderRadius.circular(10 * t.k)),
        child: kit.text(v.title, size: 10.5 * t.k, serif: true, color: t.ink),
      ),
      pw.Expanded(child: kit.text('${l10n.date}: ${_dateOnly(v.date)}', size: t.body, align: pw.TextAlign.right)),
    ]),
    pw.SizedBox(height: t.gap - 2),
    pw.Row(children: [
      pw.Expanded(flex: 3, child: dotted(l10n.name, v.partyName)),
      if (phone != null) ...[pw.SizedBox(width: 8 * t.k), pw.Expanded(flex: 2, child: dotted(l10n.phone, phone))],
    ]),
    if (address != null) ...[pw.SizedBox(height: 3 * t.k), dotted(l10n.address, address)],
    for (final line in v.partyLines) ...[pw.SizedBox(height: 2 * t.k), kit.text(line, size: t.small)],
    pw.SizedBox(height: t.gap),
    pw.Table(
      border: pw.TableBorder.all(color: t.ink, width: 0.6),
      columnWidths: {
        0: pw.FixedColumnWidth(20 * t.k),
        1: const pw.FlexColumnWidth(),
        2: pw.FixedColumnWidth(42 * t.k),
        3: pw.FixedColumnWidth(46 * t.k),
        4: pw.FixedColumnWidth(50 * t.k),
        5: pw.FixedColumnWidth(18 * t.k),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: t.tint),
          children: [
            head(l10n.pdfSl, align: pw.TextAlign.center),
            head(l10n.pdfDescription),
            head(l10n.pdfQty, align: pw.TextAlign.center),
            head(l10n.pdfRate, align: pw.TextAlign.right),
            head(l10n.pdfLineAmount, align: pw.TextAlign.right),
            head(l10n.pdfPaisa, align: pw.TextAlign.right),
          ],
        ),
        for (var i = 0; i < v.lines.length; i++)
          () {
            final line = v.lines[i];
            final (taka, paisa) = takaPaisa(line.amount);
            final note = _lineNote(v, line);
            return pw.TableRow(children: [
              cell(_cellText(kit, formatNumber(i + 1), t.small, align: pw.TextAlign.center)),
              cell(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                kit.text(line.name, size: t.body),
                if (note.isNotEmpty) kit.text(note, size: t.micro, color: PdfInk.muted),
              ])),
              cell(_cellText(kit, line.quantity, t.small, align: pw.TextAlign.center)),
              cell(_cellText(kit, formatMoneyPlain(line.rate), t.small, align: pw.TextAlign.right)),
              cell(_cellText(kit, taka, t.body, align: pw.TextAlign.right)),
              cell(_cellText(kit, paisa, t.small, align: pw.TextAlign.right)),
            ]);
          }(),
      ],
    ),
    pw.SizedBox(height: t.gap),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          for (final fact in _memoFacts(kit, v, t)) pw.Padding(padding: pw.EdgeInsets.only(bottom: 3 * t.k), child: fact),
          if (qr != null) pw.Padding(padding: pw.EdgeInsets.only(top: 3 * t.k), child: qr),
        ]),
      ),
      pw.SizedBox(width: 12 * t.k),
      pw.SizedBox(width: 150 * t.k, child: _memoTotals(kit, v, t)),
    ]),
    if (s.showSignatures) ...[pw.SizedBox(height: 30 * t.k), _memoSignatures(kit, v, t)],
    if (v.footerNotes.isNotEmpty) ...[
      pw.SizedBox(height: t.gap),
      kit.text(v.footerNotes.join('  ·  '), size: t.small, color: t.ink, align: pw.TextAlign.center),
    ],
  ];
}

// -- ই-২ Warranty invoice ---------------------------------------------------------

List<pw.Widget> _warrantyMemo(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, _Tm t, _MemoAssets icons) {
  final l10n = currentL10n;
  final s = v.settings;
  final framedLogo = _framedLogo(logo, t, round: false);
  final qr = _checkQr(kit, v, t);
  final barcode = _barcode(v, t);
  final covered = [for (final line in v.lines) if (_warrantyText(v, line) != null) line];
  final terms = s.termsNote.trim();
  final footer = s.footerNote.trim();
  pw.Widget meta(String label, String value, {bool bold = false}) => pw.Padding(
        padding: pw.EdgeInsets.only(top: 1.5 * t.k),
        child: pw.Row(children: [
          kit.text(label, size: t.small, color: PdfInk.muted),
          pw.Expanded(child: kit.text(value, size: t.small, bold: bold, align: pw.TextAlign.right)),
        ]),
      );
  pw.Widget box(String label, List<pw.Widget> children) => pw.Container(
        decoration: pw.BoxDecoration(border: pw.Border.all(color: t.ink, width: 0.8), borderRadius: pw.BorderRadius.circular(5 * t.k)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Container(
            color: t.tint,
            padding: pw.EdgeInsets.symmetric(horizontal: 6 * t.k, vertical: 1.5 * t.k),
            child: kit.text(label, size: t.small, bold: true, color: t.ink),
          ),
          pw.Padding(
            padding: pw.EdgeInsets.symmetric(horizontal: 6 * t.k, vertical: 3 * t.k),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: children),
          ),
        ]),
      );
  pw.Widget head(String text, {pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(padding: t.cell, child: _cellText(kit, text, t.small, bold: true, color: t.ink, align: align));
  pw.Widget cell(pw.Widget child) => pw.Padding(padding: t.cell, child: child);
  final phone = s.showCustomerPhone ? v.phone : null;
  final address = s.showCustomerAddress ? v.address : null;

  return [
    pw.Container(height: 3 * t.k, color: t.ink),
    if (s.topLine.trim().isNotEmpty) ...[
      pw.SizedBox(height: 3 * t.k),
      kit.text(s.topLine.trim(), size: t.small, color: t.ink, align: pw.TextAlign.center),
    ],
    pw.SizedBox(height: t.gap),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      if (framedLogo != null) ...[framedLogo, pw.SizedBox(width: 8 * t.k)],
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          kit.text(v.storeName, size: 18 * t.k, serif: true, color: t.ink),
          if (s.proprietor.trim().isNotEmpty) kit.text(l10n.pdfProprietor(s.proprietor.trim()), size: t.small, color: t.ink),
          if (s.tagline.trim().isNotEmpty) kit.text(s.tagline.trim(), size: t.small),
          if (s.storeAddress.trim().isNotEmpty) kit.text(s.storeAddress.trim(), size: t.small, color: PdfInk.muted),
        ]),
      ),
      pw.SizedBox(width: 10 * t.k),
      pw.SizedBox(
        width: 128 * t.k,
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Container(
            padding: pw.EdgeInsets.only(bottom: 1.5 * t.k),
            decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: t.ink, width: 1.2))),
            child: kit.text(v.title, size: 12 * t.k, serif: true, color: t.ink, align: pw.TextAlign.center),
          ),
          meta(l10n.pdfInvoiceNo, v.reference, bold: true),
          meta(l10n.date, formatDateTime(v.date)),
          if (v.dueDate != null) meta(l10n.pdfDueDate, _dateOnly(v.dueDate)),
          if (barcode != null) pw.Padding(padding: pw.EdgeInsets.only(top: 3 * t.k), child: pw.Center(child: barcode)),
        ]),
      ),
    ]),
    pw.Container(
      margin: pw.EdgeInsets.only(top: t.gap),
      padding: pw.EdgeInsets.symmetric(vertical: 3 * t.k),
      decoration: pw.BoxDecoration(border: pw.Border.symmetric(horizontal: pw.BorderSide(color: t.ink, width: 0.7))),
      child: pw.Wrap(spacing: 12 * t.k, runSpacing: 3 * t.k, children: _contactItems(kit, v, t, icons)),
    ),
    pw.SizedBox(height: t.gap),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(
        child: box(v.partyLabel, [
          kit.text(v.partyName, size: t.body, bold: true),
          if (phone != null || address != null)
            kit.text([?phone, ?address].join(' · '), size: t.small),
          for (final line in v.partyLines) kit.text(line, size: t.small),
        ]),
      ),
      pw.SizedBox(width: 8 * t.k),
      pw.Expanded(
        child: box(l10n.pdfPaymentMethod, [
          if (v.paymentMethod != null) kit.text(v.paymentMethod!, size: t.body, bold: true),
          kit.text('${v.paidLabel}: ${formatMoney(v.paid)}', size: t.small),
          if (v.due > 0) kit.text('${l10n.due}: ${formatMoney(v.due)}', size: t.small, bold: true),
        ]),
      ),
    ]),
    pw.SizedBox(height: t.gap),
    pw.Table(
      border: pw.TableBorder(
        left: pw.BorderSide(color: t.ink, width: 0.8),
        right: pw.BorderSide(color: t.ink, width: 0.8),
        top: pw.BorderSide(color: t.ink, width: 0.8),
        bottom: pw.BorderSide(color: t.ink, width: 0.8),
        horizontalInside: const pw.BorderSide(color: PdfInk.line, width: 0.6),
      ),
      columnWidths: {
        0: pw.FixedColumnWidth(16 * t.k),
        1: const pw.FlexColumnWidth(),
        2: pw.FixedColumnWidth(70 * t.k),
        3: pw.FixedColumnWidth(38 * t.k),
        4: pw.FixedColumnWidth(58 * t.k),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: t.tint),
          children: [
            head('#'),
            head(l10n.pdfItemAndSerial),
            head(l10n.warranty),
            head(l10n.pdfQty, align: pw.TextAlign.right),
            head(l10n.pdfLineAmount, align: pw.TextAlign.right),
          ],
        ),
        for (var i = 0; i < v.lines.length; i++)
          () {
            final line = v.lines[i];
            final until = line.warrantyDays != null && line.warrantyDays! > 0 && v.date != null
                ? l10n.pdfValidUntil(_dateOnly(v.date!.add(Duration(days: line.warrantyDays!))))
                : null;
            return pw.TableRow(children: [
              cell(_cellText(kit, formatNumber(i + 1), t.small)),
              cell(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                kit.text(line.name, size: t.body, bold: true),
                for (final serial in line.serials) kit.text('${l10n.pdfSerialNo} $serial', size: t.micro, color: PdfInk.muted),
                for (final extra in line.extras) kit.text(extra, size: t.micro, color: PdfInk.muted),
              ])),
              cell(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                kit.text(line.warranty ?? '—', size: t.small),
                if (until != null) kit.text(until, size: t.micro, color: PdfInk.muted),
              ])),
              cell(_cellText(kit, line.quantity, t.small, align: pw.TextAlign.right)),
              cell(_cellText(kit, formatMoney(line.amount), t.small, align: pw.TextAlign.right)),
            ]);
          }(),
      ],
    ),
    pw.SizedBox(height: t.gap),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          ?qr,
          for (final fact in _memoFacts(kit, v, t)) pw.Padding(padding: pw.EdgeInsets.only(top: 3 * t.k), child: fact),
        ]),
      ),
      pw.SizedBox(width: 12 * t.k),
      pw.SizedBox(width: 150 * t.k, child: _memoTotals(kit, v, t)),
    ]),
    if (s.showSignatures) ...[pw.SizedBox(height: 26 * t.k), _memoSignatures(kit, v, t)],
    if (covered.isNotEmpty)
      pw.Container(
        margin: pw.EdgeInsets.only(top: 14 * t.k),
        padding: pw.EdgeInsets.all(6 * t.k),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: t.ink, width: 1, style: pw.BorderStyle.dashed),
          borderRadius: pw.BorderRadius.circular(6 * t.k),
        ),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            kit.text(l10n.pdfWarrantyCard, size: 10.5 * t.k, serif: true, color: t.ink),
            pw.SizedBox(width: 8 * t.k),
            pw.Expanded(child: kit.text('${l10n.pdfInvoiceNo} ${v.reference} · ${_dateOnly(v.date)}', size: t.small)),
            kit.text(l10n.pdfCutAndKeep, size: t.micro, color: PdfInk.muted),
          ]),
          pw.SizedBox(height: 2 * t.k),
          for (final line in covered)
            kit.text(
              [line.name, if (line.serials.isNotEmpty) line.serials.join(', '), _warrantyText(v, line)!].join(' · '),
              size: t.small,
            ),
          if (terms.isNotEmpty) ...[pw.SizedBox(height: 2 * t.k), kit.text(terms, size: t.micro, color: PdfInk.muted)],
        ]),
      ),
    // Terms went on the warranty card when there is one.
    for (final note in [if (covered.isEmpty && terms.isNotEmpty) terms, if (footer.isNotEmpty) footer]) ...[
      pw.SizedBox(height: t.gap),
      kit.text(note, size: t.small, color: t.ink, align: pw.TextAlign.center),
    ],
  ];
}

// -- ই-৩ Showroom -----------------------------------------------------------------

List<pw.Widget> _showroomMemo(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, _Tm t, _MemoAssets icons) {
  final l10n = currentL10n;
  final s = v.settings;
  final framedLogo = _framedLogo(logo, t, round: true);
  final qr = _checkQr(kit, v, t);
  final barcode = _barcode(v, t);
  pw.Widget rules() => pw.Column(children: [
        pw.Container(height: 0.9, color: t.ink),
        pw.SizedBox(height: 1.6),
        pw.Container(height: 0.9, color: t.ink),
      ]);
  pw.Widget head(String text, {pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(padding: t.cell, child: _cellText(kit, text, t.small, bold: true, color: t.ink, align: align));
  pw.Widget cell(pw.Widget child) => pw.Padding(padding: t.cell, child: child);
  final phone = s.showCustomerPhone ? v.phone : null;
  final address = s.showCustomerAddress ? v.address : null;

  return [
    if (s.topLine.trim().isNotEmpty) ...[
      kit.text(s.topLine.trim(), size: t.small, color: t.ink, align: pw.TextAlign.center),
      pw.SizedBox(height: 3 * t.k),
    ],
    rules(),
    pw.SizedBox(height: 5 * t.k),
    pw.Row(mainAxisAlignment: pw.MainAxisAlignment.center, children: [
      if (framedLogo != null) ...[framedLogo, pw.SizedBox(width: 10 * t.k)],
      pw.Flexible(
        child: pw.Column(children: [
          kit.text(v.storeName, size: 22 * t.k, serif: true, color: t.ink, align: pw.TextAlign.center),
          if (s.proprietor.trim().isNotEmpty)
            kit.text(l10n.pdfProprietor(s.proprietor.trim()), size: t.small, color: t.ink, align: pw.TextAlign.center),
        ]),
      ),
    ]),
    if (s.tagline.trim().isNotEmpty) kit.text(s.tagline.trim(), size: t.small, color: t.ink, align: pw.TextAlign.center),
    if (s.storeAddress.trim().isNotEmpty) kit.text(s.storeAddress.trim(), size: t.small, color: PdfInk.muted, align: pw.TextAlign.center),
    pw.SizedBox(height: 3 * t.k),
    pw.Center(
      child: pw.Wrap(
        alignment: pw.WrapAlignment.center,
        spacing: 12 * t.k,
        runSpacing: 3 * t.k,
        children: _contactItems(kit, v, t, icons),
      ),
    ),
    pw.SizedBox(height: 5 * t.k),
    rules(),
    pw.SizedBox(height: t.gap),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          kit.text(v.partyLabel, size: t.small, color: PdfInk.muted),
          kit.text(v.partyName, size: t.body + 1, bold: true),
          if (phone != null || address != null) kit.text([?phone, ?address].join(' · '), size: t.small),
          for (final line in v.partyLines) kit.text(line, size: t.small),
        ]),
      ),
      pw.SizedBox(width: 12 * t.k),
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        kit.text(v.title, size: 13 * t.k, serif: true, color: t.ink),
        kit.text('${l10n.pdfInvoiceNo} ${v.reference}', size: t.small, bold: true),
        kit.text(formatDateTime(v.date), size: t.small),
        if (v.dueDate != null) kit.text('${l10n.pdfDueDate}: ${_dateOnly(v.dueDate)}', size: t.small),
        if (barcode != null) pw.Padding(padding: pw.EdgeInsets.only(top: 3 * t.k), child: barcode),
      ]),
    ]),
    pw.SizedBox(height: t.gap),
    pw.Table(
      border: pw.TableBorder(
        top: pw.BorderSide(color: t.ink, width: 1.2),
        bottom: pw.BorderSide(color: t.ink, width: 1.2),
        horizontalInside: const pw.BorderSide(color: PdfInk.line, width: 0.6),
      ),
      columnWidths: {
        0: pw.FixedColumnWidth(16 * t.k),
        1: const pw.FlexColumnWidth(),
        2: pw.FixedColumnWidth(38 * t.k),
        3: pw.FixedColumnWidth(52 * t.k),
        4: pw.FixedColumnWidth(62 * t.k),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: t.tint),
          children: [
            head('#'),
            head(l10n.pdfDescription),
            head(l10n.pdfQty, align: pw.TextAlign.right),
            head(l10n.pdfRate, align: pw.TextAlign.right),
            head(l10n.pdfLineAmount, align: pw.TextAlign.right),
          ],
        ),
        for (var i = 0; i < v.lines.length; i++)
          () {
            final line = v.lines[i];
            final note = _lineNote(v, line);
            return pw.TableRow(children: [
              cell(_cellText(kit, formatNumber(i + 1), t.small)),
              cell(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                kit.text(line.name, size: t.body),
                if (note.isNotEmpty) kit.text(note, size: t.micro, color: PdfInk.muted),
              ])),
              cell(_cellText(kit, line.quantity, t.small, align: pw.TextAlign.right)),
              cell(_cellText(kit, formatMoney(line.rate), t.small, align: pw.TextAlign.right)),
              cell(_cellText(kit, formatMoney(line.amount), t.small, align: pw.TextAlign.right)),
            ]);
          }(),
      ],
    ),
    pw.SizedBox(height: t.gap),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          for (final fact in _memoFacts(kit, v, t)) pw.Padding(padding: pw.EdgeInsets.only(bottom: 3 * t.k), child: fact),
        ]),
      ),
      pw.SizedBox(width: 12 * t.k),
      pw.SizedBox(width: 160 * t.k, child: _memoTotals(kit, v, t)),
    ]),
    if (s.showSignatures)
      ...[pw.SizedBox(height: 26 * t.k), _memoSignatures(kit, v, t, middle: qr)]
    else if (qr != null)
      ...[pw.SizedBox(height: t.gap), pw.Center(child: qr)],
    for (final note in v.footerNotes) ...[
      pw.SizedBox(height: t.gap),
      kit.text(note, size: t.small, color: t.ink, align: pw.TextAlign.center),
    ],
  ];
}
