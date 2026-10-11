import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../utils/dates.dart';
import 'feedback.dart';

/// Chip that opens date-range presets (plus a custom range picker).
class DateRangeChip extends StatelessWidget {
  const DateRangeChip({super.key, required this.value, required this.onChanged});
  final DateRangeValue value;
  final ValueChanged<DateRangeValue> onChanged;

  Future<void> _open(BuildContext context) async {
    final presets = DateRangeValue.presets();
    final picked = await pickOption<DateRangePreset>(
      context,
      title: context.l10n.dateRange,
      options: [...presets.map((p) => p.preset), DateRangePreset.custom],
      label: (p) => p == DateRangePreset.custom ? context.l10n.customRange : presets.firstWhere((v) => v.preset == p).label,
      selected: value.preset,
      icon: (p) => p == DateRangePreset.custom ? Icons.date_range_rounded : Icons.calendar_today_outlined,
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
    return FilterChip(
      avatar: const Icon(Icons.calendar_today_outlined, size: 16),
      label: Text(value.label),
      selected: !value.isAll,
      showCheckmark: false,
      onSelected: (_) => _open(context),
    );
  }
}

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
    return FilterChip(
      avatar: icon == null ? null : Icon(icon, size: 16),
      label: Text(value == null ? label : optionLabel(value as T)),
      selected: value != null,
      showCheckmark: false,
      onSelected: (_) async {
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

/// Horizontal scroller for filter chips under a search field.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 6),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: Insets.sm),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}
