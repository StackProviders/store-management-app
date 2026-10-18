import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

/// Unselected categories the form offers inline before hiding the rest.
const _inlineSuggestions = 8;

/// Categories ordered for the item form: the ones already on the item first,
/// then the store's most-used. Usage is counted from the on-device catalog,
/// so the ranking costs no request.
List<Category> rankCategories(CatalogState catalog, Set<String> selected) {
  final uses = <String, int>{};
  for (final item in catalog.items) {
    for (final id in item.categoryIds) {
      uses[id] = (uses[id] ?? 0) + 1;
    }
  }
  return [...catalog.categories]..sort((a, b) {
      final selectedFirst = (selected.contains(b.id) ? 1 : 0) - (selected.contains(a.id) ? 1 : 0);
      if (selectedFirst != 0) return selectedFirst;
      final byUse = (uses[b.id] ?? 0).compareTo(uses[a.id] ?? 0);
      if (byUse != 0) return byUse;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
}

/// Category chooser for the item form.
///
/// A store accumulates dozens of categories, and the flat list of every one of
/// them used to push the rest of the form off the screen. This shows what the
/// item already uses plus the store's most-used categories, and keeps the long
/// tail behind a searchable sheet.
class CategoryPickerField extends ConsumerWidget {
  const CategoryPickerField({super.key, required this.selected, required this.onChanged});

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  void _toggle(String id, {required bool on}) {
    HapticFeedback.selectionClick();
    final next = {...selected};
    if (on) {
      next.add(id);
    } else {
      next.remove(id);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalog = ref.watch(catalogProvider);
    final canCreate = ref.watch(storeProvider)?.can('categories', 'create') ?? false;
    final ranked = rankCategories(catalog, selected);

    // Everything on the item, then suggestions up to the inline budget.
    final shown = <Category>[];
    var suggestions = 0;
    for (final category in ranked) {
      if (selected.contains(category.id)) {
        shown.add(category);
      } else if (suggestions < _inlineSuggestions) {
        shown.add(category);
        suggestions++;
      }
    }
    final hidden = ranked.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: SectionLabel(l10n.categories, padding: const EdgeInsets.fromLTRB(0, Insets.md, 0, Insets.sm))),
            if (selected.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Insets.sm),
                child: Text(
                  l10n.categoriesSelectedCount(formatNumber(selected.length)),
                  style: context.text.bodySmall?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        if (ranked.isEmpty && !canCreate)
          Text(l10n.noCategoriesYet, style: context.text.bodySmall)
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final category in shown)
              FilterChip(
                label: Text(category.name),
                selected: selected.contains(category.id),
                onSelected: (on) => _toggle(category.id, on: on),
              ),
            if (hidden > 0)
              ActionChip(
                avatar: const Icon(AppIcons.search, size: 16),
                label: Text(l10n.moreCount(formatNumber(hidden))),
                onPressed: () => _openAll(context, ref),
              ),
            if (canCreate)
              ActionChip(
                avatar: const Icon(AppIcons.add, size: 18),
                label: Text(l10n.newLabel),
                onPressed: () async {
                  final id = await createCategory(context, ref);
                  if (id != null) _toggle(id, on: true);
                },
              ),
          ]),
      ],
    );
  }

  Future<void> _openAll(BuildContext context, WidgetRef ref) => showAppSheet<void>(
        context,
        title: context.l10n.categories,
        scrollable: false,
        builder: (sheetContext) => _AllCategoriesSheet(selected: selected, onChanged: onChanged),
      );
}

/// Full list with search and live counts. Selection is applied as it is made,
/// so dismissing the sheet never loses a tap.
class _AllCategoriesSheet extends ConsumerStatefulWidget {
  const _AllCategoriesSheet({required this.selected, required this.onChanged});

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  ConsumerState<_AllCategoriesSheet> createState() => _AllCategoriesSheetState();
}

class _AllCategoriesSheetState extends ConsumerState<_AllCategoriesSheet> {
  final _search = TextEditingController();
  late final Set<String> _selected = {...widget.selected};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(String id, {required bool on}) {
    HapticFeedback.selectionClick();
    setState(() {
      if (on) {
        _selected.add(id);
      } else {
        _selected.remove(id);
      }
    });
    widget.onChanged({..._selected});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final catalog = ref.watch(catalogProvider);
    final canCreate = ref.watch(storeProvider)?.can('categories', 'create') ?? false;
    final query = _search.text.trim().toLowerCase();
    // Rank against the selection the sheet opened with, so a row never jumps
    // out from under the finger that just tapped it.
    final all = rankCategories(catalog, widget.selected);
    final matches = query.isEmpty ? all : all.where((c) => c.name.toLowerCase().contains(query)).toList();
    final counts = <String, int>{};
    for (final item in catalog.items) {
      for (final id in item.categoryIds) {
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
      child: Column(
        // Hug the content: a search that narrows to two rows should not leave
        // half a screen of empty sheet under the buttons.
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _search,
            label: l10n.searchCategories,
            prefixIcon: AppIcons.search,
            textInputAction: TextInputAction.search,
            textCapitalization: TextCapitalization.none,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: Insets.sm),
          Flexible(
            child: matches.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: Insets.xl),
                    child: EmptyState(
                      icon: AppIcons.category,
                      title: catalog.categories.isEmpty ? l10n.noCategoriesYet : l10n.noCategoryMatches,
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: matches.length,
                    itemBuilder: (_, index) {
                      final category = matches[index];
                      return CheckboxListTile(
                        value: _selected.contains(category.id),
                        onChanged: (on) => _toggle(category.id, on: on ?? false),
                        title: Text(category.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(l10n.itemsCountPlain(counts[category.id] ?? 0)),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      );
                    },
                  ),
          ),
          const SizedBox(height: Insets.sm),
          Row(children: [
            if (canCreate)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final id = await createCategory(context, ref);
                    if (id != null) _toggle(id, on: true);
                  },
                  icon: const Icon(AppIcons.add, size: 18),
                  label: Text(l10n.newCategory),
                ),
              ),
            if (canCreate) const SizedBox(width: Insets.sm),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(_selected.isEmpty ? l10n.done : l10n.categoriesSelectedCount(formatNumber(_selected.length))),
              ),
            ),
          ]),
          const SizedBox(height: Insets.lg),
        ],
      ),
    );
  }
}

/// Create a category without leaving the item form. Returns its id.
Future<String?> createCategory(BuildContext context, WidgetRef ref) async {
  final controller = TextEditingController();
  final key = IdempotencyKey();
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.l10n.newCategory),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: dialogContext.l10n.name),
        onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(dialogContext.l10n.add)),
      ],
    ),
  );
  if (name == null || name.isEmpty || !context.mounted) return null;

  String? id;
  final body = {'name': name};
  final ok = await runTask(
    context,
    () async {
      final created = await ref.read(apiClientProvider).create('/categories', body, idempotencyKey: key.forBody(body));
      id = created is Map ? created['id']?.toString() : null;
    },
    success: context.l10n.categoryCreated,
  );
  if (!ok) return null;
  await ref.read(catalogProvider.notifier).sync();
  return id;
}
