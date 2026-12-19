import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../utils/money.dart';
import 'app_modal.dart';

/// Building blocks of the app's look (docs/UI_UX.md §2): tactile press
/// feedback, tinted icon tiles, gradient hero cards, count-up numbers, pill
/// controls and entrance motion. Screens compose these instead of styling
/// Material widgets one by one.

// ── Motion ─────────────────────────────────────────────────────────────────

/// Fades and lifts [child] in, staggered by [index] (lists, dashboards).
/// Does nothing when the OS asks for reduced motion.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0, this.offset = 0.06, this.baseDelay = Duration.zero});

  final Widget child;
  final int index;
  final double offset;
  final Duration baseDelay;

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;
    final delay = baseDelay + Duration(milliseconds: 35 * math.min(index, 10));
    return child
        .animate(delay: delay)
        .fadeIn(duration: 280.ms, curve: Curves.easeOutCubic)
        .slideY(begin: offset, end: 0, duration: 320.ms, curve: Curves.easeOutCubic);
  }
}

/// Scales its child down slightly while pressed: the "physical button" feel.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.97, this.haptic = false});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  /// Reached with the keyboard (Tab): a ring shows where Enter or Space
  /// will press (the owner's pick, 2026-12-15). Never shown after a tap.
  bool _focused = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  void _tap() {
    if (widget.haptic) HapticFeedback.selectionClick();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return FocusableActionDetector(
      enabled: widget.onTap != null,
      includeFocusSemantics: false,
      mouseCursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (show) {
        if (_focused != show) setState(() => _focused = show);
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          _tap();
          return null;
        }),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap == null ? null : _tap,
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onLongPress!();
              },
        // Outside the child, so it shows on a filled button of any colour.
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            AnimatedScale(
              scale: _down ? widget.scale : 1,
              duration: const Duration(milliseconds: 110),
              curve: Curves.easeOut,
              child: widget.child,
            ),
            if (_focused)
              Positioned(
                left: -4,
                top: -4,
                right: -4,
                bottom: -4,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Radii.md + 4),
                      border: Border.all(color: context.colors.primary, width: 2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Surfaces ───────────────────────────────────────────────────────────────

/// A white (dark: graphite) rounded card with a hairline border; tappable
/// with ripple + press scale when [onTap] is set.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Insets.lg),
    this.onTap,
    this.onLongPress,
    this.color,
    this.radius = Radii.lg,
    this.border = true,
    this.shadow = false,
    this.flat = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final double radius;
  final bool border;

  /// The wide, floating shadow (sticky bars, sheets) instead of the resting one.
  final bool shadow;

  /// No shadow at all: for a card nested inside another surface, where a
  /// second plane would read as a mistake.
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final shape = BorderRadius.circular(radius);
    final tint = color;
    final card = DecoratedBox(
      decoration: BoxDecoration(
        // A see-through tint over the card, not over the card's own shadow:
        // the shadow is painted under the whole shape and would show as grey.
        color: tint == null
            ? palette.card
            : flat
                ? tint
                : Color.alphaBlend(tint, palette.card),
        borderRadius: shape,
        border: border ? Border.all(color: palette.hairline.withValues(alpha: 0.8)) : null,
        boxShadow: shadow
            ? palette.shadow
            : flat
                ? null
                : palette.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, onLongPress: onLongPress, child: Padding(padding: padding, child: child)),
      ),
    );
    if (onTap == null && onLongPress == null) return card;
    return Pressable(scale: 0.985, child: card);
  }
}

/// Brand-gradient card with soft decorative rings: Home header, totals, receipts.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(Insets.xl), this.radius = 26, this.gradient});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: gradient ?? context.palette.hero),
        child: Stack(
          children: [
            const Positioned(right: -60, top: -70, child: _Ring(size: 200, opacity: 0.08)),
            const Positioned(right: 40, bottom: -90, child: _Ring(size: 160, opacity: 0.06)),
            const Positioned(left: -40, bottom: -50, child: _Ring(size: 120, opacity: 0.05)),
            Padding(
              padding: padding,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: context.palette.heroForeground),
                child: IconTheme.merge(data: IconThemeData(color: context.palette.heroForeground), child: child),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.opacity});
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [Colors.white.withValues(alpha: opacity * 1.6), Colors.white.withValues(alpha: opacity * 0.2)]),
        ),
      );
}

/// Rounded square with a tinted background and a colored icon.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color, this.size = 42, this.iconSize, this.radius, this.solid = false});

  final IconData icon;
  final Color? color;
  final double size;
  final double? iconSize;
  final double? radius;

  /// Solid color with a white icon (primary actions) instead of a tint.
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.primary;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: solid ? tint : tint.withValues(alpha: context.isDark ? 0.18 : 0.11),
        borderRadius: BorderRadius.circular(radius ?? size * 0.32),
      ),
      child: Icon(icon, size: iconSize ?? size * 0.5, color: solid ? Colors.white : tint),
    );
  }
}

/// Small rounded label with an optional icon (on hero cards and headers).
class InfoPill extends StatelessWidget {
  const InfoPill({super.key, required this.label, this.icon, this.color, this.background, this.onTap});

  final String label;
  final IconData? icon;
  final Color? color;
  final Color? background;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.colors.onSurface;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: background ?? fg.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 5)],
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    return onTap == null ? pill : Pressable(onTap: onTap, child: pill);
  }
}

/// Square-ish tonal icon button used in app bars and headers.
class TonalIconButton extends StatelessWidget {
  const TonalIconButton({super.key, required this.icon, required this.onPressed, this.tooltip, this.badge, this.onHero = false});

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final String? badge;

  /// White-on-glass style for gradient headers.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final bg = onHero ? Colors.white.withValues(alpha: 0.14) : context.palette.card;
    final fg = onHero ? Colors.white : context.colors.onSurface;
    Widget glyph = Icon(icon, size: 21, color: fg);
    if (badge != null) {
      glyph = Badge(label: Text(badge!), child: glyph);
    }
    final button = Pressable(
      onTap: onPressed,
      haptic: true,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(Radii.md),
          border: onHero ? Border.all(color: Colors.white.withValues(alpha: 0.12)) : Border.all(color: context.palette.hairline),
        ),
        child: glyph,
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

// ── Text & numbers ─────────────────────────────────────────────────────────

/// Section title with an optional "See all ›" action.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.actionLabel, this.onAction, this.padding = const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.md), this.trailing});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.2))),
          ?trailing,
          if (actionLabel != null && onAction != null)
            Pressable(
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(actionLabel!, style: context.text.labelLarge?.copyWith(color: context.colors.primary)),
                  const SizedBox(width: 2),
                  Icon(AppIcons.chevronRight, size: 14, color: context.colors.primary),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

/// A money amount that counts up/down to its new value.
class CountUpMoney extends StatelessWidget {
  const CountUpMoney(this.amount, {super.key, this.style, this.compact = false, this.whole = false, this.duration = const Duration(milliseconds: 900)});

  final num amount;

  /// Whole taka once it lands too ([formatWholeMoney]).
  final bool whole;
  final TextStyle? style;
  final bool compact;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final textStyle = moneyStyle(style ?? context.text.headlineMedium, weight: FontWeight.w800);
    // Whole taka while counting up; the exact amount, paisa and all, once
    // it lands.
    String format(num value) =>
        compact ? formatMoneyCompact(value) : formatMoney(value == amount.toDouble() && !whole ? amount : roundTo(value, 0));
    if (context.reduceMotion) return Text(format(amount), style: textStyle, maxLines: 1, overflow: TextOverflow.ellipsis);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: amount.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Text(format(value), style: textStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// ▲ 12% / ▼ 3% on a tinted pill.
class TrendBadge extends StatelessWidget {
  const TrendBadge({super.key, required this.percent, this.onHero = false});
  final double percent;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    // Under a twentieth of a percent rounds to 0%: no change, neither green
    // nor red, and no arrow claiming a direction.
    final flat = !percent.isFinite || percent.abs() < 0.05;
    final up = percent > 0;
    final color = onHero
        ? Colors.white
        : flat
            ? context.palette.muted
            : (up ? context.status.success : context.status.danger);
    final bg = onHero ? Colors.white.withValues(alpha: 0.16) : color.withValues(alpha: 0.12);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(flat ? AppIcons.remove : (up ? AppIcons.trendUp : AppIcons.trendDown), size: 13, color: color),
        const SizedBox(width: 4),
        Text(formatPercent(percent), style: context.text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

// ── Controls ───────────────────────────────────────────────────────────────

/// Pill segmented control (7D | 30D | 12M, In | Out). [expand] stretches the
/// segments across the available width, with a thumb that slides to the
/// choice; otherwise it hugs its labels.
///
/// For tabs that each own a page, use [PillTabBar] instead: it is the same
/// control, driven by the page the user is swiping.
class PillSegments<T> extends StatelessWidget {
  const PillSegments({super.key, required this.segments, required this.selected, required this.onChanged, this.expand = false});

  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    if (expand) {
      final index = segments.indexWhere((entry) => entry.$1 == selected);
      return TweenAnimationBuilder<double>(
        tween: Tween(end: index < 0 ? 0 : index.toDouble()),
        duration: context.reduceMotion ? Duration.zero : Motion.base,
        curve: Motion.easeOut,
        builder: (context, position, _) => _PillTrack(
          labels: [for (final entry in segments) entry.$2],
          position: position,
          selected: index,
          onTap: (i) {
            if (i == index) return;
            HapticFeedback.selectionClick();
            onChanged(segments[i].$1);
          },
        ),
      );
    }

    Widget segment((T, String) entry) {
      final active = entry.$1 == selected;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (active) return;
          HapticFeedback.selectionClick();
          onChanged(entry.$1);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: active ? context.palette.card : Colors.transparent,
            borderRadius: BorderRadius.circular(Radii.sm),
            boxShadow: active && !context.isDark ? const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))] : null,
          ),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: context.text.labelMedium!.copyWith(
              fontWeight: FontWeight.w800,
              color: active ? context.colors.onSurface : context.palette.muted,
            ),
            child: Text(entry.$2, textAlign: TextAlign.center, maxLines: 1),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: context.palette.field, borderRadius: BorderRadius.circular(Radii.md)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (final entry in segments) segment(entry)],
      ),
    );
  }
}

/// In-screen tabs (Products | Services, In | Out): the pill control of
/// [PillSegments], driven by a [TabController] whose [TabBarView] the user can
/// swipe.
///
/// The thumb and the label colours follow the page while it is being dragged,
/// so the control always says which tab the finger is taking you to; a tap
/// animates the page across. Pair the pages with [KeepAlivePage] so each tab
/// keeps its scroll position and loaded rows while the other is in front.
class PillTabBar extends StatelessWidget {
  const PillTabBar({super.key, required this.controller, required this.labels, this.icons, this.badges});

  final TabController controller;
  final List<String> labels;

  /// One per label, drawn before it.
  final List<IconData>? icons;

  /// One per label, drawn after it: a count, or null for none yet (still
  /// loading). "Customers 245 | Suppliers 18" says what is behind each tab
  /// before it is opened.
  final List<String?>? badges;

  @override
  Widget build(BuildContext context) {
    assert(labels.length == controller.length, 'One label per tab');
    final animation = controller.animation!;
    return AnimatedBuilder(
      animation: Listenable.merge([controller, animation]),
      builder: (context, _) => _PillTrack(
        labels: labels,
        icons: icons,
        badges: badges,
        position: animation.value,
        selected: controller.index,
        onTap: (i) {
          if (i == controller.index) return;
          HapticFeedback.selectionClick();
          controller.animateTo(i);
        },
      ),
    );
  }
}

/// The equal-width track and sliding thumb behind [PillTabBar] and an
/// expanded [PillSegments].
///
/// The chosen segment is tinted with the brand, as the bottom tab bar's
/// indicator and an active filter chip are, so "which one am I on" reads the
/// same everywhere in the app. [position] is fractional: 0 is the first
/// segment, 1 the second, and 0.4 is a swipe on its way from one to the
/// other, so the thumb and every colour follow the finger. Every label keeps
/// the same weight whether chosen or not, so nothing changes width as the
/// choice moves. Each segment takes taps across the whole height of the
/// track, padding included, so the target is never under [Layout.minTarget].
class _PillTrack extends StatelessWidget {
  const _PillTrack({required this.labels, required this.position, required this.selected, required this.onTap, this.icons, this.badges});

  final List<String> labels;
  final List<IconData>? icons;
  final List<String?>? badges;
  final double position;
  final int selected;
  final ValueChanged<int> onTap;

  static const _inset = 4.0;

  @override
  Widget build(BuildContext context) {
    final count = labels.length;
    final localizations = MaterialLocalizations.of(context);
    final scheme = context.colors;
    final muted = context.palette.muted;
    final chosen = scheme.onPrimaryContainer;

    Widget segment(int i) {
      // 1 when the thumb sits on this segment, 0 once it is a whole segment away.
      final t = (1 - (position - i).abs()).clamp(0.0, 1.0);
      final color = Color.lerp(muted, chosen, t)!;
      final icon = icons?[i];
      final badge = badges?[i];
      return MergeSemantics(
        child: Semantics(
          selected: i == selected,
          button: true,
          inMutuallyExclusiveGroup: true,
          label: localizations.tabLabel(tabIndex: i + 1, tabCount: count),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(i),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Layout.minTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.sm, vertical: _inset + 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 17, color: color), const SizedBox(width: 6)],
                    Flexible(
                      child: Text(
                        labels[i],
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w800, color: color, letterSpacing: -0.1),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        constraints: const BoxConstraints(minWidth: 22),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Color.lerp(context.palette.hairline, scheme.primary, t),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badge,
                          textAlign: TextAlign.center,
                          style: context.text.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: Color.lerp(muted, scheme.onPrimary, t),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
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

    return DecoratedBox(
      decoration: BoxDecoration(color: context.palette.field, borderRadius: BorderRadius.circular(Radii.md)),
      child: LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth - _inset * 2) / count;
        return Stack(children: [
          Positioned(
            left: _inset + width * position.clamp(0.0, count - 1.0),
            top: _inset,
            bottom: _inset,
            width: width,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(Radii.sm),
                border: Border.all(color: scheme.primary.withValues(alpha: context.isDark ? 0.45 : 0.3)),
                boxShadow: context.isDark ? null : [BoxShadow(color: scheme.primary.withValues(alpha: 0.12), blurRadius: 8, offset: const Offset(0, 2))],
              ),
            ),
          ),
          Row(children: [for (var i = 0; i < count; i++) Expanded(child: segment(i))]),
        ]);
      }),
    );
  }
}

/// Keeps a [TabBarView] page built while another tab is in front, so its
/// scroll position, search text and loaded rows are still there when the
/// user comes back, instead of the page reloading from the top.
class KeepAlivePage extends StatefulWidget {
  const KeepAlivePage({super.key, required this.child});
  final Widget child;

  @override
  State<KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<KeepAlivePage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Brand-gradient primary button with a soft glow (Collect, Complete sale).
class GradientButton extends StatelessWidget {
  const GradientButton({super.key, required this.label, required this.onPressed, this.icon, this.trailing, this.height = 56, this.loading = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? trailing;
  final double height;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Semantics(
      button: true,
      enabled: enabled,
      child: Pressable(
        onTap: enabled ? onPressed : null,
        haptic: true,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled || loading ? 1 : 0.5,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: Insets.xl),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.brandDark, AppColors.brand, AppColors.brandBright]),
              borderRadius: BorderRadius.circular(Radii.md + 2),
              boxShadow: enabled ? [BoxShadow(color: AppColors.brand.withValues(alpha: 0.25), blurRadius: 14, offset: const Offset(0, 5))] : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading)
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                else if (icon != null)
                  Icon(icon, color: Colors.white, size: 20),
                if (loading || icon != null) const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelLarge?.copyWith(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 10), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Page dots under a horizontal carousel.
class PageDots extends StatelessWidget {
  const PageDots({super.key, required this.count, required this.index, this.color});
  final int count;
  final int index;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final active = color ?? context.colors.primary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == index ? active : active.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

// ── Sheets ─────────────────────────────────────────────────────────────────

/// Standard bottom sheet: drag handle, title row with close, scrollable body.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext sheetContext) builder,
  String? subtitle,
  bool scrollable = true,
  double maxHeightFactor = 0.9,
}) {
  return showAppModal<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // Above the shell. Opened on a tab's own navigator, a sheet sat under
    // the floating tab bar and the + button, which covered its last rows
    // (and a long list's last options could not be scrolled clear of them).
    useRootNavigator: true,
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * maxHeightFactor),
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.md, Insets.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        if (subtitle != null) Text(subtitle, style: sheetContext.text.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(sheetContext).closeButtonTooltip,
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(AppIcons.close, size: 20),
                  ),
                ],
              ),
            ),
            if (scrollable)
              Flexible(child: SingleChildScrollView(child: SafeArea(top: false, child: builder(sheetContext))))
            else
              Flexible(child: SafeArea(top: false, child: builder(sheetContext))),
          ],
        ),
      ),
    ),
  );
}

/// Colour of an initials avatar, stable per label: the letters wear it, the
/// tile behind them a wash of it. [dark] gives the same hue, light enough to
/// read on a dark card.
Color avatarTint(String label, {bool dark = false}) {
  const darkTints = [
    Color(0xFF34D399),
    Color(0xFF60A5FA),
    Color(0xFFA78BFA),
    Color(0xFFF472B6),
    Color(0xFFFB923C),
    Color(0xFF22D3EE),
    Color(0xFFA3E635),
    Color(0xFFFACC15),
  ];
  const tints = [
    Color(0xFF059669),
    Color(0xFF2563EB),
    Color(0xFF7C3AED),
    Color(0xFFDB2777),
    Color(0xFFEA580C),
    Color(0xFF0891B2),
    Color(0xFF4D7C0F),
    Color(0xFFA16207),
  ];
  final hash = label.codeUnits.fold<int>(0, (h, c) => (h * 31 + c) & 0x7fffffff);
  return (dark ? darkTints : tints)[hash % tints.length];
}

// ── Summaries ──────────────────────────────────────────────────────────────

/// One figure in a [SummaryStrip] (Received, Due, Profit…). With [onTap] it
/// filters the list below; [selected] marks the filter that's on.
class SummaryStat {
  const SummaryStat(this.label, this.amount, {this.color, this.onTap, this.selected = false});
  final String label;
  final num amount;
  final Color? color;
  final VoidCallback? onTap;
  final bool selected;
}

/// The card on top of a transaction list: the headline total, then a row of
/// supporting figures split by hairlines.
class SummaryStrip extends StatelessWidget {
  const SummaryStrip({
    super.key,
    required this.label,
    required this.amount,
    this.caption,
    this.icon,
    this.stats = const [],
    this.whole = false,
    this.padding = const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xs),
  });

  final String label;
  final num amount;
  final String? caption;
  final IconData? icon;
  final List<SummaryStat> stats;

  /// Every figure in whole taka ([formatWholeMoney]).
  final bool whole;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[IconTile(icon!, size: 30), const SizedBox(width: Insets.sm)],
                Expanded(child: Text(label, style: context.text.labelLarge?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w600))),
                if (caption != null) InfoPill(label: caption!, color: context.colors.primary),
              ],
            ),
            const SizedBox(height: Insets.xs),
            CountUpMoney(amount, whole: whole, style: context.text.headlineMedium),
            if (stats.isNotEmpty) ...[
              const SizedBox(height: Insets.md),
              Divider(color: context.palette.hairline),
              const SizedBox(height: Insets.md),
              // Side by side while the labels fit; stacked once the user's
              // text size (or a long Bangla label) makes three columns a
              // row of ellipses.
              if (context.textScale > 1.3 || context.isNarrow && stats.length > 2)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < stats.length; i++) ...[
                      if (i > 0) Padding(padding: const EdgeInsets.symmetric(vertical: Insets.sm), child: Divider(height: 1, color: context.palette.hairline)),
                      _SummaryStatCell(stats[i], inline: true, whole: whole),
                    ],
                  ],
                )
              else
                IntrinsicHeight(
                  child: Row(
                    children: [
                      for (var i = 0; i < stats.length; i++) ...[
                        if (i > 0) VerticalDivider(width: Insets.xl, color: context.palette.hairline),
                        Expanded(child: _SummaryStatCell(stats[i], whole: whole)),
                      ],
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryStatCell extends StatelessWidget {
  const _SummaryStatCell(this.stat, {this.inline = false, this.whole = false});
  final SummaryStat stat;
  final bool whole;

  /// Label and figure on one line (the stacked layout), instead of above it.
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final tappable = stat.onTap != null;
    final accent = stat.color ?? context.colors.primary;
    final label = Text(
      stat.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.text.labelMedium?.copyWith(
        color: stat.selected ? accent : context.palette.muted,
        fontWeight: stat.selected ? FontWeight.w800 : null,
      ),
    );
    // Tappable figures hint at it; the active one shows how to clear it.
    final hint = tappable
        ? Icon(stat.selected ? AppIcons.close : AppIcons.chevronRight, size: 11, color: stat.selected ? accent : context.palette.subtle)
        : null;
    final amount = Text(
      formatMoneyCompact(whole ? roundTo(stat.amount, 0) : stat.amount),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: moneyStyle(context.text.titleMedium, weight: FontWeight.w800).copyWith(color: stat.color),
    );
    final content = inline
        ? Row(
            children: [
              Flexible(child: label),
              if (hint != null) ...[const SizedBox(width: 3), hint],
              const SizedBox(width: Insets.md),
              Flexible(child: Align(alignment: Alignment.centerRight, child: amount)),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(child: label),
                  if (hint != null) ...[const SizedBox(width: 3), hint],
                ],
              ),
              const SizedBox(height: 2),
              amount,
            ],
          );
    if (!tappable) return content;
    return Semantics(
      button: true,
      selected: stat.selected,
      child: Pressable(
        onTap: stat.onTap,
        haptic: true,
        // The tint reaches past the text so the figures stay aligned with
        // the untappable ones.
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -8,
              right: -8,
              top: -6,
              bottom: -6,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: stat.selected ? accent.withValues(alpha: 0.12) : Colors.transparent,
                  borderRadius: BorderRadius.circular(Radii.md),
                  border: Border.all(color: stat.selected ? accent.withValues(alpha: 0.45) : Colors.transparent),
                ),
              ),
            ),
            content,
          ],
        ),
      ),
    );
  }
}

/// Large screen title used by tab roots and list screens.
class LargeTitle extends StatelessWidget {
  const LargeTitle(this.text, {super.key, this.subtitle});
  final String text;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        if (subtitle != null) Text(subtitle!, style: context.text.bodySmall),
      ],
    );
  }
}

/// Icon tile + label row for popup menus.
class MenuRow extends StatelessWidget {
  const MenuRow({super.key, required this.icon, required this.label, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(children: [
        IconTile(icon, size: 32, color: color),
        const SizedBox(width: Insets.md),
        Flexible(child: Text(label, style: context.text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w600))),
      ]);
}

/// Paid vs. due as a slim two-tone bar.
class PaidProgress extends StatelessWidget {
  const PaidProgress({super.key, required this.paid, required this.total, this.onHero = false});
  final num paid;
  final num total;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final fraction = total <= 0 ? 1.0 : (paid / total).clamp(0.0, 1.0).toDouble();
    final track = onHero ? Colors.white.withValues(alpha: 0.18) : context.palette.field;
    final fill = onHero ? AppColors.mint : context.status.success;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 8,
        child: Stack(children: [
          Positioned.fill(child: ColoredBox(color: track)),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: fraction),
            duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: value,
                heightFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(999))),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Animated success check: a ring that pops in, then the tick.
class SuccessBadge extends StatelessWidget {
  const SuccessBadge({super.key, this.size = 88});
  final double size;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.brandBright, AppColors.brandDark]),
        boxShadow: [BoxShadow(color: AppColors.brand.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Icon(AppIcons.check, color: Colors.white, size: size * 0.48),
    );
    final halo = Container(
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.brand.withValues(alpha: 0.1)),
      child: badge,
    );
    if (context.reduceMotion) return halo;
    return halo
        .animate()
        .scale(begin: const Offset(0.4, 0.4), end: const Offset(1, 1), duration: 520.ms, curve: Curves.elasticOut)
        .fadeIn(duration: 200.ms);
  }
}

/// One line under a checkout's amount field: change to give back, or what
/// stays owed. Shared by the sale and purchase checkouts so both read alike.
class CheckoutNote extends StatelessWidget {
  const CheckoutNote({super.key, required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.sm + 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(Radii.md)),
        child: Row(children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: Insets.sm),
          Expanded(child: Text(text, style: context.text.labelLarge?.copyWith(color: color))),
        ]),
      );
}

/// "Pay this bill from the advance" (NEXT_TASKS ০খ): what the customer paid
/// ahead, and once switched on, what comes off it and what stays.
class AdvanceCard extends StatelessWidget {
  const AdvanceCard({super.key, required this.held, required this.used, required this.on, required this.onChanged});
  final Money held;
  final Money used;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tone = context.status.success;
    return Material(
      color: tone.withValues(alpha: 0.08),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: BorderSide(color: tone.withValues(alpha: 0.35)),
      ),
      child: SwitchListTile.adaptive(
        value: on,
        onChanged: onChanged,
        secondary: Icon(AppIcons.wallet, color: tone),
        title: Text(l10n.payFromAdvance, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(
          on ? l10n.fromAdvanceHelp(formatMoney(used), formatMoney(roundMoney(held - used))) : l10n.advanceAvailable(formatMoney(held)),
          style: context.text.bodySmall,
        ),
      ),
    );
  }
}
