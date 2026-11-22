import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/app_gate.dart';
import '../../core/update/app_updater.dart';
import '../../l10n/l10n.dart';
import 'update_sheet.dart';

/// The banner for a normal update, across the main tabs.
///
/// Updates come in two strengths (README "Publishing an update"):
///
/// * **Normal:** this banner. The shop can open it, or put it off with
///   "Later" ([AppGateController.updateSnooze], for that version), and the
///   app keeps working either way.
/// * **Important** (and every new major version, by default): the release
///   raises `minSupportedVersion`, the server answers older apps with 426, and
///   the app is blocked behind the full update screen (BlockedScreen), with
///   no way to skip it. That reaches copies installed before this banner
///   existed, too.
///
/// It sits around the tabs only, never over the till, a form or a sheet, and
/// like the offline bar it takes over the top safe area so the screens below
/// don't pad twice.
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.watch(appGateProvider);
    final installer = ref.read(apkInstallerProvider);
    final canUpdate = installer.supported || gate.storeUrl != null;
    final show = !gate.blocked && canUpdate && ref.read(appGateProvider.notifier).showUpdatePrompt;
    return Column(
      children: [
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.easeOut,
          child: show ? _Bar(version: gate.latestVersion ?? '') : const SizedBox(width: double.infinity),
        ),
        // Same structure either way, so the tabs below are never reparented.
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: show, child: child)),
      ],
    );
  }
}

class _Bar extends ConsumerWidget {
  const _Bar({required this.version});
  final String version;

  void _open(BuildContext context, WidgetRef ref) {
    if (ref.read(apkInstallerProvider).supported) {
      showUpdateSheet(context, ref);
      return;
    }
    final url = ref.read(appGateProvider).storeUrl;
    if (url != null) launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White status-bar icons over the green.
      value: heroOverlay,
      child: Material(
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [AppColors.brandDark, AppColors.brand, AppColors.brandBright]),
            // Sets it apart from Home's green header right below.
            border: Border(bottom: BorderSide(color: Color(0x33FFFFFF))),
          ),
          child: SafeArea(
            bottom: false,
            child: Semantics(
              container: true,
              liveRegion: true,
              child: InkWell(
                onTap: () => _open(context, ref),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.xs, Insets.xs),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), shape: BoxShape.circle),
                        child: const Icon(AppIcons.update, size: 15, color: Colors.white),
                      ),
                      const SizedBox(width: Insets.sm + 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.updateBannerTitle(version),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              l10n.updateBannerBody,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: Insets.sm),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.brandDark,
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: Insets.md),
                          textStyle: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        onPressed: () => _open(context, ref),
                        child: Text(l10n.update),
                      ),
                      IconButton(
                        tooltip: l10n.later,
                        onPressed: () => ref.read(appGateProvider.notifier).snoozeUpdate(),
                        icon: const Icon(AppIcons.close, size: 18, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
