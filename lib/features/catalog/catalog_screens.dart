import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/digit_input.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_modal.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/custom_field_input.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart';
import 'custom_field_sheet.dart';

// ── Categories ─────────────────────────────────────────────────────────────

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final store = ref.watch(storeProvider);
    final counts = <String, int>{};
    for (final item in catalog.items) {
      for (final id in item.categoryIds) {
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }
    final categories = [...catalog.categories]..sort((a, b) => a.sortOrder != b.sortOrder ? a.sortOrder.compareTo(b.sortOrder) : a.name.compareTo(b.name));
    final add = (store?.can('categories', 'create') ?? false)
        ? AddAction(label: context.l10n.newCategory, icon: AppIcons.add, onPressed: () => _editCategory(context, ref, null), short: true)
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.categories), actions: add?.inHeader(context)),
      floatingActionButton: add?.floating(context),
      body: RefreshIndicator(
        onRefresh: () => ref.read(catalogProvider.notifier).sync(full: true),
        child: categories.isEmpty
            ? ListView(children: [const SizedBox(height: 100), EmptyState(icon: AppIcons.category, title: context.l10n.noCategoriesYet)])
            : ReorderableListView.builder(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: categories.length,
                buildDefaultDragHandles: store?.can('categories', 'update') ?? false,
                onReorderItem: (oldIndex, newIndex) async {
                  final reordered = [...categories];
                  final moved = reordered.removeAt(oldIndex);
                  reordered.insert(newIndex, moved);
                  final api = ref.read(apiClientProvider);
                  await runTask(context, () async {
                    for (var i = 0; i < reordered.length; i++) {
                      if (reordered[i].sortOrder != i) await api.patch('/categories/${reordered[i].id}', body: {'sortOrder': i});
                    }
                  });
                  await ref.read(catalogProvider.notifier).sync();
                },
                itemBuilder: (context, index) {
                  final category = categories[index];
                  return ListTile(
                    key: ValueKey(category.id),
                    leading: const CircleAvatar(child: Icon(AppIcons.label)),
                    title: Text(category.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(context.l10n.itemsCountPlain(counts[category.id] ?? 0)),
                    onTap: () => _categoryActions(context, ref, category, store),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _categoryActions(BuildContext context, WidgetRef ref, Category category, StoreContext? store) async {
    final action = await pickOption<String>(
      context,
      title: category.name,
      options: [
        'items',
        if (store?.can('categories', 'update') ?? false) 'rename',
        if (store?.can('categories', 'delete') ?? false) 'delete',
      ],
      label: (o) => switch (o) { 'items' => context.l10n.showItems, 'rename' => context.l10n.rename, _ => context.l10n.delete },
      icon: (o) => switch (o) { 'items' => AppIcons.items, 'rename' => AppIcons.edit, _ => AppIcons.delete },
    );
    if (!context.mounted) return;
    switch (action) {
      case 'items':
        await showAppModal<void>(
          context: context,
          isScrollControlled: true,
          builder: (sheetContext) {
            final items = ref.read(catalogProvider).items.where((i) => i.categoryIds.contains(category.id)).toList();
            return FractionallySizedBox(
              heightFactor: 0.8,
              child: items.isEmpty
                  ? EmptyState(icon: AppIcons.items, title: sheetContext.l10n.noItemsInCategory)
                  : ListView(children: [
                      for (final item in items)
                        ListTile(
                          leading: AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 40),
                          title: Text(item.name),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            context.push('/items/${item.id}');
                          },
                        ),
                    ]),
            );
          },
        );
      case 'rename':
        await _editCategory(context, ref, category);
      case 'delete':
        final ok = await confirmAction(context, title: context.l10n.deleteItemTitle(category.name), message: context.l10n.deleteCategoryBody, confirmLabel: context.l10n.delete, destructive: true);
        if (!ok || !context.mounted) return;
        if (await runTask(context, () => ref.read(apiClientProvider).delete('/categories/${category.id}'), success: context.l10n.categoryDeleted)) {
          await ref.read(catalogProvider.notifier).sync();
        }
    }
  }
}

Future<void> _editCategory(BuildContext context, WidgetRef ref, Category? category) async {
  final name = TextEditingController(text: category?.name ?? '');
  final key = IdempotencyKey();
  final saved = await showAppModal<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(category == null ? sheetContext.l10n.newCategory : sheetContext.l10n.renameCategory, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: Insets.lg),
        AppTextField(controller: name, label: sheetContext.l10n.name, autofocus: true, textCapitalization: TextCapitalization.words),
        const SizedBox(height: Insets.xl),
        FilledButton(
          onPressed: () async {
            if (name.text.trim().isEmpty) return;
            final api = ref.read(apiClientProvider);
            final ok = await runTask(sheetContext, () async {
              if (category == null) {
                final body = {'name': name.text.trim()};
                await api.create('/categories', body, idempotencyKey: key.forBody(body));
              } else {
                await api.patch('/categories/${category.id}', body: {'name': name.text.trim()});
              }
            });
            if (ok && sheetContext.mounted) Navigator.pop(sheetContext, true);
          },
          child: Text(sheetContext.l10n.save),
        ),
      ]),
    ),
  );
  if (saved == true) await ref.read(catalogProvider.notifier).sync();
}

// ── Units ──────────────────────────────────────────────────────────────────

/// Adds the units most shops keep (`POST /units/defaults`). The server skips
/// the ones this store already has, by short name, and answers how many it
/// actually added — so tapping twice is harmless and says so.
Future<void> _addDefaultUnits(BuildContext context, WidgetRef ref) async {
  final result = await runWithProgress(context, () => ref.read(apiClientProvider).create('/units/defaults', const {}));
  if (result == null || !context.mounted) return;
  final added = Json.from(result as Map).integer('added');
  await ref.read(catalogProvider.notifier).sync(full: true);
  if (!context.mounted) return;
  if (added > 0) {
    showSuccess(context, context.l10n.unitsAdded(added));
  } else {
    showInfo(context, context.l10n.unitsAlreadyThere);
  }
}

class UnitsScreen extends ConsumerWidget {
  const UnitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final store = ref.watch(storeProvider);
    final usage = <String, int>{};
    for (final item in catalog.items) {
      for (final id in [item.unitId, item.secondaryUnitId]) {
        if (id != null) usage[id] = (usage[id] ?? 0) + 1;
      }
    }
    final add = (store?.can('units', 'create') ?? false)
        ? AddAction(label: context.l10n.newUnit, icon: AppIcons.add, onPressed: () => _editUnit(context, ref, null), short: true)
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.units), actions: add?.inHeader(context)),
      floatingActionButton: add?.floating(context),
      body: RefreshIndicator(
        onRefresh: () => ref.read(catalogProvider.notifier).sync(full: true),
        child: catalog.units.isEmpty
            ? ListView(children: [
                const SizedBox(height: 80),
                EmptyState(
                  icon: AppIcons.units,
                  title: context.l10n.noUnitsYet,
                  message: context.l10n.noUnitsHelp,
                  action: (store?.can('units', 'create') ?? false)
                      ? FilledButton.icon(
                          onPressed: () => _addDefaultUnits(context, ref),
                          icon: const Icon(AppIcons.add),
                          label: Text(context.l10n.addUsualUnits),
                        )
                      : null,
                ),
              ])
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: catalog.units.length + ((store?.can('units', 'create') ?? false) ? 1 : 0),
                separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                itemBuilder: (context, index) {
                  // Last row: the usual units a shop keeps, for a store made
                  // before new ones were seeded with them.
                  if (index == catalog.units.length) {
                    return ListTile(
                      leading: IconTile(AppIcons.add, color: context.colors.primary, size: 40),
                      title: Text(context.l10n.addUsualUnits, style: TextStyle(color: context.colors.primary, fontWeight: FontWeight.w700)),
                      subtitle: Text(context.l10n.addUsualUnitsHelp),
                      onTap: () => _addDefaultUnits(context, ref),
                    );
                  }
                  final unit = catalog.units[index];
                  return ListTile(
                    // The whole short name, smaller when it is long: three code units of it cut a Bangla letter in half.
                    leading: CircleAvatar(child: Padding(padding: const EdgeInsets.all(5), child: FittedBox(fit: BoxFit.scaleDown, child: Text(unit.shortName, maxLines: 1)))),
                    title: Text(unit.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(context.l10n.unitUsage(unit.shortName, usage[unit.id] ?? 0)),
                    trailing: (store?.can('units', 'delete') ?? false)
                        ? IconButton(
                            icon: const Icon(AppIcons.delete),
                            onPressed: () async {
                              final ok = await confirmAction(context, title: context.l10n.deleteItemTitle(unit.fullName), confirmLabel: context.l10n.delete, destructive: true);
                              if (!ok || !context.mounted) return;
                              if (await runTask(context, () => ref.read(apiClientProvider).delete('/units/${unit.id}'), success: context.l10n.unitDeleted)) {
                                await ref.read(catalogProvider.notifier).sync();
                              }
                            },
                          )
                        : null,
                    onTap: (store?.can('units', 'update') ?? false) ? () => _editUnit(context, ref, unit) : null,
                  );
                },
              ),
      ),
    );
  }
}

Future<void> _editUnit(BuildContext context, WidgetRef ref, Unit? unit) async {
  final full = TextEditingController(text: unit?.fullName ?? '');
  final short = TextEditingController(text: unit?.shortName ?? '');
  final form = GlobalKey<FormState>();
  final key = IdempotencyKey();
  final saved = await showAppModal<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
      child: Form(
        key: form,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(unit == null ? sheetContext.l10n.newUnit : sheetContext.l10n.editUnit, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: Insets.lg),
          AppTextField(controller: full, label: sheetContext.l10n.fullName, hint: sheetContext.l10n.unitFullHint, autofocus: true, validator: (v) => requiredText(v)),
          const SizedBox(height: Insets.md),
          AppTextField(
            controller: short,
            label: sheetContext.l10n.shortName,
            hint: 'pcs',
            textCapitalization: TextCapitalization.none,
            validator: (v) => requiredText(v) ?? ((v ?? '').trim().length > 10 ? sheetContext.l10n.max10Chars : null),
          ),
          const SizedBox(height: Insets.xl),
          FilledButton(
            onPressed: () async {
              if (!form.currentState!.validate()) return;
              final body = {'fullName': full.text.trim(), 'shortName': short.text.trim()};
              final api = ref.read(apiClientProvider);
              final ok = await runTask(sheetContext, () async {
                if (unit == null) {
                  await api.create('/units', body, idempotencyKey: key.forBody(body));
                } else {
                  await api.patch('/units/${unit.id}', body: body);
                }
              });
              if (ok && sheetContext.mounted) Navigator.pop(sheetContext, true);
            },
            child: Text(sheetContext.l10n.save),
          ),
        ]),
      ),
    ),
  );
  if (saved == true) await ref.read(catalogProvider.notifier).sync();
}

// ── Item settings ──────────────────────────────────────────────────────────

class ItemSettingsScreen extends ConsumerStatefulWidget {
  const ItemSettingsScreen({super.key});

  @override
  ConsumerState<ItemSettingsScreen> createState() => _ItemSettingsScreenState();
}

class _ItemSettingsScreenState extends ConsumerState<ItemSettingsScreen> {
  ItemSettings? _settings;

  @override
  Widget build(BuildContext context) {
    final current = _settings ?? ref.watch(storeProvider)?.itemSettings;
    if (current == null) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    void update(ItemSettings next) => setState(() => _settings = next);
    // A switch the store's plan doesn't include explains the upgrade instead
    // of turning on; turning one off is always allowed (API_CONTRACT 17.2).
    final store = ref.watch(storeProvider);
    bool locked(String feature) => store != null && !store.has(feature);
    ValueChanged<bool> gated(String feature, ValueChanged<bool> apply) => (v) {
          if (v && locked(feature)) {
            showPlanUpgradeSheet(context, feature: feature);
            return;
          }
          apply(v);
        };
    Widget? lockIcon(String feature) => locked(feature) ? Icon(AppIcons.lock, size: 18, color: context.palette.subtle) : null;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.itemSettings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          SectionLabel(context.l10n.itemFormFields),
          SwitchListTile(title: SettingTitle(context.l10n.serialNumberTracking), secondary: lockIcon(PlanFeature.serials), value: current.serialNoTracking, onChanged: gated(PlanFeature.serials, (v) => update(current.copyWith(serialNoTracking: v)))),
          SwitchListTile(title: SettingTitle(context.l10n.mrp), secondary: lockIcon(PlanFeature.advancedPricing), value: current.mrpPrice, onChanged: gated(PlanFeature.advancedPricing, (v) => update(current.copyWith(mrpPrice: v)))),
          SwitchListTile(title: SettingTitle(context.l10n.wholesalePrice), secondary: lockIcon(PlanFeature.advancedPricing), value: current.wholesalePrice, onChanged: gated(PlanFeature.advancedPricing, (v) => update(current.copyWith(wholesalePrice: v)))),
          SwitchListTile(title: SettingTitle(context.l10n.taxRate), secondary: lockIcon(PlanFeature.advancedPricing), value: current.taxRate, onChanged: gated(PlanFeature.advancedPricing, (v) => update(current.copyWith(taxRate: v)))),
          SwitchListTile(title: SettingTitle(context.l10n.description), value: current.description, onChanged: (v) => update(current.copyWith(description: v))),
          SwitchListTile(title: SettingTitle(context.l10n.category), value: current.category, onChanged: (v) => update(current.copyWith(category: v))),
          SectionLabel(context.l10n.warranty),
          SwitchListTile(title: SettingTitle(context.l10n.enableWarranty), secondary: lockIcon(PlanFeature.warranty), value: current.warrantyEnabled, onChanged: gated(PlanFeature.warranty, (v) => update(current.copyWith(warrantyEnabled: v)))),
          if (current.warrantyEnabled) ...[
            SwitchListTile(title: SettingTitle(context.l10n.printWarrantyOnInvoice), value: current.warrantyPrintInInvoice, onChanged: (v) => update(current.copyWith(warrantyPrintInInvoice: v))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final period in presetWarrantyPeriods)
                  FilterChip(
                    label: Text(period.label),
                    selected: current.warrantyPeriodIds.contains(period.id),
                    onSelected: (v) => update(current.copyWith(
                      warrantyPeriodIds: v ? [...current.warrantyPeriodIds, period.id] : current.warrantyPeriodIds.where((id) => id != period.id).toList(),
                    )),
                  ),
                for (final custom in current.customWarrantyPeriods)
                  InputChip(
                    label: Text('${custom.label} (${formatNumber(custom.days)}d)'),
                    onDeleted: () => update(current.copyWith(customWarrantyPeriods: current.customWarrantyPeriods.where((p) => p != custom).toList())),
                  ),
                ActionChip(
                  avatar: const Icon(AppIcons.add, size: 18),
                  label: Text(context.l10n.customPeriod),
                  onPressed: () async {
                    final period = await _askCustomPeriod(context);
                    if (period != null) update(current.copyWith(customWarrantyPeriods: [...current.customWarrantyPeriods, period]));
                  },
                ),
              ]),
            ),
          ],
          SectionLabel(
            context.l10n.customFieldsCount(current.customFields.length),
            trailing: current.customFields.length >= 8
                ? null
                : TextButton.icon(
                    onPressed: () async {
                      if (locked(PlanFeature.customFields)) {
                        await showPlanUpgradeSheet(context, feature: PlanFeature.customFields);
                        return;
                      }
                      final added = await editCustomField(context, taken: current.customFields.map((f) => f.name));
                      if (added != null) update(current.copyWith(customFields: [...current.customFields, added]));
                    },
                    icon: const Icon(AppIcons.add),
                    label: Text(context.l10n.add),
                  ),
          ),
          for (final field in current.customFields)
            ListTile(
              title: Text(field.name),
              subtitle: Text(
                [
                  customFieldTypeLabel(context, field.type),
                  if (field.isOption) field.options.join(', '),
                  field.printInInvoice ? context.l10n.printedOnInvoice : context.l10n.notPrinted,
                ].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              leading: Checkbox(
                value: field.printInInvoice,
                onChanged: (v) {
                  final printed = current.customFields.where((f) => f.printInInvoice).length;
                  if (v == true && printed >= 3) {
                    showInfo(context, context.l10n.max3Printed);
                    return;
                  }
                  update(current.copyWith(
                    customFields: [
                      for (final f in current.customFields) f == field ? f.copyWith(printInInvoice: v ?? false) : f,
                    ],
                  ));
                },
              ),
              trailing: IconButton(
                tooltip: context.l10n.delete,
                icon: const Icon(AppIcons.delete),
                onPressed: () => update(current.copyWith(customFields: current.customFields.where((f) => f != field).toList())),
              ),
              onTap: () async {
                final edited = await editCustomField(
                  context,
                  field: field,
                  taken: current.customFields.where((f) => f != field).map((f) => f.name),
                );
                if (edited != null) {
                  update(current.copyWith(customFields: [for (final f in current.customFields) f == field ? edited : f]));
                }
              },
            ),
        ],
      ),
      bottomNavigationBar: _settings == null
          ? null
          : BottomActionBar(
              child: FilledButton(
                onPressed: () async {
                  final ok = await runTask(context, () => ref.read(apiClientProvider).put('/item-settings', body: _settings!.toJson()), success: context.l10n.settingsSaved);
                  if (ok) {
                    await ref.read(storeContextProvider.notifier).reload();
                    setState(() => _settings = null);
                  }
                },
                child: Text(context.l10n.saveSettings),
              ),
            ),
    );
  }

  Future<WarrantyPeriod?> _askCustomPeriod(BuildContext context) async {
    final label = TextEditingController();
    final days = TextEditingController();
    return showDialog<WarrantyPeriod>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.customWarranty),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: label, decoration: InputDecoration(labelText: dialogContext.l10n.label, hintText: dialogContext.l10n.customWarrantyHint)),
          const SizedBox(height: Insets.sm),
          TextField(
            controller: days,
            keyboardType: TextInputType.number,
            inputFormatters: [DigitsInputFormatter.whole, LengthLimitingTextInputFormatter(5)],
            decoration: InputDecoration(labelText: dialogContext.l10n.days),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(
            onPressed: () {
              final d = parseWholeNumber(days.text) ?? 0;
              if (label.text.trim().isEmpty || d < 1) return;
              Navigator.pop(dialogContext, WarrantyPeriod(id: 'custom_${label.text.trim()}', label: label.text.trim(), days: d));
            },
            child: Text(dialogContext.l10n.add),
          ),
        ],
      ),
    );
  }
}
