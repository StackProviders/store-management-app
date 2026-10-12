import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/update/app_updater.dart';
import '../../core/widgets/premium.dart';
import '../../l10n/l10n.dart';

/// "Update available" / "Check for updates": checks the server, then shows
/// [UpdatePanel] in a sheet.
Future<void> showUpdateSheet(BuildContext context, WidgetRef ref) {
  final updater = ref.read(appUpdateProvider.notifier);
  final phase = ref.read(appUpdateProvider).phase;
  // Keep a running download or a pending install; otherwise ask again.
  const keep = {UpdatePhase.downloading, UpdatePhase.verifying, UpdatePhase.readyToInstall, UpdatePhase.needsPermission, UpdatePhase.installing};
  if (!keep.contains(phase)) updater.check();
  return showAppSheet<void>(
    context,
    title: context.l10n.update,
    builder: (_) => const Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
      child: UpdatePanel(),
    ),
  );
}

String formatBytes(int bytes) {
  if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
  return '$bytes B';
}

/// Everything the updater can show: release notes, progress, the install
/// permission step and failures. Also embedded in the "update required" screen.
class UpdatePanel extends ConsumerWidget {
  const UpdatePanel({super.key, this.showNotes = true});

  final bool showNotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(appUpdateProvider);
    final updater = ref.read(appUpdateProvider.notifier);
    final l10n = context.l10n;
    final release = update.release;
    final apk = update.apk;

    Widget status(IconData icon, String title, String? body, {Color? color}) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color ?? context.colors.primary, size: 28),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  if (body != null) ...[
                    const SizedBox(height: Insets.xs),
                    Text(body, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
          ],
        );

    final header = release == null || apk == null
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(release.title, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: Insets.xs),
              Text(l10n.updateVersionSize(release.label, formatBytes(apk.size)), style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
              if (showNotes && release.notes.isNotEmpty) ...[
                const SizedBox(height: Insets.lg),
                Text(l10n.updateWhatsNew, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: Insets.sm),
                ReleaseNotes(release.notes),
              ],
              const SizedBox(height: Insets.xl),
            ],
          );

    final progress = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(update.phase == UpdatePhase.verifying ? l10n.updateVerifying : l10n.updateDownloading, style: context.text.titleSmall),
        const SizedBox(height: Insets.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.sm),
          child: LinearProgressIndicator(minHeight: 8, value: update.phase == UpdatePhase.verifying ? null : update.progress),
        ),
        const SizedBox(height: Insets.sm),
        if (apk != null)
          Text(l10n.updateProgress(formatBytes(update.received), formatBytes(apk.size)), style: context.text.bodySmall),
        if (update.phase == UpdatePhase.downloading) ...[
          const SizedBox(height: Insets.md),
          OutlinedButton(onPressed: updater.cancelDownload, child: Text(l10n.cancel)),
        ],
      ],
    );

    final content = switch (update.phase) {
      UpdatePhase.idle || UpdatePhase.checking => Row(
          children: [
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: Insets.md),
            Text(l10n.updateChecking, style: context.text.titleSmall),
          ],
        ),
      UpdatePhase.upToDate => status(AppIcons.checkCircleFilled, l10n.updateUpToDate, l10n.updateUpToDateBody(release?.label ?? ''),
          color: context.status.success),
      UpdatePhase.managedByStore => status(AppIcons.info, l10n.updateCheck, l10n.updateManagedByStore),
      UpdatePhase.available => FilledButton.icon(
          onPressed: updater.downloadAndInstall,
          icon: const Icon(AppIcons.update),
          label: Text(update.received == 0
              ? l10n.updateDownloadInstall
              : update.received >= (apk?.size ?? 0)
                  ? l10n.updateInstall
                  : l10n.updateResume),
        ),
      UpdatePhase.downloading || UpdatePhase.verifying => progress,
      UpdatePhase.readyToInstall || UpdatePhase.installing => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(update.phase == UpdatePhase.installing ? l10n.updateInstalling : l10n.updateInstallHint, style: context.text.bodyMedium),
            const SizedBox(height: Insets.md),
            FilledButton.icon(onPressed: updater.install, icon: const Icon(AppIcons.update), label: Text(l10n.updateInstall)),
          ],
        ),
      UpdatePhase.needsPermission => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            status(AppIcons.shield, l10n.updatePermissionTitle, l10n.updatePermissionBody),
            const SizedBox(height: Insets.lg),
            FilledButton.icon(onPressed: updater.openInstallSettings, icon: const Icon(AppIcons.settings), label: Text(l10n.updateOpenSettings)),
          ],
        ),
      UpdatePhase.failed => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            status(
              AppIcons.warning,
              switch (update.failure) {
                UpdateFailure.network => l10n.updateFailedNetwork,
                UpdateFailure.storage => l10n.updateFailedStorage,
                UpdateFailure.corrupted => l10n.updateFailedCorrupted,
                UpdateFailure.untrusted => l10n.updateFailedUntrusted,
                UpdateFailure.installer => l10n.updateFailedInstaller,
                UpdateFailure.server || null => l10n.updateFailedServer,
              },
              null,
              color: context.status.danger,
            ),
            const SizedBox(height: Insets.lg),
            FilledButton.icon(
              onPressed: apk == null ? updater.check : updater.downloadAndInstall,
              icon: const Icon(AppIcons.refresh),
              label: Text(l10n.tryAgain),
            ),
          ],
        ),
    };

    final showHeader = header != null && update.phase != UpdatePhase.upToDate && update.phase != UpdatePhase.managedByStore;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [if (showHeader) header, content],
    );
  }
}

/// GitHub release notes are Markdown; show headings, bullets and paragraphs
/// without pulling in a Markdown renderer.
class ReleaseNotes extends StatelessWidget {
  const ReleaseNotes(this.markdown, {super.key});

  final String markdown;

  static String _inline(String text) => text.replaceAll(RegExp(r'\*\*|__|`'), '').replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m[1]!);

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final raw in markdown.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) continue;
      final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(line.trim());
      final bullet = RegExp(r'^\s*[-*+]\s+(.*)$').firstMatch(line);
      if (heading != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: Insets.sm, bottom: Insets.xs),
          child: Text(_inline(heading[1]!), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ));
      } else if (bullet != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: Insets.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: context.text.bodyMedium),
              Expanded(child: Text(_inline(bullet[1]!), style: context.text.bodyMedium)),
            ],
          ),
        ));
      } else {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: Insets.xs),
          child: Text(_inline(line.trim()), style: context.text.bodyMedium),
        ));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}
