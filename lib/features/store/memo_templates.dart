import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/pdf/invoice_pdf.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';

/// One template a store may pick (`GET /invoice-settings/templates`).
class MemoTemplateChoice {
  const MemoTemplateChoice({
    required this.key,
    required this.nameBn,
    required this.nameEn,
    this.descriptionBn = '',
    this.descriptionEn = '',
    this.template,
    this.recommended = false,
  });

  final String key;
  final String nameBn;
  final String nameEn;
  final String descriptionBn;
  final String descriptionEn;

  /// The drawing; null for a file this app can't draw (the picker leaves it
  /// out, and such a store prints with the memo pad).
  final MemoTemplate? template;
  final bool recommended;

  String name(bool bangla) => bangla ? nameBn : nameEn;
  String description(bool bangla) => bangla ? descriptionBn : descriptionEn;

  factory MemoTemplateChoice.fromJson(Json json) {
    final name = json.obj('name');
    final description = json.obj('description');
    final key = json.str('key', classicTemplate);
    return MemoTemplateChoice(
      key: key,
      nameBn: name.str('bn', key),
      nameEn: name.str('en', key),
      descriptionBn: description.str('bn', ''),
      descriptionEn: description.str('en', ''),
      template: MemoTemplate.tryParse(json['spec']),
      recommended: json.boolean('recommended'),
    );
  }
}

/// The designs this store may pick, with the one it uses now among them.
final memoTemplateChoicesProvider = FutureProvider.autoDispose<List<MemoTemplateChoice>>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['store'] ?? 0));
  final rows = await ref.read(apiClientProvider).getList('/invoice-settings/templates');
  return [
    for (final choice in rows.map(MemoTemplateChoice.fromJson))
      if (choice.template != null) choice,
  ];
});

/// A sale to draw a design with: three lines, one with IMEI and warranty,
/// partly paid, in the language the memo will print in.
Json sampleInvoice(AppLocalizations l10n, {required String storeName, String? logo, bool qr = false}) => {
      'type': 'sale',
      'id': 'sample',
      'referenceNumber': 'INV-1041',
      'date': DateTime.now().toIso8601String(),
      'partyName': l10n.memoPreviewCustomer,
      'customerPhone': '01711-223344',
      'billingAddress': l10n.memoPreviewAddress,
      'items': [
        {
          'name': l10n.memoPreviewItem1,
          'quantity': 1,
          'unitPrice': 24500,
          'total': 24500,
          'serialNo': '862345067891234, 862345067891242',
          'extras': {'Warranty': l10n.memoPreviewWarranty},
          'warrantyDays': 365,
        },
        {'name': l10n.memoPreviewItem2, 'quantity': 2, 'unitPrice': 1650, 'total': 3300},
        {'name': l10n.memoPreviewItem3, 'quantity': 1, 'unitPrice': 4200, 'total': 4200},
      ],
      'subtotal': 32000,
      'discount': 500,
      'tax': 0,
      'total': 31500,
      'paidAmount': 20000,
      'paymentStatus': 'partial',
      'paymentMethod': 'bkash',
      'orgName': storeName,
      'orgLogo': logo,
      'checkUrl': qr ? 'https://mystore.stackprovider.com/v/sample' : null,
    };

/// The strings of the language a memo will print in ([MemoLanguage.app]:
/// the app's own).
AppLocalizations memoL10n(BuildContext context, InvoiceSettings settings) => switch (settings.language) {
      MemoLanguage.app => context.l10n,
      MemoLanguage.bn => lookupAppLocalizations(const Locale('bn')),
      MemoLanguage.en => lookupAppLocalizations(const Locale('en')),
    };

/// The pages of a memo as pictures, for previews.
Future<List<Uint8List>> rasterMemo(Future<Uint8List> pdf, {double dpi = 110, int? pages}) async {
  final bytes = await pdf;
  return [
    await for (final page in Printing.raster(bytes, dpi: dpi, pages: pages == null ? null : [for (var i = 0; i < pages; i++) i]))
      await page.toPng(),
  ];
}

/// A memo drawn with [settings] and [template] on a sample sale, to look at
/// before saving (the settings screen) or uploading (the console).
class MemoPreviewScreen extends StatefulWidget {
  const MemoPreviewScreen({super.key, required this.invoice, required this.settings, this.template, this.title});

  final Json invoice;
  final InvoiceSettings settings;
  final MemoTemplate? template;
  final String? title;

  @override
  State<MemoPreviewScreen> createState() => _MemoPreviewScreenState();
}

class _MemoPreviewScreenState extends State<MemoPreviewScreen> {
  InvoiceFormat _format = InvoiceFormat.a5;
  late Future<List<Uint8List>> _pages = _draw();

  /// Sharp on this screen with room to zoom: the page drawn at one and a
  /// half times the screen's own pixels.
  Future<List<Uint8List>> _draw() {
    final pixels = MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * 1.5;
    final dpi = (pixels / _format.page.width * 72).clamp(150.0, 320.0);
    return rasterMemo(
      buildInvoicePdf(widget.invoice, format: _format, settings: widget.settings, template: widget.template),
      dpi: dpi,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? l10n.memoPreview)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.sm),
          child: SegmentedButton<InvoiceFormat>(
            segments: [
              ButtonSegment(value: InvoiceFormat.a5, label: Text(l10n.a5Invoice)),
              ButtonSegment(value: InvoiceFormat.a4, label: Text(l10n.a4Invoice)),
            ],
            selected: {_format},
            onSelectionChanged: (picked) => setState(() {
              _format = picked.first;
              _pages = _draw();
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
          child: Text(l10n.memoPreviewHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        ),
        Expanded(
          child: FutureBuilder<List<Uint8List>>(
            future: _pages,
            builder: (context, snapshot) {
              if (snapshot.hasError) return ErrorView(error: snapshot.error!, onRetry: () => setState(() => _pages = _draw()));
              final pages = snapshot.data;
              if (pages == null) return const Center(child: CircularProgressIndicator());
              return InteractiveViewer(
                maxScale: 5,
                child: ListView(
                  padding: const EdgeInsets.all(Insets.lg),
                  children: [
                    for (final page in pages)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Insets.md),
                        // Paper is white: the PDF has no background of its own.
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8)],
                          ),
                          child: Image.memory(page, fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium, semanticLabel: l10n.memoPreview),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// The first page of a design on the sample sale, small, for the picker.
class MemoThumbnail extends StatefulWidget {
  const MemoThumbnail({super.key, required this.invoice, required this.settings, this.template, this.width = 132});

  final Json invoice;
  final InvoiceSettings settings;
  final MemoTemplate? template;
  final double width;

  @override
  State<MemoThumbnail> createState() => _MemoThumbnailState();
}

class _MemoThumbnailState extends State<MemoThumbnail> {
  late final Future<List<Uint8List>> _page = rasterMemo(
    buildInvoicePdf(widget.invoice, settings: widget.settings, template: widget.template),
    dpi: 96,
    pages: 1,
  );

  @override
  Widget build(BuildContext context) {
    final height = widget.width * 1.414;
    return Container(
      width: widget.width,
      height: height,
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: context.palette.hairline)),
      child: FutureBuilder<List<Uint8List>>(
        future: _page,
        builder: (context, snapshot) {
          final pages = snapshot.data;
          if (pages == null || pages.isEmpty) {
            return Center(
              child: snapshot.hasError
                  ? Icon(AppIcons.document, color: context.palette.muted)
                  : const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          return Image.memory(pages.first, fit: BoxFit.contain, alignment: Alignment.topCenter);
        },
      ),
    );
  }
}

/// Pick one of [choices] (the settings screen's "Memo design").
class MemoTemplatePickerScreen extends StatelessWidget {
  const MemoTemplatePickerScreen({
    super.key,
    required this.choices,
    required this.selected,
    required this.invoice,
    required this.settings,
  });

  final List<MemoTemplateChoice> choices;
  final String selected;
  final Json invoice;
  final InvoiceSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bangla = l10n.localeName.startsWith('bn');
    return Scaffold(
      appBar: AppBar(title: Text(l10n.memoDesign)),
      body: ListView(
        padding: const EdgeInsets.all(Insets.lg),
        children: [
          Text(l10n.memoDesignHelp, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
          const SizedBox(height: Insets.md),
          for (final choice in choices)
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: AppCard(
                onTap: () => Navigator.of(context).pop(choice),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  MemoThumbnail(
                    invoice: invoice,
                    // The phone's own colour stays out of the small pictures: each design in its ink.
                    settings: settings.copyWith(template: choice.key, accentColor: ''),
                    template: choice.template,
                    width: 104,
                  ),
                  const SizedBox(width: Insets.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(choice.name(bangla), style: context.text.titleMedium)),
                        if (choice.key == selected) Icon(AppIcons.checkCircle, color: context.status.success),
                      ]),
                      if (choice.description(bangla).isNotEmpty) ...[
                        const SizedBox(height: Insets.xs),
                        Text(choice.description(bangla), style: context.text.bodySmall),
                      ],
                      if (choice.recommended) ...[
                        const SizedBox(height: Insets.sm),
                        StatusChip('recommended', label: l10n.memoDesignRecommended, tone: Tone.success, dense: true),
                      ],
                    ]),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

/// The memo as it prints now, drawn again a moment after each change: the
/// settings screen's live preview (NEXT_TASKS §৬, round 3). One page as
/// tall as the memo; tap to open it full size.
class LiveMemoPreview extends StatefulWidget {
  const LiveMemoPreview({super.key, required this.invoice, required this.settings, required this.template, this.onTap});

  final Json invoice;
  final InvoiceSettings settings;
  final MemoTemplate template;
  final VoidCallback? onTap;

  @override
  State<LiveMemoPreview> createState() => _LiveMemoPreviewState();
}

class _LiveMemoPreviewState extends State<LiveMemoPreview> {
  Uint8List? _image;
  Object? _error;
  Timer? _wait;
  int _run = 0;
  bool _drawing = false;

  static String _fingerprint(LiveMemoPreview w) => jsonEncode([w.invoice, w.settings.toJson(), w.template.key]);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_run == 0) unawaited(_draw());
  }

  @override
  void didUpdateWidget(LiveMemoPreview old) {
    super.didUpdateWidget(old);
    if (_fingerprint(old) == _fingerprint(widget)) return;
    // Typing in a box changes it on every key: draw once the typing pauses.
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 450), () => unawaited(_draw()));
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  Future<void> _draw() async {
    final run = ++_run;
    final pixels = math.min(MediaQuery.sizeOf(context).width, 560) * MediaQuery.devicePixelRatioOf(context) * 1.5;
    setState(() => _drawing = true);
    try {
      final pages = await rasterMemo(
        buildInvoicePdf(widget.invoice, settings: widget.settings, template: widget.template, fit: true),
        dpi: (pixels / InvoiceFormat.a5.page.width * 72).clamp(110.0, 300.0),
        pages: 1,
      );
      if (!mounted || run != _run) return;
      setState(() {
        _image = pages.firstOrNull;
        _error = null;
        _drawing = false;
      });
    } catch (error) {
      if (!mounted || run != _run) return;
      setState(() {
        _error = error;
        _drawing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return Semantics(
      button: widget.onTap != null,
      label: context.l10n.memoPreview,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Stack(children: [
          Positioned.fill(
            child: image != null
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(Insets.md),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10)],
                      ),
                      child: Image.memory(image, fit: BoxFit.fitWidth, gaplessPlayback: true, filterQuality: FilterQuality.medium),
                    ),
                  )
                : Center(
                    child: _error != null
                        ? ErrorView(error: _error!, compact: true, onRetry: () => unawaited(_draw()))
                        : const CircularProgressIndicator(),
                  ),
          ),
          if (_drawing && image != null)
            const Positioned(top: Insets.sm, right: Insets.sm, child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))),
        ]),
      ),
    );
  }
}
