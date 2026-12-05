import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/app_gate.dart';
import '../../core/providers.dart';
import '../../core/update/app_updater.dart';
import '../../core/utils/bytes.dart';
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
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
      child: UpdatePanel(onLater: () => Navigator.pop(sheetContext)),
    ),
  );
}

/// Everything the updater can show: what is new, where the update has got
/// to, the install permission step and failures. Also embedded in the
/// "update required" screen.
///
/// Laid out as one card that says which version, how big and what changed;
/// a three-step strip (download, check, install) while it works; and one
/// full-width action, so at every moment there is one obvious thing to tap.
class UpdatePanel extends ConsumerWidget {
  const UpdatePanel({super.key, this.showNotes = true, this.onLater});

  final bool showNotes;

  /// Closes the sheet: offered under the action while nothing is running.
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(appUpdateProvider);
    final updater = ref.read(appUpdateProvider.notifier);
    final installed = ref.watch(deviceProfileProvider).appVersion.split('+').first;
    final l10n = context.l10n;
    final release = update.release;
    final apk = update.apk;
    final phase = update.phase;
    // The Windows installer (setup.exe, which closes and reopens the app) or
    // an APK: what this update installs, else what this build installs.
    final windows = apk?.isWindows ?? ref.read(apkInstallerProvider).isWindows;
    // On Windows, the installer download the web page offers: the way out
    // when the in-app update can't run on this PC.
    final installerUrl = windows ? ref.watch(appGateProvider.select((g) => g.storeUrl)) : null;

    final working = {UpdatePhase.downloading, UpdatePhase.verifying, UpdatePhase.readyToInstall, UpdatePhase.installing}.contains(phase);
    final showHeader = release != null && apk != null && phase != UpdatePhase.upToDate && phase != UpdatePhase.managedByStore;

    final Widget content = switch (phase) {
      UpdatePhase.idle || UpdatePhase.checking => Padding(
          padding: const EdgeInsets.symmetric(vertical: Insets.lg),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
              const SizedBox(width: Insets.md),
              Flexible(child: Text(l10n.updateChecking, style: context.text.titleSmall)),
            ],
          ),
        ),
      UpdatePhase.upToDate => _Outcome(
          icon: AppIcons.checkCircleFilled,
          color: context.status.success,
          title: l10n.updateUpToDate,
          body: l10n.updateUpToDateBody(release?.version ?? installed),
        ),
      UpdatePhase.managedByStore => _Outcome(icon: AppIcons.info, color: context.colors.primary, title: l10n.updateCheck, body: l10n.updateManagedByStore),
      UpdatePhase.available => GradientButton(
          icon: AppIcons.update,
          label: [
            update.received == 0
                ? l10n.updateDownloadInstall
                : update.received >= (apk?.size ?? 0)
                    ? l10n.updateInstall
                    : l10n.updateResume,
            if (apk != null && update.received == 0) formatBytes(apk.size),
          ].join(' · '),
          onPressed: updater.downloadAndInstall,
        ),
      UpdatePhase.downloading || UpdatePhase.verifying => _Progress(update: update, onCancel: phase == UpdatePhase.downloading ? updater.cancelDownload : null),
      UpdatePhase.readyToInstall || UpdatePhase.installing => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Hint(
              icon: windows ? AppIcons.update : AppIcons.phone,
              title: phase == UpdatePhase.installing
                  ? (windows ? l10n.updateInstallingWindows : l10n.updateInstalling)
                  : l10n.updateReady,
              body: windows ? l10n.updateInstallStepsWindows : l10n.updateInstallSteps,
            ),
            const SizedBox(height: Insets.lg),
            GradientButton(icon: AppIcons.update, label: l10n.updateInstall, onPressed: updater.install),
          ],
        ),
      UpdatePhase.needsPermission => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Hint(icon: AppIcons.shield, title: l10n.updatePermissionTitle, body: l10n.updatePermissionBody),
            const SizedBox(height: Insets.lg),
            GradientButton(icon: AppIcons.settings, label: l10n.updateOpenSettings, onPressed: updater.openInstallSettings),
          ],
        ),
      UpdatePhase.failed => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Hint(
              icon: AppIcons.warning,
              color: context.status.danger,
              title: switch (update.failure) {
                UpdateFailure.network => l10n.updateFailedNetwork,
                UpdateFailure.storage => windows ? l10n.updateFailedStorageWindows : l10n.updateFailedStorage,
                UpdateFailure.corrupted => l10n.updateFailedCorrupted,
                UpdateFailure.untrusted => l10n.updateFailedUntrusted,
                UpdateFailure.installer => windows ? l10n.updateFailedInstallerWindows : l10n.updateFailedInstaller,
                UpdateFailure.server || null => l10n.updateFailedServer,
              },
            ),
            const SizedBox(height: Insets.lg),
            GradientButton(icon: AppIcons.refresh, label: l10n.tryAgain, onPressed: apk == null ? updater.check : updater.downloadAndInstall),
            if (installerUrl != null) ...[
              const SizedBox(height: Insets.xs),
              TextButton.icon(
                onPressed: () => launchUrl(Uri.parse(installerUrl), mode: LaunchMode.externalApplication),
                icon: const Icon(AppIcons.openExternal),
                label: Text(l10n.updateDownloadInstaller),
              ),
            ],
          ],
        ),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader) ...[
          _ReleaseCard(from: installed, to: release.version, size: apk.size),
          if (showNotes && release.notes.trim().isNotEmpty) ...[
            const SizedBox(height: Insets.md),
            _WhatsNew(notes: release.notes),
          ],
          const SizedBox(height: Insets.lg),
        ],
        if (working) ...[_Steps(phase: phase), const SizedBox(height: Insets.lg)],
        content,
        if (onLater != null && !working && phase != UpdatePhase.checking && phase != UpdatePhase.idle) ...[
          const SizedBox(height: Insets.xs),
          TextButton(
            onPressed: onLater,
            child: Text(phase == UpdatePhase.available || phase == UpdatePhase.failed ? l10n.later : l10n.close),
          ),
        ],
      ],
    );
  }
}

/// Which version, from which, and how big: on the brand gradient, so the
/// sheet reads as "a new My Store" before a word of it is read.
class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({required this.from, required this.to, required this.size});
  final String from;
  final String to;
  final int size;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget chip(IconData icon, String label) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 5),
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ]),
        );
    return HeroCard(
      padding: const EdgeInsets.all(Insets.lg),
      radius: Radii.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
              child: const Icon(AppIcons.update, color: Colors.white, size: 24),
            ),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.updateNewVersion, style: context.text.labelLarge?.copyWith(color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
                  Text('My Store $to', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: Insets.md),
          Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: [
            chip(AppIcons.priceTag, '$from → $to'),
            chip(AppIcons.cloud, formatBytes(size)),
          ]),
        ],
      ),
    );
  }
}

/// The release notes, in the app's language when they come in both.
class _WhatsNew extends StatelessWidget {
  const _WhatsNew({required this.notes});
  final String notes;

  @override
  Widget build(BuildContext context) {
    final bangla = Localizations.localeOf(context).languageCode == 'bn';
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(AppIcons.sparkle, size: 16, color: context.colors.primary),
            const SizedBox(width: 6),
            Text(context.l10n.updateWhatsNew, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: Insets.sm),
          ReleaseNotes(notesForLanguage(notes, bangla: bangla)),
        ],
      ),
    );
  }
}

/// [notes] cut to one language when they carry a section in each.
///
/// A release written for both ("**What's new**" then "**নতুন যা আছে**")
/// showed both, one under the other, to everyone. Sections start at a
/// heading (`#` or a line that is all bold); a section is Bangla when its
/// heading is. Notes in one language, or without headings, come back whole.
String notesForLanguage(String notes, {required bool bangla}) {
  final sections = <({bool bangla, List<String> lines})>[];
  for (final line in notes.split('\n')) {
    final heading = _headingText(line);
    if (heading != null || sections.isEmpty) {
      sections.add((bangla: heading != null && _hasBangla(heading), lines: [line]));
    } else {
      sections.last.lines.add(line);
    }
  }
  final hasBangla = sections.any((s) => s.bangla);
  final hasOther = sections.any((s) => !s.bangla && s.lines.any((l) => l.trim().isNotEmpty));
  if (!hasBangla || !hasOther) return notes;
  return sections.where((s) => s.bangla == bangla).expand((s) => s.lines).join('\n').trim();
}

String? _headingText(String line) {
  final trimmed = line.trim();
  final hash = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(trimmed);
  if (hash != null) return hash[1];
  final bold = RegExp(r'^\*\*(.+)\*\*$').firstMatch(trimmed);
  return bold?[1];
}

bool _hasBangla(String text) => text.runes.any((c) => c >= 0x0980 && c <= 0x09FF);

/// Download, check, install: where the update has got to.
class _Steps extends StatelessWidget {
  const _Steps({required this.phase});
  final UpdatePhase phase;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = switch (phase) {
      UpdatePhase.downloading => 0,
      UpdatePhase.verifying => 1,
      _ => 2,
    };
    final labels = [l10n.updateStepDownload, l10n.updateStepCheck, l10n.updateStepInstall];
    Widget dot(int i) {
      final done = i < current;
      final active = i == current;
      final color = done || active ? context.colors.primary : context.palette.hairline;
      return Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? color : (active ? context.colors.primaryContainer : context.palette.card),
          border: Border.all(color: color, width: 2),
        ),
        child: done
            ? Icon(AppIcons.check, size: 13, color: context.colors.onPrimary)
            : Text('${i + 1}', style: context.text.labelSmall?.copyWith(fontWeight: FontWeight.w800, color: active ? context.colors.primary : context.palette.muted)),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(top: 11),
                height: 2,
                color: i <= current ? context.colors.primary : context.palette.hairline,
              ),
            ),
          SizedBox(
            width: 72,
            child: Column(children: [
              dot(i),
              const SizedBox(height: 4),
              Text(
                labels[i],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelSmall?.copyWith(
                  fontWeight: i == current ? FontWeight.w800 : FontWeight.w600,
                  color: i <= current ? context.colors.onSurface : context.palette.muted,
                ),
              ),
            ]),
          ),
        ],
      ],
    );
  }
}

/// The download bar: percent, bytes, and a way out.
class _Progress extends StatelessWidget {
  const _Progress({required this.update, this.onCancel});
  final UpdateState update;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final verifying = update.phase == UpdatePhase.verifying;
    final progress = update.progress;
    final apk = update.apk;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text(verifying ? l10n.updateVerifying : l10n.updateDownloading, style: context.text.titleSmall)),
          if (!verifying && progress != null)
            Text('${(progress * 100).round()}%', style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: context.colors.primary)),
        ]),
        const SizedBox(height: Insets.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.sm),
          child: LinearProgressIndicator(minHeight: 10, value: verifying ? null : progress),
        ),
        if (apk != null) ...[
          const SizedBox(height: Insets.sm),
          Text(l10n.updateProgress(formatBytes(update.received), formatBytes(apk.size)), style: context.text.bodySmall),
        ],
        if (onCancel != null) ...[
          const SizedBox(height: Insets.md),
          OutlinedButton(onPressed: onCancel, child: Text(l10n.cancel)),
        ],
      ],
    );
  }
}

/// A short instruction with its icon, tinted card.
class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.title, this.body, this.color});
  final IconData icon;
  final String title;
  final String? body;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.primary;
    return Container(
      padding: const EdgeInsets.all(Insets.md),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: context.isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: tint.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, color: tint, size: 36, radius: 12, iconSize: 18),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                if (body != null) ...[
                  const SizedBox(height: 2),
                  Text(body!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A finished state: up to date, or updated from the store instead.
class _Outcome extends StatelessWidget {
  const _Outcome({required this.icon, required this.color, required this.title, required this.body});
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Insets.md),
      child: Column(children: [
        IconTile(icon, color: color, size: 56, radius: 20, iconSize: 28),
        const SizedBox(height: Insets.md),
        Text(title, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: Insets.xs),
        Text(body, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
      ]),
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
      final heading = _headingText(line);
      final bullet = RegExp(r'^\s*[-*+]\s+(.*)$').firstMatch(line);
      if (heading != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: Insets.xs, bottom: Insets.xs),
          child: Text(_inline(heading), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ));
      } else if (bullet != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: Insets.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 7, right: 10),
                child: Container(width: 6, height: 6, decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle)),
              ),
              Expanded(child: Text(_inline(bullet[1]!), style: context.text.bodyMedium?.copyWith(height: 1.4))),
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
