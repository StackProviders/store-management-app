import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../features/billing/billing_screen.dart';
import '../../features/visual_search/live_search_screen.dart';
import '../../features/visual_search/server_visual_search.dart';
import '../../features/visual_search/visual_search_sheet.dart';
import '../../l10n/l10n.dart';
import '../app_prefs.dart';
import '../catalog.dart';
import '../models/models.dart';
import '../providers.dart';
import '../scan_lookup.dart';
import '../utils/search_text.dart';
import '../utils/stock.dart';
import '../visual_search/visual_search.dart';
import 'app_modal.dart';
import 'common.dart';
import 'paged_list.dart';
import 'party_balance.dart';
import 'scanner.dart';

/// Search parties on the server; optional "add new" that returns the created party.
///
/// With [either] a small button beside the title goes between customers and
/// suppliers, starting on [type]: a shop buys from its customers too, and sells to its
/// suppliers (NEXT_TASKS ৩২).
Future<Party?> pickParty(BuildContext context, {String? type, String? title, bool either = false}) {
  return showAppModal<Party>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(heightFactor: 0.9, child: _PartyPicker(type: type, title: title ?? context.l10n.selectParty, either: either)),
  );
}

class _PartyPicker extends ConsumerStatefulWidget {
  const _PartyPicker({this.type, required this.title, required this.either});
  final String? type;
  final String title;
  final bool either;

  @override
  ConsumerState<_PartyPicker> createState() => _PartyPickerState();
}

class _PartyPickerState extends ConsumerState<_PartyPicker> {
  String _search = '';
  late String? _type = widget.type;

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final canCreate = ref.watch(storeProvider)?.can('parties', 'create') ?? false;
    final supplier = _type == 'supplier';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
          child: Row(
            children: [
              // Whose list this is, and beside it, small, the way to the other.
              Expanded(
                child: Row(children: [
                  Flexible(
                    child: Text(
                      !widget.either ? widget.title : (supplier ? context.l10n.supplier : context.l10n.customer),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (widget.either) ...[
                    const SizedBox(width: Insets.sm),
                    InfoPill(
                      icon: AppIcons.swap,
                      label: supplier ? context.l10n.customer : context.l10n.supplier,
                      color: context.colors.primary,
                      onTap: () => setState(() => _type = supplier ? 'customer' : 'supplier'),
                    ),
                  ],
                ]),
              ),
              if (canCreate)
                TextButton.icon(
                  onPressed: () async {
                    final created = await context.push<Party>('/parties/new${_type == null ? '' : '?type=$_type'}');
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
          child: SearchField(voice: true, hint: context.l10n.searchByName, autofocus: true, onChanged: (v) => setState(() => _search = v)),
        ),
        const SizedBox(height: Insets.sm),
        Expanded(
          child: PagedListView<Party>(
            reloadKey: '$_type $_search',
            fetch: (offset, limit) => api.getPage('/parties', Party.fromJson, query: {
              'offset': offset,
              'limit': limit,
              'search': _search,
              'type': _type,
            }),
            empty: EmptyState(icon: AppIcons.personSearch, title: context.l10n.noPartiesFound),
            itemBuilder: (context, party, _) => ListTile(
              leading: AppAvatar(imageUrl: party.image, label: party.name, size: 40),
              title: Text(party.name),
              subtitle: Text(party.phone ?? humanize(party.type)),
              trailing: party.hasDue || party.inAdvance ? PartyBalance(party) : null,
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
///
/// On a phone with the model the live camera opens instead
/// (docs/VISUAL_SEARCH.md §11). With [onAdd] it stays open and hands over one
/// product after another, and every barcode of the shop's it sees to [onCode];
/// then nothing is returned.
Future<Item?> findItemByPhoto(
  BuildContext context,
  WidgetRef ref, {
  Future<bool> Function(Item item)? onAdd,
  Future<ScanOutcome> Function(ScanMatch match)? onCode,
}) async {
  // A plan without photo search: say what it needs instead (API_CONTRACT 17.2).
  if (ref.read(storeProvider)?.has(PlanFeature.visualSearch) == false) {
    await showPlanUpgradeSheet(context, feature: PlanFeature.visualSearch);
    return null;
  }
  if (!context.mounted) return null;
  if (ref.read(visualSearchConfiguredProvider) && ref.read(liveSearchProvider)) {
    return Navigator.of(context, rootNavigator: true).push<Item>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => LiveSearchScreen(onAdd: onAdd, onCode: onCode)),
    );
  }
  return ref.read(visualSearchConfiguredProvider)
      ? showVisualSearchSheet(context)
      : findItemByPhotoOnServer(context, ref);
}

/// Pick an item from the on-device catalog (instant), by scan, or by search.
/// [allowCreate] adds "New", which creates the item and picks it.
/// [onAddTyped] offers a searched name that matches no item, for the caller
/// to put on the bill as it is; the picker closes first.
Future<Item?> pickItem(BuildContext context, {String? type, bool activeOnly = true, String? title, bool allowCreate = false, ValueChanged<String>? onAddTyped}) {
  return showAppModal<Item>(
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

/// Picks several items: a tap ticks one or takes the tick off, a scan ticks
/// it, and the button at the bottom takes them all. [confirm] names the
/// button for how many are ticked.
Future<List<Item>?> pickItems(BuildContext context, {String? type, String? title, required String Function(int count) confirm}) {
  return showAppModal<List<Item>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(heightFactor: 0.92, child: _ItemsPicker(type: type, title: title ?? context.l10n.selectItem, confirm: confirm)),
  );
}

class _ItemsPicker extends StatefulWidget {
  const _ItemsPicker({this.type, required this.title, required this.confirm});
  final String? type;
  final String title;
  final String Function(int count) confirm;

  @override
  State<_ItemsPicker> createState() => _ItemsPickerState();
}

class _ItemsPickerState extends State<_ItemsPicker> {
  /// In the order they were ticked.
  final _ticked = <String, Item>{};

  @override
  Widget build(BuildContext context) => Padding(
        // The button stays above the keyboard.
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(children: [
          Expanded(
            child: ItemPickerPanel(
              type: widget.type,
              title: widget.title,
              ticked: _ticked.keys.toSet(),
              onPicked: (item) => setState(() => _ticked.containsKey(item.id) ? _ticked.remove(item.id) : _ticked[item.id] = item),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.lg),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _ticked.isEmpty ? null : () => Navigator.pop(context, _ticked.values.toList()),
                child: Text(widget.confirm(_ticked.length)),
              ),
            ),
          ),
        ]),
      );
}

class ItemPickerPanel extends ConsumerStatefulWidget {
  const ItemPickerPanel({
    super.key,
    this.type,
    this.activeOnly = true,
    this.allowCreate = false,
    required this.title,
    required this.onPicked,
    this.onAddTyped,
    this.keepOpen = false,
    this.onCode,
    this.ticked,
  });
  final String? type;
  final bool activeOnly;
  final bool allowCreate;
  final String title;
  final ValueChanged<Item> onPicked;
  final ValueChanged<String>? onAddTyped;

  /// The panel stays on screen after a pick (the desktop New sale's left
  /// pane): the search empties and takes the cursor again for the next item.
  final bool keepOpen;

  /// A code entered in the search box (a USB reader types into the focused
  /// field and presses Enter) that the catalog search can't settle on its
  /// own: the caller resolves it, serial numbers included.
  final ValueChanged<String>? onCode;

  /// Picking several ([pickItems]): the ids that have a tick. [onPicked] then
  /// ticks an item or takes its tick off, and the search stays as it is.
  final Set<String>? ticked;

  @override
  ConsumerState<ItemPickerPanel> createState() => _ItemPickerPanelState();
}

class _ItemPickerPanelState extends ConsumerState<ItemPickerPanel> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String _query = '';

  /// A scanned code nothing matched: "New" fills it in as the item code.
  String? _unmatchedCode;

  /// What a barcode, IMEI or item code looks like: no spaces, a digit in it.
  static final _codeLike = RegExp(r'^(?=.*\d)[A-Za-z0-9._/-]{4,}$');

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// An item that was searched out, scanned or photographed.
  void _pick(Item item) {
    final ticked = widget.ticked;
    // Scanned twice is still ticked.
    if (ticked == null || !ticked.contains(item.id)) widget.onPicked(item);
    if (widget.keepOpen || ticked != null) _reset();
  }

  void _reset() {
    if (!mounted) return;
    _controller.clear();
    setState(() {
      _query = '';
      _unmatchedCode = null;
    });
    _focus.requestFocus();
  }

  /// Enter: one match goes straight in; a code goes to [ItemPickerPanel.onCode].
  void _submit(String text) {
    if (text.isEmpty) return;
    final results = ref.read(catalogProvider).search(text, type: widget.type, activeOnly: widget.activeOnly);
    if (results.length == 1) return _pick(results.single);
    final onCode = widget.onCode;
    if (onCode != null && _codeLike.hasMatch(text)) {
      onCode(text);
      if (widget.keepOpen) _reset();
      return;
    }
    _focus.requestFocus();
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
      _pick(match.item);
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
    if (created != null && mounted) _pick(created);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final results = catalog.search(_query, type: widget.type, activeOnly: widget.activeOnly);
    final store = ref.watch(storeProvider);
    final showCost = ref.watch(showCostProvider);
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
            voice: true,
            controller: _controller,
            focusNode: _focus,
            hint: context.l10n.nameOrCode,
            autofocus: true,
            onChanged: (v) => setState(() => _query = v),
            onSubmitted: _submit,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (ref.watch(itemScanProvider)) IconButton(tooltip: context.l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan),
              if (ref.watch(photoSearchProvider))
                IconButton(
                  tooltip: context.l10n.findByPhoto,
                  icon: const Icon(AppIcons.photoSearch),
                  onPressed: () async {
                    final item = await findItemByPhoto(context, ref);
                    if (item != null && mounted) _pick(item);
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
                      // Under the names, past the thumbnails.
                      separatorBuilder: (_, _) => const Divider(height: 1, indent: Insets.lg + 42 + Insets.md),
                      itemBuilder: (context, index) {
                        if (addTyped != null) {
                          if (index == 0) return addTyped;
                          index--;
                        }
                        final item = results[index];
                        // A plain row rather than a ListTile, whose fixed
                        // height clipped the price above "Out of stock" at
                        // large text (docs/UI_UX.md §2).
                        return AppListRow(
                          padding: _pickerRowPadding,
                          leading: widget.ticked == null
                              ? AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 42)
                              : Row(mainAxisSize: MainAxisSize.min, children: [
                                  Checkbox(
                                    value: widget.ticked!.contains(item.id),
                                    semanticLabel: item.name,
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    onChanged: (_) => widget.onPicked(item),
                                  ),
                                  const SizedBox(width: Insets.xs),
                                  AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 42),
                                ]),
                          title: Text(item.nameWithShelf, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text([
                            if (item.itemCode != null) item.itemCode!,
                            if (item.isService) context.l10n.service,
                            if (item.tracksStock) context.l10n.stockQuantity(stockAmount(item, item.currentStock)),
                            if (showCost && !item.isService && item.purchasePrice != null) context.l10n.costAmount(formatItemPrice(item, item.purchasePrice!)),
                          ].join(' · ')),
                          trailing: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ItemPrice(item, style: context.text.bodyLarge),
                              if (item.isOutOfStock) ...[
                                const SizedBox(height: Insets.xs),
                                StatusChip('out', label: context.l10n.outOfStock, dense: true),
                              ],
                            ],
                          ),
                          onTap: () => widget.ticked == null ? _pick(item) : widget.onPicked(item),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

/// The item picker's rows: in line with its title and search field.
const _pickerRowPadding = EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 10);

/// "Add "name" to the cart": the searched name as an additional bill line.
/// Laid out like the item rows below it, so the two line up.
class _AddTypedTile extends StatelessWidget {
  const _AddTypedTile({required this.name, required this.onTap});
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppListRow(
      padding: _pickerRowPadding,
      crossAxisAlignment: CrossAxisAlignment.center,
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
