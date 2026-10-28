import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../network/api_exception.dart';
import '../utils/money.dart';
import 'premium.dart';

export 'premium.dart';

/// Amount in BDT with tabular figures. [colored] tints positive/negative.
class MoneyText extends StatelessWidget {
  const MoneyText(this.amount, {super.key, this.style, this.colored = false, this.compact = false, this.weight = FontWeight.w600});

  final num amount;
  final TextStyle? style;
  final bool colored;
  final bool compact;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    var textStyle = moneyStyle(style ?? context.text.titleMedium, weight: weight);
    if (colored && amount != 0) {
      textStyle = textStyle.copyWith(color: amount > 0 ? context.status.success : context.status.danger);
    }
    return Text(compact ? formatMoneyCompact(amount) : formatMoney(amount), style: textStyle, maxLines: 1, overflow: TextOverflow.ellipsis);
  }
}

/// What one invoice earned, as a compact row label.
///
/// Only the roles the server grants `viewPurchasePrice` to — owner and
/// manager — get a `profit` on a sale at all, so a screen that has none shows
/// nothing here rather than ৳0: "not yours to see" is not a zero margin.
/// A sale below cost reads in the danger tone, with the same warning icon the
/// till shows when a price is set under what the goods cost.
class SaleProfitLabel extends StatelessWidget {
  const SaleProfitLabel(this.profit, {super.key, this.style});

  final int profit;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final loss = profit < 0;
    final tone = loss ? context.status.danger : context.status.success;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loss) ...[
          Icon(AppIcons.warning, size: 12, color: tone),
          const SizedBox(width: 3),
        ],
        Text(
          context.l10n.profitAmount(formatMoney(profit)),
          style: (style ?? context.text.labelSmall)?.copyWith(color: tone, fontWeight: FontWeight.w700),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

enum Tone { success, warning, danger, info, neutral, primary }

Tone toneFor(String status) {
  switch (status.toLowerCase()) {
    case 'paid':
    case 'completed':
    case 'received':
    case 'delivered':
    case 'active':
    case 'approved':
    case 'resellable':
    case 'ready_for_handover':
    case 'resolved':
    case 'replaced':
    case 'repaired':
    case 'refunded':
    case 'in_warranty':
      return Tone.success;
    case 'partial':
    case 'pending':
    case 'expiring-soon':
    case 'low':
    case 'draft':
    case 'in_repair':
    case 'awaiting_stock':
    case 'awaiting_replacement':
    case 'partly_returned':
      return Tone.warning;
    case 'unpaid':
    case 'cancelled':
    case 'rejected':
    case 'expired':
    case 'overdue':
    case 'out':
    case 'defective':
    case 'damaged':
    case 'out_of_warranty':
    // A sale whose goods all came back.
    case 'returned':
      return Tone.danger;
    case 'confirmed':
    case 'processing':
    // Warranty service: a case someone still has to act on.
    case 'open':
    case 'with_supplier':
    case 'exchanged':
    case 'partly_exchanged':
      return Tone.info;
    case 'shipped':
      return Tone.primary;
    default:
      return Tone.neutral;
  }
}

Color toneColor(BuildContext context, Tone tone) {
  final s = context.status;
  switch (tone) {
    case Tone.success:
      return s.success;
    case Tone.warning:
      return s.warning;
    case Tone.danger:
      return s.danger;
    case Tone.info:
      return s.info;
    case Tone.primary:
      return context.colors.primary;
    case Tone.neutral:
      return context.colors.onSurfaceVariant;
  }
}

String humanize(String value) {
  if (value.isEmpty) return value;
  final spaced = value.replaceAll(RegExp(r'[_-]'), ' ');
  return spaced[0].toUpperCase() + spaced.substring(1);
}

/// Display name of a server status value in the current language
/// (falls back to a humanized English word for unknown values).
String statusLabel(String status) {
  final l10n = currentL10n;
  return switch (status.toLowerCase()) {
    'paid' => l10n.statusPaid,
    'partial' => l10n.statusPartial,
    'unpaid' => l10n.statusUnpaid,
    'due' => l10n.due,
    'draft' => l10n.statusDraft,
    'completed' => l10n.statusCompleted,
    'cancelled' => l10n.statusCancelled,
    'pending' => l10n.statusPending,
    'confirmed' => l10n.statusConfirmed,
    'processing' => l10n.statusProcessing,
    'shipped' => l10n.statusShipped,
    'delivered' => l10n.statusDelivered,
    'active' => l10n.statusActive,
    'inactive' => l10n.statusInactive,
    'approved' => l10n.statusApproved,
    'rejected' => l10n.statusRejected,
    'received' => l10n.statusReceived,
    'overdue' => l10n.statusOverdue,
    'expired' => l10n.statusExpired,
    'expiring-soon' => l10n.statusExpiringSoon,
    'open' => l10n.statusOpen,
    'in_repair' => l10n.statusInRepair,
    'awaiting_stock' => l10n.statusAwaitingStock,
    'awaiting_replacement' => l10n.statusAwaitingReplacement,
    'with_supplier' => l10n.statusWithSupplier,
    'ready_for_handover' => l10n.statusReadyForHandover,
    'resolved' => l10n.statusResolved,
    'replaced' => l10n.statusReplaced,
    'repaired' => l10n.statusRepaired,
    'refunded' => l10n.statusRefunded,
    'returned' => l10n.statusReturned,
    'partly_returned' => l10n.statusPartlyReturned,
    'exchanged' => l10n.statusExchanged,
    'partly_exchanged' => l10n.statusPartlyExchanged,
    'in_warranty' => l10n.coverageInWarranty,
    'out_of_warranty' => l10n.coverageOutOfWarranty,
    'none' => l10n.coverageNone,
    'resellable' => l10n.statusResellable,
    'damaged' => l10n.statusDamaged,
    'defective' => l10n.statusDefective,
    'low' => l10n.statusLow,
    'out' => l10n.statusOut,
    _ => humanize(status),
  };
}

/// Status pill with text + color (never color alone, for accessibility).
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.label, this.tone, this.dense = false});

  final String status;
  final String? label;
  final Tone? tone;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild on a language switch
    final color = toneColor(context, tone ?? toneFor(status));
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 7 : 9, vertical: dense ? 3 : 4),
      decoration: BoxDecoration(color: color.withValues(alpha: context.isDark ? 0.18 : 0.11), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          SizedBox(width: dense ? 4 : 5),
          Flexible(
            child: Text(
              label ?? statusLabel(status),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: dense ? 10.5 : 11.5, letterSpacing: 0.1),
            ),
          ),
        ],
      ),
    );
  }
}

/// A titled card section used on detail screens and forms.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.trailing, required this.child, this.padding = const EdgeInsets.all(Insets.lg)});

  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Expanded(child: Text(title!, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.1))),
                ?trailing,
              ],
            ),
            const SizedBox(height: Insets.md),
          ],
          child,
        ],
      ),
    );
  }
}

/// Label on the left, value on the right.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.label, this.value, {super.key, this.valueWidget, this.emphasize = false});

  final String label;
  final String? value;
  final Widget? valueWidget;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final valueStyle = emphasize
        ? moneyStyle(context.text.titleMedium, weight: FontWeight.w800)
        : context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: context.text.bodyMedium?.copyWith(color: context.palette.muted))),
          const SizedBox(width: Insets.md),
          Flexible(
            flex: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: valueWidget ?? Text(value ?? '—', style: valueStyle, textAlign: TextAlign.right),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final primary = context.colors.primary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xxl),
        child: FadeSlideIn(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Layered halo: soft outer ring, tinted disc, icon.
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(shape: BoxShape.circle, color: primary.withValues(alpha: 0.05)),
                child: Container(
                  width: 76,
                  height: 76,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [primary.withValues(alpha: 0.18), primary.withValues(alpha: 0.06)],
                    ),
                  ),
                  child: Icon(icon, size: 34, color: primary),
                ),
              ),
              const SizedBox(height: Insets.lg),
              Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.center),
              if (message != null) ...[
                const SizedBox(height: Insets.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Text(message!, style: context.text.bodyMedium?.copyWith(color: context.palette.muted), textAlign: TextAlign.center),
                ),
              ],
              if (action != null) ...[const SizedBox(height: Insets.xl), action!],
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry, this.compact = false});

  final Object error;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final apiError = ApiException.from(error);
    final icon = apiError.isNetwork
        ? AppIcons.wifiOff
        : apiError.isForbidden
            ? AppIcons.lock
            : apiError.isNotFound
                ? AppIcons.searchOff
                : AppIcons.error;
    final l10n = context.l10n;
    final title = apiError.isNetwork
        ? l10n.errorCantConnect
        : apiError.isForbidden
            ? l10n.errorNoAccess
            : apiError.isNotFound
                ? l10n.errorNotFound
                : l10n.errorGeneric;
    if (compact) {
      return AppCard(
        padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.sm),
        child: Row(
          children: [
            IconTile(icon, color: context.status.danger, size: 36),
            const SizedBox(width: Insets.md),
            Expanded(child: Text(apiError.message, style: context.text.bodyMedium, maxLines: 3, overflow: TextOverflow.ellipsis)),
            if (onRetry != null) TextButton(onPressed: onRetry, child: Text(l10n.retry)),
          ],
        ),
      );
    }
    return EmptyState(
      icon: icon,
      title: title,
      message: apiError.message,
      action: onRetry == null ? null : OutlinedButton.icon(onPressed: onRetry, icon: const Icon(AppIcons.refresh), label: Text(l10n.tryAgain)),
    );
  }
}

/// Placeholder bar while content loads (wrap groups in [Shimmer]).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 8});
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.colors.onSurface.withValues(alpha: context.isDark ? 0.09 : 0.065),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// A light sweep across skeletons so loading feels alive (off with reduced motion).
class Shimmer extends StatelessWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;
    return child
        .animate(onPlay: (controller) => controller.repeat())
        .shimmer(duration: 1400.ms, color: context.isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.7));
  }
}

/// Card-row skeletons matching the app's list rows. A plain column (not a
/// scroll view), so it also works inside slivers that measure their child.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 7, this.padding = const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.lg)});
  final int count;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Shimmer(
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i > 0) const SizedBox(height: Insets.sm),
                _skeletonRow(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _skeletonRow(BuildContext context) => Container(
          padding: const EdgeInsets.all(Insets.md + 2),
          decoration: BoxDecoration(color: context.palette.card, borderRadius: BorderRadius.circular(Radii.lg)),
          child: const Row(
            children: [
              SkeletonBox(width: 44, height: 44, radius: 14),
              SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [SkeletonBox(width: 150), SizedBox(height: 8), SkeletonBox(width: 96, height: 11)],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [SkeletonBox(width: 72), SizedBox(height: 8), SkeletonBox(width: 44, height: 11)],
              ),
            ],
          ),
        );
}

/// Loading / error / data for an [AsyncValue].
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({super.key, required this.value, required this.data, this.onRetry, this.loading});

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: data,
      loading: () => loading ?? const SkeletonList(),
      error: (error, _) => ErrorView(error: error, onRetry: onRetry),
      skipLoadingOnRefresh: true,
    );
  }
}

/// Network image (ImageKit-aware) or initials fallback.
class AppAvatar extends StatelessWidget {
  const AppAvatar({super.key, this.imageUrl, required this.label, this.size = 44, this.square = false, this.icon, this.glass = false});

  final String? imageUrl;
  final String label;
  final double size;
  final bool square;
  final IconData? icon;

  /// White-on-glass initials for gradient headers.
  final bool glass;

  /// First letters of the first two words that start with a letter
  /// ("Redmi Note 13 (8/256)" → RN), so codes and sizes don't leak in.
  String get _initials {
    final words = label.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    final lettered = words.where((w) => RegExp(r'^\p{L}', unicode: true).hasMatch(w)).toList();
    final source = lettered.isEmpty ? words : lettered;
    final first = String.fromCharCode(source.first.runes.first);
    if (source.length == 1) return first.toUpperCase();
    return (first + String.fromCharCode(source[1].runes.first)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final radius = square ? BorderRadius.circular(size * 0.3) : BorderRadius.circular(size / 2);
    final tint = glass ? Colors.white : (icon != null ? context.colors.primary : avatarTint(label));
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tint.withValues(alpha: glass ? 0.2 : (context.isDark ? 0.22 : 0.13)), borderRadius: radius),
      child: icon != null
          ? Icon(icon, color: tint, size: size * 0.5)
          : Text(_initials, style: TextStyle(color: tint, fontWeight: FontWeight.w800, fontSize: size * 0.36, letterSpacing: -0.2)),
    );
    final url = imageUrl;
    if (url == null || url.isEmpty) return fallback;
    final pixel = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: radius,
      child: CachedNetworkImage(
        imageUrl: thumbnailUrl(url, pixel),
        width: size,
        height: size,
        fit: BoxFit.cover,
        memCacheWidth: pixel,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      ),
    );
  }
}

/// ImageKit URL transform for a resized thumbnail; other hosts unchanged.
String thumbnailUrl(String url, int width) {
  if (!url.contains('ik.imagekit.io') || url.contains('/tr:')) return url;
  final uri = Uri.parse(url);
  final segments = [...uri.pathSegments];
  if (segments.isEmpty) return url;
  segments.insert(1, 'tr:w-$width');
  return uri.replace(pathSegments: segments).toString();
}

/// KPI tile for dashboards and summaries.
class KpiCard extends StatelessWidget {
  const KpiCard({super.key, required this.label, required this.value, this.caption, this.icon, this.tone, this.onTap, this.width});

  final String label;
  final Widget value;
  final String? caption;
  final IconData? icon;
  final Tone? tone;
  final VoidCallback? onTap;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final color = tone == null ? context.colors.primary : toneColor(context, tone!);
    return SizedBox(
      width: width,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(Insets.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (icon != null) IconTile(icon!, color: color, size: 34),
                const Spacer(),
                if (onTap != null) Icon(AppIcons.chevronRight, size: 14, color: context.palette.subtle),
              ],
            ),
            const SizedBox(height: Insets.md),
            Text(
              label,
              style: context.text.labelMedium?.copyWith(color: context.palette.muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            DefaultTextStyle.merge(style: moneyStyle(context.text.titleLarge, weight: FontWeight.w800), child: value),
            if (caption != null) ...[
              const SizedBox(height: 2),
              Text(caption!, style: context.text.bodySmall?.copyWith(color: context.palette.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small grey label above a group of fields or list.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, Insets.sm)});
  final String text;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: context.text.labelSmall?.copyWith(color: context.palette.subtle, letterSpacing: 1.0, fontWeight: FontWeight.w800),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Full-width primary action pinned above the keyboard/bottom inset.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child, this.top});
  final Widget child;
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.xl)),
        border: Border(top: BorderSide(color: context.palette.hairline)),
        boxShadow: context.palette.shadow,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md + 2, Insets.lg, Insets.md),
          // Primary actions span the full width (docs/UI_UX.md §2 touch targets).
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [?top, child]),
        ),
      ),
    );
  }
}
