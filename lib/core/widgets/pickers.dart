import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../features/visual_search/server_visual_search.dart';
import '../../features/visual_search/visual_search_sheet.dart';
import '../../l10n/l10n.dart';
import '../catalog.dart';
import '../models/models.dart';
import '../providers.dart';
import '../scan_lookup.dart';
import '../utils/money.dart';
import '../utils/search_text.dart';
import '../utils/stock.dart';
import '../visual_search/visual_search.dart';
import 'common.dart';
import 'paged_list.dart';
import 'scanner.dart';

/// Search parties on the server; optional "add new" that returns the created party.
Future<Party?> pickParty(BuildContext context, {String? type, String? title}) {
  return showModalBottomSheet<Party>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(heightFactor: 0.9, child: _PartyPicker(type: type, title: title ?? context.l10n.selectParty)),
  );
}

class _PartyPicker extends ConsumerStatefulWidget {
  const _PartyPicker({this.type, required this.title});
  final String? type;
  final String title;

  @override
  ConsumerState<_PartyPicker> createState() => _PartyPickerState();
}

class _PartyPickerState extends ConsumerState<_PartyPicker> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final canCreate = ref.watch(storeProvider)?.can('parties', 'create') ?? false;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
          child: Row(
            children: [
              Expanded(child: Text(widget.title, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
              if (canCreate)
                TextButton.icon(
                  onPressed: () async {
                    final created = await context.push<Party>('/parties/new${widget.type == null ? '' : '?type=${widget.type}'}');
                    if (created != null && context.mounted) Navigator.pop(context, created);
                  },
                  icon: const Icon(AppIcons.personAdd),
                  label: Text(context.l10n.newLabel),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
          child: SearchField(hint: context.l10n.searchByName, autofocus: true, onChanged: (v) => setState(() => _search = v)),
        ),
        const SizedBox(height: Insets.sm),
        Expanded(
          child: PagedListView<Party>(
            reloadKey: _search,
            fetch: (offset, limit) => api.getPage('/parties', Party.fromJson, query: {
              'offset': offset,
              'limit': limit,
              'search': _search,
              'type': widget.type,
            }),
            empty: EmptyState(icon: AppIcons.personSearch, title: context.l10n.noPartiesFound),
            itemBuilder: (context, party, _) => ListTile(
              leading: AppAvatar(imageUrl: party.image, label: party.name, size: 40),
              title: Text(party.name),
              subtitle: Text(party.phone ?? humanize(party.type)),
              trailing: party.balance == 0 ? null : MoneyText(party.balance.abs(), style: context.text.bodyMedium, colored: false),
              onTap: () => Navigator.pop(context, party),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Find item by photo" (FEATURES.md §4 camera search), from the Items list,
/// POS and the price checker.
///
/// Builds that carry the optional on-device model
/// (`VISUAL_MODEL_MANIFEST_URL`, docs/VISUAL_SEARCH.md) open the visual-search
/// sheet, which installs the model on request and then searches offline, and
/// which still offers the server search beside every failure. Builds without
/// it go straight to the server search, exactly as before.
Future<Item?> findItemByPhoto(BuildContext context, WidgetRef ref) {
  return ref.read(visualSearchConfiguredProvider)
      ? showVisualSearchSheet(context)
      : findItemByPhotoOnServer(context, ref);
}

/// Pick an item from the on-device catalog (instant), by scan, or by search.
/// [allowCreate] adds "New", which creates the item and picks it.
/// [onAddTyped] offers a searched name that matches no item, for the caller
/// to put on the bill as it is; the picker closes first.
Future<Item?> pickItem(BuildContext context, {String? type, bool activeOnly = true, String? title, bool allowCreate = false, ValueChanged<String>? onAddTyped}) {
  return showModalBottomSheet<Item>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.92,
      child: ItemPickerPanel(
        type: type,
        activeOnly: activeOnly,
        allowCreate: allowCreate,
        title: title ?? context.l10n.selectItem,
        onPicked: (item) => Navigator.pop(context, item),
        onAddTyped: onAddTyped == null
            ? null
            : (name) {
                Navigator.pop(context);
                onAddTyped(name);
              },
      ),
    ),
  );
}

class ItemPickerPanel extends ConsumerStatefulWidget {
  const ItemPickerPanel({super.key, this.type, this.activeOnly = true, this.allowCreate = false, required this.title, required this.onPicked, this.onAddTyped});
  final String? type;
  final bool activeOnly;
  final bool allowCreate;
  final String title;
  final ValueChanged<Item> onPicked;
  final ValueChanged<String>? onAddTyped;

  @override
  ConsumerState<ItemPickerPanel> createState() => _ItemPickerPanelState();
}

class _ItemPickerPanelState extends ConsumerState<ItemPickerPanel> {
  final _controller = TextEditingController();
  String _query = '';

  /// A scanned code nothing matched: "New" fills it in as the item code.
  String? _unmatchedCode;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.scanItem);
    if (code == null || !mounted) return;
    ScanMatch? match;
    try {
      match = await resolveScannedCode(ref, code);
    } catch (_) {}
    if (!mounted) return;
    if (match != null) {
      widget.onPicked(match.item);
      return;
    }
    _controller.text = code;
    _unmatchedCode = code;
    setState(() => _query = code);
  }

  /// Opens the item form with what was searched, then picks the created item.
  Future<void> _create() async {
    final query = _query.trim();
    final created = await context.push<Item>(Uri(path: '/items/new', queryParameters: {
      'pick': '1',
      'type': ?widget.type,
      if (query.isNotEmpty) (query == _unmatchedCode ? 'code' : 'name'): query,
    }).toString());
    if (created != null && mounted) widget.onPicked(created);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final results = catalog.search(_query, type: widget.type, activeOnly: widget.activeOnly);
    final store = ref.watch(storeProvider);
    final showCost = store?.viewPurchasePrice ?? false;
    final canCreate = widget.allowCreate && (store?.can('items', 'create') ?? false);
    // A name the catalog does not have yet. A scanned code that matched
    // nothing is not a name, so it gets "Create item" only.
    final typed = _query.trim();
    final canAddTyped = widget.onAddTyped != null &&
        typed.isNotEmpty &&
        typed != _unmatchedCode &&
        !results.any((item) => normalizeSearch(item.name.trim()) == normalizeSearch(typed));
    final addTyped = canAddTyped ? _AddTypedTile(name: typed, onTap: () => widget.onAddTyped!(typed)) : null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
          child: Row(
            children: [
              Expanded(child: Text(widget.title, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
              if (catalog.syncing) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              if (canCreate) TextButton.icon(onPressed: _create, icon: const Icon(AppIcons.addItem), label: Text(context.l10n.newLabel)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
          child: SearchField(
            controller: _controller,
            hint: context.l10n.nameOrCode,
            autofocus: true,
            onChanged: (v) => setState(() => _query = v),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: context.l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan),
              IconButton(
                tooltip: context.l10n.findByPhoto,
                icon: const Icon(AppIcons.photoSearch),
                onPressed: () async {
                  final item = await findItemByPhoto(context, ref);
                  if (item != null && mounted) widget.onPicked(item);
                },
              ),
            ]),
          ),
        ),
        const SizedBox(height: Insets.sm),
        Expanded(
          child: !catalog.loaded
              ? const SkeletonList()
              : results.isEmpty && addTyped != null
                  ? ListView(children: [
                      addTyped,
                      Padding(
                        padding: const EdgeInsets.only(top: Insets.xl),
                        child: EmptyState(
                          icon: AppIcons.searchOff,
                          title: context.l10n.noMatchFor(_query),
                          message: catalog.error,
                          action: canCreate
                              ? OutlinedButton.icon(onPressed: _create, icon: const Icon(AppIcons.addItem), label: Text(context.l10n.createItem))
                              : null,
                        ),
                      ),
                    ])
              : results.isEmpty
                  ? EmptyState(
                      icon: AppIcons.searchOff,
                      title: _query.isEmpty ? context.l10n.noItemsYet : context.l10n.noMatchFor(_query),
                      message: catalog.error,
                      action: canCreate
                          ? FilledButton.icon(onPressed: _create, icon: const Icon(AppIcons.add), label: Text(context.l10n.createItem))
                          : null,
                    )
                  : ListView.separated(
                      itemCount: results.length + (addTyped == null ? 0 : 1),
                      separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                      itemBuilder: (context, index) {
                        if (addTyped != null) {
                          if (index == 0) return addTyped;
                          index--;
                        }
                        final item = results[index];
                        return ListTile(
                          leading: AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 42),
                          title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text([
                            if (item.itemCode != null) item.itemCode!,
                            if (item.tracksStock) context.l10n.stockQuantity(stockAmount(item, item.currentStock)),
                            if (showCost && item.purchasePrice != null) context.l10n.costAmount(formatMoney(item.purchasePrice!)),
                          ].join(' · ')),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              MoneyText(item.salePrice, style: context.text.bodyLarge),
                              if (item.isOutOfStock) StatusChip('out', label: context.l10n.outOfStock, dense: true),
                            ],
                          ),
                          onTap: () => widget.onPicked(item),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

/// "Add "name" to the cart": the searched name as an additional bill line.
class _AddTypedTile extends StatelessWidget {
  const _AddTypedTile({required this.name, required this.onTap});
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const IconTile(AppIcons.add, size: 42, radius: Radii.md),
      title: Text(
        context.l10n.addTypedToCart(name),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w700, color: context.colors.primary),
      ),
      subtitle: Text(context.l10n.addTypedToCartHelp),
      trailing: Icon(AppIcons.chevronRight, size: 16, color: context.palette.muted),
      onTap: onTap,
    );
  }
}
