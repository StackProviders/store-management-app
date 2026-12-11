// Branches (server API_CONTRACT 3.2): a shop in another place is a full store
// linked to a main store. The owner sees every shop of the group, adds and
// links branches; the store switcher lists a main store with its branches
// under it. The server decides who may do what and what a branch starts with.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/branches/branches_screen.dart';
import 'package:store_management_app/features/store/store_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Map<String, Object?> _shop(String id, String name,
        {String? code, bool main = false, String? role = 'owner', String? phone, String? address, Map<String, String>? share}) =>
    {
      'id': id,
      'name': name,
      'slug': name.toLowerCase().replaceAll(' ', '-'),
      'logo': null,
      'code': code,
      'isMain': main,
      'phone': phone,
      'address': address,
      'role': role,
      'partyShare': ?share,
      'createdAt': '2026-12-01T10:00:00.000Z',
    };

/// What the screen reloads after a shop is added or changed.
final _reloads = <String, Object Function(RequestOptions)>{
  '/me': (_) => {
        'data': {'user': demoUser.toJson(), 'stores': demoStores.map((store) => store.toJson()).toList(), 'activeStoreId': 's1'},
      },
  '/stores/current': (_) => {
        'data': {
          'store': {'id': 's1', 'name': 'Shakib Electronics'},
          'role': 'owner',
          'permissions': {
            'branches': ['read', 'create', 'update', 'delete'],
          },
          'itemSettings': <String, Object>{},
        },
      },
};

Map<String, Object?> _group({bool canManage = true, int? max = 3, List<Map<String, Object?>>? branches}) {
  final list = branches ?? [_shop('s2', 'Mirpur', code: 'MIR', phone: '01711000000', address: 'Mirpur 10, Dhaka')];
  return {
    'currentStoreId': 's1',
    'main': _shop('s1', 'Shakib Electronics', main: true, code: 'HQ'),
    'branches': list,
    'canManage': canManage,
    'limit': {'max': max, 'used': list.length},
  };
}

Map<String, Object?> _bodyOf(RequestOptions options) {
  final data = options.data;
  return Map<String, Object?>.from(data is String ? jsonDecode(data) as Map : data as Map);
}

Future<void> _pump(WidgetTester tester, Widget screen, {Map<String, Object Function(RequestOptions)> routes = const {}, StoreContext? store}) async {
  tester.view.physicalSize = const Size(412, 2000);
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

StoreSummary _summary(String id, {String? mainId, String? code, String role = 'owner'}) =>
    StoreSummary(id: id, name: 'Store $id', role: role, headOfficeId: mainId, code: code);

void main() {
  group('what the server tells the app', () {
    test('a store in /me knows its main store and code', () {
      final branch = StoreSummary.fromJson({'id': 's2', 'name': 'Mirpur', 'role': 'owner', 'headOfficeId': 's1', 'code': 'MIR'});
      expect(branch.isBranch, isTrue);
      expect(branch.code, 'MIR');
      // Kept across a restart: the switcher groups the saved list too.
      final saved = StoreSummary.fromJson(branch.toJson());
      expect(saved.headOfficeId, 's1');
      expect(saved.code, 'MIR');

      final standalone = StoreSummary.fromJson({'id': 's1', 'name': 'Shakib Electronics', 'role': 'owner'});
      expect(standalone.isBranch, isFalse);
      expect(standalone.code, isNull);
    });

    test("the current store's place in its group", () {
      StoreContext context(Map<String, Object?>? branch) => StoreContext.fromJson({
            'store': {'id': 's2', 'name': 'Mirpur'},
            'role': 'owner',
            'permissions': {
              'branches': ['read', 'create', 'update', 'delete'],
            },
            'criteria': {'viewPurchasePrice': true, 'manageAllSales': true},
            'itemSettings': <String, Object>{},
            'branch': branch,
          });
      final branch = context({'mainStoreId': 's1', 'mainStoreName': 'Shakib Electronics', 'code': 'MIR', 'isMain': false, 'isBranch': true, 'branchCount': 2});
      expect(branch.isBranch, isTrue);
      expect(branch.branch?.mainStoreName, 'Shakib Electronics');
      expect(branch.branch?.branchCount, 2);

      // A store with no branches, as every store was before: no group.
      final alone = context(null);
      expect(alone.isBranch, isFalse);
      expect(alone.branch, isNull);
    });

    test('the group: plan limit and who may manage it', () {
      final group = BranchGroup.fromJson(_group(max: 1));
      expect(group.main.isMain, isTrue);
      expect(group.main.code, 'HQ');
      expect(group.branches.single.phone, '01711000000');
      expect(group.canManage, isTrue);
      expect(group.atLimit, isTrue);
      expect(group.stores.map((store) => store.id), ['s1', 's2']);

      final unlimited = BranchGroup.fromJson(_group(max: null));
      expect(unlimited.maxBranches, isNull);
      expect(unlimited.atLimit, isFalse);

      // A main store the user is not a member of.
      final member = BranchStore.fromJson(_shop('s1', 'Shakib Electronics', role: null));
      expect(member.isMember, isFalse);
    });
  });

  group('the store switcher groups shops', () {
    test('a branch goes under its main store, wherever each is listed', () {
      final groups = groupStores([
        _summary('b1', mainId: 'm1', code: 'MIR'),
        _summary('solo'),
        _summary('m1'),
        _summary('b2', mainId: 'm1', code: 'UTT'),
      ]);
      expect(groups.map((group) => group.mainStoreId), ['solo', 'm1']);
      final group = groups.last;
      expect(group.main?.id, 'm1');
      expect(group.branches.map((branch) => branch.id), ['b1', 'b2']);
      expect(group.hasBranches, isTrue);
      expect(groups.first.hasBranches, isFalse);
    });

    test("branches of a main store the user can't open stay together", () {
      final groups = groupStores([
        _summary('own'),
        _summary('b1', mainId: 'hidden', role: 'seller'),
        _summary('b2', mainId: 'hidden', role: 'manager'),
      ]);
      expect(groups, hasLength(2));
      expect(groups.last.main, isNull);
      expect(groups.last.mainStoreId, 'hidden');
      expect(groups.last.branches.map((branch) => branch.id), ['b1', 'b2']);
    });

    test('every store appears exactly once', () {
      final stores = [_summary('m1'), _summary('b1', mainId: 'm1'), _summary('m2'), _summary('b2', mainId: 'm2'), _summary('b3', mainId: 'gone')];
      final listed = [
        for (final group in groupStores(stores)) ...[?group.main?.id, ...group.branches.map((branch) => branch.id)],
      ];
      expect(listed..sort(), stores.map((store) => store.id).toList()..sort());
    });
  });

  group('Store settings', () {
    testWidgets('an owner finds Branches with the team', (tester) async {
      await _pump(tester, const StoreSettingsScreen(), routes: routes());
      expect(find.text('Branches'), findsOneWidget);
      expect(find.text('Your shops in other places'), findsOneWidget);
    });

    testWidgets('a seller is not offered it', (tester) async {
      await _pump(tester, const StoreSettingsScreen(), routes: routes(), store: demoStore(owner: false));
      expect(find.text('Branches'), findsNothing);
    });
  });

  group('the Branches screen', () {
    testWidgets('lists the main store and its branches', (tester) async {
      await _pump(tester, const BranchesScreen(), routes: {'/branches': (_) => {'data': _group()}});

      expect(find.text('Shakib Electronics'), findsOneWidget);
      expect(find.text('Mirpur'), findsOneWidget);
      expect(find.text('MIR'), findsOneWidget);
      expect(find.text('Mirpur 10, Dhaka'), findsOneWidget);
      expect(find.text('1 of 3 branches on your plan'), findsOneWidget);
      // The shop in use is marked; another one opens.
      expect(find.text('Open now'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Add branch'), findsOneWidget);
      expect(find.text('Link a store'), findsOneWidget);
    });

    testWidgets('without branches, says what one is for', (tester) async {
      await _pump(tester, const BranchesScreen(), routes: {'/branches': (_) => {'data': _group(branches: [])}});
      expect(find.text('No branches yet'), findsOneWidget);
      expect(find.text('Add branch'), findsOneWidget);
    });

    testWidgets("a plan without branches doesn't offer one", (tester) async {
      await _pump(tester, const BranchesScreen(), routes: {'/branches': (_) => {'data': _group(branches: [], max: 0)}});
      expect(find.text("Your plan doesn't include branches. Upgrade to add one."), findsOneWidget);
      expect(find.text('Add branch'), findsNothing);
    });

    testWidgets('a manager sees the shops and is told who changes them', (tester) async {
      await _pump(
        tester,
        const BranchesScreen(),
        routes: {'/branches': (_) => {'data': _group(canManage: false)}},
        store: demoStore(role: 'manager'),
      );
      expect(find.text('Mirpur'), findsOneWidget);
      expect(find.text('Add branch'), findsNothing);
      expect(find.text('Link a store'), findsNothing);
      expect(find.text("Only the main store's owner can add or change branches."), findsOneWidget);
      expect(find.text('1 of 3 branches on your plan'), findsNothing);
    });

    testWidgets('adds a branch with the main store\'s items, and offers to open it', (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      Map<String, Object?>? sent;
      String? idempotencyKey;
      Object? withoutStore;
      await _pump(tester, const BranchesScreen(), routes: {
        '/branches': (options) {
          if (options.method == 'POST') {
            sent = _bodyOf(options);
            idempotencyKey = options.headers['Idempotency-Key'] as String?;
            withoutStore = options.extra['noStore'];
            return (
              201,
              {
                'data': {
                  'branch': _shop('s3', 'Uttara', code: 'UTT'),
                  'copied': {'items': 12, 'categories': 3, 'units': 2, 'variants': 0, 'roles': 1, 'customers': 0, 'suppliers': 0},
                },
              },
            );
          }
          return {'data': _group()};
        },
        '/me': (_) => {
              'data': {'user': demoUser.toJson(), 'stores': demoStores.map((store) => store.toJson()).toList(), 'activeStoreId': 's1'},
            },
        '/stores/current': (_) => {
              'data': {
                'store': {'id': 's1', 'name': 'Shakib Electronics'},
                'role': 'owner',
                'permissions': {
                  'branches': ['read', 'create', 'update', 'delete'],
                },
                'itemSettings': <String, Object>{},
              },
            },
      });

      await tester.tap(find.text('Add branch'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Uttara');
      await tester.enterText(find.byType(TextField).at(1), 'utt');
      await tester.ensureVisible(find.text('Create branch'));
      await tester.tap(find.text('Create branch'));
      await tester.pumpAndSettle();

      expect(sent?['name'], 'Uttara');
      expect(sent?['code'], 'UTT');
      expect(idempotencyKey, isNotEmpty);
      // The branch is added to the store in use: the server finds the main
      // store from it, so the request carries the store (X-Store-Id).
      expect(withoutStore, isNot(true));
      // Items, categories, units, settings and roles start in the branch;
      // customers and suppliers are shared, not copied (round ত২).
      expect(sent?['copy'], {
        'items': true,
        'categories': true,
        'units': true,
        'settings': true,
        'roles': true,
      });
      expect(sent?['share'], {'customer': 'all', 'supplier': 'all'});
      expect(find.text('Uttara is ready'), findsOneWidget);
      expect(find.textContaining('12 items copied'), findsOneWidget);
    });

    testWidgets("a branch's customers and suppliers can be shared with the main store only, or not at all", (tester) async {
      Map<String, dynamic>? sent;
      await _pump(tester, const BranchesScreen(), routes: {
        '/branches': (options) {
          if (options.method == 'POST') {
            sent = _bodyOf(options);
            return (201, {'data': {'branch': _shop('s3', 'Uttara'), 'copied': {'items': 0}}});
          }
          return {'data': _group()};
        },
        ..._reloads,
      });
      await tester.tap(find.text('Add branch'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Uttara');
      await tester.ensureVisible(find.byKey(const Key('share-suppliers')));
      await tester.tap(find.descendant(of: find.byKey(const Key('share-customers')), matching: find.text('Main store only')));
      await tester.tap(find.descendant(of: find.byKey(const Key('share-suppliers')), matching: find.text('Off')));
      await tester.pump();
      await tester.ensureVisible(find.text('Create branch'));
      await tester.tap(find.text('Create branch'));
      await tester.pumpAndSettle();

      expect(sent?['share'], {'customer': 'main', 'supplier': 'off'});
    });

    testWidgets('editing a branch changes who it shares with, and sends it only when changed', (tester) async {
      final patches = <Map<String, dynamic>>[];
      await _pump(tester, const BranchesScreen(), routes: {
        '/branches': (_) => {
              'data': _group(branches: [
                _shop('s2', 'Mirpur', code: 'MIR', share: {'customer': 'all', 'supplier': 'all'}),
              ]),
            },
        '/branches/s2': (options) {
          patches.add(_bodyOf(options));
          return {'data': _shop('s2', 'Mirpur', code: 'MIR', share: {'customer': 'all', 'supplier': 'off'})};
        },
        ..._reloads,
      });
      await tester.tap(find.byTooltip('Edit').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit branch'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('share-suppliers')));
      await tester.tap(find.descendant(of: find.byKey(const Key('share-suppliers')), matching: find.text('Off')));
      await tester.pump();
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(patches.single['partyShare'], {'customer': 'all', 'supplier': 'off'});
    });

    testWidgets('a code that is not 2 to 6 letters or digits is caught before sending', (tester) async {
      var posted = false;
      await _pump(tester, const BranchesScreen(), routes: {
        '/branches': (options) {
          if (options.method == 'POST') posted = true;
          return {'data': _group()};
        },
      });
      await tester.tap(find.text('Add branch'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Uttara');
      await tester.enterText(find.byType(TextField).at(1), 'U');
      await tester.ensureVisible(find.text('Create branch'));
      await tester.tap(find.text('Create branch'));
      await tester.pumpAndSettle();
      expect(find.text('Use 2 to 6 letters or digits'), findsOneWidget);
      expect(posted, isFalse);
    });
  });
}
