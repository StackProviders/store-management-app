import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../app_gate.dart';

/// Wraps the whole app: a slim persistent bar above every screen while the
/// device is offline (docs/UI_UX.md §6). It takes over the top safe-area
/// inset so app bars below don't pad twice.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineProvider).value ?? true;
    if (online) return child;
    return Column(
      children: [
        Material(
          color: context.colors.inverseSurface,
          child: SafeArea(
            bottom: false,
            child: Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.cloud_off_rounded, size: 16, color: context.colors.onInverseSurface),
                    const SizedBox(width: Insets.sm),
                    Expanded(
                      child: Text(
                        context.l10n.offlineBanner,
                        style: context.text.labelMedium?.copyWith(color: context.colors.onInverseSurface),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
      ],
    );
  }
}
