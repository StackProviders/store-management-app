import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../app_gate.dart';
import '../sync/live_sync.dart';
import '../utils/dates.dart';

/// Wraps the whole app: a slim persistent bar above every screen while the
/// device is offline, or online but unable to reach the server (screens then
/// show their last saved copy; docs/UI_UX.md §6). It takes over the top
/// safe-area inset so app bars below don't pad twice.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineProvider).value ?? true;
    final savedAt = ref.watch(offlineDataProvider);
    final show = !online || savedAt != null;
    final message = !online || savedAt == null ? context.l10n.offlineBanner : context.l10n.serverUnreachable(timeAgo(savedAt));
    return Column(
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          child: !show
              ? const SizedBox(width: double.infinity)
              : Material(
                  color: const Color(0xFF1C1917),
                  child: SafeArea(
                    bottom: false,
                    child: Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 7),
                        child: Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: AppColors.warningDark.withValues(alpha: 0.2), shape: BoxShape.circle),
                              child: const Icon(AppIcons.cloudOff, size: 13, color: AppColors.warningDark),
                            ),
                            const SizedBox(width: Insets.sm),
                            Expanded(
                              child: Text(
                                message,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        // Same widget structure either way, so the app below is never reparented.
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: show, child: child)),
      ],
    );
  }
}
