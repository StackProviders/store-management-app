import '../utils/json.dart';

/// Which language a memo's own words print in (invoice settings `language`):
/// the printing phone's ([app], as before templates), or always Bangla or
/// English. Names, products and numbers print as typed either way.
enum MemoLanguage {
  app('app'),
  bn('bn'),
  en('en');

  const MemoLanguage(this.wire);
  final String wire;

  static MemoLanguage parse(String? wire) => values.firstWhere((l) => l.wire == wire, orElse: () => app);
}

/// Where the shop's logo sits in a memo's heading (NEXT_TASKS §৬, round 3).
enum MemoLogoPosition {
  left('left'),
  center('center'),
  right('right');

  const MemoLogoPosition(this.wire);
  final String wire;

  static MemoLogoPosition parse(String? wire) => values.firstWhere((p) => p.wire == wire, orElse: () => left);
}

enum MemoFrame { none, single, double, topBar }

enum MemoBlockType { header, contacts, memoLine, customer, items, summary, signatures, warrantyCard, notes }

/// One block of a template file, with its style and options (server
/// `lib/invoice-templates/spec.ts`, docs/mobile-api/INVOICE_TEMPLATES.md).
class MemoBlock {
  const MemoBlock(
    this.type, {
    this.style = '',
    this.paisa = false,
    this.tintRate = false,
    this.title = true,
    this.equals = false,
    this.qr = false,
  });

  final MemoBlockType type;

  /// header: pad/left/center/banner/split; customer: dotted/boxes/bill_to/
  /// inline; items: grid/warranty/rules. Empty for the others.
  final String style;

  /// items `grid`: taka and paisa apart; the rate column tinted.
  final bool paisa;
  final bool tintRate;

  /// memo_line: the title pill.
  final bool title;

  /// summary: মোট = / জমা = / বাকী = instead of the boxed rows.
  final bool equals;

  /// summary: the memo-check QR goes here (`qr: left`); signatures: between
  /// the two lines (`qr: true`).
  final bool qr;
}

/// A memo template: ready-made blocks in an order, an ink and a frame. The
/// server sends the store's own one with its context, so a phone prints it
/// offline; the console uploads new ones without an app update.
class MemoTemplate {
  const MemoTemplate({
    required this.key,
    required this.nameBn,
    required this.nameEn,
    this.descriptionBn = '',
    this.descriptionEn = '',
    required this.ink,
    this.frame = MemoFrame.none,
    required this.blocks,
  });

  final String key;
  final String nameBn;
  final String nameEn;
  final String descriptionBn;
  final String descriptionEn;

  /// `#rrggbb`.
  final String ink;
  final MemoFrame frame;
  final List<MemoBlock> blocks;

  String name(bool bangla) => bangla ? nameBn : nameEn;
  String description(bool bangla) => bangla ? descriptionBn : descriptionEn;

  bool has(MemoBlockType type) => blocks.any((block) => block.type == type);

  static const _headers = {'pad', 'left', 'center', 'banner', 'split'};
  static const _customers = {'dotted', 'boxes', 'bill_to', 'inline'};
  static const _items = {'grid', 'warranty', 'rules'};

  /// The file, or null when it says anything this app can't draw (a newer
  /// format, block, style or option): such a memo prints with the memo pad rather
  /// than with a part missing.
  static MemoTemplate? tryParse(Object? value) {
    if (value is! Map) return null;
    final json = Json.from(value);
    if (json['format'] != 1) return null;
    final ink = json.strOrNull('ink') ?? '';
    final key = json.strOrNull('key') ?? '';
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(ink) || !RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(key) || key == 'classic') return null;
    final frame = switch (json['frame'] ?? 'none') {
      'none' => MemoFrame.none,
      'single' => MemoFrame.single,
      'double' => MemoFrame.double,
      'top_bar' => MemoFrame.topBar,
      _ => null,
    };
    if (frame == null) return null;
    final raw = json['blocks'];
    if (raw is! List || raw.length < 3 || raw.length > 20) return null;
    final blocks = <MemoBlock>[];
    for (final item in raw) {
      final block = _block(item);
      if (block == null) return null;
      blocks.add(block);
    }
    // As the server's schema: each block once, and these three always.
    if (blocks.map((b) => b.type).toSet().length != blocks.length) return null;
    if (![MemoBlockType.header, MemoBlockType.items, MemoBlockType.summary].every((t) => blocks.any((b) => b.type == t))) return null;
    final name = json.obj('name');
    final description = json.obj('description');
    return MemoTemplate(
      key: key,
      nameBn: name.str('bn', key),
      nameEn: name.str('en', key),
      descriptionBn: description.str('bn', ''),
      descriptionEn: description.str('en', ''),
      ink: ink,
      frame: frame,
      blocks: blocks,
    );
  }

  static MemoBlock? _block(Object? value) {
    if (value is! Map) return null;
    final json = Json.from(value);
    final keys = json.keys.toSet();
    bool only(Set<String> allowed) => keys.difference({'type', ...allowed}).isEmpty;
    bool? flag(String name, bool fallback) {
      final v = json[name];
      return v == null ? fallback : (v is bool ? v : null);
    }

    final style = json.strOrNull('style') ?? '';
    switch (json['type']) {
      case 'header':
        return only({'style'}) && _headers.contains(style) ? MemoBlock(MemoBlockType.header, style: style) : null;
      case 'contacts':
        return only({}) ? const MemoBlock(MemoBlockType.contacts) : null;
      case 'memo_line':
        final title = flag('title', true);
        return only({'title'}) && title != null ? MemoBlock(MemoBlockType.memoLine, title: title) : null;
      case 'customer':
        return only({'style'}) && _customers.contains(style) ? MemoBlock(MemoBlockType.customer, style: style) : null;
      case 'items':
        final paisa = flag('paisa', false);
        final tintRate = flag('tintRate', false);
        return only({'style', 'paisa', 'tintRate'}) && _items.contains(style) && paisa != null && tintRate != null
            ? MemoBlock(MemoBlockType.items, style: style, paisa: paisa, tintRate: tintRate)
            : null;
      case 'summary':
        final totals = json['totals'] ?? 'box';
        final qr = json['qr'] ?? 'left';
        if (!only({'totals', 'qr'}) || !{'box', 'equals'}.contains(totals) || !{'left', 'none'}.contains(qr)) return null;
        return MemoBlock(MemoBlockType.summary, equals: totals == 'equals', qr: qr == 'left');
      case 'signatures':
        final qr = flag('qr', false);
        return only({'qr'}) && qr != null ? MemoBlock(MemoBlockType.signatures, qr: qr) : null;
      case 'warranty_card':
        return only({}) ? const MemoBlock(MemoBlockType.warrantyCard) : null;
      case 'notes':
        return only({}) ? const MemoBlock(MemoBlockType.notes) : null;
    }
    return null;
  }
}
