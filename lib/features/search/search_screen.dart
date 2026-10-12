import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import '../items/items_screen.dart' show ItemTile;
import '../sales/sales_list_screen.dart' show SaleTile;

/// One field across items (on-device), parties, sales and purchases (server),
/// grouped by kind (docs/UI_UX.md §4 "Search everywhere").
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

typedef _Results = ({List<Party> parties, List<Sale> sales, List<Purchase> purchases});

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  _Results? _remote;
  Object? _error;
  bool _loading = false;
  int _generation = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    setState(() => _query = value.trim());
    _debounce = Timer(const Duration(milliseconds: 350), () => _searchServer(value.trim()));
  }

  Future<void> _searchServer(String query) async {
    final generation = ++_generation;
    if (query.length < 2) {
      setState(() {
        _remote = null;
        _loading = false;
        _error = null;
      });
      return;
    }
    final store = ref.read(storeProvider);
    final api = ref.read(apiClientProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final params = {'search': query, 'limit': 5, 'offset': 0};
      final results = await Future.wait<Object>([
        if (store?.can('parties', 'read') ?? false) api.getPage('/parties', Party.fromJson, query: params) else Future.value(const PageResult<Party>(items: [], total: 0, hasMore: false)),
        if (store?.can('sales', 'read') ?? false) api.getPage('/sales', Sale.fromJson, query: params) else Future.value(const PageResult<Sale>(items: [], total: 0, hasMore: false)),
        if (store?.can('purchase', 'read') ?? false)
          api.getPage('/purchases', Purchase.fromJson, query: params)
        else
          Future.value(const PageResult<Purchase>(items: [], total: 0, hasMore: false)),
      ]);
      if (!mounted || generation != _generation) return;
      setState(() {
        _remote = (
          parties: (results[0] as PageResult<Party>).items,
          sales: (results[1] as PageResult<Sale>).items,
          purchases: (results[2] as PageResult<Purchase>).items,
        );
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  /// Enter / a scan: an exact item code or serial number opens the item.
  Future<void> _submitted(String value) async {
    ScanMatch? match;
    try {
      match = await resolveScannedCode(ref, value);
    } catch (_) {}
    if (match != null && mounted) unawaited(context.push('/items/${match.item.id}'));
  }

  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.scanToSearch);
    if (code == null || !mounted) return;
    _controller.text = code;
    _changed(code);
    await _submitted(code);
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    final catalog = ref.watch(catalogProvider);
    final canItems = store?.can('items', 'read') ?? false;
    final items = canItems && _query.isNotEmpty ? catalog.search(_query, limit: 6) : const <Item>[];
    final remote = _remote;
    final l10n = context.l10n;
    final empty = _query.length >= 2 &&
        !_loading &&
        items.isEmpty &&
        remote != null &&
        remote.parties.isEmpty &&
        remote.sales.isEmpty &&
        remote.purchases.isEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _changed,
          onSubmitted: _submitted,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              tooltip: l10n.clear,
              icon: const Icon(AppIcons.close),
              onPressed: () {
                _controller.clear();
                _changed('');
              },
            ),
          IconButton(tooltip: l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan),
        ],
        bottom: _loading ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2)) : null,
      ),
      body: _query.isEmpty
          ? EmptyState(icon: AppIcons.manageSearch, title: l10n.searchEverything, message: l10n.searchEverythingHelp)
          : empty
              ? EmptyState(icon: AppIcons.searchOff, title: l10n.nothingMatches(_query))
              : ListView(
                  padding: const EdgeInsets.only(bottom: Insets.xxl),
                  children: [
                    if (_error != null) ErrorView(error: _error!, compact: true, onRetry: () => _searchServer(_query)),
                    if (items.isNotEmpty) ...[
                      SectionLabel(l10n.navItems),
                      for (final item in items) ItemTile(item: item, showCost: store?.viewPurchasePrice ?? false),
                    ],
                    if (remote != null && remote.parties.isNotEmpty) ...[
                      SectionLabel(l10n.navParties),
                      for (final party in remote.parties)
                        ListTile(
                          leading: AppAvatar(imageUrl: party.image, label: party.name, size: 40),
                          title: Text(party.name),
                          subtitle: Text([humanize(party.type), ?party.phone].join(' · ')),
                          trailing: party.balance == 0 ? null : MoneyText(party.balance.abs(), style: context.text.bodyMedium),
                          onTap: () => context.push('/parties/${party.id}'),
                        ),
                    ],
                    if (remote != null && remote.sales.isNotEmpty) ...[
                      SectionLabel(l10n.sales),
                      for (final sale in remote.sales) SaleTile(sale: sale),
                    ],
                    if (remote != null && remote.purchases.isNotEmpty) ...[
                      SectionLabel(l10n.purchases),
                      for (final purchase in remote.purchases)
                        ListTile(
                          leading: const CircleAvatar(child: Icon(AppIcons.purchase)),
                          title: Text(purchase.partyName),
                          subtitle: Text('${purchase.referenceNumber ?? '—'} · ${formatDate(purchase.date)}'),
                          trailing: MoneyText(purchase.total, style: context.text.bodyMedium),
                          onTap: () => context.push('/purchases/${purchase.id}'),
                        ),
                    ],
                  ],
                ),
    );
  }
}
