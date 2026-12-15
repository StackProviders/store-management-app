import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/shop_types.dart';
import '../../core/utils/search_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart' show SearchField;
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart';
import '../paddy/paddy_settings.dart';
import 'shop_type_widgets.dart';

/// "আরও ফিচার": the kind of shop, and every module with its switch
/// (API_CONTRACT 3.3). What the shop's type needs is on from the start; the
/// rest waits here, so the app shows a shopkeeper only what their shop uses.
/// Only the owner switches; everyone else sees what is on.
class MoreFeaturesScreen extends ConsumerStatefulWidget {
  const MoreFeaturesScreen({super.key, this.find = ''});

  /// What the search starts with: a link to one feature's switch.
  final String find;

  @override
  ConsumerState<MoreFeaturesScreen> createState() => _MoreFeaturesScreenState();
}

class _MoreFeaturesScreenState extends ConsumerState<MoreFeaturesScreen> {
  late String _find = widget.find;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    if (store == null) return Scaffold(appBar: AppBar(title: Text(l10n.moreFeatures)), body: const SkeletonList());
    final profile = store.shopProfile;
    final canChange = store.can('organization', 'update');

    if (profile == null) {
      // A store from before types: the type comes first.
      return Scaffold(
        appBar: AppBar(title: Text(l10n.moreFeatures)),
        body: canChange ? const ShopTypePrompt() : Center(child: Text(l10n.modulesOwnerOnly)),
      );
    }

    final shown = [
      for (final m in ShopCatalog.modulesFor(profile.type))
        if (matchesText(_find, '${m.name(l10n)} ${m.description(l10n)}')) m,
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.moreFeatures)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
        children: [
          _TypeCard(store: store, profile: profile, canChange: canChange),
          if (store.isPaddy) ...[
            const SizedBox(height: Insets.md),
            PaddyMaundRow(store: store, canChange: canChange),
          ],
          if (!canChange)
            Padding(
              padding: const EdgeInsets.only(top: Insets.md),
              child: Text(l10n.modulesOwnerOnly, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
            ),
          const SizedBox(height: Insets.lg),
          SearchField(hint: l10n.findFeature, initial: widget.find, onChanged: (v) => setState(() => _find = v)),
          for (final group in ModuleGroup.values)
            if (shown.where((m) => m.group == group).toList() case final modules when modules.isNotEmpty)
              SettingsSection(
                title: group.label(l10n),
                padding: const EdgeInsets.only(top: Insets.xl),
                children: [for (final m in modules) _ModuleRow(module: m, store: store, canChange: canChange)],
              ),
          if (shown.isEmpty) EmptyState(icon: AppIcons.searchOff, title: l10n.noFeatureMatches(_find.trim())),
        ],
      ),
    );
  }
}

class _TypeCard extends ConsumerWidget {
  const _TypeCard({required this.store, required this.profile, required this.canChange});

  final StoreContext store;
  final ShopProfile profile;
  final bool canChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final type = profile.def;
    // A branch is the kind of shop its main store is (API_CONTRACT 3.3).
    final fromMain = store.isBranch;
    return AppCard(
      child: Row(
        children: [
          IconTile(type.icon, color: type.tint, size: 52, iconSize: 28),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.shopTypeLabel, style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                Text(type.name(l10n), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                if (fromMain) Text(l10n.branchTypeFromMain, style: context.text.bodySmall),
              ],
            ),
          ),
          if (canChange && !fromMain)
            TextButton(onPressed: () => _changeType(context, ref, profile.type), child: Text(l10n.changeAction)),
        ],
      ),
    );
  }

  Future<void> _changeType(BuildContext context, WidgetRef ref, ShopTypeId current) async {
    final l10n = context.l10n;
    final picked = await showAppSheet<ShopTypeId>(
      context,
      title: l10n.shopTypeLabel,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: ShopTypeGrid(selected: current, onPick: (type) => Navigator.of(sheetContext).pop(type)),
      ),
    );
    if (picked == null || picked == current || !context.mounted) return;
    final name = ShopCatalog.type(picked).name(l10n);
    final ok = await confirmAction(context, title: l10n.changeTypeTitle(name), message: l10n.changeTypeBody, confirmLabel: l10n.changeAction);
    if (!ok || !context.mounted) return;
    await runTask(context, () => saveShopType(ref, picked), success: l10n.pickTypeSaved);
  }
}

class _ModuleRow extends ConsumerWidget {
  const _ModuleRow({required this.module, required this.store, required this.canChange});

  final ModuleDef module;
  final StoreContext store;
  final bool canChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final on = store.isOn(module.id);
    final feature = module.planFeature;
    final inPlan = feature == null || store.has(feature);
    final name = module.name(l10n);
    return SettingsSwitchRow(
      icon: module.icon,
      title: name,
      subtitle: inPlan ? module.description(l10n) : '${module.description(l10n)}\n${l10n.moduleNotInPlan}',
      value: on && inPlan,
      onChanged: !canChange
          ? null
          : (value) async {
              // Switching on what the plan doesn't include: say what it needs.
              if (value && !inPlan) return showPlanUpgradeSheet(context, feature: feature);
              await runTask(
                context,
                () => saveModule(ref, module.id, value),
                success: value ? l10n.moduleOnSaved(name) : l10n.moduleOffSaved(name),
              );
            },
    );
  }
}

/// Asked once of an owner whose store is from before types (plan answer খ৯):
/// what kind of shop is this? Home shows it until they pick.
class ShopTypePrompt extends ConsumerWidget {
  const ShopTypePrompt({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.lg, Insets.xl, Insets.xxl),
      children: [
        Text(l10n.pickTypeTitle, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: Insets.xs),
        Text(l10n.pickTypeBody, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Insets.xl),
        ShopTypeGrid(
          onPick: (type) => runTask(context, () => saveShopType(ref, type), success: l10n.pickTypeSaved),
        ),
      ],
    );
  }
}
