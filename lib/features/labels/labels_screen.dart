import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/pdf/raster.dart';
import '../../core/print/bluetooth_printer.dart' show bluetoothPrintReadyProvider;
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../core/widgets/readable_width.dart';
import '../../l10n/l10n.dart';
import 'add_labels.dart';
import 'label_models.dart';
import 'label_pdf.dart';
import 'label_print.dart';

/// Barcode labels (NEXT_TASKS ৫৮): the shop's labels waiting to be printed,
/// what a label shows, the paper, and the sheet as it will come out. Both of
/// the owner's ways are here: gathering a few labels of many products to fill
/// a sheet, and as many as wanted of one.
class LabelsScreen extends ConsumerStatefulWidget {
  const LabelsScreen({super.key});

  @override
  ConsumerState<LabelsScreen> createState() => _LabelsScreenState();
}

class _LabelsScreenState extends ConsumerState<LabelsScreen> {
  /// Changed here and not yet answered by the server: shown at once.
  final _copies = <String, int>{};
  LabelSettings? _settings;
  final _waiting = <String, Timer>{};

  /// The place of the first label, on a sheet used before.
  int _from = 1;

  @override
  void dispose() {
    for (final timer in _waiting.values) {
      timer.cancel();
    }
    super.dispose();
  }

  /// Sends [send] once the changes pause, and the list is read again.
  void _later(String key, Future<void> Function() send, {required VoidCallback done}) {
    _waiting.remove(key)?.cancel();
    _waiting[key] = Timer(const Duration(milliseconds: 600), () async {
      _waiting.remove(key);
      try {
        await send();
        if (!mounted) return;
        ref.notifyChanged(['labels']);
        await ref.read(labelListProvider.future);
      } catch (error) {
        if (mounted) showError(context, error);
      }
      // Changed again meanwhile: that one is still on its way.
      if (mounted && !_waiting.containsKey(key)) setState(done);
    });
  }

  void _setCopies(LabelLine line, int copies) {
    setState(() => _copies[line.id] = copies);
    _later(
      line.id,
      () => ref.read(apiClientProvider).patch('/labels/lines/${line.id}', body: {'copies': copies}),
      done: () => _copies.remove(line.id),
    );
  }

  void _setSettings(LabelSettings settings) {
    setState(() {
      _settings = settings;
      if (_from > settings.sheet.perPage) _from = 1;
    });
    _later('settings', () => ref.read(apiClientProvider).put('/labels/settings', body: settings.toJson()), done: () => _settings = null);
  }

  Future<void> _remove(List<LabelLine> lines) async {
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).post('/labels/remove', body: {'ids': [for (final line in lines) line.id]}),
    );
    if (ok) ref.notifyChanged(['labels']);
  }

  Future<void> _addItem() async {
    final item = await pickItem(context, type: 'product', title: context.l10n.labelsAddItem);
    if (item != null && mounted) await showItemLabels(context, ref, item, onList: true);
  }

  Future<void> _print(LabelTarget target, List<LabelLine> shown, LabelSettings settings) async {
    final l10n = context.l10n;
    final lines = await runWithProgress(context, () => withCodes(ref, shown));
    if (lines == null || !mounted) return;
    final printed = await printLabels(context, ref, lines: lines, settings: settings, target: target, from: _from);
    if (!printed || !mounted) return;
    // Only what was printed: another phone may have added more meanwhile.
    final done = await confirmAction(context, title: l10n.labelsPrintedTitle, message: l10n.labelsPrintedBody, confirmLabel: l10n.labelsEmptyList);
    if (done && mounted) {
      setState(() => _from = 1);
      await _remove(shown);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(labelListProvider);
    final list = async.value;
    // On a computer the list and the sheet stand side by side.
    return ReadableWidth(
      maxWidth: 1120,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.labelsTitle)),
        body: list == null
            ? AsyncValueView<LabelList>(value: async, onRetry: () => ref.invalidate(labelListProvider), data: (_) => const SizedBox.shrink())
            : _page(context, list),
        bottomNavigationBar: list == null || list.lines.isEmpty ? null : _bar(context, list),
      ),
    );
  }

  List<LabelLine> _shown(LabelList list) => [for (final line in list.lines) line.copyWith(copies: _copies[line.id])];

  Widget _page(BuildContext context, LabelList list) {
    final settings = _settings ?? list.settings;
    final lines = _shown(list);
    final side = [_preview(context, lines, settings), _settingsCard(context, settings)];
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 900) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
          children: [..._list(context, lines, settings), if (lines.isNotEmpty) side.first, side.last],
        );
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl), children: _list(context, lines, settings)),
        ),
        SizedBox(
          width: math.min(480, box.maxWidth * 0.42),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(0, Insets.sm, Insets.lg, Insets.xxl),
            children: [if (lines.isNotEmpty) side.first, side.last],
          ),
        ),
      ]);
    });
  }

  List<Widget> _list(BuildContext context, List<LabelLine> lines, LabelSettings settings) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    return [
      Text(l10n.labelsHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
      const SizedBox(height: Insets.md),
      Wrap(spacing: Insets.sm, runSpacing: Insets.sm, children: [
        FilledButton.icon(icon: const Icon(AppIcons.add), label: Text(l10n.labelsAddItem), onPressed: _addItem),
        if (store?.can('purchase', 'read') ?? false)
          OutlinedButton.icon(icon: const Icon(AppIcons.purchase), label: Text(l10n.labelsFromPurchase), onPressed: () => showPurchaseLabels(context, ref)),
        OutlinedButton.icon(icon: const Icon(AppIcons.edit), label: Text(l10n.labelsTyped), onPressed: () => showTypedLabel(context, ref)),
      ]),
      const SizedBox(height: Insets.md),
      if (lines.isEmpty)
        EmptyState(icon: AppIcons.barcode, title: l10n.labelsEmpty, message: l10n.labelsEmptyBody)
      else
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Insets.xs),
          child: Column(children: [
            for (final (i, line) in lines.indexed) ...[
              if (i > 0) Divider(height: 1, indent: Insets.lg, endIndent: Insets.lg, color: context.palette.hairline),
              _line(context, line, settings),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () async {
                  if (await confirmAction(context, title: l10n.labelsEmptyList, message: l10n.labelsEmptyConfirm, confirmLabel: l10n.labelsEmptyList, destructive: true)) {
                    await _remove(lines);
                  }
                },
                child: Text(l10n.labelsEmptyList),
              ),
            ),
          ]),
        ),
    ];
  }

  Widget _line(BuildContext context, LabelLine line, LabelSettings settings) {
    final l10n = context.l10n;
    final warning = line.code == null
        ? l10n.labelsNoCode
        : !labelCodeOk(line.code!) || labelTooSmall(line.code, settings.sheet)
            ? l10n.labelsCodeTooLong
            : null;
    final details = [?line.variantLabel, if (line.price != null) '${formatMoney(line.price!)}${line.unit == null ? '' : ' / ${line.unit}'}', ?line.code];
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.sm, Insets.sm),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(line.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
            Text(details.join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            if (warning != null) Text(warning, style: context.text.bodySmall?.copyWith(color: context.status.warning)),
          ]),
        ),
        const SizedBox(width: Insets.sm),
        QtyStepper(value: line.copies.toDouble(), onChanged: (value) => _setCopies(line, value.ceil().clamp(1, LabelLine.maxCopies))),
        IconButton(tooltip: '${l10n.remove}: ${line.name}', icon: const Icon(AppIcons.close, size: 20), onPressed: () => _remove([line])),
      ]),
    );
  }

  // -- The sheet and its settings ----------------------------------------------

  Widget _preview(BuildContext context, List<LabelLine> lines, LabelSettings settings) => Padding(
        padding: const EdgeInsets.only(top: Insets.md, bottom: Insets.md),
        child: LabelSheetPreview(shop: ref.watch(storeProvider.select((store) => store?.name)) ?? '', lines: lines, settings: settings, from: _from),
      );

  String _paper(AppLocalizations l10n, LabelPaperKind kind, LabelSettings settings) => switch (kind) {
        LabelPaperKind.a4x24 => l10n.labelsPaperA4(formatNumber(24)),
        LabelPaperKind.a4x30 => l10n.labelsPaperA4(formatNumber(30)),
        LabelPaperKind.a4x40 => l10n.labelsPaperA4(formatNumber(40)),
        LabelPaperKind.a4x65 => l10n.labelsPaperA4Small(formatNumber(65)),
        LabelPaperKind.a4Custom => l10n.labelsPaperCustom,
        LabelPaperKind.roll50x25 => l10n.labelsPaperRoll('50 × 25'),
        LabelPaperKind.roll38x25 => l10n.labelsPaperRoll('38 × 25'),
      };

  Widget _settingsCard(BuildContext context, LabelSettings settings) {
    final l10n = context.l10n;
    final canEdit = ref.watch(storeProvider)?.can('items', 'update') ?? false;
    void Function(bool)? set(LabelSettings Function(bool) apply) => canEdit ? (on) => _setSettings(apply(on)) : null;
    final quiet = context.palette.muted;
    Widget count(IconData icon, String label, int value, int most, void Function(int) change, {bool enabled = true}) => SettingsRow(
          icon: icon,
          iconColor: quiet,
          title: label,
          trailing: IgnorePointer(
            ignoring: !enabled,
            child: QtyStepper(value: value.toDouble(), onChanged: (typed) => change(typed.ceil().clamp(1, most))),
          ),
        );
    final roll = settings.paper.isRoll;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SettingsSection(
        title: l10n.labelsPaperSection,
        padding: EdgeInsets.zero,
        children: [
          SettingsRow(
            icon: AppIcons.document,
            title: l10n.labelsPaper,
            subtitle: _paper(l10n, settings.paper, settings),
            onTap: !canEdit
                ? null
                : () async {
                    final picked = await pickOption<LabelPaperKind>(
                      context,
                      title: l10n.labelsPaper,
                      options: LabelPaperKind.values,
                      label: (kind) => _paper(l10n, kind, settings),
                      selected: settings.paper,
                    );
                    if (picked != null) _setSettings(settings.copyWith(paper: picked));
                  },
          ),
          if (settings.paper == LabelPaperKind.a4Custom) ...[
            count(AppIcons.arrowForward, l10n.labelsColumns, settings.columns, LabelSettings.maxColumns, (v) => _setSettings(settings.copyWith(columns: v)), enabled: canEdit),
            count(AppIcons.arrowDown, l10n.labelsRows, settings.rows, LabelSettings.maxRows, (v) => _setSettings(settings.copyWith(rows: v)), enabled: canEdit),
          ],
          if (!roll) ...[
            SettingsSwitchRow(icon: AppIcons.scissors, iconColor: quiet, title: l10n.labelsCutLines, value: settings.cutLines, onChanged: set((on) => settings.copyWith(cutLines: on))),
            count(AppIcons.pin, l10n.labelsFrom, _from, settings.sheet.perPage, (v) => setState(() => _from = v)),
          ],
        ],
      ),
      SettingsSection(
        title: l10n.labelsShows,
        padding: const EdgeInsets.only(top: Insets.lg),
        children: [
          SettingsSwitchRow(icon: AppIcons.store, iconColor: quiet, title: l10n.labelsShowShop, value: settings.showShop, onChanged: set((on) => settings.copyWith(showShop: on))),
          SettingsSwitchRow(icon: AppIcons.items, iconColor: quiet, title: l10n.labelsShowName, value: settings.showName, onChanged: set((on) => settings.copyWith(showName: on))),
          SettingsSwitchRow(icon: AppIcons.palette, iconColor: quiet, title: l10n.labelsShowVariant, value: settings.showVariant, onChanged: set((on) => settings.copyWith(showVariant: on))),
          SettingsSwitchRow(icon: AppIcons.cash, iconColor: quiet, title: l10n.labelsShowPrice, value: settings.showPrice, onChanged: set((on) => settings.copyWith(showPrice: on))),
          SettingsSwitchRow(icon: AppIcons.priceTag, iconColor: quiet, title: l10n.mrp, value: settings.showMrp, onChanged: set((on) => settings.copyWith(showMrp: on))),
          SettingsSwitchRow(icon: AppIcons.barcode, iconColor: quiet, title: l10n.labelsShowNumber, value: settings.showNumber, onChanged: set((on) => settings.copyWith(showNumber: on))),
          SettingsSwitchRow(icon: AppIcons.calendar, iconColor: quiet, title: l10n.labelsShowDate, value: settings.showDate, onChanged: set((on) => settings.copyWith(showDate: on))),
        ],
      ),
    ]);
  }

  // -- The bar at the foot -------------------------------------------------------

  Widget _bar(BuildContext context, LabelList list) {
    final l10n = context.l10n;
    final settings = _settings ?? list.settings;
    final lines = _shown(list);
    final total = lines.fold(0, (sum, line) => sum + line.copies);
    final sheet = settings.sheet;
    final roll = settings.paper.isRoll;
    final pages = sheet.pages(total, from: roll ? 1 : _from);
    final empty = roll ? 0 : sheet.empty(total, from: _from);
    final summary = [
      l10n.labelsTotal(formatNumber(total)),
      if (!roll) l10n.labelsPages(formatNumber(pages)),
      if (!roll) empty == 0 ? l10n.labelsNoneEmpty : l10n.labelsPlacesEmpty(formatNumber(empty)),
    ].join(' · ');
    return BottomActionBar(
      top: Row(children: [
        Expanded(child: Text(summary, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
        if (empty > 0)
          TextButton(
            onPressed: () {
              for (final (i, line) in filledUp(lines, empty).indexed) {
                if (line.copies != lines[i].copies) _setCopies(line, math.min(line.copies, LabelLine.maxCopies));
              }
            },
            child: Text(l10n.labelsFillPage),
          ),
      ]),
      child: Row(children: [
        Expanded(
          child: FilledButton.icon(icon: const Icon(AppIcons.print), label: Text(l10n.print), onPressed: () => _print(LabelTarget.printer, lines, settings)),
        ),
        if (ref.watch(bluetoothPrintReadyProvider)) ...[
          const SizedBox(width: Insets.sm),
          TonalIconButton(tooltip: l10n.labelsBluetooth, icon: AppIcons.bluetooth, onPressed: () => _print(LabelTarget.bluetooth, lines, settings)),
        ],
        const SizedBox(width: Insets.sm),
        TonalIconButton(tooltip: l10n.labelsPdf, icon: AppIcons.share, onPressed: () => _print(LabelTarget.pdf, lines, settings)),
      ]),
    );
  }
}

/// A sheet as it will come out of the printer, page by page.
class LabelSheetPreview extends StatefulWidget {
  const LabelSheetPreview({super.key, required this.shop, required this.lines, required this.settings, this.from = 1});

  final String shop;
  final List<LabelLine> lines;
  final LabelSettings settings;
  final int from;

  @override
  State<LabelSheetPreview> createState() => _LabelSheetPreviewState();
}

class _LabelSheetPreviewState extends State<LabelSheetPreview> {
  Uint8List? _image;
  Timer? _wait;
  int _page = 1;
  int _run = 0;

  int get _pages => widget.settings.sheet.pages(
        widget.lines.fold(0, (sum, line) => sum + line.copies),
        from: widget.settings.paper.isRoll ? 1 : widget.from,
      );

  static List<Object?> _what(LabelSheetPreview w) => [
        w.shop,
        w.from,
        ...w.settings.toJson().values,
        for (final line in w.lines) ...[line.name, line.variantLabel, line.price, line.mrp, line.code, line.copies, line.day],
      ];

  @override
  void initState() {
    super.initState();
    unawaited(_draw());
  }

  @override
  void didUpdateWidget(LabelSheetPreview old) {
    super.didUpdateWidget(old);
    if (listEquals(_what(old), _what(widget))) return;
    _page = _page.clamp(1, math.max(1, _pages));
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 350), () => unawaited(_draw()));
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  Future<void> _draw() async {
    final run = ++_run;
    try {
      final settings = widget.settings;
      final images = await rasterPages(
        buildLabelSheets(shop: widget.shop, lines: widget.lines, settings: settings, from: settings.paper.isRoll ? 1 : widget.from, onlyPage: _page),
        dpi: settings.paper.isRoll ? 300 : 130,
      );
      if (mounted && run == _run) setState(() => _image = images.firstOrNull);
    } catch (_) {
      // The list and the printing do not depend on this picture.
    }
  }

  void _go(int page) {
    setState(() => _page = page);
    unawaited(_draw());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sheet = widget.settings.sheet;
    final pages = math.max(1, _pages);
    final image = _image;
    return Column(children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: AspectRatio(
          aspectRatio: sheet.pageWidth / sheet.pageHeight,
          child: Semantics(
            image: true,
            label: l10n.labelsPreview,
            child: DecoratedBox(
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: context.palette.hairline), boxShadow: context.palette.cardShadow),
              child: image == null ? const SizedBox.expand() : Image.memory(image, fit: BoxFit.contain, gaplessPlayback: true, excludeFromSemantics: true),
            ),
          ),
        ),
      ),
      if (pages > 1)
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(tooltip: MaterialLocalizations.of(context).previousPageTooltip, icon: const Icon(AppIcons.chevronLeft), onPressed: _page > 1 ? () => _go(_page - 1) : null),
          Text(l10n.pdfPageOf(formatNumber(_page), formatNumber(pages)), style: context.text.bodyMedium),
          IconButton(tooltip: MaterialLocalizations.of(context).nextPageTooltip, icon: const Icon(AppIcons.chevronRight), onPressed: _page < pages ? () => _go(_page + 1) : null),
        ]),
    ]);
  }
}
