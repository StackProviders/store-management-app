import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_guard.dart';
import '../../l10n/l10n.dart';
import 'role_permissions.dart';
import 'store_screens.dart' show roleDescription, roleLabel;

/// `GET /stores/current/roles` (API_CONTRACT 3.1). Members come and go with
/// the `members` scope, and a saved change bumps it too.
final rolesProvider = FutureProvider.autoDispose<RolesMatrix>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['members'] ?? 0));
  return RolesMatrix.fromJson(await ref.read(apiClientProvider).getJson('/stores/current/roles'));
});

String featureLabel(AppLocalizations l10n, String resource) => switch (resource) {
      'sales' => l10n.sales,
      'purchase' => l10n.purchases,
      'payment' => l10n.payments,
      'expenses' => l10n.featureExpensesAndLoans,
      'warranty' => l10n.warrantyClaims,
      'items' => l10n.navItems,
      'categories' => l10n.categories,
      'units' => l10n.units,
      'parties' => l10n.navParties,
      'sharedParties' => l10n.featureSharedParties,
      'staff' => l10n.staff,
      'onlineOrders' => l10n.onlineOrders,
      'report' => l10n.reports,
      'notifications' => l10n.notifications,
      _ => humanize(resource),
    };

String? _featureHint(AppLocalizations l10n, String resource) => switch (resource) {
      'sales' => l10n.featureSalesHint,
      'purchase' => l10n.featurePurchaseHint,
      'sharedParties' => l10n.featureSharedPartiesHint,
      _ => null,
    };

IconData _featureIcon(String resource) => switch (resource) {
      'sales' => AppIcons.sales,
      'purchase' => AppIcons.purchase,
      'payment' => AppIcons.moneyIn,
      'expenses' => AppIcons.expense,
      'warranty' => AppIcons.shieldStar,
      'items' => AppIcons.items,
      'categories' => AppIcons.category,
      'units' => AppIcons.units,
      'parties' => AppIcons.partiesTab,
      'sharedParties' => AppIcons.people,
      'staff' => AppIcons.badge,
      'onlineOrders' => AppIcons.orders,
      'report' => AppIcons.chart,
      'notifications' => AppIcons.bell,
      _ => AppIcons.shield,
    };

String _actionLabel(AppLocalizations l10n, String resource, String action) => switch ((resource, action)) {
      // Another shop's people: `create` is trading with them on credit (round ত৩).
      ('sharedParties', 'create') => l10n.rolePermTradeOnCredit,
      ('sharedParties', 'update') => l10n.rolePermEditNamePhone,
      (_, 'read') => l10n.rolePermView,
      (_, 'create') => l10n.rolePermAdd,
      (_, 'update') => l10n.rolePermEdit,
      (_, 'delete') => l10n.rolePermDelete,
      _ => humanize(action),
    };

String _scopeLabel(AppLocalizations l10n, String scope) => switch (scope) {
      scopeOwn => l10n.scopeOwn,
      scopeAll => l10n.scopeAll,
      _ => l10n.scopeNone,
    };

// ── The roles ──────────────────────────────────────────────────────────────

class RolesScreen extends ConsumerWidget {
  const RolesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final matrix = ref.watch(rolesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.rolesAndPermissions)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(rolesProvider.future),
        child: AsyncValueView<RolesMatrix>(
          value: matrix,
          onRetry: () => ref.invalidate(rolesProvider),
          data: (value) => ListView(
            padding: const EdgeInsets.only(bottom: Insets.xxl),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                child: Text(l10n.rolesIntro, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
              ),
              if (!value.canEdit) _Notice(icon: AppIcons.lock, text: l10n.rolesOwnerOnly),
              SettingsSection(
                children: [
                  for (final role in value.roles)
                    SettingsRow(
                      key: ValueKey('role-${role.role}'),
                      icon: role.locked ? AppIcons.lock : AppIcons.badge,
                      title: roleLabel(role.role),
                      // A changed role no longer matches its preset's description.
                      subtitle: role.customized
                          ? l10n.roleMemberCount(role.memberCount)
                          : '${roleDescription(role.role)} · ${l10n.roleMemberCount(role.memberCount)}',
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (role.customized) StatusChip('customized', label: l10n.roleCustomized, tone: Tone.info, dense: true),
                        const SizedBox(width: Insets.xs),
                        Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
                      ]),
                      onTap: () => context.push('/roles/${role.role}'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: context.palette.muted),
        const SizedBox(width: Insets.sm),
        Expanded(child: Text(text, style: context.text.bodySmall?.copyWith(color: context.palette.muted))),
      ]),
    );
  }
}

// ── One role ───────────────────────────────────────────────────────────────

class RoleEditorScreen extends ConsumerStatefulWidget {
  const RoleEditorScreen({super.key, required this.role});
  final String role;

  @override
  ConsumerState<RoleEditorScreen> createState() => _RoleEditorScreenState();
}

class _RoleEditorScreenState extends ConsumerState<RoleEditorScreen> with UnsavedChangesGuard {
  /// The edited copy; null until the server's matrix arrives.
  RolePermissions? _draft;
  List<RoleResource> _resources = const [];

  /// The server's 422, keyed `scopes.<resource>.<action>` or `viewPurchasePrice`.
  Map<String, String> _errors = const {};

  @override
  Object? formFingerprint() => _draft?.toBody();

  void _adopt(RolesMatrix matrix) {
    final role = matrix.role(widget.role);
    if (role == null) return;
    _draft = role;
    _resources = matrix.resources;
    _errors = const {};
    rememberPristine();
  }

  void _set(RoleResource resource, String action, String scope) {
    setState(() {
      _draft = applyScope(_draft!, resource, action, scope);
      _errors = const {};
    });
  }

  Future<void> _save() async {
    final body = _draft!.toBody();
    final result = await runWithProgress(
      context,
      () => ref.read(apiClientProvider).put('/stores/current/roles/${widget.role}', body: body),
      success: context.l10n.rolePermissionsSaved,
      onFieldErrors: (errors) => setState(() => _errors = errors),
    );
    if (result is Map) await _saved(Map<String, dynamic>.from(result));
  }

  Future<void> _reset() async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.resetRoleTitle(roleLabel(widget.role)),
      message: l10n.resetRoleBody,
      confirmLabel: l10n.resetToDefault,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final result = await runWithProgress(
      context,
      () => ref.read(apiClientProvider).delete('/stores/current/roles/${widget.role}'),
      success: l10n.rolePermissionsSaved,
    );
    if (result is Map) await _saved(Map<String, dynamic>.from(result));
  }

  /// The server's answer is what the role now is; adopt it, then let every
  /// screen that reads permissions see the change.
  Future<void> _saved(Json payload) async {
    setState(() => _adopt(RolesMatrix.fromJson(payload)));
    ref.notifyChanged(['members']);
    try {
      await ref.read(storeContextProvider.notifier).reload();
    } catch (_) {
      // Saved either way; live sync brings the new permissions in later.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(rolesProvider);
    // Adopt the server's copy once; later refreshes must not throw away edits.
    if (_draft == null && async.hasValue) _adopt(async.value!);
    final draft = _draft;
    final canEdit = async.value?.canEdit ?? false;
    final editable = draft != null && canEdit && !draft.locked;

    return guardPop(
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.rolePermissionsTitle(roleLabel(widget.role))),
          actions: [
            if (editable && draft.customized)
              PopupMenuButton<String>(
                icon: const Icon(AppIcons.dotsVertical),
                onSelected: (_) => _reset(),
                itemBuilder: (_) => [PopupMenuItem(value: 'reset', child: Text(l10n.resetToDefault))],
              ),
          ],
        ),
        bottomNavigationBar: editable
            ? BottomActionBar(
                child: FilledButton(onPressed: hasUnsavedChanges ? _save : null, child: Text(l10n.save)),
              )
            : null,
        body: draft == null
            ? AsyncValueView<RolesMatrix>(
                value: async,
                onRetry: () => ref.invalidate(rolesProvider),
                data: (_) => EmptyState(icon: AppIcons.badge, title: l10n.errorNotFound),
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: Insets.xxl),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                    child: Text(
                      draft.locked
                          ? l10n.roleLockedHelp
                          : draft.customized
                              ? l10n.scopeLegend
                              : '${roleDescription(draft.role)}. ${l10n.scopeLegend}',
                      style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
                    ),
                  ),
                  if (!draft.locked && !canEdit) _Notice(icon: AppIcons.lock, text: l10n.rolesOwnerOnly),
                  SettingsSection(children: [
                    SettingsSwitchRow(
                      icon: AppIcons.coins,
                      title: l10n.seeCostPrices,
                      subtitle: costPricesRequired(draft) && !draft.locked ? l10n.seeCostPricesRequired : l10n.seeCostPricesHelp,
                      value: draft.viewPurchasePrice,
                      onChanged: !editable || costPricesRequired(draft)
                          ? null
                          : (v) => setState(() {
                                _draft = draft.copyWith(viewPurchasePrice: v);
                                _errors = const {};
                              }),
                    ),
                    SettingsSwitchRow(
                      icon: AppIcons.warning,
                      title: l10n.roleLowStockAlerts,
                      subtitle: l10n.roleLowStockAlertsHelp,
                      value: draft.lowStockAlerts,
                      onChanged: !editable ? null : (v) => setState(() => _draft = draft.copyWith(lowStockAlerts: v)),
                    ),
                  ]),
                  if (_errors['viewPurchasePrice'] != null) _FieldError(_errors['viewPurchasePrice']!),
                  // Other shops' people only mean something in a group of branches.
                  for (final resource in _resources.where((r) => r.resource != 'sharedParties' || ref.watch(storeProvider)?.branch != null))
                    _FeatureCard(
                      resource: resource,
                      role: draft,
                      errors: _errors,
                      onChanged: editable ? (action, scope) => _set(resource, action, scope) : null,
                    ),
                ],
              ),
      ),
    );
  }
}

/// One feature: a row per action, each a choice of None / Own / All.
class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.resource, required this.role, required this.errors, required this.onChanged});

  final RoleResource resource;
  final RolePermissions role;
  final Map<String, String> errors;

  /// Null shows the matrix without letting it change.
  final void Function(String action, String scope)? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hint = _featureHint(l10n, resource.resource);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
      child: AppCard(
        key: ValueKey('feature-${resource.resource}'),
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.md, Insets.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconTile(_featureIcon(resource.resource), size: 32, iconSize: 18),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(featureLabel(l10n, resource.resource), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                if (hint != null) Text(hint, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: Insets.sm),
          for (final action in resource.actions) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.xs),
              child: Row(children: [
                Expanded(child: Text(_actionLabel(l10n, resource.resource, action.action), style: context.text.bodyMedium)),
                SegmentedButton<String>(
                  key: ValueKey('scope-${resource.resource}-${action.action}'),
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  segments: [
                    for (final scope in action.scopes) ButtonSegment(value: scope, label: Text(_scopeLabel(l10n, scope))),
                  ],
                  selected: {role.scope(resource.resource, action.action)},
                  onSelectionChanged: onChanged == null ? null : (picked) => onChanged!(action.action, picked.first),
                ),
              ]),
            ),
            if (errors['scopes.${resource.resource}.${action.action}'] case final error?) _FieldError(error, inset: 0),
          ],
          if (errors['scopes.${resource.resource}'] case final error?) _FieldError(error, inset: 0),
        ]),
      ),
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.message, {this.inset = Insets.lg});
  final String message;
  final double inset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, Insets.xs, inset, 0),
      child: Text(message, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
    );
  }
}
