import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../network/api_exception.dart';
import '../utils/money.dart';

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
      return Tone.success;
    case 'partial':
    case 'pending':
    case 'expiring-soon':
    case 'low':
    case 'draft':
      return Tone.warning;
    case 'unpaid':
    case 'cancelled':
    case 'rejected':
    case 'expired':
    case 'overdue':
    case 'out':
    case 'defective':
    case 'damaged':
      return Tone.danger;
    case 'confirmed':
    case 'processing':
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
      padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 8, vertical: dense ? 2 : 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
      child: Text(
        label ?? statusLabel(status),
        style: context.text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600, fontSize: dense ? 10.5 : 11.5),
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
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Expanded(child: Text(title!, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                  ?trailing,
                ],
              ),
              const SizedBox(height: Insets.md),
            ],
            child,
          ],
        ),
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
        ? moneyStyle(context.text.titleMedium, weight: FontWeight.w700)
        : context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w500);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant))),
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: context.colors.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(icon, size: 36, color: context.colors.primary),
            ),
            const SizedBox(height: Insets.lg),
            Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: Insets.sm),
              Text(message!, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant), textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: Insets.lg), action!],
          ],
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
        ? Icons.wifi_off_rounded
        : apiError.isForbidden
            ? Icons.lock_outline_rounded
            : apiError.isNotFound
                ? Icons.search_off_rounded
                : Icons.error_outline_rounded;
    final l10n = context.l10n;
    final title = apiError.isNetwork
        ? l10n.errorCantConnect
        : apiError.isForbidden
            ? l10n.errorNoAccess
            : apiError.isNotFound
                ? l10n.errorNotFound
                : l10n.errorGeneric;
    if (compact) {
      return ListTile(
        leading: Icon(icon, color: context.status.danger),
        title: Text(apiError.message),
        trailing: onRetry == null ? null : TextButton(onPressed: onRetry, child: Text(l10n.retry)),
      );
    }
    return EmptyState(
      icon: icon,
      title: title,
      message: apiError.message,
      action: onRetry == null ? null : OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: Text(l10n.tryAgain)),
    );
  }
}

/// Grey placeholder bars while content loads.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 6});
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.colors.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 8, this.padding = const EdgeInsets.all(Insets.lg)});
  final int count;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: Insets.md),
      itemBuilder: (_, _) => const Row(
        children: [
          SkeletonBox(width: 44, height: 44, radius: 22),
          SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [SkeletonBox(width: 160), SizedBox(height: 8), SkeletonBox(width: 100, height: 12)],
            ),
          ),
          SkeletonBox(width: 70),
        ],
      ),
    );
  }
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
  const AppAvatar({super.key, this.imageUrl, required this.label, this.size = 44, this.square = false, this.icon});

  final String? imageUrl;
  final String label;
  final double size;
  final bool square;
  final IconData? icon;

  String get _initials {
    final parts = label.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final radius = square ? BorderRadius.circular(10) : BorderRadius.circular(size / 2);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: context.colors.primary.withValues(alpha: 0.12), borderRadius: radius),
      child: icon != null
          ? Icon(icon, color: context.colors.primary, size: size * 0.5)
          : Text(_initials, style: TextStyle(color: context.colors.primary, fontWeight: FontWeight.w700, fontSize: size * 0.36)),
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
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Insets.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: color),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        label,
                        style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Insets.sm),
                DefaultTextStyle.merge(style: moneyStyle(context.text.titleLarge, weight: FontWeight.w700), child: value),
                if (caption != null) ...[
                  const SizedBox(height: 2),
                  Text(caption!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant), maxLines: 1),
                ],
              ],
            ),
          ),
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
              style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant, letterSpacing: 0.8, fontWeight: FontWeight.w700),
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
    return Material(
      color: context.theme.scaffoldBackgroundColor,
      elevation: 8,
      shadowColor: Colors.black26,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [?top, child]),
        ),
      ),
    );
  }
}
