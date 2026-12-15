import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/hardware_scanner.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';

/// Scan or search → instant price card. Works offline from the catalog cache.
class PriceCheckerScreen extends ConsumerStatefulWidget {
  const PriceCheckerScreen({super.key});

  @override
  ConsumerState<PriceCheckerScreen> createState() => _PriceCheckerScreenState();
}

class _PriceCheckerScreenState extends ConsumerState<PriceCheckerScreen> {
  final _search = TextEditingController();
  String _query = '';
  Item? _selected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.priceCheck, hint: context.l10n.scanBarcodeOrSerial);
    if (code == null || !mounted) return;
    await _lookup(code);
  }

  Future<void> _photo() async {
    final item = await findItemByPhoto(context, ref);
    if (item != null && mounted) setState(() => _selected = item);
  }

  /// Barcode (offline, catalog cache) or serial number (server).
  Future<void> _lookup(String code) async {
    Item? item;
    try {
      item = (await resolveScannedCode(ref, code))?.item;
    } catch (_) {}
    if (!mounted) return;
    if (item != null) {
      await HapticFeedback.mediumImpact();
      setState(() => _selected = item);
    } else {
      _search.text = code;
      setState(() {
        _query = code;
        _selected = null;
      });
      showInfo(context, context.l10n.noExactMatch(code));
    }
  }

  @override
  Widget build(BuildContext context) =>
      HardwareScanListener(onScan: (code) => unawaited(_lookup(code)), child: _buildChecker(context));

  Widget _buildChecker(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final store = ref.watch(storeProvider);
    final results = _query.isEmpty ? const <Item>[] : catalog.search(_query, limit: 30);
    final item = _selected;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.priceChecker),
        actions: [
          if (ref.watch(photoSearchProvider)) IconButton(tooltip: context.l10n.findByPhoto, icon: const Icon(AppIcons.photoSearch), onPressed: _photo),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Insets.lg),
        children: [
          SearchField(
            controller: _search,
            hint: context.l10n.searchItem,
            onChanged: (v) => setState(() {
              _query = v;
              _selected = null;
            }),
            trailing: IconButton(tooltip: context.l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan),
          ),
          const SizedBox(height: Insets.lg),
          if (item != null)
            _PriceCard(item: item, showCost: ref.watch(showCostProvider), canSell: store?.can('sales', 'create') ?? false)
          else if (_query.isEmpty)
            EmptyState(
              icon: AppIcons.scan,
              title: context.l10n.scanToCheckPrice,
              message: context.l10n.worksOffline,
              action: FilledButton.icon(onPressed: _scan, icon: const Icon(AppIcons.scan), label: Text(context.l10n.scan)),
            )
          else
            for (final result in results)
              Card(
                margin: const EdgeInsets.only(bottom: Insets.sm),
                child: ListTile(
                  leading: AppAvatar(imageUrl: result.image, label: result.name, square: true, size: 40),
                  title: Text(result.name),
                  subtitle: result.itemCode == null ? null : Text(result.itemCode!),
                  trailing: ItemPrice(result),
                  onTap: () => setState(() => _selected = result),
                ),
              ),
        ],
      ),
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.item, required this.showCost, required this.canSell});
  final Item item;
  final bool showCost;
  final bool canSell;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 64),
            const SizedBox(width: Insets.lg),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.name, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                if (item.itemCode != null) Text(item.itemCode!, style: context.text.bodySmall),
              ]),
            ),
          ]),
          const SizedBox(height: Insets.xl),
          Text(context.l10n.salePrice, style: context.text.labelLarge),
          MoneyText(item.salePrice, style: context.text.displaySmall, weight: FontWeight.w800),
          if (item.unit != null) Text(context.l10n.perUnit(item.unit!.shortName), style: context.text.bodySmall),
          if (item.secondaryUnitPrice case final price?) Text(context.l10n.pricePerUnit(formatMoney(price), item.secondaryUnit!.shortName), style: context.text.titleMedium),
          const SizedBox(height: Insets.lg),
          if (item.wholesalePrice > 0) KeyValueRow(context.l10n.wholesale, context.l10n.wholesaleWithMin(formatItemPrice(item, item.wholesalePrice), item.minWholesaleQty)),
          if (item.mrp > 0) KeyValueRow(context.l10n.mrp, formatItemPrice(item, item.mrp)),
          if (showCost && item.purchasePrice != null) KeyValueRow(context.l10n.cost, formatItemPrice(item, item.purchasePrice!)),
          if (item.tracksStock)
            KeyValueRow(
              context.l10n.inStock,
              null,
              valueWidget: StatusChip(
                item.isOutOfStock ? 'out' : (item.isLowStock ? 'low' : 'active'),
                label: stockAmount(item, item.currentStock),
              ),
            ),
          const SizedBox(height: Insets.lg),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => context.push('/items/${item.id}'), child: Text(context.l10n.details))),
            if (canSell) ...[
              const SizedBox(width: Insets.sm),
              Expanded(child: FilledButton(onPressed: () => context.push('/pos'), child: Text(context.l10n.sell))),
            ],
          ]),
        ]),
      ),
    );
  }
}

/// Look up warranty by serial, invoice, phone or name.
class WarrantyScreen extends ConsumerStatefulWidget {
  const WarrantyScreen({super.key});

  @override
  ConsumerState<WarrantyScreen> createState() => _WarrantyScreenState();
}

class _WarrantyScreenState extends ConsumerState<WarrantyScreen> {
  final _search = TextEditingController();
  List<Json>? _results;
  bool _loading = false;
  Object? _error;

  Future<void> _lookup(String query) async {
    if (query.trim().length < 2) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref.read(apiClientProvider).getList('/warranty/lookup', query: {'q': query.trim()});
      setState(() => _results = rows);
    } catch (error) {
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.warrantyChecker)),
      body: ListView(
        padding: const EdgeInsets.all(Insets.lg),
        children: [
          SearchField(
            controller: _search,
            hint: context.l10n.warrantySearchHint,
            autofocus: true,
            onChanged: _lookup,
            trailing: IconButton(
              tooltip: context.l10n.scan,
              icon: const Icon(AppIcons.scan),
              onPressed: () async {
                final code = await scanOnce(context, title: context.l10n.scanSerialImei);
                if (code != null) {
                  _search.text = code;
                  await _lookup(code);
                }
              },
            ),
          ),
          const SizedBox(height: Insets.lg),
          if (_loading) const InlineSpinner(),
          if (_error != null) ErrorView(error: _error!, compact: true),
          if (_results != null && _results!.isEmpty && !_loading)
            EmptyState(icon: AppIcons.warranty, title: context.l10n.noWarrantyFound, message: context.l10n.checkSerialOrInvoice),
          for (final r in _results ?? const <Json>[])
            Card(
              margin: const EdgeInsets.only(bottom: Insets.sm),
              child: Padding(
                padding: const EdgeInsets.all(Insets.lg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(r.str('itemName'), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                    StatusChip(r.str('status')),
                  ]),
                  if (r.strOrNull('serialNo') != null) CopyOnHold(text: r.str('serialNo'), child: Text(context.l10n.serialNo(r.str('serialNo')))),
                  const SizedBox(height: Insets.sm),
                  KeyValueRow(context.l10n.customer, [r.strOrNull('partyName'), r.strOrNull('customerPhone')].whereType<String>().join(' · ')),
                  KeyValueRow(context.l10n.invoice, r.str('invoiceNumber')),
                  KeyValueRow(context.l10n.sold, formatDate(r.date('soldDate'))),
                  KeyValueRow(context.l10n.warranty, r.str('warrantyLabel', context.l10n.daysCount(r.integer('warrantyDays')))),
                  KeyValueRow(
                    context.l10n.expires,
                    r.integer('daysRemaining') >= 0 ? context.l10n.daysLeft(formatDate(r.date('expiryDate')), r.integer('daysRemaining')) : formatDate(r.date('expiryDate')),
                  ),
                  if (r.objOrNull('replacement') != null)
                    KeyValueRow(
                      context.l10n.replacement,
                      null,
                      // The unit the customer holds now, and the claim that swapped it.
                      valueWidget: TextButton(
                        onPressed: () => context.push('/warranty/claims/${r.obj('replacement').str('claimId')}'),
                        child: Text(
                          '${context.l10n.replacedWith(r.obj('replacement').strOrNull('serialNo') ?? r.str('itemName'))} · ${r.obj('replacement').str('claimNumber')}',
                        ),
                      ),
                    ),
                  Row(children: [
                    if (r.objOrNull('openClaim') != null)
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => context.push('/warranty/claims/${r.obj('openClaim').str('id')}'),
                            icon: StatusChip(r.obj('openClaim').str('status'), dense: true),
                            label: Text(r.obj('openClaim').str('claimNumber')),
                          ),
                        ),
                      )
                    else if (ref.watch(storeProvider)?.can('warranty', 'create') ?? false)
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => context.push(
                              '/warranty/claims/new?q=${Uri.encodeQueryComponent(r.strOrNull('currentSerialNo') ?? r.strOrNull('serialNo') ?? r.str('invoiceNumber'))}',
                            ),
                            icon: const Icon(AppIcons.shieldStar),
                            label: Text(context.l10n.startClaim),
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                    TextButton(onPressed: () => context.push('/sales/${r.str('saleId')}'), child: Text(context.l10n.openInvoice)),
                  ]),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
