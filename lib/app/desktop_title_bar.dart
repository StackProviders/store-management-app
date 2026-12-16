import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_prefs.dart';
import '../core/providers.dart';
import '../core/sync/live_sync.dart';
import '../core/widgets/common.dart';
import '../features/notifications/notifications_screen.dart';
import '../l10n/l10n.dart';
import '../core/utils/money.dart';
import 'keyboard_shortcuts.dart';
import 'theme.dart';

/// Preview only: which look the bar wears (0 calm, 1 brand green).
final titleBarStyle = ValueNotifier<int>(0);

/// The window's own bar on a computer, in place of Windows': the shop, back
/// and refresh, search in the middle, and what is wanted from any page.
class DesktopTitleBar extends ConsumerWidget {
  const DesktopTitleBar({super.key, required this.router});
  final GoRouter router;
  static const height = 48.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ValueListenableBuilder<int>(
        valueListenable: titleBarStyle,
        builder: (context, style, _) => _bar(context, ref, style == 1),
      );

  Widget _bar(BuildContext context, WidgetRef ref, bool green) {
    final palette = context.palette;
    final l10n = context.l10n;
    final session = ref.watch(sessionProvider);
    final store = session.activeStore;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final live = ref.watch(liveSyncProvider).connected;
    final ink = green ? Colors.white : context.colors.onSurface;
    final muted = green ? Colors.white.withValues(alpha: 0.85) : palette.muted;
    Widget button(IconData icon, VoidCallback? onTap, {int badge = 0, Color? color}) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.sm),
          hoverColor: green ? Colors.white.withValues(alpha: 0.14) : null,
          child: SizedBox(
            width: 38,
            height: 36,
            child: Stack(alignment: Alignment.center, children: [
              Icon(icon, size: 19, color: onTap == null ? muted.withValues(alpha: 0.4) : (color ?? muted)),
              if (badge > 0)
                Positioned(
                  top: 2,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: context.status.danger, borderRadius: BorderRadius.circular(99)),
                    child: Text(formatNumber(badge), style: context.text.labelSmall?.copyWith(color: context.isDark ? Colors.black : Colors.white, fontSize: 10, height: 1.2)),
                  ),
                ),
            ]),
          ),
        );
    final search = InkWell(
      onTap: () => router.push('/search'),
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Container(
        height: 34,
        decoration: BoxDecoration(
          color: green ? Colors.white.withValues(alpha: 0.16) : palette.canvas,
          borderRadius: BorderRadius.circular(Radii.sm),
          border: Border.all(color: green ? Colors.white.withValues(alpha: 0.25) : palette.hairline),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(children: [
          Icon(AppIcons.search, size: 16, color: muted),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text('পণ্য, মেমো, কাস্টমার বা সেটিং খুঁজুন',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: green ? Colors.white.withValues(alpha: 0.85) : palette.muted, fontSize: 13)),
          ),
          KeyCap('Ctrl K', onHero: green),
        ]),
      ),
    );
    Widget caption(IconData icon, {double size = 10}) => SizedBox(width: 46, height: height, child: Icon(icon, size: size, color: ink));
    return Material(
      color: green ? null : palette.card,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: green ? palette.hero : null,
          border: Border(bottom: BorderSide(color: green ? Colors.transparent : palette.hairline)),
        ),
        child: Stack(children: [
          Row(children: [
            const SizedBox(width: 14),
            ClipRRect(borderRadius: BorderRadius.circular(7), child: Image.asset('assets/branding/logo.png', width: 26, height: 26)),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => router.push('/stores/switch'),
              borderRadius: BorderRadius.circular(Radii.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Row(children: [
                  Text(store?.name ?? l10n.appTitle, style: context.text.titleSmall?.copyWith(color: ink, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 6),
                  Icon(AppIcons.caretUpDown, size: 14, color: muted),
                ]),
              ),
            ),
            const SizedBox(width: 6),
            button(AppIcons.arrowBack, router.canPop() ? () => router.routerDelegate.popRoute() : null),
            button(AppIcons.refresh, () {}),
            const Spacer(),
            Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: live ? (green ? AppColors.mint : context.status.success) : context.status.warning)),
            const SizedBox(width: 6),
            Text(live ? 'অনলাইন' : 'অফলাইন', style: context.text.labelMedium?.copyWith(color: muted)),
            const SizedBox(width: 10),
            button(context.isDark ? AppIcons.sun : AppIcons.moon, () => ref.read(themeModeProvider.notifier).set(context.isDark ? ThemeMode.light : ThemeMode.dark)),
            button(AppIcons.help, () {
              final c = router.routerDelegate.navigatorKey.currentContext;
              if (c != null) showKeyboardShortcuts(c, canSell: true);
            }),
            button(AppIcons.bell, () => router.go('/notifications'), badge: unread),
            button(AppIcons.settings, () => router.go('/settings')),
            const SizedBox(width: 4),
            InkWell(
              onTap: () => router.go('/more'),
              customBorder: const CircleBorder(),
              child: green
                  ? Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.5))),
                      child: AppAvatar(imageUrl: session.user?.image, label: session.user?.name ?? '?', size: 28, glass: true),
                    )
                  : AppAvatar(imageUrl: session.user?.image, label: session.user?.name ?? '?', size: 30),
            ),
            const SizedBox(width: 8),
            Container(width: 1, height: 20, color: green ? Colors.white24 : palette.hairline),
            caption(const IconData(0xe921, fontFamily: 'Segoe Fluent Icons')),
            caption(const IconData(0xe922, fontFamily: 'Segoe Fluent Icons')),
            caption(const IconData(0xe8bb, fontFamily: 'Segoe Fluent Icons')),
          ]),
          Align(child: SizedBox(width: 400, child: search)),
        ]),
      ),
    );
  }
}
