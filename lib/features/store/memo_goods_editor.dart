import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/memo_goods.dart';
import '../../core/models/models.dart';
import '../../core/shop_types.dart';
import '../../core/utils/money.dart' show formatNumber;
import '../../core/widgets/app_modal.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paged_list.dart' show SearchField;
import '../../l10n/l10n.dart';

/// One picture being edited, with the shop's own name for it.
class MemoGoodDraft {
  MemoGoodDraft(InvoiceGood good)
      : icon = good.icon,
        name = TextEditingController(text: good.name);

  final String icon;
  final TextEditingController name;

  /// Null for one a newer app picked: it is kept, and prints as its name.
  MemoGood? get picture => MemoGood.of(icon);

  /// As it prints; a name left empty prints the picture's own, in [words]
  /// (the memo's language).
  InvoiceGood? value(AppLocalizations words) {
    final typed = name.text.trim();
    final shown = typed.isNotEmpty ? typed : picture?.name(words);
    return shown == null ? null : InvoiceGood(icon, shown);
  }
}

/// Counts as the server does, where a Bangla joined letter is several.
final _nameLimit = TextInputFormatter.withFunction(
  (before, after) => after.text.length > InvoiceGood.maxName ? before : after,
);

/// What the shop sells in pictures, under the memo's heading (NEXT_TASKS ৫৫):
/// the chosen ones in print order, each with a name to change, and the
/// button that opens the whole set.
class MemoGoodsEditor extends StatelessWidget {
  const MemoGoodsEditor({super.key, required this.goods, required this.words, required this.type, required this.onChanged, this.ink, this.enabled = true});

  final List<MemoGoodDraft> goods;

  /// The memo's own language: a picture's name starts in it.
  final AppLocalizations words;

  /// The kind of shop, whose pictures are offered first.
  final ShopTypeId? type;

  /// The memo's ink, so the pictures look as they print.
  final Color? ink;

  /// Called with the new list, or the same one when a name was typed.
  final ValueChanged<List<MemoGoodDraft>> onChanged;
  final bool enabled;

  Future<void> _pick(BuildContext context) async {
    final picked = await pickMemoGoods(context, chosen: [for (final good in goods) good.icon], type: type);
    if (picked == null) return;
    final kept = {for (final good in goods) good.icon: good};
    onChanged([for (final icon in picked) kept[icon] ?? MemoGoodDraft(InvoiceGood(icon, MemoGood.of(icon)!.name(words)))]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final color = ink ?? context.colors.onSurface;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SettingTitle(l10n.memoGoods, style: context.text.labelLarge),
      const SizedBox(height: Insets.xs),
      Text(l10n.memoGoodsHelp, style: context.text.bodySmall),
      const SizedBox(height: Insets.sm),
      if (goods.isNotEmpty)
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: (from, to) {
            final next = [...goods];
            next.insert(to, next.removeAt(from));
            onChanged(next);
          },
          children: [
            for (final (i, good) in goods.indexed)
              Padding(
                key: ObjectKey(good),
                padding: const EdgeInsets.only(bottom: Insets.sm),
                child: Row(children: [
                  SizedBox(
                    width: 40,
                    child: good.picture == null ? null : MemoGoodPicture(good.picture!, size: 32, color: color),
                  ),
                  const SizedBox(width: Insets.sm),
                  Expanded(
                    child: TextField(
                      controller: good.name,
                      enabled: enabled,
                      inputFormatters: [_nameLimit],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: good.picture?.name(words),
                        semanticCounterText: '',
                      ),
                      onChanged: (_) => onChanged(goods),
                    ),
                  ),
                  if (enabled) ...[
                    IconButton(
                      tooltip: '${l10n.remove}: ${good.name.text}',
                      icon: const Icon(AppIcons.close),
                      onPressed: () => onChanged([...goods]..removeAt(i)),
                    ),
                    ReorderableDragStartListener(
                      index: i,
                      child: Padding(
                        padding: const EdgeInsets.all(Insets.sm),
                        child: Icon(AppIcons.sort, color: context.palette.subtle, semanticLabel: l10n.homeTilesMove),
                      ),
                    ),
                  ],
                ]),
              ),
          ],
        ),
      if (enabled)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(AppIcons.add),
            label: Text(goods.isEmpty ? l10n.memoGoodsPick : '${l10n.memoGoodsPick} · ${_count(l10n, goods.length)}'),
            onPressed: () => _pick(context),
          ),
        ),
    ]);
  }
}

String _count(AppLocalizations l10n, int count) => l10n.memoGoodsCount(formatNumber(count), formatNumber(InvoiceGood.max));

/// The whole set to pick from, this kind of shop's pictures first. Returns
/// the keys in the order they were picked, or null when closed unchanged.
Future<List<String>?> pickMemoGoods(BuildContext context, {required List<String> chosen, ShopTypeId? type}) => showAppModal<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _GoodsPicker(chosen: chosen, type: type),
    );

class _GoodsPicker extends StatefulWidget {
  const _GoodsPicker({required this.chosen, required this.type});

  final List<String> chosen;
  final ShopTypeId? type;

  @override
  State<_GoodsPicker> createState() => _GoodsPickerState();
}

class _GoodsPickerState extends State<_GoodsPicker> {
  late final List<String> _picked = [...widget.chosen];
  String _query = '';

  bool get _full => _picked.length >= InvoiceGood.max;

  void _toggle(MemoGood good) => setState(() {
        if (!_picked.remove(good.key) && !_full) _picked.add(good.key);
      });

  /// Each picture once: under the shop's own kind, else the first it is for.
  List<(String, List<MemoGood>)> _groups(AppLocalizations l10n) {
    final query = _query.toLowerCase();
    final found = [
      for (final good in MemoGood.all)
        if (query.isEmpty || good.bn.contains(query) || good.en.toLowerCase().contains(query) || good.key.contains(query)) good,
    ];
    final mine = widget.type;
    final order = [?mine, for (final type in ShopTypeId.values) if (type != mine) type];
    ShopTypeId home(MemoGood good) => good.types.contains(mine) ? mine! : good.types.firstOrNull ?? ShopTypeId.other;
    return [
      for (final type in order)
        if ([for (final good in found) if (home(good) == type) good] case final goods when goods.isNotEmpty)
          (
            type == mine && type != ShopTypeId.other ? l10n.memoDesignRecommended : ShopCatalog.type(type).name(l10n),
            goods,
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final groups = _groups(l10n);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
            child: Row(children: [
              Expanded(child: Text(l10n.memoGoodsPick, style: context.text.titleMedium)),
              Text(_count(l10n, _picked.length), style: context.text.labelLarge?.copyWith(color: context.palette.muted)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
            child: SearchField(voice: true, onChanged: (value) => setState(() => _query = value)),
          ),
          // Said where the next tap would go unheard.
          if (_full)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
              child: Text(l10n.memoGoodsFull(formatNumber(InvoiceGood.max)), style: context.text.bodySmall?.copyWith(color: context.status.warning)),
            ),
          Expanded(
            child: groups.isEmpty
                ? Center(child: Text(l10n.memoGoodsNone, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)))
                : ListView(
                    padding: const EdgeInsets.all(Insets.lg),
                    children: [
                      for (final (title, goods) in groups) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: Insets.sm),
                          child: Text(title, style: context.text.labelLarge?.copyWith(color: context.palette.muted)),
                        ),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 104,
                            mainAxisExtent: 60 + MediaQuery.textScalerOf(context).scale(34),
                            crossAxisSpacing: Insets.sm,
                            mainAxisSpacing: Insets.sm,
                          ),
                          itemCount: goods.length,
                          itemBuilder: (context, i) => _GoodTile(
                            good: goods[i],
                            picked: _picked.contains(goods[i].key),
                            onTap: _full && !_picked.contains(goods[i].key) ? null : () => _toggle(goods[i]),
                          ),
                        ),
                        const SizedBox(height: Insets.xl),
                      ],
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.lg),
            child: FilledButton(onPressed: () => Navigator.of(context).pop(_picked), child: Text(l10n.done)),
          ),
        ]),
      ),
    );
  }
}

class _GoodTile extends StatelessWidget {
  const _GoodTile({required this.good, required this.picked, required this.onTap});

  final MemoGood good;
  final bool picked;

  /// Null once the row is full.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.primary;
    final name = good.name(context.l10n);
    return Semantics(
      button: true,
      selected: picked,
      enabled: onTap != null,
      label: name,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Material(
          color: picked ? accent.withValues(alpha: 0.12) : context.palette.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.md),
            side: BorderSide(color: picked ? accent : context.palette.hairline, width: picked ? 1.6 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
              child: Column(children: [
                MemoGoodPicture(good, size: 38, color: picked ? accent : context.colors.onSurface),
                const SizedBox(height: 6),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall?.copyWith(height: 1.2, color: picked ? accent : null, fontWeight: picked ? FontWeight.w700 : null),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
