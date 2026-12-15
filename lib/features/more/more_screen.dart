import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/features.dart';
import '../../app/menu.dart';
import '../../app/settings_index.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/print/bluetooth_printer.dart' show bluetoothPrintingSupportedProvider;
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart' show SearchField;
import '../../core/widgets/readable_width.dart';
import '../../core/widgets/tile_grid.dart';
import '../../l10n/l10n.dart';
import '../account/account_screens.dart';
import '../sales/unsent_screens.dart' show guardSignOut;
import '../store/store_screens.dart';

/// Everything not on the bottom bar, on about one screen (docs/UI_UX.md §3):
/// who you are and in which store, the pages as tiles (Business; Tools and
/// team), then Settings as three rows (Store, App, Account) that each hold
/// the pages they name, and Sign out.
///
/// Under the profile card, one search for every feature and every single setting, down to one
/// switch (NEXT_TASKS ২৮). It finds no data: items, memos and people have the
/// search of their own pages.
class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  String _find = '';

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final l10n = context.l10n;
    final groups = appMenu(context, ref);
    final store = ref.watch(storeProvider);

    return ReadableWidth(
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.navMore, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          actions: const [NotificationBell(), SizedBox(width: Insets.lg)],
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, tabScrollInset(context)),
          children: [
            // Who and where first, then the search, then the pages (the owner's order).
            if (session.user != null) const FadeSlideIn(child: _ProfileCard()),
            if (store != null)
              Padding(
                padding: const EdgeInsets.only(top: Insets.md),
                child: SearchField(voice: true, hint: l10n.findSettingOrFeature, onChanged: (v) => setState(() => _find = v)),
              ),
            if (store != null && _find.trim().isNotEmpty)
              _Found(entries: searchApp(l10n, store, _find, bluetooth: ref.watch(bluetoothPrintingSupportedProvider)), query: _find.trim())
            else ...[
              for (final (g, group) in groups.indexed)
                if (group.settings)
                  FadeSlideIn(
                    index: g + 1,
                    child: SettingsSection(
                      title: group.label,
                      padding: const EdgeInsets.only(top: Insets.xl),
                      children: [
                        for (final entry in group.entries)
                          SettingsRow(
                            icon: entry.icon,
                            iconColor: entry.color,
                            title: entry.label,
                            subtitle: entry.hint,
                            onTap: () => context.push(entry.route),
                          ),
                      ],
                    ),
                  )
                else ...[
                  SectionLabel(group.label, padding: const EdgeInsets.fromLTRB(Insets.xs, Insets.xl, Insets.xs, Insets.sm)),
                  // Unbalanced, so the tiles of both grids are one width and
                  // line up down the page, and their names one size.
                  TileGrid(
                    balance: false,
                    labels: [for (final entry in group.entries) entry.label],
                    sizeWith: [
                      for (final g in groups)
                        if (!g.settings) ...[for (final entry in g.entries) entry.label],
                    ],
                    tiles: [
                      for (final entry in group.entries)
                        MenuTile(
                          icon: entry.icon,
                          color: entry.color,
                          label: entry.label,
                          badge: entry.badge,
                          onTap: () => context.push(entry.route),
                        ),
                    ],
                  ),
                ],
              const SizedBox(height: Insets.lg),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                child: SettingsRow(
                  icon: AppIcons.logout,
                  destructive: true,
                  title: l10n.signOut,
                  trailing: const SizedBox.shrink(),
                  onTap: () async {
                    // Memos still on the phone go first (plan step 4খ).
                    if (!await guardSignOut(context, ref) || !context.mounted) return;
                    final ok = await confirmAction(context, title: l10n.signOutThisDevice, confirmLabel: l10n.signOut, destructive: true);
                    if (ok) await signOutEverywhere(ref);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What More's search found, each marked a setting or a feature; a tap opens
/// the page, at the setting itself where it is one.
class _Found extends ConsumerWidget {
  const _Found({required this.entries, required this.query});
  final List<AppFeature> entries;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    if (entries.isEmpty) return EmptyState(icon: AppIcons.searchOff, title: l10n.noSettingOrFeature(query));
    return SettingsSection(
      padding: const EdgeInsets.only(top: Insets.md),
      children: [
        for (final entry in entries)
          SettingsRow(
            icon: entry.icon,
            iconColor: entry.isSetting ? context.palette.muted : context.colors.primary,
            title: entry.title,
            subtitle: entry.page ?? entry.line,
            trailing: StatusChip(
              entry.isSetting ? 'setting' : 'feature',
              label: entry.isSetting ? l10n.foundSetting : l10n.foundFeature,
              tone: entry.isSetting ? Tone.neutral : Tone.info,
              dense: true,
            ),
            onTap: () => openFeature(context, ref, entry),
          ),
      ],
    );
  }
}

/// Who is signed in, their role and the store, in one compact card: a tap
/// opens Account, "Switch" the store picker.
class _ProfileCard extends ConsumerWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final store = ref.watch(storeProvider);
    final user = session.user!;
    final l10n = context.l10n;
    final where = [if (store != null) roleLabel(store.role), ?session.activeStore?.name].join(' · ');
    final switchStore = InfoPill(
      icon: AppIcons.swap,
      label: l10n.switchStore,
      color: AppColors.brandDeep,
      background: Colors.white,
      onTap: () => context.push('/stores/switch'),
    );
    final who = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          user.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        if (where.isNotEmpty)
          Text(
            where,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
          ),
      ],
    );
    // Large text: "Switch" goes under the name instead of squeezing it.
    final stacked = context.textScale > 1.3;
    return Pressable(
      onTap: () => context.push('/account'),
      child: HeroCard(
        padding: const EdgeInsets.all(Insets.lg),
        radius: Radii.lg + 4,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppAvatar(imageUrl: user.image, label: user.name, size: 48, glass: true),
                const SizedBox(width: Insets.md),
                Expanded(child: who),
                if (!stacked) ...[const SizedBox(width: Insets.sm), switchStore],
              ],
            ),
            if (stacked) ...[const SizedBox(height: Insets.md), switchStore],
          ],
        ),
      ),
    );
  }
}
