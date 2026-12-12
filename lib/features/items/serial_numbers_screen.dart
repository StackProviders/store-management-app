import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/models/models.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import 'item_detail_screen.dart' show itemDetailProvider;

/// Every serial of one item, whatever state it is in.
///
/// The item page shows what can still be sold; this is the whole register —
/// sold units, units out at a supplier under warranty, write-offs and all. A
/// shop looking for one particular unit ("where did IMEI … go?") comes here,
/// scans it, and sees its state at once.
///
/// It reads the item it was opened from (`GET /items/:id` already carries every
/// serial), so there is no second endpoint and no extra round trip.

/// The states a unit can be in, in the order the list groups them.
const _states = ['in_stock', 'in_transit', 'sold', 'defective', 'with_supplier', 'replaced', 'scrapped'];

String serialStateLabel(BuildContext context, String state) => switch (state) {
      'in_stock' => context.l10n.serialInStock,
      // On a challan to another shop (plan step 5খ).
      'in_transit' => context.l10n.transferOnTheWay,
      'sold' => context.l10n.serialSold,
      'defective' => context.l10n.serialDefective,
      'with_supplier' => context.l10n.filterAtSupplier,
      'replaced' => context.l10n.serialReplaced,
      'scrapped' => context.l10n.serialScrapped,
      _ => humanize(state),
    };

Tone serialStateTone(String state) => switch (state) {
      'in_stock' => Tone.success,
      'sold' => Tone.info,
      'defective' => Tone.danger,
      'with_supplier' => Tone.warning,
      'in_transit' => Tone.info,
      _ => Tone.neutral,
    };

IconData serialStateIcon(String state) => switch (state) {
      'in_stock' => AppIcons.items,
      'sold' => AppIcons.priceTag,
      'defective' => AppIcons.warning,
      'with_supplier' => AppIcons.purchase,
      'in_transit' => AppIcons.transport,
      _ => AppIcons.close,
    };

class SerialNumbersScreen extends ConsumerStatefulWidget {
  const SerialNumbersScreen({super.key, required this.itemId});
  final String itemId;

  @override
  ConsumerState<SerialNumbersScreen> createState() => _SerialNumbersScreenState();
}

class _SerialNumbersScreenState extends ConsumerState<SerialNumbersScreen> {
  final _search = TextEditingController();
  String _query = '';
  String? _state;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detail = ref.watch(itemDetailProvider(widget.itemId));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.allSerialNumbers)),
      body: detail.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(itemDetailProvider(widget.itemId))),
        data: (item) {
          final all = [...item.serialNumbers]..sort((a, b) => a.serialNo.compareTo(b.serialNo));
          final counts = <String, int>{};
          for (final s in all) {
            counts[s.state] = (counts[s.state] ?? 0) + 1;
          }
          final needle = _query.trim().toLowerCase();
          final shown = all
              .where((s) => _state == null || s.state == _state)
              .where((s) => needle.isEmpty || s.serialNo.toLowerCase().contains(needle))
              .toList();
          // Only the states this item actually has earn a tab.
          final present = _states.where(counts.containsKey).toList();

          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
              child: SearchField(
                controller: _search,
                hint: l10n.serialImei,
                onChanged: (v) => setState(() => _query = v),
                trailing: IconButton(
                  tooltip: l10n.scan,
                  icon: const Icon(AppIcons.scan),
                  // Find one unit by scanning it, rather than reading a list.
                  onPressed: () async {
                    final code = await scanOnce(context, title: l10n.scanSerialImei);
                    if (code == null) return;
                    _search.text = code;
                    setState(() {
                      _query = code;
                      _state = null;
                    });
                  },
                ),
              ),
            ),
            FilterBar(children: [
              FilterPill(
                label: '${l10n.all} ${formatNumber(all.length)}',
                active: _state == null,
                onTap: () => setState(() => _state = null),
              ),
              for (final state in present)
                FilterPill(
                  label: '${serialStateLabel(context, state)} ${formatNumber(counts[state] ?? 0)}',
                  active: _state == state,
                  onTap: () => setState(() => _state = state),
                ),
            ]),
            Expanded(
              child: shown.isEmpty
                  ? EmptyState(
                      icon: AppIcons.items,
                      title: all.isEmpty ? l10n.noSerialNumbersYet : l10n.nothingHereYet,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: Insets.xxl),
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) => _SerialTile(serial: shown[i], item: item),
                    ),
            ),
          ]);
        },
      ),
    );
  }
}

class _SerialTile extends ConsumerWidget {
  const _SerialTile({required this.serial, required this.item});
  final SerialNumberInfo serial;
  final Item item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = serial.state;
    final tone = serialStateTone(state);
    final showCost = ref.watch(showCostProvider);
    final price = state == 'sold' ? serial.salePrice : (showCost ? serial.purchasePrice : null);

    return CopyOnHold(
      text: serial.serialNo,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: toneColor(context, tone).withValues(alpha: 0.14),
          child: Icon(serialStateIcon(state), size: 18, color: toneColor(context, tone)),
        ),
        title: Text(serial.serialNo, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: serial.soldAt == null
            ? null
            : Text(context.l10n.soldOn(formatDate(serial.soldAt))),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            StatusChip(state, label: serialStateLabel(context, state), tone: tone, dense: true),
            if (price != null && price > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: MoneyText(price, style: context.text.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}
