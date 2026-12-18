import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../core/widgets/scanner.dart';
import '../../core/widgets/variant_picker.dart';
import '../../l10n/l10n.dart';
import '../branches/branches_screen.dart' show branchGroupProvider;
import '../items/serial_picker.dart';
import 'transfer_models.dart';

/// One product on a challan being written.
class _Draft {
  _Draft(this.item, {this.variant});

  final Item item;
  ItemVariant? variant;
  final List<String> serials = [];
  Qty quantity = 1;

  /// What this shop can send of it: the kind's own count, or the product's
  /// less what warranty claims hold (ঝ৭). The server checks again.
  Qty get available => variant != null ? variant!.stock : item.currentStock - item.reservedStock;

  String get title => variant == null ? item.name : '${item.name} · ${variant!.label}';
}

/// "নতুন চালান" (ঝ২): pick the shop, add products by search or scan, set
/// each count (never more than the shop has, ঝ৭) or pick each unit's serial,
/// and send. Opened from a product's page it starts with that product.
class NewTransferScreen extends ConsumerStatefulWidget {
  const NewTransferScreen({super.key, this.itemId});

  /// The product to start with (the product page's "মাল পাঠান").
  final String? itemId;

  @override
  ConsumerState<NewTransferScreen> createState() => _NewTransferScreenState();
}

class _NewTransferScreenState extends ConsumerState<NewTransferScreen> {
  final _lines = <_Draft>[];
  final _note = TextEditingController();
  final _key = IdempotencyKey();
  String? _toStoreId;

  /// Per line, what the server said about it (`lines.i.quantity`).
  final _lineErrors = <int, String>{};

  @override
  void initState() {
    super.initState();
    final id = widget.itemId;
    if (id != null) {
      final item = ref.read(catalogProvider).byId(id);
      if (item != null) WidgetsBinding.instance.addPostFrameCallback((_) => _add(item));
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// Adds [item], asking for its kind or its units' serials when it needs
  /// them. A product already on the list gets one more instead.
  Future<bool> _add(Item item, {ItemVariant? variant}) async {
    final l10n = context.l10n;
    if (!item.tracksStock) {
      showError(context, l10n.cantSendNoStock(item.name));
      return false;
    }
    if (item.countsByOption && variant == null) {
      variant = await pickVariant(context, item, title: item.name);
      if (variant == null || !mounted) return false;
    }
    final existing = _lines.where((line) => line.item.id == item.id && line.variant?.id == variant?.id).firstOrNull;
    final line = existing ?? _Draft(item, variant: variant);
    if (line.available <= 0) {
      showError(context, l10n.outOfStockCantSend(line.title));
      return false;
    }
    if (item.serialNoTracking) {
      final picked = await pickSerials(context, item, selected: line.serials, variantId: variant?.id);
      if (picked == null || picked.isEmpty || !mounted) return false;
      line.serials
        ..clear()
        ..addAll(picked);
      line.quantity = picked.length.toDouble();
    } else if (existing != null) {
      line.quantity = (line.quantity + 1).clamp(0, line.available).toDouble();
    }
    setState(() {
      if (existing == null) _lines.add(line);
      _lineErrors.clear();
    });
    return true;
  }

  Future<void> _search() async {
    final item = await pickItem(context, type: 'product', title: context.l10n.addItem);
    if (item != null && mounted) await _add(item);
  }

  Future<void> _scan() async {
    final l10n = context.l10n;
    await scanContinuous(
      context,
      title: l10n.scanItem,
      onScan: (code) async {
        final match = ref.read(catalogProvider).matchCode(code);
        final item = match?.$1;
        if (item == null) return ScanOutcome.rejected(ScanReject.notFound, message: l10n.noItemForCode(code));
        // A product that needs a kind or serials asks for them here, over
        // the scanner, rather than guessing.
        final added = await _add(item, variant: match?.$2);
        return added ? ScanOutcome.accepted(message: item.name) : ScanOutcome.rejected(ScanReject.failed, message: item.name);
      },
    );
  }

  void _setQuantity(int index, Qty value) {
    final line = _lines[index];
    setState(() {
      line.quantity = value.clamp(0, line.available).toDouble();
      _lineErrors.remove(index);
    });
    if (value > line.available) showInfo(context, context.l10n.onlyInStock(formatQuantity(line.available)));
  }

  Future<void> _editSerials(int index) async {
    final line = _lines[index];
    final picked = await pickSerials(context, line.item, selected: line.serials, variantId: line.variant?.id);
    if (picked == null || !mounted) return;
    setState(() {
      if (picked.isEmpty) {
        _lines.removeAt(index);
      } else {
        line.serials
          ..clear()
          ..addAll(picked);
        line.quantity = picked.length.toDouble();
      }
      _lineErrors.clear();
    });
  }

  Future<void> _send(BranchGroup group) async {
    final l10n = context.l10n;
    final to = _toStoreId;
    if (to == null) {
      showError(context, l10n.pickShopToSend);
      return;
    }
    final lines = _lines.where((line) => line.quantity > 0).toList();
    if (lines.isEmpty) {
      showError(context, l10n.nothingToSend);
      return;
    }
    final body = {
      'toStoreId': to,
      if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      'lines': [
        for (final line in lines)
          {
            'itemId': line.item.id,
            'quantity': line.quantity,
            if (line.variant != null) 'variantId': line.variant!.id,
            if (line.item.serialNoTracking) 'serials': [...line.serials],
          },
      ],
    };
    final result = await runWithProgress(
      context,
      () => ref.read(apiClientProvider).create('/transfers', body, idempotencyKey: _key.forBody(body)),
      onFieldErrors: (Map<String, String> errors) => setState(() {
        for (final MapEntry(:key, :value) in errors.entries) {
          final match = RegExp(r'^lines\.(\d+)\.quantity$').firstMatch(key);
          if (match == null) continue;
          final line = lines.elementAtOrNull(int.parse(match[1]!));
          if (line != null) _lineErrors[_lines.indexOf(line)] = l10n.onlyInStock(formatQuantity(double.tryParse(value) ?? 0));
        }
      }),
    );
    if (result == null || !mounted) return;
    _key.reset();
    final sent = Transfer.fromJson(Json.from(result as Map));
    ref.notifyChanged(['items']);
    unawaited(ref.read(catalogProvider.notifier).sync());
    showSuccess(context, l10n.transferSentMsg(sent.number));
    context.pushReplacement('/transfers/${sent.id}');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final group = ref.watch(branchGroupProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.newTransfer)),
      body: AsyncValueView<BranchGroup>(
        value: group,
        onRetry: () => ref.invalidate(branchGroupProvider),
        data: (group) {
          final shops = [group.main, ...group.branches].where((shop) => shop.id != group.currentStoreId).toList();
          // One shop to send to: it is the one.
          if (_toStoreId == null && shops.length == 1) _toStoreId = shops.first.id;
          final from = [group.main, ...group.branches].where((shop) => shop.id == group.currentStoreId).firstOrNull;
          return Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
                children: [
                  if (from != null) Text(l10n.sendingFrom(from.name), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                  const SizedBox(height: Insets.sm),
                  AppDropdownField<String>(
                    label: l10n.sendTo,
                    value: _toStoreId,
                    items: [
                      for (final shop in shops)
                        DropdownMenuItem(value: shop.id, child: Text(shop.isGodown ? '${shop.name} · ${l10n.godown}' : shop.name)),
                    ],
                    onChanged: (value) => setState(() => _toStoreId = value),
                  ),
                  const SizedBox(height: Insets.lg),
                  Row(children: [
                    Expanded(child: OutlinedButton.icon(onPressed: _search, icon: const Icon(AppIcons.search), label: Text(l10n.addItem))),
                    const SizedBox(width: Insets.sm),
                    Expanded(child: OutlinedButton.icon(onPressed: _scan, icon: const Icon(AppIcons.scan), label: Text(l10n.scan))),
                  ]),
                  const SizedBox(height: Insets.md),
                  if (_lines.isEmpty)
                    AppCard(child: Text(l10n.nothingToSend, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)))
                  else
                    for (final (i, line) in _lines.indexed)
                      Padding(padding: const EdgeInsets.only(bottom: Insets.sm), child: _lineCard(context, i, line)),
                  const SizedBox(height: Insets.md),
                  AppTextField(controller: _note, label: l10n.noteOptional, maxLines: 2),
                ],
              ),
            ),
            BottomActionBar(
              child: FilledButton.icon(
                onPressed: _lines.isEmpty ? null : () => _send(group),
                icon: const Icon(AppIcons.transport),
                label: Text(l10n.sendProducts(formatNumber(_lines.length))),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _lineCard(BuildContext context, int index, _Draft line) {
    final l10n = context.l10n;
    final error = _lineErrors[index];
    final unit = line.item.stockUnit?.shortName;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(line.title, style: context.text.titleSmall),
              Text(l10n.inStockNow(countLabel(line.available, unit)), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ]),
          ),
          IconButton(
            tooltip: l10n.remove,
            icon: const Icon(AppIcons.close, size: 18),
            onPressed: () => setState(() {
              _lines.removeAt(index);
              _lineErrors.clear();
            }),
          ),
        ]),
        const SizedBox(height: Insets.sm),
        if (line.item.serialNoTracking)
          OutlinedButton.icon(
            onPressed: () => _editSerials(index),
            icon: const Icon(AppIcons.barcode, size: 18),
            label: Text(l10n.serialCount(line.serials.length)),
          )
        else
          Align(alignment: Alignment.centerRight, child: QtyStepper(value: line.quantity, onChanged: (value) => _setQuantity(index, value))),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: Insets.xs),
            child: Text(error, style: context.text.bodySmall?.copyWith(color: context.status.danger)),
          ),
      ]),
    );
  }
}
