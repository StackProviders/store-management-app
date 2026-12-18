part of 'invoice_pdf.dart';

// -- Memo templates (NEXT_TASKS §৬) -------------------------------------------
//
// A template is a file (MemoTemplate, server lib/invoice-templates/spec.ts,
// docs/mobile-api/INVOICE_TEMPLATES.md): ready-made blocks in an order, one
// ink and a frame. Ink-saving: lines and letters in the ink, no filled
// bands, only an 8% tint behind the table head and the total. The payment
// status is an outlined watermark. Sizes are set for A5 and grow for A4.
// A block added here needs the same in the server's schema and on the web
// (components/common/memo-template.tsx).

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

PdfColor? _hexColor(String value) {
  final hex = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(value.trim())?.group(1);
  return hex == null ? null : PdfColor.fromInt(0xFF000000 | int.parse(hex, radix: 16));
}

/// The store's own ink, else the template's.
PdfColor _ink(InvoiceSettings settings, MemoTemplate template) =>
    _hexColor(settings.accentColor) ?? _hexColor(template.ink) ?? PdfInk.brand;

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

  PdfColor get tint => _fade(ink, 0.1);
  double get body => 9 * k;
  double get small => 8 * k;
  double get micro => 7 * k;
  double get gap => 8 * k;
  double get icon => 9 * k;
  double get qr => 50 * k;
  double get logo => 46 * k;
  pw.EdgeInsets get cell => pw.EdgeInsets.symmetric(horizontal: 4.5 * k, vertical: 4 * k);

  /// Grey for second lines (serials, notes): dark enough to read on a phone
  /// and on a cheap printer, unlike the app's lighter grey.
  PdfColor get muted => const PdfColor.fromInt(0xFF4B5563);

  /// The shop's name at [size], smaller when it would not fit on one line
  /// in [room] points (A5; serif letters average a little over half an em).
  double nameSize(String name, double size, double room) {
    final chars = name.trim().length;
    if (chars == 0) return size * k;
    return (room / (chars * 0.56)).clamp(13.0, size) * k;
  }
}

/// A memo drawn from [template]. [fit] makes one page as tall as the memo
/// (a PDF to send), else the paper's pages, the head repeated on each.
pw.Page _memo(
  PdfKit kit,
  _InvoiceView v,
  pw.ImageProvider? logo,
  InvoiceFormat format,
  _MemoAssets icons,
  MemoTemplate template, {
  bool fit = false,
}) {
  final l10n = currentL10n;
  final t = _Tm(format, _ink(v.settings, template));
  final frame = template.frame;
  pw.Widget inset(double by, {required double width, double radius = 0}) => pw.Positioned(
        left: by * t.k,
        top: by * t.k,
        right: by * t.k,
        bottom: by * t.k,
        child: pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: t.ink, width: width),
            borderRadius: radius == 0 ? null : pw.BorderRadius.circular(radius * t.k),
          ),
        ),
      );
  pw.Widget corner({required bool right, required bool bottom}) => pw.Positioned(
        left: right ? null : 12 * t.k,
        right: right ? 12 * t.k : null,
        top: bottom ? null : 12 * t.k,
        bottom: bottom ? 12 * t.k : null,
        child: pw.SvgImage(svg: _cornerSvg(t.ink, right: right, bottom: bottom), width: 22 * t.k, height: 22 * t.k),
      );
  final theme = pw.PageTheme(
    pageFormat: fit ? PdfPageFormat(format.page.width, double.infinity) : format.page,
    margin: pw.EdgeInsets.all(switch (frame) {
      MemoFrame.double => 26,
      MemoFrame.single => 24,
      _ => 22,
    } * t.k),
    buildBackground: (context) => pw.FullPage(
      ignoreMargins: true,
      child: pw.Stack(alignment: pw.Alignment.center, children: [
        if (frame == MemoFrame.double) ...[
          inset(9, width: 1.2),
          inset(13, width: 0.5),
          corner(right: false, bottom: false),
          corner(right: true, bottom: false),
          corner(right: false, bottom: true),
          corner(right: true, bottom: true),
        ],
        if (frame == MemoFrame.single) inset(10, width: 0.9, radius: 6),
        if (v.showStatus && v.settings.showPaymentStatusStamp) _watermark(kit, v, t),
      ]),
    ),
  );
  final body = _memoBody(kit, v, logo, t, icons, template);
  if (fit) {
    return pw.Page(
      pageTheme: theme,
      build: (context) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: body),
    );
  }
  return pw.MultiPage(
    pageTheme: theme,
    // The library gives up at 20, its own guard against a layout that never
    // ends; a site's account of a whole building is longer.
    maxPages: v.isSite ? 500 : 20,
    header: (context) => context.pageNumber == 1
        ? pw.SizedBox()
        : pw.Padding(
            padding: pw.EdgeInsets.only(bottom: t.gap),
            child: pw.Row(children: [
              pw.Expanded(child: kit.text(v.storeName, size: t.small, bold: true, color: t.ink)),
              kit.text('${v.title} · ${v.reference}', size: t.small, color: t.muted),
            ]),
          ),
    // Only a memo that ran over a page says which page this is. It stands in
    // the margin: the first page is laid out before there is a second, so no
    // room is kept for it and it would print over the last line.
    footer: (context) => context.pagesCount == 1
        ? pw.SizedBox()
        : pw.Transform.translate(
            offset: PdfPoint(frame == MemoFrame.double ? -8 * t.k : 0, -10 * t.k),
            child: kit.text(l10n.pdfPageOf(formatNumber(context.pageNumber), formatNumber(context.pagesCount)),
                size: t.micro, color: t.muted, align: pw.TextAlign.right),
          ),
    build: (context) => body,
  );
}

/// The template's blocks, top to bottom, with the room each wants above it.
List<pw.Widget> _memoBody(PdfKit kit, _InvoiceView v, pw.ImageProvider? logo, _Tm t, _MemoAssets icons, MemoTemplate template) {
  final b = _Blocks(kit, v, logo, t, icons, template);
  final out = <pw.Widget>[
    if (template.frame == MemoFrame.topBar) ...[pw.Container(height: 3 * t.k, color: t.ink), pw.SizedBox(height: 3 * t.k)],
  ];
  MemoBlockType? previous;
  for (final block in template.blocks) {
    final widgets = switch (block.type) {
      MemoBlockType.header => b.header(block.style),
      MemoBlockType.contacts => b.contactsBand(),
      MemoBlockType.memoLine => b.memoLine(title: block.title),
      MemoBlockType.customer => b.customer(block.style),
      MemoBlockType.items => b.items(block),
      MemoBlockType.summary => [...b.summary(block), ...b.siteLists()],
      MemoBlockType.signatures => b.signatures(qrBetween: block.qr),
      MemoBlockType.warrantyCard => b.warrantyCard(),
      MemoBlockType.notes => b.notes(),
    };
    if (widgets.isEmpty) continue;
    if (previous != null) {
      out.add(pw.SizedBox(
        height: switch (block.type) {
          MemoBlockType.signatures => 28 * t.k,
          MemoBlockType.warrantyCard => 14 * t.k,
          MemoBlockType.customer when previous == MemoBlockType.memoLine => t.gap - 2,
          MemoBlockType.contacts => 0,
          _ => t.gap,
        },
      ));
    }
    out.addAll(widgets);
    previous = block.type;
  }
  // The plan's own line, the last and smallest thing on the memo.
  if (v.settings.madeWith case final line? when line.isNotEmpty) {
    out
      ..add(pw.SizedBox(height: t.gap))
      ..add(kit.text(line, size: t.micro, color: t.muted, align: pw.TextAlign.center));
  }
  return out;
}

/// The payment status behind the page, in outline only.
pw.Widget _watermark(PdfKit kit, _InvoiceView v, _Tm t) {
  final (label, color) = v.status;
  // Light enough that the totals under it read clearly.
  final faded = _fade(color, 0.2);
  return pw.Transform.rotate(
    angle: 0.28,
    child: pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: 14 * t.k, vertical: 1 * t.k),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: faded, width: 1.3), borderRadius: pw.BorderRadius.circular(10 * t.k)),
      child: kit.text(v.caps(label), size: 38 * t.k, serif: true, stroke: 0.9, color: faded),
    ),
  );
}

String _dateOnly(DateTime? date) => formatDate(date);

/// "1 year · until 14/12/2027", for a line with a warranty.
String? _warrantyText(_InvoiceView v, _Line line) {
  final label = line.warranty;
  if (label == null || label.trim().isEmpty) return null;
  final until = _warrantyUntil(v, line);
  return until == null ? label : '$label ($until)';
}

String? _warrantyUntil(_InvoiceView v, _Line line) {
  final days = line.warrantyDays;
  final date = v.date;
  if (line.warranty == null || days == null || days <= 0 || date == null) return null;
  return currentL10n.pdfValidUntil(_dateOnly(date.add(Duration(days: days))));
}

/// Serials, warranty and custom fields of a line, one kind to a line, so a
/// long IMEI does not run into the warranty.
List<String> _lineNotes(_InvoiceView v, _Line line) {
  final l10n = currentL10n;
  final warranty = _warrantyText(v, line);
  return [
    if (line.serials.isNotEmpty) '${l10n.pdfSerialNo}: ${line.serials.join(', ')}',
    if (warranty != null) '${l10n.warranty}: $warranty',
    if (line.extras.isNotEmpty) line.extras.join(' · '),
  ];
}

/// The blocks a template is made of (docs/mobile-api/INVOICE_TEMPLATES.md).
class _Blocks {
  _Blocks(this.kit, this.v, this.logo, this.t, this.icons, this.template)
      : l10n = currentL10n,
        s = v.settings;

  final PdfKit kit;
  final _InvoiceView v;
  final pw.ImageProvider? logo;
  final _Tm t;
  final _MemoAssets icons;
  final MemoTemplate template;
  final AppLocalizations l10n;
  final InvoiceSettings s;

  String? get _phone => s.showCustomerPhone ? v.phone : null;
  String? get _address => s.showCustomerAddress ? v.address : null;
  String get _proprietor => s.proprietor.trim();

  late final List<_Line> _covered = [for (final line in v.lines) if (_warrantyText(v, line) != null) line];

  pw.Widget? get _qr {
    final url = v.checkUrl;
    if (!s.showVerifyQr || url == null || url.isEmpty) return null;
    return pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
      pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: url, width: t.qr, height: t.qr),
      pw.SizedBox(width: 5 * t.k),
      pw.SizedBox(width: 62 * t.k, child: kit.text(l10n.pdfScanToCheck, size: t.micro, color: t.muted)),
    ]);
  }

  pw.Widget? get _barcode => v.hasBarcode
      ? pw.BarcodeWidget(barcode: pw.Barcode.code128(), data: v.reference, width: 90 * t.k, height: 16 * t.k, drawText: false)
      : null;

  /// A logo in a frame of the ink; nothing when there is none.
  pw.Widget? _framedLogo({required bool round, double? size}) {
    final image = logo;
    if (image == null) return null;
    final side = size ?? t.logo;
    return pw.Container(
      width: side,
      height: side,
      padding: pw.EdgeInsets.all(3 * t.k),
      decoration: pw.BoxDecoration(
        shape: round ? pw.BoxShape.circle : pw.BoxShape.rectangle,
        borderRadius: round ? null : pw.BorderRadius.circular(7 * t.k),
        border: pw.Border.all(color: t.ink, width: 1.2),
      ),
      child: round ? pw.ClipOval(child: pw.Image(image, fit: pw.BoxFit.contain)) : pw.Image(image, fit: pw.BoxFit.contain),
    );
  }

  MemoLogoPosition get _logoAt => s.logoPosition;

  /// [name] with [logo] where the owner put it: before it, above it, or after.
  pw.Widget _withLogo(pw.Widget? logo, pw.Widget name, {double gap = 8, pw.CrossAxisAlignment above = pw.CrossAxisAlignment.center}) {
    if (logo == null) return name;
    return switch (_logoAt) {
      MemoLogoPosition.left => pw.Row(children: [logo, pw.SizedBox(width: gap * t.k), pw.Expanded(child: name)]),
      MemoLogoPosition.right => pw.Row(children: [pw.Expanded(child: name), pw.SizedBox(width: gap * t.k), logo]),
      MemoLogoPosition.center => pw.Column(crossAxisAlignment: above, children: [logo, pw.SizedBox(height: 3 * t.k), name]),
    };
  }

  pw.Widget _rule({double width = 0.7}) => pw.Container(height: width, color: t.ink);

  pw.Widget _doubleRule() => pw.Column(children: [
        pw.Container(height: 0.9, color: t.ink),
        pw.SizedBox(height: 1.6),
        pw.Container(height: 0.9, color: t.ink),
      ]);

  pw.Widget _between(pw.Widget child, {double pad = 2}) => pw.Container(
        padding: pw.EdgeInsets.symmetric(vertical: pad * t.k),
        decoration: pw.BoxDecoration(border: pw.Border.symmetric(horizontal: pw.BorderSide(color: t.ink, width: 0.7))),
        child: child,
      );

  List<pw.Widget> _topLine({double after = 3}) => [
        if (s.topLine.trim().isNotEmpty) ...[
          kit.text(s.topLine.trim(), size: t.small, color: t.ink, align: pw.TextAlign.center),
          pw.SizedBox(height: after * t.k),
        ],
      ];

  /// The shop's name, on one line: smaller when long ([room]: its width on A5).
  pw.Widget _name(double size, double room, {pw.TextAlign align = pw.TextAlign.center}) =>
      kit.text(v.storeName, size: t.nameSize(v.storeName, size, room), serif: true, color: t.ink, align: align);

  /// The store's numbers (once each, with the services they take) and links.
  List<pw.Widget> _contacts() {
    final iconsOn = s.showContactIcons;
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
          if (iconsOn) ...[svg(_lineSvg(_phoneIcon, t.ink)), gap],
          kit.text(phone.number, size: t.small),
          if (iconsOn && phone.whatsapp) ...[gap, svg(_brandSvg(icons.whatsapp, '#25D366'))],
          if (iconsOn && phone.bkash) ...[gap, png(icons.bkash)],
          if (iconsOn && phone.nagad) ...[gap, png(icons.nagad)],
        ]),
      // A long link breaks onto a second line rather than off the page.
      if (page.isNotEmpty)
        item([
          if (iconsOn) ...[svg(_brandSvg(icons.facebook, '#0866FF')), gap],
          pw.Flexible(child: kit.text(iconsOn ? '/$page' : 'facebook.com/$page', size: t.small)),
        ]),
      if (s.website.trim().isNotEmpty)
        item([
          if (iconsOn) ...[svg(_lineSvg(_globeIcon, t.ink)), gap],
          pw.Flexible(child: kit.text(_bareUrl(s.website), size: t.small)),
        ]),
    ];
  }

  pw.Widget _contactsWrap({pw.WrapAlignment align = pw.WrapAlignment.start}) =>
      pw.Wrap(alignment: align, spacing: 12 * t.k, runSpacing: 3 * t.k, children: _contacts());

  pw.Widget _contactsColumn({pw.CrossAxisAlignment align = pw.CrossAxisAlignment.start}) => pw.Column(
        crossAxisAlignment: align,
        children: [for (final item in _contacts()) pw.Padding(padding: pw.EdgeInsets.only(bottom: 2 * t.k), child: item)],
      );

  // -- header ------------------------------------------------------------------

  List<pw.Widget> header(String style) => [
        ...switch (style) {
          'left' => _headerLeft(),
          'center' => _headerCenter(),
          'banner' => _headerBanner(),
          'split' => _headerSplit(),
          _ => _headerPad(),
        },
        ..._goodsRow(),
      ];

  /// Typed text with the owner's own line breaks, without blank lines.
  static String _typed(String text) => [
        for (final line in text.split('\n'))
          if (line.trim().isNotEmpty) line.trim(),
      ].join('\n');

  late final String _tagline = _typed(s.tagline);
  late final String _shopAddress = _typed(s.storeAddress);

  /// What the shop sells and its address, each on its own lines, in the
  /// owner's order (NEXT_TASKS ৫৪).
  List<pw.Widget> _headTexts({pw.TextAlign align = pw.TextAlign.left, PdfColor taglineColor = PdfColors.black}) {
    final texts = [
      if (_tagline.isNotEmpty) kit.text(_tagline, size: t.small, color: taglineColor, align: align),
      if (_shopAddress.isNotEmpty) kit.text(_shopAddress, size: t.small, color: t.muted, align: align),
    ];
    return s.addressFirst ? texts.reversed.toList() : texts;
  }

  /// What the shop sells in pictures, one row under the heading (৫৫). A bill
  /// from a supplier is not the place for it.
  List<pw.Widget> _goodsRow() {
    if (v.isPurchase || s.goods.isEmpty) return const [];
    return [
      pw.SizedBox(height: 5 * t.k),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.center, crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        // Eight of these are as wide as an A5 memo between its frames.
        for (final good in s.goods.take(InvoiceGood.max))
          pw.SizedBox(
            width: 44 * t.k,
            child: pw.Column(children: [
              if (MemoGood.of(good.icon) case final picture?) ...[
                pw.SvgImage(svg: picture.svg(_hex(t.ink)), width: 21 * t.k, height: 21 * t.k),
                pw.SizedBox(height: 1 * t.k),
              ],
              kit.text(good.name.trim(), size: t.micro, color: t.ink, align: pw.TextAlign.center),
            ]),
          ),
      ]),
    ];
  }

  /// ই-১: round logo | the name | the numbers; tagline and address between rules.
  List<pw.Widget> _headerPad() {
    final side = 96 * t.k;
    final band = _headTexts(align: pw.TextAlign.center);
    return [
      ..._topLine(),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        // The logo in the left column, or the right one (the numbers then
        // move left), or above the name in the middle.
        pw.SizedBox(
          width: side,
          child: _logoAt == MemoLogoPosition.right
              ? _contactsColumn()
              : pw.Align(alignment: pw.Alignment.centerLeft, child: _logoAt == MemoLogoPosition.left ? _framedLogo(round: true) : null),
        ),
        pw.Expanded(
          child: pw.Column(children: [
            if (_logoAt == MemoLogoPosition.center && logo != null) ...[_framedLogo(round: true)!, pw.SizedBox(height: 3 * t.k)],
            _name(23, 174),
            if (_proprietor.isNotEmpty) kit.text('— ${l10n.pdfProprietor(_proprietor)} —', size: t.small, color: t.ink, align: pw.TextAlign.center),
          ]),
        ),
        pw.SizedBox(
          width: side,
          child: _logoAt == MemoLogoPosition.right
              ? pw.Align(alignment: pw.Alignment.centerRight, child: _framedLogo(round: true))
              : _contactsColumn(),
        ),
      ]),
      if (band.isNotEmpty) ...[
        pw.SizedBox(height: 5 * t.k),
        _between(pw.Column(children: band)),
      ],
    ];
  }

  /// ই-২: square logo and the shop on the left, the memo's own box on the right.
  List<pw.Widget> _headerLeft() {
    final framed = _framedLogo(round: false);
    final barcode = _barcode;
    pw.Widget meta(String label, String value, {bool bold = false}) => pw.Padding(
          padding: pw.EdgeInsets.only(top: 1.5 * t.k),
          child: pw.Row(children: [
            kit.text(label, size: t.small, color: t.muted),
            pw.Expanded(child: kit.text(value, size: t.small, bold: bold, align: pw.TextAlign.right)),
          ]),
        );
    return [
      ..._topLine(after: 7),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: _withLogo(
            framed,
            above: pw.CrossAxisAlignment.start,
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              _name(19, logo == null || _logoAt == MemoLogoPosition.center ? 222 : 168, align: pw.TextAlign.left),
              if (_proprietor.isNotEmpty) kit.text(l10n.pdfProprietor(_proprietor), size: t.small, color: t.ink),
              ..._headTexts(),
            ]),
          ),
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
            meta(v.numberLabel, v.reference, bold: true),
            meta(l10n.date, formatPrintDateTime(v.date)),
            if (v.dueDate != null) meta(l10n.pdfDueDate, _dateOnly(v.dueDate)),
            if (barcode != null) pw.Padding(padding: pw.EdgeInsets.only(top: 3 * t.k), child: pw.Center(child: barcode)),
          ]),
        ),
      ]),
    ];
  }

  /// ই-৩: the name centred between double rules, everything under it.
  List<pw.Widget> _headerCenter() {
    final framed = _framedLogo(round: true);
    return [
      ..._topLine(),
      _doubleRule(),
      pw.SizedBox(height: 5 * t.k),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.center, children: [
        if (framed != null && _logoAt == MemoLogoPosition.left) ...[framed, pw.SizedBox(width: 10 * t.k)],
        pw.Flexible(
          child: pw.Column(children: [
            if (framed != null && _logoAt == MemoLogoPosition.center) ...[framed, pw.SizedBox(height: 3 * t.k)],
            _name(23, logo == null || _logoAt == MemoLogoPosition.center ? 360 : 300),
            if (_proprietor.isNotEmpty) kit.text(l10n.pdfProprietor(_proprietor), size: t.small, color: t.ink, align: pw.TextAlign.center),
          ]),
        ),
        if (framed != null && _logoAt == MemoLogoPosition.right) ...[pw.SizedBox(width: 10 * t.k), framed],
      ]),
      ..._headTexts(align: pw.TextAlign.center, taglineColor: t.ink),
      pw.SizedBox(height: 3 * t.k),
      pw.Center(child: _contactsWrap(align: pw.WrapAlignment.center)),
      pw.SizedBox(height: 5 * t.k),
      _doubleRule(),
    ];
  }

  /// রড-সিমেন্ট: big name, what the shop sells, the numbers; the title stands
  /// upright at the right edge, the address between rules under it.
  List<pw.Widget> _headerBanner() {
    final framed = _framedLogo(round: true);
    final (underName, inBand) = s.addressFirst ? (_shopAddress, _tagline) : (_tagline, _shopAddress);
    return [
      ..._topLine(),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        if (framed != null && _logoAt == MemoLogoPosition.left) ...[framed, pw.SizedBox(width: 8 * t.k)],
        pw.Expanded(
          child: pw.Column(children: [
            if (framed != null && _logoAt == MemoLogoPosition.center) ...[framed, pw.SizedBox(height: 3 * t.k)],
            _name(25, logo == null || _logoAt == MemoLogoPosition.center ? 320 : 266),
            if (underName.isNotEmpty) kit.text(underName, size: t.body, color: t.ink, align: pw.TextAlign.center),
            if (_proprietor.isNotEmpty) kit.text(l10n.pdfProprietor(_proprietor), size: t.small, align: pw.TextAlign.center),
            pw.SizedBox(height: 3 * t.k),
            pw.Center(child: _contactsWrap(align: pw.WrapAlignment.center)),
          ]),
        ),
        if (framed != null && _logoAt == MemoLogoPosition.right) ...[pw.SizedBox(width: 8 * t.k), framed],
        pw.SizedBox(width: 8 * t.k),
        pw.Container(
          padding: pw.EdgeInsets.symmetric(horizontal: 3 * t.k, vertical: 8 * t.k),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: t.ink, width: 1.1), borderRadius: pw.BorderRadius.circular(4 * t.k)),
          child: pw.Transform.rotateBox(angle: 1.5708, child: kit.text(v.title, size: 11 * t.k, serif: true, color: t.ink)),
        ),
      ]),
      if (inBand.isNotEmpty) ...[
        pw.SizedBox(height: 5 * t.k),
        _between(kit.text(inBand, size: t.small, align: pw.TextAlign.center)),
      ],
    ];
  }

  /// সহজ মেমো: the shop on the left, the numbers on the right, one rule.
  List<pw.Widget> _headerSplit() {
    final framed = _framedLogo(round: false, size: 36 * t.k);
    return [
      ..._topLine(),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        if (framed != null && _logoAt == MemoLogoPosition.left) ...[framed, pw.SizedBox(width: 7 * t.k)],
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            if (framed != null && _logoAt == MemoLogoPosition.center) ...[framed, pw.SizedBox(height: 3 * t.k)],
            _name(19, logo == null || _logoAt == MemoLogoPosition.center ? 250 : 206, align: pw.TextAlign.left),
            if (_proprietor.isNotEmpty) kit.text(l10n.pdfProprietor(_proprietor), size: t.small, color: t.ink),
            ..._headTexts(),
          ]),
        ),
        pw.SizedBox(width: 8 * t.k),
        _contactsColumn(align: pw.CrossAxisAlignment.end),
        if (framed != null && _logoAt == MemoLogoPosition.right) ...[pw.SizedBox(width: 7 * t.k), framed],
      ]),
      pw.SizedBox(height: 4 * t.k),
      _rule(width: 1),
    ];
  }

  // -- contacts, memo line, customer ---------------------------------------------

  List<pw.Widget> contactsBand() {
    final items = _contacts();
    if (items.isEmpty) return const [];
    return [
      pw.SizedBox(height: t.gap),
      _between(pw.Wrap(spacing: 12 * t.k, runSpacing: 3 * t.k, children: items), pad: 3),
    ];
  }

  List<pw.Widget> memoLine({required bool title}) {
    final barcode = _barcode;
    return [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Row(mainAxisSize: pw.MainAxisSize.min, crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
              // A site's name may be long; a memo number never is.
              if (v.isSite) ...[
                kit.text('${l10n.site}:', size: t.body),
                pw.SizedBox(width: 4 * t.k),
                pw.Flexible(child: kit.text(v.reference, size: 12 * t.k, serif: true, color: PdfInk.danger)),
              ] else ...[
                kit.text('${l10n.pdfMemoNo} ', size: t.body),
                kit.text(v.reference, size: 12 * t.k, serif: true, color: PdfInk.danger),
              ],
            ]),
            if (barcode != null) pw.Padding(padding: pw.EdgeInsets.only(top: 2 * t.k), child: barcode),
          ]),
        ),
        if (title)
          pw.Container(
            padding: pw.EdgeInsets.symmetric(horizontal: 12 * t.k, vertical: 1.5 * t.k),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: t.ink, width: 1), borderRadius: pw.BorderRadius.circular(10 * t.k)),
            child: kit.text(v.title, size: 10.5 * t.k, serif: true, color: t.ink),
          ),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            kit.text('${l10n.date}: ${_dateOnly(v.date)}', size: t.body, align: pw.TextAlign.right),
            if (v.dueDate != null) kit.text('${l10n.pdfDueDate}: ${_dateOnly(v.dueDate)}', size: t.small, align: pw.TextAlign.right),
          ]),
        ),
      ]),
    ];
  }

  List<pw.Widget> customer(String style) => switch (style) {
        'boxes' => _customerBoxes(),
        'bill_to' => _customerBillTo(),
        'inline' => _customerInline(),
        _ => _customerDotted(),
      };

  List<pw.Widget> _customerDotted() {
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
    final phone = _phone;
    final address = _address;
    return [
      pw.Row(children: [
        pw.Expanded(flex: 3, child: dotted(l10n.name, v.partyName)),
        if (phone != null) ...[pw.SizedBox(width: 8 * t.k), pw.Expanded(flex: 2, child: dotted(l10n.phone, phone))],
      ]),
      if (address != null) ...[pw.SizedBox(height: 3 * t.k), dotted(l10n.address, address)],
      for (final line in v.partyLines) ...[pw.SizedBox(height: 2 * t.k), kit.text(line, size: t.small)],
    ];
  }

  List<pw.Widget> _customerBoxes() {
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
    final phone = _phone;
    final address = _address;
    return [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: box(v.partyLabel, [
            kit.text(v.partyName, size: t.body, bold: true),
            if (phone != null || address != null) kit.text([?phone, ?address].join(' · '), size: t.small),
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
    ];
  }

  List<pw.Widget> _customerBillTo() {
    final barcode = _barcode;
    final phone = _phone;
    final address = _address;
    return [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            kit.text(v.partyLabel, size: t.small, color: t.muted),
            kit.text(v.partyName, size: t.body + 1, bold: true),
            if (phone != null || address != null) kit.text([?phone, ?address].join(' · '), size: t.small),
            for (final line in v.partyLines) kit.text(line, size: t.small),
          ]),
        ),
        pw.SizedBox(width: 12 * t.k),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          kit.text(v.title, size: 13 * t.k, serif: true, color: t.ink),
          kit.text('${v.numberLabel} ${v.reference}', size: t.small, bold: true),
          kit.text(formatPrintDateTime(v.date), size: t.small),
          if (v.dueDate != null) kit.text('${l10n.pdfDueDate}: ${_dateOnly(v.dueDate)}', size: t.small),
          if (barcode != null) pw.Padding(padding: pw.EdgeInsets.only(top: 3 * t.k), child: barcode),
        ]),
      ]),
    ];
  }

  List<pw.Widget> _customerInline() {
    final details = [?_phone, ?_address].join(' · ');
    return [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        kit.text('${v.partyLabel}: ', size: t.body, color: t.muted),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            kit.text(details.isEmpty ? v.partyName : '${v.partyName} · $details', size: t.body),
            for (final line in v.partyLines) kit.text(line, size: t.small),
          ]),
        ),
      ]),
    ];
  }

  // -- items -------------------------------------------------------------------

  pw.Widget _head(String text, {pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(padding: t.cell, child: kit.text(text, size: t.small, bold: true, color: t.ink, align: align));

  pw.Widget _cell(pw.Widget child, {PdfColor? color}) =>
      color == null ? pw.Padding(padding: t.cell, child: child) : pw.Container(color: color, padding: t.cell, child: child);

  pw.Widget _cellText(String text, {double? size, bool bold = false, pw.TextAlign align = pw.TextAlign.left}) =>
      kit.text(text, size: size ?? t.small, bold: bold, align: align);

  pw.Widget _nameAndNote(_Line line) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        kit.text(line.name, size: t.body),
        for (final note in _lineNotes(v, line))
          pw.Padding(padding: pw.EdgeInsets.only(top: 1.2 * t.k), child: kit.text(note, size: t.micro, color: t.muted)),
      ]);

  /// Room for the line numbers: a memo of ten lines or more needs a wider
  /// column, or "10" breaks into 1 over 0.
  double get _numberWidth => (v.lines.length > 99 ? 28 : v.lines.length > 9 ? 22 : 16) * t.k;

  List<pw.Widget> items(MemoBlock block) => [
        switch (block.style) {
          'warranty' => _itemsWarranty(),
          'rules' => _itemsRules(),
          _ => _itemsGrid(paisa: block.paisa, tintRate: block.tintRate),
        },
      ];

  pw.Widget _itemsGrid({required bool paisa, required bool tintRate}) {
    (String, String) takaPaisa(Money amount) {
      final cents = (roundMoney(amount) * 100).round().abs();
      final taka = formatNumber(cents ~/ 100);
      return (amount < 0 ? '-$taka' : taka, '${formatNumber(cents % 100 ~/ 10)}${formatNumber(cents % 10)}');
    }

    final rateTint = tintRate ? t.tint : null;
    return pw.Table(
      border: pw.TableBorder.all(color: t.ink, width: 0.6),
      defaultVerticalAlignment: tintRate ? pw.TableCellVerticalAlignment.full : pw.TableCellVerticalAlignment.top,
      columnWidths: {
        0: pw.FixedColumnWidth(26 * t.k),
        1: const pw.FlexColumnWidth(),
        2: pw.FixedColumnWidth(44 * t.k),
        3: pw.FixedColumnWidth(48 * t.k),
        4: pw.FixedColumnWidth((paisa ? 54 : 62) * t.k),
        if (paisa) 5: pw.FixedColumnWidth(24 * t.k),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: t.tint),
          children: [
            _head(l10n.pdfSl, align: pw.TextAlign.center),
            _head(l10n.pdfDescription),
            _head(l10n.pdfQty, align: pw.TextAlign.center),
            _head(l10n.pdfRate, align: pw.TextAlign.right),
            _head(l10n.pdfLineAmount, align: pw.TextAlign.right),
            if (paisa) _head(l10n.pdfPaisa, align: pw.TextAlign.right),
          ],
        ),
        for (var i = 0; i < v.lines.length; i++)
          () {
            final line = v.lines[i];
            final (taka, paise) = takaPaisa(line.amount);
            return pw.TableRow(children: [
              _cell(_cellText(formatNumber(i + 1), align: pw.TextAlign.center)),
              _cell(_nameAndNote(line)),
              _cell(_cellText(line.quantity, align: pw.TextAlign.center)),
              _cell(_cellText(formatMoneyPlain(line.rate), align: pw.TextAlign.right), color: rateTint),
              _cell(_cellText(paisa ? taka : formatMoneyPlain(line.amount), size: t.body, align: pw.TextAlign.right)),
              if (paisa) _cell(_cellText(paise, align: pw.TextAlign.right)),
            ]);
          }(),
      ],
    );
  }

  pw.Widget _itemsWarranty() => pw.Table(
        border: pw.TableBorder(
          left: pw.BorderSide(color: t.ink, width: 0.8),
          right: pw.BorderSide(color: t.ink, width: 0.8),
          top: pw.BorderSide(color: t.ink, width: 0.8),
          bottom: pw.BorderSide(color: t.ink, width: 0.8),
          horizontalInside: const pw.BorderSide(color: PdfInk.line, width: 0.6),
        ),
        columnWidths: {
          0: pw.FixedColumnWidth(_numberWidth),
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
              _head('#'),
              _head(l10n.pdfItemAndSerial),
              _head(l10n.warranty),
              _head(l10n.pdfQty, align: pw.TextAlign.right),
              _head(l10n.pdfLineAmount, align: pw.TextAlign.right),
            ],
          ),
          for (var i = 0; i < v.lines.length; i++)
            () {
              final line = v.lines[i];
              final until = _warrantyUntil(v, line);
              return pw.TableRow(children: [
                _cell(_cellText(formatNumber(i + 1))),
                _cell(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  kit.text(line.name, size: t.body, bold: true),
                  for (final serial in line.serials) kit.text('${l10n.pdfSerialNo} $serial', size: t.micro, color: t.muted),
                  for (final extra in line.extras) kit.text(extra, size: t.micro, color: t.muted),
                ])),
                _cell(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  kit.text(line.warranty ?? '—', size: t.small),
                  if (until != null) kit.text(until, size: t.micro, color: t.muted),
                ])),
                _cell(_cellText(line.quantity, align: pw.TextAlign.right)),
                _cell(_cellText(formatMoney(line.amount), align: pw.TextAlign.right)),
              ]);
            }(),
        ],
      );

  pw.Widget _itemsRules() => pw.Table(
        border: pw.TableBorder(
          top: pw.BorderSide(color: t.ink, width: 1.2),
          bottom: pw.BorderSide(color: t.ink, width: 1.2),
          horizontalInside: const pw.BorderSide(color: PdfInk.line, width: 0.6),
        ),
        columnWidths: {
          0: pw.FixedColumnWidth(_numberWidth),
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
              _head('#'),
              _head(l10n.pdfDescription),
              _head(l10n.pdfQty, align: pw.TextAlign.right),
              _head(l10n.pdfRate, align: pw.TextAlign.right),
              _head(l10n.pdfLineAmount, align: pw.TextAlign.right),
            ],
          ),
          for (var i = 0; i < v.lines.length; i++)
            pw.TableRow(children: [
              _cell(_cellText(formatNumber(i + 1))),
              _cell(_nameAndNote(v.lines[i])),
              _cell(_cellText(v.lines[i].quantity, align: pw.TextAlign.right)),
              _cell(_cellText(formatMoney(v.lines[i].rate), align: pw.TextAlign.right)),
              _cell(_cellText(formatMoney(v.lines[i].amount), align: pw.TextAlign.right)),
            ]),
        ],
      );

  // -- summary, signatures, warranty card, notes --------------------------------

  List<pw.Widget> summary(MemoBlock block) {
    final qr = block.qr ? _qr : null;
    final facts = [
      if (s.showAmountInWords) kit.text('${l10n.pdfInWords}: ${v.amountInWordsLine}', size: t.small),
      if (s.showTotalQuantity && v.totalQuantity != null)
        kit.text('${l10n.pdfTotalQty}: ${formatQuantity(v.totalQuantity!)}', size: t.small, color: t.muted),
      if (v.notes != null) kit.text('${l10n.notes}: ${v.notes}', size: t.small, color: t.muted),
      for (final fact in v.facts) kit.text(fact, size: t.small),
    ];
    return [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            for (final fact in facts) pw.Padding(padding: pw.EdgeInsets.only(bottom: 3 * t.k), child: fact),
            if (qr != null) pw.Padding(padding: pw.EdgeInsets.only(top: 3 * t.k), child: qr),
          ]),
        ),
        pw.SizedBox(width: 12 * t.k),
        pw.SizedBox(width: (block.equals ? 160 : 150) * t.k, child: block.equals ? _totalsEquals() : _totalsBox()),
      ]),
    ];
  }

  /// Under a site account's totals: when the money came, and what each product
  /// adds up to over all its memos. Beside each other where they fit; else one
  /// under the other, as tables, so a long one runs onto a new page.
  List<pw.Widget> siteLists() {
    final lists = [
      if (v.money.isNotEmpty)
        _siteList(
          [l10n.date, l10n.pdfSitePayments, l10n.pdfLineAmount],
          [for (final row in v.money) [formatDate(row.date), row.label(l10n), formatMoney(row.amount)]],
          widths: {0: pw.FixedColumnWidth(58 * t.k), 1: const pw.FlexColumnWidth(), 2: pw.FixedColumnWidth(60 * t.k)},
        ),
      if (v.products.isNotEmpty)
        _siteList(
          [l10n.pdfSiteProducts, l10n.pdfQty, l10n.pdfLineAmount],
          [for (final row in v.products) [row.name, row.quantity, formatMoney(row.amount)]],
          widths: {0: const pw.FlexColumnWidth(), 1: pw.FixedColumnWidth(58 * t.k), 2: pw.FixedColumnWidth(60 * t.k)},
        ),
    ];
    final beside = lists.length == 2 && t.k > 1 && v.money.length <= 12 && v.products.length <= 12;
    return [
      if (beside) ...[
        pw.SizedBox(height: t.gap),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: lists.first),
          pw.SizedBox(width: 10 * t.k),
          pw.Expanded(child: lists.last),
        ]),
      ] else
        for (final list in lists) ...[pw.SizedBox(height: t.gap), list],
    ];
  }

  pw.Widget _siteList(List<String> head, List<List<String>> rows, {required Map<int, pw.TableColumnWidth> widths}) => pw.Table(
        border: pw.TableBorder(
          top: pw.BorderSide(color: t.ink, width: 0.8),
          bottom: pw.BorderSide(color: t.ink, width: 0.8),
          horizontalInside: const pw.BorderSide(color: PdfInk.line, width: 0.6),
        ),
        columnWidths: widths,
        children: [
          pw.TableRow(
            repeat: true,
            decoration: pw.BoxDecoration(color: t.tint),
            children: [for (final (i, text) in head.indexed) _head(text, align: i == 2 ? pw.TextAlign.right : pw.TextAlign.left)],
          ),
          for (final row in rows)
            pw.TableRow(children: [
              for (final (i, text) in row.indexed) _cell(_cellText(text, align: i == 2 ? pw.TextAlign.right : pw.TextAlign.left)),
            ]),
        ],
      );

  /// Subtotal down to what is still owed, in a thin box; the total on a tint.
  pw.Widget _totalsBox() {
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

  /// মোট = / জমা = / বাকী =, each figure in its own box, as on a memo pad.
  pw.Widget _totalsEquals() {
    pw.Widget row(String label, String value, {bool strong = false}) => pw.Padding(
          padding: pw.EdgeInsets.only(bottom: 3 * t.k),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
            pw.Expanded(child: kit.text('$label =', size: strong ? t.body : t.small, bold: strong, color: t.ink, align: pw.TextAlign.right)),
            pw.SizedBox(width: 5 * t.k),
            pw.Container(
              width: 88 * t.k,
              padding: pw.EdgeInsets.symmetric(horizontal: 5 * t.k, vertical: 2 * t.k),
              decoration: pw.BoxDecoration(
                color: strong ? t.tint : null,
                border: pw.Border.all(color: t.ink, width: strong ? 1 : 0.7),
                borderRadius: pw.BorderRadius.circular(3 * t.k),
              ),
              child: kit.text(value, size: strong ? t.body + 1 : t.small, bold: strong, align: pw.TextAlign.right),
            ),
          ]),
        );
    return pw.Column(children: [
      if (v.discount > 0 || v.tax > 0) row(l10n.subtotal, formatMoney(v.subtotal)),
      if (v.discount > 0) row(l10n.discount, '- ${formatMoney(v.discount)}'),
      if (v.tax > 0) row(l10n.tax, formatMoney(v.tax)),
      row(l10n.pdfGrandTotal, formatMoney(v.total), strong: true),
      row(v.paidLabel, formatMoney(v.paid)),
      // Paid in full: no "due = ৳0" line (the owner, 2026-12-15).
      if (v.due > 0) row(l10n.due, formatMoney(v.due)),
    ]);
  }

  List<pw.Widget> signatures({required bool qrBetween}) {
    final qr = qrBetween ? _qr : null;
    if (!s.showSignatures) return [if (qr != null) pw.Center(child: qr)];
    pw.Widget line(String label) => pw.Container(
          width: 105 * t.k,
          padding: pw.EdgeInsets.only(top: 3 * t.k),
          decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: t.ink, width: 0.8))),
          child: kit.text(label, size: t.small, align: pw.TextAlign.center),
        );
    return [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          line(v.isPurchase ? l10n.pdfSupplierSignature : l10n.pdfCustomerSignature),
          ?qr,
          line(l10n.pdfAuthorizedSignature),
        ],
      ),
    ];
  }

  List<pw.Widget> warrantyCard() {
    if (_covered.isEmpty) return const [];
    final terms = s.termsNote.trim();
    return [
      pw.Container(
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
            kit.text(l10n.pdfCutAndKeep, size: t.micro, color: t.muted),
          ]),
          pw.SizedBox(height: 2 * t.k),
          for (final line in _covered)
            kit.text([line.name, if (line.serials.isNotEmpty) line.serials.join(', '), _warrantyText(v, line)!].join(' · '), size: t.small),
          if (terms.isNotEmpty) ...[pw.SizedBox(height: 2 * t.k), kit.text(terms, size: t.micro, color: t.muted)],
        ]),
      ),
    ];
  }

  /// The store's terms and footer. The terms went on the warranty card when
  /// there is one.
  List<pw.Widget> notes() {
    final onCard = template.has(MemoBlockType.warrantyCard) && _covered.isNotEmpty;
    final notes = [
      if (!onCard && s.termsNote.trim().isNotEmpty) s.termsNote.trim(),
      if (s.footerNote.trim().isNotEmpty) s.footerNote.trim(),
    ];
    if (notes.isEmpty) return const [];
    final joined = notes.join('  ·  ');
    return [
      if (joined.length <= 110)
        kit.text(joined, size: t.small, color: t.ink, align: pw.TextAlign.center)
      else
        for (var i = 0; i < notes.length; i++) ...[
          if (i > 0) pw.SizedBox(height: 3 * t.k),
          kit.text(notes[i], size: t.small, color: t.ink, align: pw.TextAlign.center),
        ],
    ];
  }
}
