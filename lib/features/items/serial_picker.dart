import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/barcode.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';

/// Opens the serial picker for a tracked item. Null when it was dismissed,
/// otherwise the serials chosen (possibly none).
///
/// [title] and [actionLabel] let a caller say what the serials are for — the
/// POS and returns pick units to sell, the stock sheet picks units to take off
/// the shelf. [variantId] narrows the list to one combination of an item
/// counted by option, because a line takes its units from one of them
/// (docs/VARIANT_STOCK_PLAN.md).
Future<List<String>?> pickSerials(
  BuildContext context,
  Item item, {
  List<String> selected = const [],
  String? title,
  String Function(int count)? actionLabel,
  String? variantId,
}) {
  return showAppModal<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.85,
      child: SerialPicker(item: item, selected: selected, title: title, actionLabel: actionLabel, variantId: variantId),
    ),
  );
}

/// Choose / scan serial numbers for a tracked item (from its unsold serials).
/// The list comes from the server: the on-device catalog carries no serials.
class SerialPicker extends ConsumerStatefulWidget {
  const SerialPicker({super.key, required this.item, required this.selected, this.title, this.actionLabel, this.variantId});
  final Item item;
  final List<String> selected;
  final String? title;
  final String Function(int count)? actionLabel;

  /// Only this combination's units, for an item counted by option.
  final String? variantId;

  @override
  ConsumerState<SerialPicker> createState() => _SerialPickerState();
}

class _SerialPickerState extends ConsumerState<SerialPicker> {
  late final Set<String> _selected = {...widget.selected};
  List<String>? _available;
  Object? _error;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final detail = Item.fromJson(await ref.read(apiClientProvider).getJson('/items/${widget.item.id}'));
      final offered = detail.serialsOf(widget.variantId).map((s) => s.serialNo);
      setState(() => _available = {...offered, ..._selected}.toList()..sort());
    } catch (error) {
      setState(() => _error = error);
    }
  }

  Future<void> _scan() async {
    await scanContinuous(context, title: context.l10n.scanSerials, onScan: (code) {
      final match = _available?.firstWhere((s) => serialMatchesScan(s, code), orElse: () => '');
      if (match == null || match.isEmpty) {
        return ScanOutcome.rejected(ScanReject.notForThisItem, message: context.l10n.serialNotForThisItem(code));
      }
      if (_selected.contains(match)) {
        return ScanOutcome.rejected(ScanReject.alreadyAdded, message: context.l10n.serialAlreadyAdded(match));
      }
      setState(() => _selected.add(match));
      return const ScanOutcome.accepted();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = _available ?? const <String>[];
    final list = all.where((s) => s.toLowerCase().contains(_filter.toLowerCase())).toList();
    // "Select all" works on what the search left on screen, so a shop can tick
    // one batch at a time; once they are all on, the same button clears them.
    final allShown = list.isNotEmpty && list.every(_selected.contains);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
          child: Row(children: [
            Expanded(child: Text(widget.title ?? l10n.serialNumbersFor(widget.item.name), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            IconButton.filledTonal(tooltip: l10n.scan, onPressed: _scan, icon: const Icon(AppIcons.scan)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
          child: SearchField(hint: l10n.filter, onChanged: (v) => setState(() => _filter = v)),
        ),
        if (all.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.sm, 0),
            child: Row(children: [
              Expanded(
                child: Text(l10n.serialsSelectedOf(_selected.length, all.length), style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
              ),
              TextButton.icon(
                onPressed: list.isEmpty
                    ? null
                    : () => setState(() => allShown ? _selected.removeAll(list) : _selected.addAll(list)),
                icon: Icon(allShown ? AppIcons.close : AppIcons.checkCircle, size: 18),
                label: Text(allShown ? l10n.clear : l10n.selectAllCount(list.length)),
              ),
            ]),
          ),
        Expanded(
          child: _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : _available == null
                  // Sized for the sheet, so the placeholder is not cut off.
                  ? const SkeletonList(count: 5)
                  : list.isEmpty
                      ? EmptyState(
                          icon: AppIcons.qrCode,
                          title: all.isEmpty ? l10n.noSerialsInStock : l10n.noMatch,
                          message: all.isEmpty ? l10n.receiveSerialsFirst : null,
                        )
                      : ListView(
                          children: [
                            for (final serial in list)
                              CopyOnHold(
                                text: serial,
                                child: CheckboxListTile(
                                  value: _selected.contains(serial),
                                  title: Text(serial),
                                  onChanged: (v) => setState(() => v == true ? _selected.add(serial) : _selected.remove(serial)),
                                ),
                              ),
                          ],
                        ),
        ),
        BottomActionBar(
          child: FilledButton(
            onPressed: () => Navigator.pop(context, _selected.toList()),
            child: Text((widget.actionLabel ?? l10n.useSerials)(_selected.length)),
          ),
        ),
      ],
    );
  }
}
