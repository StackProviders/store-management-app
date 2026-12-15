// Roles & permissions (server API_CONTRACT 3.1): an owner decides what each
// role may do in the store, feature by feature and action by action, each
// reaching every record or only the member's own. The server decides and
// enforces; the editor only keeps a change from being one the server refuses.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/store/role_permissions.dart';
import 'package:store_management_app/features/store/roles_screen.dart';
import 'package:store_management_app/features/store/store_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Map<String, String> _crud(String read, String create, String update, String delete) =>
    {'read': read, 'create': create, 'update': update, 'delete': delete};

Map<String, Object?> _role(
  String role, {
  required Map<String, Map<String, String>> scopes,
  bool locked = false,
  bool customized = false,
  int members = 1,
  bool cost = false,
}) =>
    {
      'role': role,
      'locked': locked,
      'customized': customized,
      'memberCount': members,
      'updatedAt': customized ? '2026-12-01T10:00:00.000Z' : null,
      'scopes': scopes,
      'viewPurchasePrice': cost,
      'manageAllSales': scopes['sales']?['update'] == 'all' && scopes['sales']?['delete'] == 'all',
    };

/// Four features: two that remember who made a record, two that don't.
Map<String, Object?> _matrix({bool canEdit = true, bool sellerCustomized = false}) {
  const own = ['none', 'own', 'all'];
  const allOrNothing = ['none', 'all'];
  Map<String, Object?> feature(String resource, {required bool ownScope, List<String> actions = const ['read', 'create', 'update', 'delete']}) => {
        'resource': resource,
        'ownScope': ownScope,
        'actions': [
          for (final action in actions) {'action': action, 'scopes': ownScope && action != 'create' ? own : allOrNothing},
        ],
      };
  final everything = {
    'sales': _crud('all', 'all', 'all', 'all'),
    'purchase': _crud('all', 'all', 'all', 'all'),
    'items': _crud('all', 'all', 'all', 'all'),
    'report': {'read': 'all'},
  };
  return {
    'canEdit': canEdit,
    'resources': [
      feature('sales', ownScope: true),
      feature('purchase', ownScope: true),
      feature('items', ownScope: false),
      feature('report', ownScope: false, actions: const ['read']),
    ],
    'roles': [
      _role('owner', scopes: everything, locked: true, cost: true),
      _role('manager', scopes: everything, cost: true, members: 0),
      _role('seller', members: 3, customized: sellerCustomized, scopes: {
        'sales': _crud('own', 'all', 'own', 'own'),
        'purchase': _crud('none', 'none', 'none', 'none'),
        'items': _crud('all', 'all', 'all', 'none'),
        'report': {'read': 'none'},
      }),
      _role('viewer', scopes: {
        'sales': _crud('own', 'none', 'none', 'none'),
        'purchase': _crud('own', 'none', 'none', 'none'),
        'items': _crud('all', 'none', 'none', 'none'),
        'report': {'read': 'all'},
      }),
    ],
  };
}

RolesMatrix get _parsed => RolesMatrix.fromJson(_matrix());
RoleResource _resource(String name) => _parsed.resources.firstWhere((r) => r.resource == name);
RolePermissions _of(String role) => _parsed.role(role)!;

Future<void> _pump(WidgetTester tester, Widget screen, {Map<String, Object Function(RequestOptions)> routes = const {}, StoreContext? store}) async {
  tester.view.physicalSize = const Size(412, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides(routes, store: store);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _scope(String resource, String action) => find.byKey(ValueKey('scope-$resource-$action'));

Set<String> _selected(WidgetTester tester, String resource, String action) =>
    tester.widget<SegmentedButton<String>>(_scope(resource, action)).selected;

Future<void> _pick(WidgetTester tester, String resource, String action, String label) async {
  final segment = find.descendant(of: _scope(resource, action), matching: find.text(label));
  await tester.ensureVisible(segment);
  await tester.tap(segment);
  await tester.pumpAndSettle();
}

/// The "see cost prices" switch: the first of the editor's switches.
Switch _costSwitch(WidgetTester tester) => tester.widget<Switch>(find.byType(Switch).first);

void main() {
  group('the matrix', () {
    test('reads what the server sends', () {
      final matrix = _parsed;
      expect(matrix.canEdit, isTrue);
      expect(matrix.roles.map((r) => r.role), ['owner', 'manager', 'seller', 'viewer']);
      expect(_resource('sales').ownScope, isTrue);
      expect(_resource('sales').action('create')!.scopes, ['none', 'all']);
      expect(_resource('items').action('read')!.scopes, ['none', 'all']);
      final seller = _of('seller');
      expect(seller.scope('sales', 'read'), 'own');
      expect(seller.scope('report', 'create'), 'none');
      expect(seller.memberCount, 3);
      expect(_of('owner').locked, isTrue);
      expect(RolesMatrix.fromJson(_matrix(sellerCustomized: true)).role('seller')!.updatedAt, isNotNull);
    });

    test('lowering view lowers edit and delete; turning it off turns adding off', () {
      final manager = _of('manager');
      final own = applyScope(manager, _resource('sales'), 'read', 'own');
      expect(own.scopes['sales'], _crud('own', 'all', 'own', 'own'));

      final none = applyScope(manager, _resource('sales'), 'read', 'none');
      expect(none.scopes['sales'], _crud('none', 'none', 'none', 'none'));
    });

    test('editing what you cannot see raises view to match', () {
      final viewer = applyScope(_of('viewer'), _resource('sales'), 'update', 'all');
      expect(viewer.scopes['sales'], _crud('all', 'none', 'all', 'none'));
    });

    test('adding needs view: the member\'s own where offered, else everything', () {
      final seller = applyScope(_of('seller'), _resource('purchase'), 'create', 'all');
      expect(seller.scope('purchase', 'read'), 'own');

      final noItems = _of('viewer').copyWith(scopes: {..._of('viewer').scopes, 'items': _crud('none', 'none', 'none', 'none')});
      expect(applyScope(noItems, _resource('items'), 'create', 'all').scope('items', 'read'), 'all');
    });

    test('a role that adds or edits purchases sees cost prices', () {
      final seller = _of('seller');
      expect(costPricesRequired(seller), isFalse);
      final buys = applyScope(seller, _resource('purchase'), 'create', 'all');
      expect(buys.viewPurchasePrice, isTrue);
      expect(costPricesRequired(buys), isTrue);
    });

    test('ignores a scope the action does not offer', () {
      final seller = _of('seller');
      expect(applyScope(seller, _resource('purchase'), 'create', 'own').scopes, seller.scopes);
      expect(applyScope(seller, _resource('items'), 'read', 'own').scopes, seller.scopes);
    });

    test('previews "manages every invoice" from sales edit and delete', () {
      var seller = applyScope(_of('seller'), _resource('sales'), 'update', 'all');
      expect(seller.manageAllSales, isFalse);
      seller = applyScope(seller, _resource('sales'), 'delete', 'all');
      expect(seller.manageAllSales, isTrue);
      expect(seller.scope('sales', 'read'), 'all');
    });

    test('saves the whole matrix', () {
      final body = applyScope(_of('seller'), _resource('purchase'), 'create', 'all').toBody();
      expect((body['scopes'] as Map)['purchase'], _crud('own', 'all', 'none', 'none'));
      expect((body['scopes'] as Map)['sales'], _crud('own', 'all', 'own', 'own'));
      expect(body['viewPurchasePrice'], isTrue);
    });

    test('carries who hears low stock (NEXT_TASKS ৯)', () {
      final seller = RolePermissions.fromJson({..._role('seller', scopes: const {}), 'lowStockAlerts': false});
      expect(seller.lowStockAlerts, isFalse);
      expect(seller.copyWith(lowStockAlerts: true).toBody()['lowStockAlerts'], isTrue);
    });
  });

  group('the store context', () {
    StoreContext parse(Map<String, Object?> extra) => StoreContext.fromJson({
          'store': {'id': 's1', 'name': 'Shop'},
          'role': 'seller',
          'permissions': {
            'sales': ['read', 'create', 'update', 'delete'],
            'purchase': ['read', 'create'],
            'member': <String>[],
          },
          'criteria': {'viewPurchasePrice': true, 'manageAllSales': false},
          ...extra,
        });

    test('says how far each action reaches', () {
      final store = parse({
        'scopes': {
          'sales': _crud('own', 'all', 'own', 'own'),
          'purchase': _crud('own', 'all', 'none', 'none'),
        },
      });
      expect(store.scope('sales', 'read'), 'own');
      expect(store.ownOnly('sales'), isTrue);
      expect(store.ownOnly('purchase', 'create'), isFalse);
      expect(store.scope('purchase', 'update'), 'none');
    });

    test('answers from the permissions where there are no scopes', () {
      final store = parse({});
      expect(store.scopes, isEmpty);
      expect(store.scope('sales', 'delete'), 'all');
      expect(store.scope('member', 'update'), 'none');
      expect(store.ownOnly('sales'), isFalse);
    });
  });

  group('Store settings', () {
    testWidgets('an owner finds Roles & permissions next to the members', (tester) async {
      await _pump(tester, const StoreSettingsScreen(), routes: routes());
      expect(find.text('Members & invitations'), findsOneWidget);
      expect(find.text('Roles & permissions'), findsOneWidget);
    });

    testWidgets('a seller is not offered it', (tester) async {
      await _pump(tester, const StoreSettingsScreen(), routes: routes(), store: demoStore(owner: false));
      expect(find.text('Roles & permissions'), findsNothing);
    });

    testWidgets('it opens the roles, and a role opens its editor', (tester) async {
      final router = await pumpRoutedApp(tester, routes: {...routes(), '/stores/current/roles': (_) => {'data': _matrix()}});
      router.go('/store-settings');
      await settleApp(tester);
      await tester.tap(find.text('Roles & permissions'));
      await settleApp(tester);

      expect(find.text('Staff'), findsOneWidget);
      expect(find.textContaining('3 members'), findsOneWidget);
      expect(find.textContaining('No members'), findsOneWidget);

      await tester.tap(find.text('Staff'));
      await settleApp(tester);
      expect(find.text('Staff permissions'), findsOneWidget);
    });
  });

  group('the role list', () {
    testWidgets('marks a role the owner changed', (tester) async {
      await _pump(tester, const RolesScreen(), routes: {'/stores/current/roles': (_) => {'data': _matrix(sellerCustomized: true)}});
      expect(find.text('Customized'), findsOneWidget);
      expect(find.text("Only the store's owner can change roles."), findsNothing);
    });

    testWidgets('tells a manager only the owner changes them', (tester) async {
      await _pump(tester, const RolesScreen(), routes: {'/stores/current/roles': (_) => {'data': _matrix(canEdit: false)}});
      expect(find.text("Only the store's owner can change roles."), findsOneWidget);
    });
  });

  group('the editor', () {
    testWidgets("saves the owner's example: a seller buys stock, and sees only their own purchases", (tester) async {
      Object? sent;
      String? method;
      await _pump(tester, const RoleEditorScreen(role: 'seller'), routes: {
        '/stores/current/roles': (_) => {'data': _matrix()},
        '/stores/current/roles/seller': (options) {
          method = options.method;
          sent = options.data;
          return {'data': _matrix(sellerCustomized: true)};
        },
        '/stores/current': (_) => {'data': <String, Object?>{}},
      });

      expect(_costSwitch(tester).value, isFalse);
      expect(find.text('Save'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNull);

      await _pick(tester, 'purchase', 'create', 'All');
      // Adding needs view: the member's own, the least that works.
      expect(_selected(tester, 'purchase', 'read'), {'own'});
      // A role that buys stock sees what it cost, and can't turn that off.
      expect(_costSwitch(tester).value, isTrue);
      expect(_costSwitch(tester).onChanged, isNull);
      expect(find.text('Needed to add or edit purchases'), findsOneWidget);

      await _pick(tester, 'purchase', 'update', 'Own');
      await _pick(tester, 'purchase', 'delete', 'Own');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(method, 'PUT');
      final body = sent! as Map;
      expect((body['scopes'] as Map)['purchase'], _crud('own', 'all', 'own', 'own'));
      expect((body['scopes'] as Map)['sales'], _crud('own', 'all', 'own', 'own'));
      expect(body['viewPurchasePrice'], isTrue);
      expect(find.text('Permissions saved'), findsOneWidget);
    });

    testWidgets('lowering view takes edit and delete down with it', (tester) async {
      await _pump(tester, const RoleEditorScreen(role: 'manager'), routes: {'/stores/current/roles': (_) => {'data': _matrix()}});

      await _pick(tester, 'sales', 'read', 'Own');
      expect(_selected(tester, 'sales', 'update'), {'own'});
      expect(_selected(tester, 'sales', 'delete'), {'own'});
      expect(_selected(tester, 'sales', 'create'), {'all'});

      await _pick(tester, 'sales', 'read', 'None');
      expect(_selected(tester, 'sales', 'create'), {'none'});
    });

    testWidgets("shows the server's reason beside the action it refused", (tester) async {
      await _pump(tester, const RoleEditorScreen(role: 'seller'), routes: {
        '/stores/current/roles': (_) => {'data': _matrix()},
        '/stores/current/roles/seller': (_) => (
              422,
              {
                'error': {
                  'code': 'VALIDATION_FAILED',
                  'message': 'Check the highlighted permissions',
                  'details': {
                    'fieldErrors': {
                      'scopes.items.delete': ["Can't reach further than read (all)"],
                    },
                  },
                },
              },
            ),
      });

      await _pick(tester, 'items', 'delete', 'All');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(find.text("Can't reach further than read (all)"), findsOneWidget);
    });

    testWidgets('a manager sees the matrix and cannot change it', (tester) async {
      await _pump(tester, const RoleEditorScreen(role: 'seller'), routes: {'/stores/current/roles': (_) => {'data': _matrix(canEdit: false)}});

      expect(find.text("Only the store's owner can change roles."), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      expect(tester.widget<SegmentedButton<String>>(_scope('sales', 'read')).onSelectionChanged, isNull);
      expect(_costSwitch(tester).onChanged, isNull);
    });

    testWidgets('the owner role is shown, locked', (tester) async {
      await _pump(tester, const RoleEditorScreen(role: 'owner'), routes: {'/stores/current/roles': (_) => {'data': _matrix()}});

      expect(find.textContaining('The owner always has every permission'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      expect(_selected(tester, 'purchase', 'delete'), {'all'});
      expect(tester.widget<SegmentedButton<String>>(_scope('purchase', 'delete')).onSelectionChanged, isNull);
    });

    testWidgets('a changed role can go back to its default', (tester) async {
      String? method;
      await _pump(tester, const RoleEditorScreen(role: 'seller'), routes: {
        '/stores/current/roles': (_) => {'data': _matrix(sellerCustomized: true)},
        '/stores/current/roles/seller': (options) {
          method = options.method;
          return {'data': _matrix()};
        },
        '/stores/current': (_) => {'data': <String, Object?>{}},
      });

      await tester.tap(find.byIcon(AppIcons.dotsVertical));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset to default'));
      await tester.pumpAndSettle();
      expect(find.text('Reset Staff to default?'), findsOneWidget);
      await tester.tap(find.text('Reset to default').last);
      await tester.pumpAndSettle();

      expect(method, 'DELETE');
      // Back to the preset: nothing left to reset.
      expect(find.byIcon(AppIcons.dotsVertical), findsNothing);
    });
  });
}
