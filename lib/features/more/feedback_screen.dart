import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/app_gate.dart' show onlineProvider;
import '../../core/device_caps.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../l10n/l10n.dart';

/// The last pages opened, oldest first, sent with a report so a problem can
/// be looked for where it happened. More and the report page itself are left
/// out: every report passes through them.
final recentPages = <String>[];

void notePage(String path) {
  if (path == '/more' || path == '/feedback' || (recentPages.isNotEmpty && recentPages.last == path)) return;
  recentPages.add(path);
  if (recentPages.length > 5) recentPages.removeAt(0);
}

const _types = ['bug', 'feature', 'other'];
const _maxPhotos = 3;

/// "Report a problem or idea" (API_CONTRACT §18, plan round থ): what the user
/// writes, up to three screenshots, and who and where they are go to the
/// developer as a GitHub issue, through the server.
class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> with UnsavedChangesGuard {
  final _title = TextEditingController();
  final _description = TextEditingController();
  String _type = 'bug';
  final _photos = <(XFile, Uint8List)>[];
  bool _picking = false;
  String? _titleError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Object? formFingerprint() => [_title.text.trim(), _description.text.trim(), _photos.length];

  Future<void> _addPhotos() async {
    final l10n = context.l10n;
    final sources = DeviceCaps.photoSources;
    final source = sources.length == 1
        ? sources.single
        : await pickOption<ImageSource>(
            context,
            title: l10n.addPhoto,
            options: sources,
            label: (s) => s == ImageSource.camera ? l10n.takePhoto : l10n.chooseFromGallery,
            icon: (s) => s == ImageSource.camera ? AppIcons.camera : AppIcons.gallery,
          );
    if (source == null) return;
    final picker = ImagePicker();
    // The browser has no file for [compressImage], so its picker scales instead.
    final maxSide = kIsWeb ? 1600.0 : null;
    final quality = kIsWeb ? 80 : null;
    final left = _maxPhotos - _photos.length;
    final picked = source == ImageSource.gallery && left > 1
        ? await picker.pickMultiImage(limit: left, maxWidth: maxSide, maxHeight: maxSide, imageQuality: quality)
        : [if (await picker.pickImage(source: source, maxWidth: maxSide, maxHeight: maxSide, imageQuality: quality) case final XFile file) file];
    if (picked.isEmpty || !mounted) return;

    setState(() => _picking = true);
    try {
      for (final file in picked.take(left)) {
        final small = await compressImage(file);
        final bytes = await small.readAsBytes();
        if (!mounted) return;
        setState(() => _photos.add((small, bytes)));
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    final title = _title.text.trim();
    if (title.length < 5) {
      setState(() => _titleError = l10n.feedbackTitleTooShort);
      return;
    }
    // Nothing is cleared: the report waits here until there is internet.
    if (ref.read(onlineProvider).value == false) {
      showInfo(context, l10n.feedbackNeedsInternet);
      return;
    }
    final api = ref.read(apiClientProvider);
    final device = ref.read(deviceProfileProvider);
    final locale = Localizations.localeOf(context).languageCode;
    var number = 0;
    final ok = await runTask(context, () async {
      number = await api.sendFeedback(
        type: _type,
        title: title,
        description: _description.text.trim(),
        context: {
          'appVersion': device.appVersion,
          'platform': device.platform,
          'os': device.osVersion,
          'device': device.name,
          'locale': locale,
          'pages': [...recentPages],
          'errors': [...api.recentErrors],
        },
        photos: [for (final (file, _) in _photos) file],
      );
    });
    if (!ok || !mounted) return;
    markSaved();
    showSuccess(context, l10n.feedbackSent(formatNumber(number)));
    context.pop();
  }

  String _typeLabel(String type) => switch (type) {
        'bug' => context.l10n.feedbackTypeBug,
        'feature' => context.l10n.feedbackTypeFeature,
        _ => context.l10n.feedbackTypeOther,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return guardPop(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.feedback)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
          children: [
            ChoiceChips<String>(
              options: _types,
              selected: _type,
              label: _typeLabel,
              icon: (t) => switch (t) { 'bug' => AppIcons.bug, 'feature' => AppIcons.idea, _ => AppIcons.feedback },
              onSelected: (v) => setState(() => _type = v),
            ),
            const SizedBox(height: Insets.lg),
            AppTextField(
              controller: _title,
              label: l10n.feedbackTitle,
              hint: l10n.feedbackTitleHint,
              isRequired: true,
              errorText: _titleError,
              onChanged: (_) {
                if (_titleError != null) setState(() => _titleError = null);
              },
            ),
            const SizedBox(height: Insets.md),
            AppTextField(
              controller: _description,
              label: l10n.feedbackDescription,
              hint: l10n.feedbackDescriptionHint,
              maxLines: 6,
              keyboardType: TextInputType.multiline,
            ),
            const SizedBox(height: Insets.md),
            LabeledField(label: l10n.feedbackPhotos, child: _photoStrip(context)),
            const SizedBox(height: Insets.lg),
            Text(l10n.feedbackWhatGoes, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
          ],
        ),
        bottomNavigationBar: BottomActionBar(
          child: FilledButton(onPressed: _picking ? null : _send, child: Text(l10n.feedbackSend)),
        ),
      ),
    );
  }

  Widget _photoStrip(BuildContext context) {
    final tile = BorderRadius.circular(10);
    return SizedBox(
      height: 88,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final (index, (_, bytes)) in _photos.indexed)
            Padding(
              padding: const EdgeInsets.only(right: Insets.sm),
              child: Stack(
                children: [
                  ClipRRect(borderRadius: tile, child: Image.memory(bytes, width: 88, height: 88, fit: BoxFit.cover, cacheWidth: 240)),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Semantics(
                      button: true,
                      label: context.l10n.remove,
                      child: InkWell(
                        onTap: () => setState(() => _photos.removeAt(index)),
                        child: Container(
                          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                          padding: const EdgeInsets.all(3),
                          child: const Icon(AppIcons.close, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_picking)
            Container(
              width: 88,
              height: 88,
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: tile, color: context.colors.surfaceContainerHighest),
              child: const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else if (_photos.length < _maxPhotos)
            InkWell(
              borderRadius: tile,
              onTap: _addPhotos,
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(borderRadius: tile, border: Border.all(color: context.colors.outlineVariant)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(AppIcons.addPhoto, color: context.colors.primary),
                    const SizedBox(height: 4),
                    Text(context.l10n.add, style: context.text.labelSmall),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
