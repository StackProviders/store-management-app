import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/menu.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/readable_width.dart';
import '../../l10n/l10n.dart';
import '../account/account_screens.dart';
import '../store/store_screens.dart';

/// Everything not on the bottom bar, grouped like the web sidebar, styled as
/// a settings hub: profile card, then colored icon rows per group. On the
/// phone Parties lives here too, since its tab gave way to Sell.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final session = ref.watch(sessionProvider);
    final device = ref.watch(deviceProfileProvider);
    final l10n = context.l10n;
    final s = context.status;
    // The desktop sidebar already lists Parties next to Sales and Items.
    final visibleGroups = appMenu(context, ref, withParties: !context.isExpanded);

    return ReadableWidth(child: Scaffold(
      appBar: AppBar(
        title: Text(l10n.navMore, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        actions: const [NotificationBell(), SizedBox(width: Insets.lg)],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, tabScrollInset(context)),
        children: [
          if (session.user != null)
            FadeSlideIn(
              child: Pressable(
                onTap: () => context.push('/account'),
                child: HeroCard(
                  padding: const EdgeInsets.all(Insets.lg),
                  radius: Radii.lg + 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AppAvatar(imageUrl: session.user!.image, label: session.user!.name, size: 56, glass: true),
                          const SizedBox(width: Insets.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  session.user!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  session.user!.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
                                ),
                              ],
                            ),
                          ),
                          Icon(AppIcons.chevronRight, color: Colors.white.withValues(alpha: 0.8), size: 18),
                        ],
                      ),
                      const SizedBox(height: Insets.lg),
                      Builder(builder: (context) {
                        final role = store == null
                            ? null
                            : InfoPill(
                                icon: AppIcons.shieldStar,
                                label: roleLabel(store.role),
                                color: Colors.white,
                                background: Colors.white.withValues(alpha: 0.16),
                              );
                        final storeName = InfoPill(
                          icon: AppIcons.store,
                          label: session.activeStore?.name ?? '',
                          color: Colors.white,
                          background: Colors.white.withValues(alpha: 0.16),
                        );
                        final switchStore = InfoPill(
                          icon: AppIcons.swap,
                          label: l10n.switchStore,
                          color: AppColors.brandDeep,
                          background: Colors.white,
                          onTap: () => context.push('/stores/switch'),
                        );
                        // Large text on a small phone: the three pills no
                        // longer fit one line, so they wrap instead of
                        // running off the card.
                        if (context.textScale > 1.3) {
                          return Wrap(spacing: Insets.sm, runSpacing: Insets.sm, children: [?role, storeName, switchStore]);
                        }
                        return Row(
                          children: [
                            if (role != null) ...[role, const SizedBox(width: Insets.sm)],
                            // The store name takes whatever is left rather than
                            // being squeezed to "Shaki…" by a spacer.
                            Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: storeName)),
                            const SizedBox(width: Insets.sm),
                            switchStore,
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          for (var g = 0; g < visibleGroups.length; g++) ...[
            SectionLabel(visibleGroups[g].label, padding: const EdgeInsets.fromLTRB(Insets.xs, Insets.xl, Insets.xs, Insets.sm)),
            FadeSlideIn(
              index: g + 1,
              child: AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                child: Column(children: [
                  for (final (i, entry) in visibleGroups[g].entries.indexed) ...[
                    if (i > 0) Divider(indent: 64, endIndent: Insets.lg, color: context.palette.hairline),
                    _MoreRow(entry: entry),
                  ],
                ]),
              ),
            ),
          ],
          const SizedBox(height: Insets.xl),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.xs),
            child: ListTile(
              leading: IconTile(AppIcons.logout, color: s.danger, size: 36),
              title: Text(l10n.signOut, style: context.text.titleSmall?.copyWith(color: s.danger, fontWeight: FontWeight.w700)),
              onTap: () async {
                final ok = await confirmAction(context, title: l10n.signOutThisDevice, confirmLabel: l10n.signOut, destructive: true);
                if (ok) await signOutEverywhere(ref);
              },
            ),
          ),
          const SizedBox(height: Insets.lg),
          Center(
            child: Text(
              '${l10n.appTitle} · ${l10n.appVersionShort(device.appVersion)}',
              style: context.text.labelSmall?.copyWith(color: context.palette.subtle),
            ),
          ),
        ],
      ),
    ));
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.entry});
  final MenuEntry entry;

  @override
  Widget build(BuildContext context) {
    final badge = entry.badge;
    return ListTile(
      leading: IconTile(entry.icon, color: entry.color, size: 36),
      title: Text(entry.label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: context.status.danger, borderRadius: BorderRadius.circular(999)),
              child: Text('$badge', style: context.text.labelSmall?.copyWith(color: Colors.white)),
            ),
          const SizedBox(width: Insets.xs),
          Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
        ],
      ),
      onTap: () => context.push(entry.route),
    );
  }
}
