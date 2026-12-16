import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/utils/stock.dart';
import '../../core/visual_search/live_recognizer.dart';
import '../../core/visual_search/visual_search.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/scan_feedback.dart';
import '../../l10n/l10n.dart';

/// The bottom of the live search: what it sees, and what to do about it.
/// Plain data in, taps out, so every state can be looked at without a camera.
class LivePanel extends StatelessWidget {
  const LivePanel({
    super.key,
    required this.view,
    required this.ready,
    required this.knows,
    required this.teaches,
    required this.onPick,
    required this.onByName,
    required this.onPhoto,
    required this.onDone,
    this.problem,
    this.added,
    this.notice,
  });

  final LiveView view;

  /// The camera is open and the model has answered once.
  final bool ready;

  /// Why there is no live search just now.
  final String? problem;

  /// Products there is something to know by.
  final int knows;

  /// This person may tell the camera what it sees.
  final bool teaches;

  /// Products put on the bill from here; null when the first pick is the answer.
  final int? added;
  final ScanOutcome? notice;
  final ValueChanged<Item> onPick;
  final VoidCallback onByName;
  final VoidCallback onPhoto;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notice = this.notice;
    final added = this.added;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null && notice.message != null)
          Padding(padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm), child: _NoticeBar(notice)),
        Material(
          color: context.palette.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.xl)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: Insets.md),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, Insets.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The product in front of the camera has to stay in sight.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
                    child: SingleChildScrollView(
                      child: AnimatedSize(
                        duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
                        alignment: Alignment.topCenter,
                        curve: Curves.easeOut,
                        child: Semantics(liveRegion: true, container: true, child: _body(context)),
                      ),
                    ),
                  ),
                  if (added != null) ...[
                    const SizedBox(height: Insets.md),
                    const Divider(height: 1),
                    const SizedBox(height: Insets.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.liveAddedCount(added),
                            style: context.text.bodyMedium?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w600),
                          ),
                        ),
                        OutlinedButton(onPressed: onDone, child: Text(l10n.done)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final l10n = context.l10n;
    if (problem case final problem?) return _problemBody(context, problem);
    if (!ready) return _Words(title: l10n.liveStarting, busy: true);
    return switch (view) {
      LiveFound(:final match) => _Found(
          item: match.item,
          // Short of certain it says so: something this shop never showed it
          // can look this much like something it did.
          certain: match.score >= LiveRecognizer.certainScore,
          label: added == null ? l10n.liveThisOne : l10n.liveAddToBill,
          onPick: () => onPick(match.item),
          onNot: onByName,
        ),
      LiveChoices(:final matches) => _Choices(matches: matches, onPick: onPick, onNone: onByName),
      LiveUnknown() => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Words(title: l10n.liveUnknown, body: teaches ? l10n.liveUnknownTeach : l10n.liveUnknownPick),
            const SizedBox(height: Insets.md),
            FilledButton.icon(onPressed: onByName, icon: const Icon(AppIcons.search), label: Text(l10n.livePickByName)),
          ],
        ),
      LiveLooking(:final hint) => _Words(
          title: switch (hint) {
            LiveHint.dark => l10n.liveTooDark,
            LiveHint.blurry => l10n.liveHoldSteady,
            LiveHint.none => l10n.livePointAt,
          },
          body: knows > 0
              ? l10n.liveKnows(knows)
              : teaches
                  ? l10n.liveKnowsNone
                  : null,
        ),
    };
  }

  Widget _problemBody(BuildContext context, String problem) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Words(title: problem, icon: AppIcons.warning),
        const SizedBox(height: Insets.md),
        FilledButton.icon(onPressed: onByName, icon: const Icon(AppIcons.search), label: Text(l10n.livePickByName)),
        const SizedBox(height: Insets.sm),
        OutlinedButton.icon(onPressed: onPhoto, icon: const Icon(AppIcons.gallery), label: Text(l10n.chooseFromGallery)),
      ],
    );
  }
}

class _Words extends StatelessWidget {
  const _Words({required this.title, this.body, this.busy = false, this.icon});

  final String title;
  final String? body;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (busy) ...[
          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(width: Insets.md),
        ] else if (icon != null) ...[
          Icon(icon, color: context.status.danger),
          const SizedBox(width: Insets.md),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              if (body != null) ...[
                const SizedBox(height: Insets.xs),
                Text(body!, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Name, price and stock, read at arm's length.
class LiveProductRow extends StatelessWidget {
  const LiveProductRow(this.item, {super.key, this.large = false});

  final Item item;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        AppAvatar(imageUrl: item.image, label: item.name, square: true, size: large ? 60 : 48),
        const SizedBox(width: Insets.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: (large ? context.text.titleMedium : context.text.bodyLarge)?.copyWith(fontWeight: FontWeight.w700),
              ),
              // Under the name and not beside it: at a large text size there
              // is no width for both.
              Wrap(
                spacing: Insets.md,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ItemPrice(item, style: large ? context.text.titleLarge : context.text.bodyLarge, weight: FontWeight.w800),
                  if (item.isOutOfStock)
                    StatusChip('out', label: l10n.outOfStock, dense: true)
                  else if (item.tracksStock)
                    Text(
                      l10n.stockQuantity(stockAmount(item, item.currentStock)),
                      style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Found extends StatelessWidget {
  const _Found({required this.item, required this.certain, required this.label, required this.onPick, required this.onNot});

  final Item item;
  final bool certain;
  final String label;
  final VoidCallback onPick;
  final VoidCallback onNot;

  @override
  Widget build(BuildContext context) {
    final pick = FilledButton.icon(onPressed: onPick, icon: const Icon(AppIcons.check), label: Text(label));
    final not = OutlinedButton(onPressed: onNot, child: Text(context.l10n.liveNotThis));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!certain) ...[
          Text(context.l10n.liveMaybe, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
          const SizedBox(height: Insets.sm),
        ],
        LiveProductRow(item, large: true),
        const SizedBox(height: Insets.md),
        if (context.textScale > 1.3) ...[
          pick,
          const SizedBox(height: Insets.sm),
          not,
        ] else
          Row(children: [not, const SizedBox(width: Insets.md), Expanded(child: pick)]),
      ],
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({required this.matches, required this.onPick, required this.onNone});

  final List<VisualMatch> matches;
  final ValueChanged<Item> onPick;
  final VoidCallback onNone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.liveWhich, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: Insets.xs),
        for (final match in matches)
          InkWell(
            borderRadius: BorderRadius.circular(Radii.md),
            onTap: () => onPick(match.item),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: Insets.sm), child: LiveProductRow(match.item)),
          ),
        const SizedBox(height: Insets.xs),
        OutlinedButton.icon(onPressed: onNone, icon: const Icon(AppIcons.search), label: Text(l10n.liveNoneOfThese)),
      ],
    );
  }
}

class _NoticeBar extends StatelessWidget {
  const _NoticeBar(this.notice);

  final ScanOutcome notice;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: notice.accepted ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.sm + 2),
          child: Row(
            children: [
              Icon(notice.accepted ? AppIcons.checkCircleFilled : AppIcons.warning, color: Colors.white, size: 20),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: Text(
                  notice.message!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
