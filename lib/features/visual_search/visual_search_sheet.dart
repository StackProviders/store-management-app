import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/device_caps.dart';
import '../../core/models/models.dart';
import '../../core/utils/bytes.dart';
import '../../core/utils/stock.dart';
import '../../core/visual_search/embedding_index.dart';
import '../../core/visual_search/look_index.dart';
import '../../core/visual_search/model_manager.dart';
import '../../core/visual_search/onnx_embedder.dart';
import '../../core/visual_search/visual_search.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import 'live_search_screen.dart';
import 'server_visual_search.dart';

/// "Find by photo", running on the device (docs/VISUAL_SEARCH.md §9).
///
/// The sheet is the only thing that builds the model, index and embedder
/// providers, which is what keeps the feature out of startup, login, the
/// dashboard and POS until someone asks for it.

/// Opens photo search and returns the product the user picked, if any.
/// [live]: offer the live camera from here, on a phone that has it.
Future<Item?> showVisualSearchSheet(BuildContext context, {String? title, bool live = true}) {
  return showAppSheet<Item>(
    context,
    title: title ?? context.l10n.findByPhoto,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
      child: VisualSearchPanel(live: live),
    ),
  );
}

/// Opens the model's own screen: status, update, rebuild, remove. Reached from
/// App settings, so a shop can manage the download without taking a photo.
Future<void> showVisualModelSheet(BuildContext context) {
  return showAppSheet<void>(
    context,
    title: context.l10n.aiVisualSearch,
    builder: (sheetContext) => const Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
      child: VisualModelPanel(showManagement: true),
    ),
  );
}

class VisualSearchPanel extends ConsumerStatefulWidget {
  const VisualSearchPanel({super.key, this.live = true});

  /// Offers the live camera, once the model that was just fetched is here.
  final bool live;

  @override
  ConsumerState<VisualSearchPanel> createState() => _VisualSearchPanelState();
}

class _VisualSearchPanelState extends ConsumerState<VisualSearchPanel> with WidgetsBindingObserver {
  List<VisualMatch>? _results;
  bool _searching = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Ask what the download would cost (and whether one is even needed) the
    // moment the sheet opens — a few hundred bytes, throttled to once a day
    // once a model is installed.
    Future<void>(() async {
      if (!mounted) return;
      await ref.read(visualModelProvider.notifier).check();
      if (!mounted) return;
      // Pick up where an interrupted index left off.
      if (ref.read(visualModelProvider).usable) await ref.read(visualIndexProvider.notifier).start();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    // Give the model's memory back now; the next photo reloads it.
    ref.read(visualIndexProvider.notifier).releaseResources();
  }

  Future<void> _capture(ImageSource source) async {
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
    if (picked == null || !mounted) return;
    Uint8List bytes;
    try {
      bytes = await picked.readAsBytes();
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.aiFailedPhoto);
      return;
    }
    if (!mounted) return;
    setState(() {
      _searching = true;
      _error = null;
      _results = null;
    });
    try {
      final matches = await ref.read(visualSearchProvider).search(bytes);
      if (!mounted) return;
      if (certainMatch(matches) case final certain?) {
        Navigator.pop(context, certain);
        return;
      }
      setState(() {
        _results = matches;
        _searching = false;
      });
    } on EmbedException catch (error) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = switch (error.reason) {
          EmbedFailure.image => context.l10n.aiFailedPhoto,
          EmbedFailure.session || EmbedFailure.contract => context.l10n.aiFailedRuntime,
          EmbedFailure.inference => context.l10n.aiFailedSearch,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = context.l10n.aiFailedSearch;
      });
    }
  }

  Future<void> _openLive() async {
    final item = await Navigator.of(context, rootNavigator: true).push<Item>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => const LiveSearchScreen()),
    );
    if (item != null && mounted) Navigator.pop(context, item);
  }

  /// The photo search this app has always had: the server embeds the image.
  /// Offered whenever the on-device path cannot answer, so the feature only
  /// ever adds a way to search.
  Future<void> _searchOnServer() async {
    final item = await findItemByPhotoOnServer(context, ref);
    if (item != null && mounted) Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final model = ref.watch(visualModelProvider);
    final index = ref.watch(visualIndexProvider);

    // The moment a model finishes installing, start indexing the catalog's
    // photos in the background (step 15 of the setup flow).
    ref.listen(visualModelProvider.select((state) => state.usable), (was, now) {
      if (now && was != true) ref.read(visualIndexProvider.notifier).start();
    });

    if (!model.usable) {
      return VisualModelPanel(onSearchOnServer: _searchOnServer);
    }

    final children = <Widget>[];

    if (index.phase == IndexPhase.indexing || index.remaining > 0 || index.phase == IndexPhase.failed) {
      children
        ..add(const _IndexBanner())
        ..add(const SizedBox(height: Insets.lg));
    }

    if (widget.live && ref.watch(liveSearchProvider)) {
      children
        ..add(SectionCard(
          child: Row(
            children: [
              const IconTile(AppIcons.camera, size: 44),
              const SizedBox(width: Insets.md),
              Expanded(child: Text(l10n.liveOpenBlurb, style: context.text.bodyMedium)),
              const SizedBox(width: Insets.sm),
              FilledButton(onPressed: _openLive, child: Text(l10n.liveOpen)),
            ],
          ),
        ))
        ..add(const SizedBox(height: Insets.lg));
    }

    children.add(_CaptureRow(onPick: _searching ? null : _capture));

    // An empty local index is no longer a dead end. The vector this phone
    // computes is also ranked by the server, which holds the whole catalog's
    // index, so searching works the moment the model is installed. Indexing
    // here is what adds offline cover, so it is offered, not demanded.
    // Not while the shop's looks are on their way: those may be all it needs.
    if (!index.searchable && index.phase != IndexPhase.indexing && !ref.watch(lookIndexProvider).syncing) {
      children
        ..add(const SizedBox(height: Insets.lg))
        ..add(SectionCard(
          child: Row(
            children: [
              Icon(AppIcons.sparkle, size: 20, color: context.colors.primary),
              const SizedBox(width: Insets.md),
              Expanded(child: Text(l10n.aiIndexForOffline, style: context.text.bodySmall)),
              TextButton(
                onPressed: () => ref.read(visualIndexProvider.notifier).start(),
                child: Text(l10n.aiIndexNow),
              ),
            ],
          ),
        ));
    }

    if (_searching) {
      children
        ..add(const SizedBox(height: Insets.xl))
        ..add(Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: Insets.md),
            Text(l10n.aiSearching, style: context.text.titleSmall),
          ],
        ));
    } else if (_error != null) {
      children
        ..add(const SizedBox(height: Insets.lg))
        ..add(_Notice(icon: AppIcons.warning, tone: context.status.danger, message: _error!))
        ..add(const SizedBox(height: Insets.md))
        ..add(OutlinedButton.icon(
          onPressed: _searchOnServer,
          icon: const Icon(AppIcons.cloud),
          label: Text(l10n.aiSearchOnline),
        ));
    } else if (_results != null) {
      children
        ..add(const SizedBox(height: Insets.lg))
        ..add(_results!.isEmpty
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EmptyState(icon: AppIcons.searchOff, title: l10n.aiNoMatchTitle, message: l10n.aiNoMatchBody),
                  const SizedBox(height: Insets.md),
                  OutlinedButton.icon(
                    onPressed: _searchOnServer,
                    icon: const Icon(AppIcons.cloud),
                    label: Text(l10n.aiSearchOnline),
                  ),
                ],
              )
            : VisualMatchList(
                matches: _results!,
                onPicked: (item) => Navigator.pop(context, item),
              ));
    }

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

/// Camera and gallery, offering only what this device actually supports
/// (the Windows build has no camera capture).
class _CaptureRow extends StatelessWidget {
  const _CaptureRow({required this.onPick});

  final void Function(ImageSource source)? onPick;

  @override
  Widget build(BuildContext context) {
    final sources = DeviceCaps.photoSources;
    return Row(
      children: [
        for (final source in sources) ...[
          Expanded(
            child: source == ImageSource.camera
                ? FilledButton.icon(
                    onPressed: onPick == null ? null : () => onPick!(source),
                    icon: const Icon(AppIcons.camera),
                    label: Text(context.l10n.takePhoto),
                  )
                : OutlinedButton.icon(
                    onPressed: onPick == null ? null : () => onPick!(source),
                    icon: const Icon(AppIcons.gallery),
                    label: Text(context.l10n.chooseFromGallery),
                  ),
          ),
          if (source != sources.last) const SizedBox(width: Insets.md),
        ],
      ],
    );
  }
}

/// Indexing progress, which never blocks searching: whatever is already
/// indexed can be matched while the rest catches up.
class _IndexBanner extends ConsumerWidget {
  const _IndexBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(visualIndexProvider);
    final l10n = context.l10n;
    final notifier = ref.read(visualIndexProvider.notifier);
    final subtitle = [
      if (index.total > 0) l10n.aiIndexProgress(index.done, index.total),
      if (index.indexed > 0) l10n.aiIndexedPhotos(index.indexed),
      if (index.failed > 0) l10n.aiIndexFailedPhotos(index.failed),
    ].join(' · ');

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  index.phase == IndexPhase.indexing ? l10n.aiStatusIndexing : l10n.aiStatusNotInstalled,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (index.phase == IndexPhase.indexing)
                TextButton(onPressed: notifier.pause, child: Text(l10n.aiPauseIndexing))
              else
                TextButton(onPressed: notifier.start, child: Text(l10n.aiIndexNow)),
            ],
          ),
          if (index.phase == IndexPhase.indexing) ...[
            const SizedBox(height: Insets.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.sm),
              child: LinearProgressIndicator(minHeight: 6, value: index.progress),
            ),
          ],
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            Text(subtitle, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
          ],
          if (index.phase == IndexPhase.indexing) ...[
            const SizedBox(height: Insets.xs),
            Text(l10n.aiKeepUsing, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
          ],
        ],
      ),
    );
  }
}

/// Everything about the model itself: what it is, what it costs, how far the
/// download got, and — with [showManagement] — update, rebuild and remove.
class VisualModelPanel extends ConsumerWidget {
  const VisualModelPanel({super.key, this.onSearchOnServer, this.showManagement = false});

  final Future<void> Function()? onSearchOnServer;
  final bool showManagement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final model = ref.watch(visualModelProvider);
    final notifier = ref.read(visualModelProvider.notifier);
    final size = model.totalBytes;

    if (model.phase == VisualModelPhase.unavailable) {
      return _Notice(icon: AppIcons.info, tone: context.palette.muted, message: l10n.aiFailedManifest);
    }

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const IconTile(AppIcons.sparkle, size: 44),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.aiVisualSearch, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  Text(_statusLabel(l10n, model.phase), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        Text(l10n.aiVisualSearchBlurb, style: context.text.bodyMedium),
      ],
    );

    final body = <Widget>[header, const SizedBox(height: Insets.lg)];

    switch (model.phase) {
      case VisualModelPhase.unavailable:
        break;
      case VisualModelPhase.checking:
        body.add(Row(
          children: [
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: Insets.md),
            Text(l10n.aiStatusChecking, style: context.text.bodyMedium),
          ],
        ));
      case VisualModelPhase.notInstalled:
      case VisualModelPhase.failed:
        if (model.failure != null) {
          body
            ..add(_Notice(icon: AppIcons.warning, tone: context.status.danger, message: _failureLabel(l10n, model.failure!)))
            ..add(const SizedBox(height: Insets.md));
        }
        if (size > 0) {
          body
            ..add(_Bullet(icon: AppIcons.cloud, text: l10n.aiModelDownloadSize(formatBytes(size))))
            ..add(_Bullet(icon: AppIcons.info, text: l10n.aiModelNeedsInternet))
            ..add(const SizedBox(height: Insets.lg));
        }
        body.add(FilledButton.icon(
          onPressed: notifier.download,
          icon: const Icon(AppIcons.update),
          label: Text(model.received > 0 ? l10n.aiResumeDownload : l10n.aiDownloadModel),
        ));
      case VisualModelPhase.downloading:
      case VisualModelPhase.verifying:
      case VisualModelPhase.installing:
        body.add(_DownloadProgress(state: model));
      case VisualModelPhase.ready:
      case VisualModelPhase.updateAvailable:
        final installed = model.installed;
        if (installed != null) {
          body.add(_Bullet(
            icon: AppIcons.checkCircle,
            text: l10n.aiModelVersion(installed.manifest.version, formatBytes(installed.manifest.sizeBytes)),
          ));
        }
        if (model.phase == VisualModelPhase.updateAvailable) {
          body
            ..add(const SizedBox(height: Insets.md))
            ..add(FilledButton.icon(
              onPressed: notifier.download,
              icon: const Icon(AppIcons.update),
              label: Text(l10n.aiUpdateModel),
            ));
        }
        if (showManagement) body.addAll(_management(context, ref, l10n));
    }

    if (onSearchOnServer != null && model.phase != VisualModelPhase.downloading) {
      body
        ..add(const SizedBox(height: Insets.md))
        ..add(OutlinedButton.icon(
          onPressed: onSearchOnServer,
          icon: const Icon(AppIcons.cloud),
          label: Text(l10n.aiSearchOnline),
        ));
    }

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: body);
  }

  List<Widget> _management(BuildContext context, WidgetRef ref, AppLocalizations l10n) {
    final index = ref.watch(visualIndexProvider);
    return [
      const SizedBox(height: Insets.lg),
      if (index.indexed > 0 || index.total > 0) ...[
        Text(
          [
            if (index.indexed > 0) l10n.aiIndexedPhotos(index.indexed),
            if (index.remaining > 0) l10n.aiIndexRemaining(index.remaining),
          ].join(' · '),
          style: context.text.bodySmall?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: Insets.md),
      ],
      OutlinedButton.icon(
        onPressed: index.busy
            ? ref.read(visualIndexProvider.notifier).pause
            : () => ref.read(visualIndexProvider.notifier).rebuild(),
        icon: Icon(index.busy ? AppIcons.close : AppIcons.refresh),
        label: Text(index.busy ? l10n.aiPauseIndexing : l10n.aiRebuildIndex),
      ),
      const SizedBox(height: Insets.sm),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: context.status.danger),
        onPressed: () async {
          final confirmed = await confirmAction(
            context,
            title: l10n.aiRemoveModel,
            message: l10n.aiRemoveModelConfirm,
            confirmLabel: l10n.remove,
            destructive: true,
          );
          if (confirmed) await ref.read(visualModelProvider.notifier).removeModel();
        },
        icon: const Icon(AppIcons.delete),
        label: Text(l10n.aiRemoveModel),
      ),
    ];
  }

  static String _statusLabel(AppLocalizations l10n, VisualModelPhase phase) => switch (phase) {
        VisualModelPhase.unavailable || VisualModelPhase.notInstalled => l10n.aiStatusNotInstalled,
        VisualModelPhase.checking => l10n.aiStatusChecking,
        VisualModelPhase.downloading => l10n.aiStatusDownloading,
        VisualModelPhase.verifying => l10n.aiStatusVerifying,
        VisualModelPhase.installing => l10n.aiStatusInstalling,
        VisualModelPhase.ready => l10n.aiStatusReady,
        VisualModelPhase.updateAvailable => l10n.aiStatusUpdateAvailable,
        VisualModelPhase.failed => l10n.aiStatusFailed,
      };

  static String _failureLabel(AppLocalizations l10n, ModelFailure failure) => switch (failure) {
        ModelFailure.network => l10n.aiFailedNetwork,
        ModelFailure.server => l10n.aiFailedServer,
        ModelFailure.manifest => l10n.aiFailedManifest,
        ModelFailure.storage => l10n.aiFailedStorage,
        ModelFailure.corrupted => l10n.aiFailedCorrupted,
        ModelFailure.runtime => l10n.aiFailedRuntime,
      };
}

class _DownloadProgress extends ConsumerWidget {
  const _DownloadProgress({required this.state});

  final VisualModelState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final downloading = state.phase == VisualModelPhase.downloading;
    final percent = state.progress == null ? null : (state.progress! * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.sm),
          child: LinearProgressIndicator(minHeight: 8, value: downloading ? state.progress : null),
        ),
        if (state.totalBytes > 0) ...[
          const SizedBox(height: Insets.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.aiDownloadProgress(formatBytes(state.received), formatBytes(state.totalBytes)),
                  style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                ),
              ),
              if (downloading && percent != null)
                Text('$percent%', style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
        ],
        if (downloading) ...[
          const SizedBox(height: Insets.md),
          OutlinedButton(
            onPressed: ref.read(visualModelProvider.notifier).cancelDownload,
            child: Text(l10n.cancel),
          ),
        ],
      ],
    );
  }
}

/// The ranked candidates. Tapping one picks it; nothing is added to a cart on
/// the strength of a similarity score alone.
class VisualMatchList extends ConsumerWidget {
  const VisualMatchList({super.key, required this.matches, required this.onPicked});

  final List<VisualMatch> matches;
  final ValueChanged<Item> onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final showCost = ref.watch(showCostProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.similarItems, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: Insets.sm),
        for (final match in matches)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: AppAvatar(imageUrl: match.item.image, label: match.item.name, square: true, size: 48),
            title: Text(match.item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text([
              l10n.percentMatch((match.score.clamp(0, 1) * 100).round()),
              if (match.item.itemCode != null) match.item.itemCode!,
              if (match.item.tracksStock) l10n.stockQuantity(stockAmount(match.item, match.item.currentStock)),
              if (showCost && match.item.purchasePrice != null) l10n.costAmount(formatItemPrice(match.item, match.item.purchasePrice!)),
            ].join(' · ')),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ItemPrice(match.item, style: context.text.bodyLarge),
                if (match.item.isOutOfStock) StatusChip('out', label: l10n.outOfStock, dense: true),
              ],
            ),
            onTap: () => onPicked(match.item),
          ),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: context.palette.muted),
          const SizedBox(width: Insets.sm),
          Expanded(child: Text(text, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant))),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.tone, required this.message});

  final IconData icon;
  final Color tone;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: tone),
        const SizedBox(width: Insets.sm),
        Expanded(child: Text(message, style: context.text.bodyMedium?.copyWith(color: tone))),
      ],
    );
  }
}
