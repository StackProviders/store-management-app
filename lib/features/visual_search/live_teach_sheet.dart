import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/visual_search/camera_frame.dart';
import '../../core/visual_search/image_preprocessor.dart';
import '../../core/visual_search/look_index.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/premium.dart';
import '../../l10n/l10n.dart';
import 'live_panel.dart';

/// "It is this one": shows what the camera saw, and asks whether to remember
/// it. True once it is remembered, false to pick and leave it at that, null
/// when it was swiped away.
Future<bool?> showLiveTeachSheet(BuildContext context, {required Item item, required List<Float32List> views, required FrameRequest picture}) {
  return showAppSheet<bool>(
    context,
    title: context.l10n.liveTeachTitle,
    builder: (_) => _TeachSheet(item: item, views: views, picture: picture),
  );
}

class _TeachSheet extends ConsumerStatefulWidget {
  const _TeachSheet({required this.item, required this.views, required this.picture});

  final Item item;
  final List<Float32List> views;
  final FrameRequest picture;

  @override
  ConsumerState<_TeachSheet> createState() => _TeachSheetState();
}

RgbaImage _cut(FrameRequest request) => cutSquare(request.frame, request.rotation, request.square, 360);

class _TeachSheetState extends ConsumerState<_TeachSheet> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    unawaited(_draw());
  }

  Future<void> _draw() async {
    final seen = await compute(_cut, widget.picture);
    ui.decodeImageFromPixels(seen.pixels, seen.width, seen.height, ui.PixelFormat.rgba8888, (image) {
      if (!mounted) return image.dispose();
      setState(() => _image = image);
    });
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _remember() async {
    final done = await runTask(context, () => teachLook(ref, widget.item.id, widget.views));
    if (done && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Radii.lg),
              child: SizedBox.square(
                dimension: 180,
                child: _image == null ? ColoredBox(color: context.palette.muted.withValues(alpha: 0.2)) : RawImage(image: _image, fit: BoxFit.cover),
              ),
            ),
          ),
          const SizedBox(height: Insets.lg),
          LiveProductRow(widget.item),
          const SizedBox(height: Insets.md),
          Text(l10n.liveTeachBody(widget.item.name), style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
          const SizedBox(height: Insets.lg),
          FilledButton.icon(onPressed: _remember, icon: const Icon(AppIcons.sparkle), label: Text(l10n.liveRemember)),
          const SizedBox(height: Insets.sm),
          OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.liveJustPick)),
        ],
      ),
    );
  }
}
