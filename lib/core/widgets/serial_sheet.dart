import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import 'common.dart';
import 'feedback.dart';
import 'paged_list.dart';

/// A line's serial numbers, as one row that opens the list.
///
/// A serial is about fifteen characters, and a purchase line can hold dozens.
/// Drawn as a chip each, they pushed the cost field, the actions and the line
/// total apart until one line filled the screen and the form could not be
/// read. The count stands in for them, and the list — with its removing,
/// correcting and adding — lives in [showSerialSheet], where it has room.
class SerialSummaryRow extends StatelessWidget {
  const SerialSummaryRow({super.key, required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final empty = count == 0;
    return Semantics(
      button: true,
      label: empty ? l10n.noSerialsYet : l10n.serialCount(count),
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.field,
        child: Ink(
          decoration: BoxDecoration(
            color: context.palette.field,
            borderRadius: Radii.field,
            border: Border.all(color: context.palette.hairline),
          ),
          padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.md - 2),
          child: Row(children: [
            Icon(AppIcons.barcode, size: 18, color: empty ? context.palette.subtle : context.colors.primary),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: Text(
                empty ? l10n.noSerialsYet : l10n.serialCount(count),
                style: context.text.titleSmall?.copyWith(color: empty ? context.palette.muted : null),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
          ]),
        ),
      ),
    );
  }
}

/// The serials on one line: see them, correct one, remove one, add more.
///
/// Works on [serials] in place and calls [onChanged] after every edit, so the
/// form behind it keeps its quantity in step while the sheet is open. [onScan]
/// and [onType] are the host's own flows, so a serial added here is checked
/// exactly as one added from the form.
///
/// Leave [onChanged] out to show a saved purchase's serials: the list reads
/// the same, without the controls for changing what is already recorded.
///
/// [allowEdit] false keeps removing but drops correcting, for a list whose
/// members were picked from somewhere else — the units leaving a shelf are
/// chosen from the stock that is actually there, so typing over one would
/// invent a unit the shop does not hold.
Future<void> showSerialSheet(
  BuildContext context, {
  required String title,
  required List<String> serials,
  VoidCallback? onChanged,
  Future<void> Function()? onScan,
  Future<void> Function()? onType,
  bool allowEdit = true,
}) {
  return showAppSheet<void>(
    context,
    title: context.l10n.serialNumbersLabel,
    subtitle: title,
    scrollable: false,
    builder: (sheetContext) => _SerialSheetBody(
      serials: serials,
      onChanged: onChanged,
      onScan: onScan,
      onType: onType,
      allowEdit: allowEdit,
    ),
  );
}

class _SerialSheetBody extends StatefulWidget {
  const _SerialSheetBody({
    required this.serials,
    required this.onChanged,
    required this.onScan,
    required this.onType,
    required this.allowEdit,
  });

  final List<String> serials;
  final VoidCallback? onChanged;
  final Future<void> Function()? onScan;
  final Future<void> Function()? onType;
  final bool allowEdit;

  /// Nothing to change here — a purchase already saved.
  bool get readOnly => onChanged == null;

  @override
  State<_SerialSheetBody> createState() => _SerialSheetBodyState();
}

class _SerialSheetBodyState extends State<_SerialSheetBody> {
  String _filter = '';

  /// The search box earns its place only once the list is long enough to
  /// scroll; below that it is one more thing between the person and the list.
  static const _searchFrom = 8;

  /// The list changed: tell the form behind the sheet, and redraw here.
  void _changed() {
    widget.onChanged?.call();
    setState(() {});
  }

  Future<void> _rename(String serial) async {
    final l10n = context.l10n;
    final controller = TextEditingController(text: serial);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.editSerial),
        content: TextField(
          controller: controller,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(labelText: dialogContext.l10n.serialImei),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(dialogContext.l10n.save)),
        ],
      ),
    );
    if (!mounted || value == null || value.isEmpty || value == serial) return;
    // A corrected serial must not collide with one already on this line:
    // two identical serials would be two units that are the same unit.
    if (widget.serials.any((s) => s.toLowerCase() == value.toLowerCase())) {
      showInfo(context, l10n.serialAlreadyAdded(value));
      return;
    }
    final at = widget.serials.indexOf(serial);
    if (at < 0) return;
    widget.serials[at] = value;
    _changed();
  }

  void _remove(String serial) {
    widget.serials.remove(serial);
    _changed();
  }

  Future<void> _add(Future<void> Function() flow) async {
    await flow();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final needle = _filter.trim().toLowerCase();
    final shown = [
      for (final serial in widget.serials)
        if (needle.isEmpty || serial.toLowerCase().contains(needle)) serial,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.serials.length >= _searchFrom)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
            child: SearchField(hint: l10n.search, onChanged: (v) => setState(() => _filter = v)),
          ),
        Flexible(
          child: widget.serials.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: Insets.xl),
                  child: EmptyState(
                    icon: AppIcons.barcode,
                    title: l10n.noSerialsYet,
                    message: widget.readOnly ? null : l10n.scanEachUnitSerial,
                  ),
                )
              : shown.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: Insets.xl),
                      child: EmptyState(icon: AppIcons.search, title: l10n.noMatchingRows),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => Divider(height: 1, color: context.palette.hairline),
                      itemBuilder: (context, i) {
                        final serial = shown[i];
                        // Numbered by its place on the line, not in the filter,
                        // so a number means the same thing while searching.
                        final position = widget.serials.indexOf(serial) + 1;
                        return CopyOnHold(
                          text: serial,
                          child: AppListRow(
                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                            leading: SizedBox(
                              width: 26,
                              child: Text('$position', textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: context.palette.muted)),
                            ),
                            title: Text(serial, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyLarge),
                            trailing: widget.readOnly
                                ? null
                                : Row(mainAxisSize: MainAxisSize.min, children: [
                                    if (widget.allowEdit)
                                      IconButton(
                                        tooltip: l10n.edit,
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(AppIcons.edit, size: 18),
                                        onPressed: () => _rename(serial),
                                      ),
                                    IconButton(
                                      tooltip: l10n.delete,
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(AppIcons.delete, size: 18, color: context.status.danger),
                                      onPressed: () => _remove(serial),
                                    ),
                                  ]),
                          ),
                        );
                      },
                    ),
        ),
        if (widget.onScan case final scan?)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.lg),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(AppIcons.scan, size: 18),
                  label: Text(l10n.scan),
                  onPressed: () => _add(scan),
                ),
              ),
              if (widget.onType case final type?) ...[
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(AppIcons.keyboard, size: 18),
                    label: Text(l10n.typeIn),
                    onPressed: () => _add(type),
                  ),
                ),
              ],
            ]),
          )
        else
          const SizedBox(height: Insets.lg),
      ],
    );
  }
}
