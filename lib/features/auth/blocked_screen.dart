import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/app_gate.dart';
import '../../core/providers.dart';
import '../../core/update/app_updater.dart';
import '../../l10n/l10n.dart';
import '../update/update_sheet.dart';

/// Full-screen notice when the app can't be used: update required,
/// maintenance, or a suspended account.
class BlockedScreen extends ConsumerStatefulWidget {
  const BlockedScreen({super.key});

  @override
  ConsumerState<BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends ConsumerState<BlockedScreen> {
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    // Too old to use the API: look up the release right away so the update
    // can start from here.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(appGateProvider).reason == GateReason.upgradeRequired && ref.read(apkInstallerProvider).supported) {
        ref.read(appUpdateProvider.notifier).check();
      }
    });
  }

  Future<void> _retry() async {
    setState(() => _checking = true);
    await ref.read(appGateProvider.notifier).check();
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final gate = ref.watch(appGateProvider);
    final device = ref.watch(deviceProfileProvider);
    final l10n = context.l10n;
    final updatePhase = ref.watch(appUpdateProvider.select((u) => u.phase));
    // A Play install (or a server without releases) falls back to the store link.
    final inAppUpdate = ref.read(apkInstallerProvider).supported &&
        updatePhase != UpdatePhase.managedByStore &&
        !(updatePhase == UpdatePhase.upToDate && gate.storeUrl != null);
    final (icon, title, body) = switch (gate.reason) {
      GateReason.upgradeRequired => (AppIcons.update, l10n.updateRequired, l10n.updateRequiredBody),
      GateReason.maintenance => (AppIcons.construction, l10n.backSoon, gate.message ?? l10n.maintenanceBody),
      GateReason.banned => (AppIcons.block, l10n.accountSuspended, gate.message ?? l10n.accountSuspendedBody),
      null => (AppIcons.checkCircle, '', ''),
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Insets.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(icon, size: 64, color: gate.reason == GateReason.banned ? context.status.danger : context.colors.primary),
                  const SizedBox(height: Insets.xl),
                  Text(title, textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: Insets.md),
                  Text(body, textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
                  if (gate.reason == GateReason.upgradeRequired) ...[
                    const SizedBox(height: Insets.md),
                    Text(
                      [l10n.installedVersion(device.appVersion), if (gate.latestVersion != null) l10n.needsVersion(gate.latestVersion!)].join(' · '),
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall,
                    ),
                  ],
                  const SizedBox(height: Insets.xxl),
                  // An important update: the whole update, with what's new,
                  // and no "Later". "Try again" below only re-reads the
                  // server, for when the requirement was lifted.
                  if (gate.reason == GateReason.upgradeRequired && inAppUpdate)
                    const UpdatePanel()
                  else if (gate.reason == GateReason.upgradeRequired)
                    FilledButton.icon(
                      onPressed: gate.storeUrl == null ? null : () => launchUrl(Uri.parse(gate.storeUrl!), mode: LaunchMode.externalApplication),
                      icon: const Icon(AppIcons.openExternal),
                      label: Text(gate.storeUrl == null ? l10n.updateFromStore : l10n.updateNow),
                    ),
                  if (gate.reason == GateReason.banned)
                    FilledButton(onPressed: () => ref.read(appGateProvider.notifier).acknowledgeBan(), child: Text(l10n.ok))
                  else ...[
                    const SizedBox(height: Insets.sm),
                    OutlinedButton.icon(
                      onPressed: _checking ? null : _retry,
                      icon: _checking
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(AppIcons.refresh),
                      label: Text(l10n.tryAgain),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
