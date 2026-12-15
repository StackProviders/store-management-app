import '../../core/utils/json.dart';

/// Roles & permissions (server API_CONTRACT 3.1): what manager, seller and
/// viewer may do in one store, feature by feature and action by action, each
/// reaching every record (`all`), only the member's own (`own`), or nothing.
///
/// The server decides and enforces all of it. The rules here only keep the
/// editor from offering a combination the server would refuse with a 422, so
/// the owner sees the consequence of a change before saving it.

const scopeNone = 'none';
const scopeOwn = 'own';
const scopeAll = 'all';

const _rank = {scopeNone: 0, scopeOwn: 1, scopeAll: 2};

int _rankOf(String scope) => _rank[scope] ?? 0;

/// One action of a feature, and the scopes it may be given.
class RoleAction {
  const RoleAction({required this.action, required this.scopes});

  final String action;

  /// `none`/`all`, plus `own` where the feature's records remember who made them.
  final List<String> scopes;

  factory RoleAction.fromJson(Json json) => RoleAction(
        action: json.str('action'),
        scopes: json.strList('scopes'),
      );
}

/// A feature the editor offers, in the server's display order.
class RoleResource {
  const RoleResource({required this.resource, required this.ownScope, required this.actions});

  final String resource;

  /// Whether "only my own" is offered for it.
  final bool ownScope;
  final List<RoleAction> actions;

  RoleAction? action(String action) => actions.where((a) => a.action == action).firstOrNull;

  factory RoleResource.fromJson(Json json) => RoleResource(
        resource: json.str('resource'),
        ownScope: json.boolean('ownScope'),
        actions: json.objList('actions').map(RoleAction.fromJson).toList(),
      );
}

/// What one role may do in this store.
class RolePermissions {
  const RolePermissions({
    required this.role,
    required this.locked,
    required this.customized,
    required this.memberCount,
    required this.scopes,
    required this.viewPurchasePrice,
    required this.manageAllSales,
    this.lowStockAlerts = false,
    this.updatedAt,
  });

  final String role;

  /// The owner: always everything, never editable.
  final bool locked;

  /// False when the role is exactly its preset (nothing stored on the server).
  final bool customized;
  final int memberCount;
  final DateTime? updatedAt;

  /// resource → action → scope.
  final Map<String, Map<String, String>> scopes;
  final bool viewPurchasePrice;
  final bool manageAllSales;

  /// Hears when an item runs low (NEXT_TASKS ৯); the owner always does.
  final bool lowStockAlerts;

  String scope(String resource, String action) => scopes[resource]?[action] ?? scopeNone;

  /// What `PUT /stores/current/roles/:role` takes. The whole matrix goes, so
  /// what is saved is exactly what the owner sees.
  Json toBody() => {
        'scopes': {for (final entry in scopes.entries) entry.key: Map<String, String>.from(entry.value)},
        'viewPurchasePrice': viewPurchasePrice,
        'lowStockAlerts': lowStockAlerts,
      };

  RolePermissions copyWith({Map<String, Map<String, String>>? scopes, bool? viewPurchasePrice, bool? lowStockAlerts}) {
    final next = scopes ?? this.scopes;
    return RolePermissions(
      role: role,
      locked: locked,
      customized: customized,
      memberCount: memberCount,
      updatedAt: updatedAt,
      scopes: next,
      viewPurchasePrice: viewPurchasePrice ?? this.viewPurchasePrice,
      lowStockAlerts: lowStockAlerts ?? this.lowStockAlerts,
      // The server's rule: sales update and delete both reach every invoice.
      manageAllSales: next['sales']?['update'] == scopeAll && next['sales']?['delete'] == scopeAll,
    );
  }

  factory RolePermissions.fromJson(Json json) {
    final raw = json.obj('scopes');
    return RolePermissions(
      role: json.str('role'),
      locked: json.boolean('locked'),
      customized: json.boolean('customized'),
      memberCount: json.integer('memberCount'),
      updatedAt: json.date('updatedAt'),
      scopes: {
        for (final entry in raw.entries)
          if (entry.value is Map)
            entry.key: {
              for (final action in (entry.value as Map).entries) action.key.toString(): action.value.toString(),
            },
      },
      viewPurchasePrice: json.boolean('viewPurchasePrice'),
      manageAllSales: json.boolean('manageAllSales'),
      lowStockAlerts: json.boolean('lowStockAlerts'),
    );
  }
}

/// `GET /stores/current/roles`: every role, and what the editor may offer.
class RolesMatrix {
  const RolesMatrix({required this.canEdit, required this.resources, required this.roles});

  /// `roles:update`. A manager sees the matrix but cannot change it.
  final bool canEdit;
  final List<RoleResource> resources;
  final List<RolePermissions> roles;

  RolePermissions? role(String role) => roles.where((r) => r.role == role).firstOrNull;

  factory RolesMatrix.fromJson(Json json) => RolesMatrix(
        canEdit: json.boolean('canEdit'),
        resources: json.objList('resources').map(RoleResource.fromJson).toList(),
        roles: json.objList('roles').map(RolePermissions.fromJson).toList(),
      );
}

/// A role that may buy stock or change a purchase sees what it cost.
bool costPricesRequired(RolePermissions role) =>
    role.scope('purchase', 'create') != scopeNone || role.scope('purchase', 'update') != scopeNone;

/// [role] with [resource]'s [action] set to [scope], and whatever else that
/// change needs to stay valid (the same rules the server checks):
///
/// - edit and delete reach no further than view, so lowering view lowers
///   them, and raising them raises view;
/// - adding needs view (at least the member's own, where offered), so turning
///   view off turns adding off;
/// - adding or editing purchases turns on "See cost prices and profit".
RolePermissions applyScope(RolePermissions role, RoleResource resource, String action, String scope) {
  final offered = resource.action(action)?.scopes ?? const [];
  if (!offered.contains(scope)) return role;

  final current = Map<String, String>.from(role.scopes[resource.resource] ?? const {});
  current[action] = scope;

  String read() => current['read'] ?? scopeNone;
  void raiseRead(String to) {
    if (_rankOf(read()) < _rankOf(to)) current['read'] = to;
  }

  if (action == 'read') {
    for (final dependent in const ['update', 'delete']) {
      if (current.containsKey(dependent) && _rankOf(current[dependent]!) > _rankOf(scope)) current[dependent] = scope;
    }
    if (scope == scopeNone && current.containsKey('create')) current['create'] = scopeNone;
  } else if (action == 'create') {
    if (scope != scopeNone && read() == scopeNone) {
      final readScopes = resource.action('read')?.scopes ?? const [];
      raiseRead(readScopes.contains(scopeOwn) ? scopeOwn : scopeAll);
    }
  } else {
    raiseRead(scope);
  }

  final scopes = {...role.scopes, resource.resource: current};
  final next = role.copyWith(scopes: scopes);
  return costPricesRequired(next) ? next.copyWith(viewPurchasePrice: true) : next;
}
