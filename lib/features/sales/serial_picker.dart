import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/barcode.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';

/// Opens the serial picker for a tracked item. Null when it was dismissed,
/// otherwise the serials chosen (possibly none).
Future<List<String>?> pickSerials(BuildContext context, Item item, {List<String> selected = const []}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(heightFactor: 0.85, child: SerialPicker(item: item, selected: selected)),
  );
}

/// Choose / scan serial numbers for a tracked item (from its unsold serials).
/// The list comes from the server: the on-device catalog carries no serials.
class SerialPicker extends ConsumerStatefulWidget {
  const SerialPicker({super.key, required this.item, required this.selected});
  final Item item;
  final List<String> selected;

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
      setState(() => _available = {...detail.availableSerials, ..._selected}.toList()..sort());
    } catch (error) {
      setState(() => _error = error);
    }
  }

  Future<void> _scan() async {
    await scanContinuous(context, title: context.l10n.scanSerials, onScan: (code) {
      final match = _available?.firstWhere((s) => serialMatchesScan(s, code), orElse: () => '');
      if (match == null || match.isEmpty) return false;
      setState(() => _selected.add(match));
      return true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = (_available ?? const <String>[]).where((s) => s.toLowerCase().contains(_filter.toLowerCase())).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
          child: Row(children: [
            Expanded(child: Text(context.l10n.serialNumbersFor(widget.item.name), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            IconButton.filledTonal(onPressed: _scan, icon: const Icon(AppIcons.scan)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(AppIcons.search), hintText: context.l10n.filter, isDense: true),
            onChanged: (v) => setState(() => _filter = v),
          ),
        ),
        Expanded(
          child: _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : _available == null
                  ? const SkeletonList()
                  : list.isEmpty
                      ? EmptyState(icon: AppIcons.qrCode, title: context.l10n.noSerialsInStock, message: context.l10n.receiveSerialsFirst)
                      : ListView(
                          children: [
                            for (final serial in list)
                              CheckboxListTile(
                                value: _selected.contains(serial),
                                title: Text(serial),
                                onChanged: (v) => setState(() => v == true ? _selected.add(serial) : _selected.remove(serial)),
                              ),
                          ],
                        ),
        ),
        BottomActionBar(
          child: FilledButton(
            onPressed: () => Navigator.pop(context, _selected.toList()),
            child: Text(context.l10n.useSerials(_selected.length)),
          ),
        ),
      ],
    );
  }
}
