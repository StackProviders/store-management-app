import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/app_gate.dart';
import '../../core/providers.dart';
import '../../l10n/l10n.dart';

/// Full-screen notice when the app can't be used: update required,
/// maintenance, or a suspended account.
class BlockedScreen extends ConsumerStatefulWidget {
  const BlockedScreen({super.key});

  @override
  ConsumerState<BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends ConsumerState<BlockedScreen> {
  bool _checking = false;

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
    final (icon, title, body) = switch (gate.reason) {
      GateReason.upgradeRequired => (Icons.system_update_rounded, l10n.updateRequired, l10n.updateRequiredBody),
      GateReason.maintenance => (Icons.construction_rounded, l10n.backSoon, gate.message ?? l10n.maintenanceBody),
      GateReason.banned => (Icons.block_rounded, l10n.accountSuspended, gate.message ?? l10n.accountSuspendedBody),
      null => (Icons.check_circle_outline_rounded, '', ''),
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
                  if (gate.reason == GateReason.upgradeRequired)
                    FilledButton.icon(
                      onPressed: gate.storeUrl == null ? null : () => launchUrl(Uri.parse(gate.storeUrl!), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.open_in_new_rounded),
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
                          : const Icon(Icons.refresh_rounded),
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
