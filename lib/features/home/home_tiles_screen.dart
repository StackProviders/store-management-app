import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/features.dart' show FeatureGroup;
import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/readable_width.dart';
import '../../core/widgets/tile_grid.dart';
import '../../l10n/l10n.dart';
import 'home_tiles.dart';

/// Which buttons Home shows and in what order (NEXT_TASKS ৩১, ৫৭), on this
/// phone and for this shop. On top the buttons as Home has them, to drag into
/// place; below everything the shop can open, with a tick for what is on
/// Home. Each change is kept at once.
class HomeTilesScreen extends ConsumerWidget {
  const HomeTilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    if (store == null) return const Scaffold(body: SizedBox.shrink());
    final chosen = ref.watch(homeTilesProvider);
    final shown = HomeTile.forStore(l10n, store, chosen: chosen);
    final ids = [for (final tile in shown) tile.id];
    final all = HomeTile.all(l10n, store);
    final full = shown.length >= HomeTile.most;
    final tiles = ref.read(homeTilesProvider.notifier);

    void remove(HomeTile tile) => shown.length == 1 ? showInfo(context, l10n.homeTilesKeepOne) : tiles.remove(ids, tile.id);

    void toggle(HomeTile tile) {
      if (ids.contains(tile.id)) return remove(tile);
      if (full) return showInfo(context, l10n.homeTilesFull(formatNumber(shown.length)));
      tiles.add(ids, tile.id);
    }

    final home = [
      Text(
        Theme.of(context).platform.hasMouse ? l10n.homeTilesHelpMouse : l10n.homeTilesHelp,
        style: context.text.bodySmall?.copyWith(color: context.palette.muted),
      ),
      const SizedBox(height: Insets.md),
      _HomeGrid(tiles: shown, onRemove: remove, onArranged: (order) => tiles.arrange(ids, order)),
    ];
    final list = [
      for (final group in FeatureGroup.values)
        SettingsSection(
          title: group.label(l10n),
          padding: const EdgeInsets.only(top: Insets.xl),
          children: [
            for (final tile in all)
              if (tile.group == group)
                SettingsRow(
                  icon: tile.icon,
                  iconColor: tile.color(context),
                  title: tile.label,
                  subtitle: tile.line,
                  trailing: Checkbox(
                    value: ids.contains(tile.id),
                    semanticLabel: tile.label,
                    onChanged: full && !ids.contains(tile.id) ? null : (_) => toggle(tile),
                  ),
                  onTap: () => toggle(tile),
                ),
          ],
        ),
    ];

    return ReadableWidth(
      maxWidth: 1120,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.homeTilesTitle),
          actions: [
            if (chosen != null) TextButton(onPressed: () => tiles.set(null), child: Text(l10n.homeTilesReset)),
          ],
        ),
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // In sight however far down the list one is: why a box can't be
          // ticked is said before it is tried.
          _Room(count: shown.length),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              const edge = EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.xxl);
              if (box.maxWidth < 900) return ListView(padding: edge, children: [...home, ...list]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: box.maxWidth * 0.45, child: ListView(padding: edge, children: home)),
                Expanded(child: ListView(padding: edge.copyWith(left: 0, top: 0), children: list)),
              ]);
            }),
          ),
        ]),
      ),
    );
  }
}

extension on TargetPlatform {
  bool get hasMouse => this == TargetPlatform.windows || this == TargetPlatform.macOS || this == TargetPlatform.linux;
}

/// How many buttons there are, and how many more there is room for.
class _Room extends StatelessWidget {
  const _Room({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final full = count >= HomeTile.most;
    final tone = full ? context.status.warning : context.colors.primary;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Insets.lg),
      padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.sm),
      decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(Radii.md)),
      child: Semantics(
        liveRegion: true,
        child: Text(
          full ? l10n.homeTilesFull(formatNumber(count)) : l10n.homeTilesLeft(formatNumber(count), formatNumber(HomeTile.most - count)),
          style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Home's grid with its buttons to drag: at once with a mouse, after a short
/// hold with a finger, so the page still scrolls. The others make room while
/// one is carried over them. "আরও" is always the last.
class _HomeGrid extends StatefulWidget {
  const _HomeGrid({required this.tiles, required this.onRemove, required this.onArranged});

  final List<HomeTile> tiles;
  final ValueChanged<HomeTile> onRemove;
  final ValueChanged<List<String>> onArranged;

  @override
  State<_HomeGrid> createState() => _HomeGridState();
}

class _HomeGridState extends State<_HomeGrid> {
  final _area = GlobalKey();
  late List<HomeTile> _order = widget.tiles;
  String? _carried;

  @override
  void didUpdateWidget(_HomeGrid old) {
    super.didUpdateWidget(old);
    if (_carried == null) _order = widget.tiles;
  }

  /// [id] goes to [place]; the ones between move up by one.
  void _move(String id, int place) {
    final from = _order.indexWhere((tile) => tile.id == id);
    if (from < 0 || place < 0 || place >= _order.length || place == from) return;
    final next = [..._order];
    next.insert(place, next.removeAt(from));
    setState(() => _order = next);
  }

  void _keep() => widget.onArranged([for (final tile in _order) tile.id]);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = TileGrid.gap;
    return LayoutBuilder(builder: (context, box) {
      final count = _order.length + 1;
      final columns = TileGrid.columns(context, box.maxWidth, count, phoneColumns: HomeTile.phoneColumns(_order.length));
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      final labels = [for (final tile in _order) tile.label, l10n.tileMore];
      final fit = LabelFit.of(context, labels, room: width - MenuTile.sidePadding * 2, style: MenuTile.labelStyle(context));
      final height = MenuTile.height(context, fit, labels, width);
      final rows = (count / columns).ceil();

      Widget cell(Widget child) => SizedBox(width: width, height: height, child: TileCell(width: width, label: fit, child: child));
      Widget face(IconData icon, Color color, String label) => cell(IgnorePointer(child: ExcludeSemantics(child: MenuTile(icon: icon, color: color, label: label, onTap: () {}))));
      Widget placed(Key key, int place, Widget child) => AnimatedPositioned(
            key: key,
            duration: Motion.fast,
            curve: Curves.easeOut,
            left: place % columns * (width + gap),
            top: place ~/ columns * (height + gap),
            child: child,
          );

      /// The place under a pointer; "আরও" keeps its own.
      int placeAt(Offset global) {
        final at = (_area.currentContext!.findRenderObject()! as RenderBox).globalToLocal(global);
        final column = (at.dx / (width + gap)).floor().clamp(0, columns - 1);
        final row = (at.dy / (height + gap)).floor().clamp(0, rows - 1);
        return math.min(row * columns + column, _order.length - 1);
      }

      Widget button(HomeTile tile, int place) {
        final look = face(tile.icon, tile.color(context), tile.label);
        Widget draggable(Widget child, {required bool mouse}) => _TileDraggable(
              data: tile.id,
              mouse: mouse,
              onStart: () {
                HapticFeedback.selectionClick();
                setState(() => _carried = tile.id);
              },
              onMoved: (at) => _move(tile.id, placeAt(at)),
              onEnd: () {
                if (_carried == null) return;
                setState(() => _carried = null);
                _keep();
              },
              feedback: Transform.scale(scale: 1.06, child: look),
              child: child,
            );
        return Semantics(
          container: true,
          label: tile.label,
          customSemanticsActions: {
            if (place > 0)
              CustomSemanticsAction(label: WidgetsLocalizations.of(context).reorderItemLeft): () {
                _move(tile.id, place - 1);
                _keep();
              },
            if (place < _order.length - 1)
              CustomSemanticsAction(label: WidgetsLocalizations.of(context).reorderItemRight): () {
                _move(tile.id, place + 1);
                _keep();
              },
          },
          // Two, because only the kind of pointer tells them apart: a touch
          // laptop has both.
          child: draggable(
            mouse: false,
            draggable(
              mouse: true,
              Opacity(
                opacity: _carried == tile.id ? 0.25 : 1,
                child: Stack(children: [
                  look,
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: IconButton(
                      tooltip: l10n.remove,
                      onPressed: () => widget.onRemove(tile),
                      // In the corner, clear of the icon, with room around it
                      // for a finger.
                      padding: const EdgeInsets.all(5),
                      alignment: AlignmentDirectional.topEnd,
                      constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                      style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      icon: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: context.colors.surfaceContainerHighest),
                        child: Icon(AppIcons.close, size: 12, color: context.colors.onSurface),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );
      }

      return SizedBox(
        key: _area,
        height: rows * height + (rows - 1) * gap,
        child: Stack(clipBehavior: Clip.none, children: [
          for (final (i, tile) in _order.indexed) placed(ValueKey(tile.id), i, button(tile, i)),
          placed(const ValueKey('more'), _order.length, Opacity(opacity: 0.5, child: face(AppIcons.moreGrid, context.colors.onSurfaceVariant, l10n.tileMore))),
        ]),
      );
    });
  }
}

/// A [Draggable] for one kind of pointer: a mouse carries at once, a finger
/// after a short hold.
class _TileDraggable extends Draggable<String> {
  _TileDraggable({
    required String super.data,
    required this.mouse,
    required VoidCallback onStart,
    required ValueChanged<Offset> onMoved,
    required VoidCallback onEnd,
    required super.feedback,
    required super.child,
  }) : super(
          maxSimultaneousDrags: 1,
          hitTestBehavior: HitTestBehavior.opaque,
          onDragStarted: onStart,
          onDragUpdate: (details) => onMoved(details.globalPosition),
          onDragEnd: (_) => onEnd(),
        );

  final bool mouse;

  static const _hold = Duration(milliseconds: 220);

  @override
  MultiDragGestureRecognizer createRecognizer(GestureMultiDragStartCallback onStart) => mouse
      ? (ImmediateMultiDragGestureRecognizer(supportedDevices: const {PointerDeviceKind.mouse})..onStart = onStart)
      : (DelayedMultiDragGestureRecognizer(delay: _hold, supportedDevices: {...PointerDeviceKind.values}..remove(PointerDeviceKind.mouse))..onStart = onStart);
}
