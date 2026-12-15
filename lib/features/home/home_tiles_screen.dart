import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import 'home_tiles.dart';

/// Which buttons Home shows and in what order (NEXT_TASKS ৩১), on this phone
/// and for this shop. Each change is kept at once.
class HomeTilesScreen extends ConsumerWidget {
  const HomeTilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    if (store == null) return const Scaffold(body: SizedBox.shrink());
    final chosen = ref.watch(homeTilesProvider);
    final shown = HomeTile.forStore(store, chosen: chosen);
    final rest = [for (final tile in HomeTile.all) if (tile.allowedFor(store) && !shown.contains(tile)) tile];

    void keep(List<HomeTile> tiles) => ref.read(homeTilesProvider.notifier).set([for (final tile in tiles) tile.id]);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.homeTilesTitle),
        actions: [
          if (chosen != null)
            TextButton(onPressed: () => ref.read(homeTilesProvider.notifier).set(null), child: Text(l10n.homeTilesReset)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
        children: [
          Text(l10n.homeTilesHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
          const SizedBox(height: Insets.md),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.xs),
            child: ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (from, to) {
                final next = [...shown];
                next.insert(to, next.removeAt(from));
                keep(next);
              },
              children: [
                for (final (i, tile) in shown.indexed)
                  ListTile(
                    key: ValueKey(tile.id),
                    leading: IconTile(tile.icon, color: tile.color(context), size: 36),
                    title: Text(tile.label(l10n)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: l10n.remove,
                        icon: const Icon(AppIcons.close),
                        onPressed: () => shown.length == 1 ? showInfo(context, l10n.homeTilesKeepOne) : keep([...shown]..removeAt(i)),
                      ),
                      ReorderableDragStartListener(
                        index: i,
                        child: Padding(
                          padding: const EdgeInsets.all(Insets.sm),
                          child: Icon(AppIcons.sort, color: context.palette.subtle, semanticLabel: l10n.homeTilesMove),
                        ),
                      ),
                    ]),
                  ),
              ],
            ),
          ),
          if (rest.isNotEmpty)
            SettingsSection(
              title: l10n.homeTilesMore,
              padding: const EdgeInsets.only(top: Insets.xl),
              children: [
                for (final tile in rest)
                  SettingsRow(
                    icon: tile.icon,
                    iconColor: tile.color(context),
                    title: tile.label(l10n),
                    trailing: Icon(AppIcons.add, color: context.colors.primary),
                    onTap: () => keep([...shown, tile]),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
