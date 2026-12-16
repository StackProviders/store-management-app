import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../utils/dates.dart';
import 'feedback.dart';
import 'premium.dart';

/// Chip that opens date-range presets (plus a custom range picker).
class DateRangeChip extends StatelessWidget {
  const DateRangeChip({super.key, required this.value, required this.onChanged, this.label});
  final DateRangeValue value;

  /// Instead of the range's own name: "December 2026" for a month.
  final String? label;
  final ValueChanged<DateRangeValue> onChanged;

  Future<void> _open(BuildContext context) async {
    final presets = DateRangeValue.presets();
    final picked = await pickOption<DateRangePreset>(
      context,
      title: context.l10n.dateRange,
      options: [...presets.map((p) => p.preset), DateRangePreset.custom],
      label: (p) => p == DateRangePreset.custom ? context.l10n.customRange : presets.firstWhere((v) => v.preset == p).label,
      selected: value.preset,
      icon: (p) => p == DateRangePreset.custom ? AppIcons.dateRange : AppIcons.calendar,
    );
    if (picked == null || !context.mounted) return;
    if (picked == DateRangePreset.custom) {
      final now = DateTime.now();
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2015),
        lastDate: DateTime(now.year, now.month, now.day),
        initialDateRange: value.from == null ? null : DateTimeRange(start: value.from!, end: value.to ?? value.from!),
      );
      if (range != null) onChanged(DateRangeValue(from: range.start, to: range.end));
      return;
    }
    onChanged(presets.firstWhere((p) => p.preset == picked));
  }

  @override
  Widget build(BuildContext context) {
    // Depend on the locale so the label follows a language switch.
    Localizations.localeOf(context);
    return FilterPill(icon: AppIcons.calendar, label: label ?? value.label, active: !value.isAll, onTap: () => _open(context));
  }
}

/// Payment filter values on the sales and purchase lists. `due` is anything
/// with a balance left (partial + unpaid); tapping Due on the summary picks it,
/// tapping Received / Paid picks `paid`.
const paymentFilterOptions = ['paid', 'due', 'partial', 'unpaid'];

/// List query for a payment filter. The summary above a list only counts
/// [settledStatus] rows (completed sales, received purchases), so while a
/// payment filter is on and no status is picked, drafts stay out and the list
/// matches the figure that was tapped.
Map<String, dynamic> paymentFilterQuery(String? payment, {String? status, required String settledStatus}) => {
      'paymentStatus': payment == 'due' ? 'partial,unpaid' : payment,
      'status': status ?? (payment == null ? null : settledStatus),
    };

/// A chip that opens a single-choice list; `null` means "Any".
class OptionFilterChip<T> extends StatelessWidget {
  const OptionFilterChip({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.optionLabel,
    required this.onChanged,
    this.icon,
  });

  final String label;
  final T? value;
  final List<T> options;
  final String Function(T) optionLabel;
  final ValueChanged<T?> onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return FilterPill(
      icon: icon,
      label: value == null ? label : optionLabel(value as T),
      active: value != null,
      onTap: () async {
        final picked = await pickOption<Object>(
          context,
          title: label,
          options: <Object>['__any__', ...options.cast<Object>()],
          label: (o) => o == '__any__' ? context.l10n.any : optionLabel(o as T),
          selected: value ?? '__any__',
        );
        if (picked == null) return;
        onChanged(picked == '__any__' ? null : picked as T);
      },
    );
  }
}

/// Rounded filter button: tinted when a filter is set, with a ▾ affordance
/// unless [chevron] is off (a one-tap on/off filter opens nothing).
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.active, required this.onTap, this.icon, this.chevron = true});

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final fg = active ? context.colors.onPrimaryContainer : context.colors.onSurface;
    return Pressable(
      onTap: onTap,
      haptic: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? context.colors.primaryContainer : context.palette.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? context.colors.primary.withValues(alpha: 0.35) : context.palette.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 6)],
            Text(label, style: context.text.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w700)),
            if (chevron) ...[
              const SizedBox(width: 4),
              Icon(AppIcons.expandMore, size: 12, color: fg.withValues(alpha: 0.7)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Horizontal scroller for filter chips under a search field.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 8),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: Insets.sm),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}
