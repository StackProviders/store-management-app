// The platform console and the store access it grants
// (../store-management/docs/mobile-api/API_CONTRACT.md section 16).
//
// What matters here is the mode: an admin working inside somebody else's shop
// must be told so, must be able to leave, and must not leave that store behind
// in the session afterwards.
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/network/http_cache.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/admin/admin_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _ownStore = StoreSummary(id: 's1', name: 'Shakib Electronics', role: 'owner');
const _otherStore = StoreSummary(id: 's9', name: 'Dhaka Mobile Zone', role: 'owner', viaAdmin: true);

final _adminUser = const AppUser(id: 'u1', name: 'Ops', email: 'ops@example.com', platformAdmin: true);

/// A signed-in platform admin, optionally already inside a store they opened
/// from the console.
class _AdminSession extends SessionController {
  _AdminSession({this.inOtherStore = false, this.platformAdmin = true});
  final bool inOtherStore;
  final bool platformAdmin;

  @override
  SessionState build() => SessionState(
        status: SessionStatus.ready,
        user: platformAdmin ? _adminUser : demoUser,
        stores: [_ownStore, if (inOtherStore) _otherStore],
        activeStoreId: inOtherStore ? _otherStore.id : _ownStore.id,
      );
}

Future<void> _pump(WidgetTester tester, Widget screen, List<Object> overrides) async {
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
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// A session controller over a real [TokenStore] (mocked keystore), so the
/// enter/leave bookkeeping is exercised the way the app does it.
Future<(ProviderContainer, TokenStore)> _liveSession(Map<String, Object Function(RequestOptions)> routes) async {
  FlutterSecureStorage.setMockInitialValues({});
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final tokens = TokenStore();
  await tokens.load();
  await tokens.saveAuthResult({
    'accessToken': 'a' * 24,
    'accessTokenExpiresAt': DateTime.now().add(const Duration(hours: 20)).toIso8601String(),
    'refreshToken': 'smr_${'b' * 24}',
    'deviceId': 'd1',
    'user': _adminUser.toJson(),
    'stores': [_ownStore.toJson()],
    'activeStoreId': _ownStore.id,
  });
  final api = ApiClient(
    tokens: tokens,
    device: device,
    cache: HttpCache(directory: () async => throw const FileSystemException('memory only')),
    adapter: FakeServer(routes),
  );
  final container = ProviderContainer(
    overrides: [
      preferencesProvider.overrideWithValue(preferences),
      tokenStoreProvider.overrideWithValue(tokens),
      deviceProfileProvider.overrideWithValue(device),
      apiClientProvider.overrideWithValue(api),
    ],
  );
  addTearDown(container.dispose);
  return (container, tokens);
}

void main() {
  group('reaching the console', () {
    test('it stays reachable with no store selected: an admin may own no shop', () {
      const needsStore = SessionStatus.needsStore;
      expect(appRedirect(location: '/admin', session: needsStore, locked: false, blocked: false), isNull);
      expect(appRedirect(location: '/admin/users', session: needsStore, locked: false, blocked: false), isNull);
      // Everything else still goes to the store picker.
      expect(appRedirect(location: '/settings', session: needsStore, locked: false, blocked: false), '/stores');
      // A locked app, or one that must be updated, comes first.
      expect(appRedirect(location: '/admin', session: needsStore, locked: true, blocked: false), '/lock');
      expect(appRedirect(location: '/admin', session: needsStore, locked: false, blocked: true), '/blocked');
    });

    testWidgets('App settings offers it to an administrator', (tester) async {
      await _pump(
        tester,
        const AppSettingsScreen(),
        await baseOverrides(adminRoutes(), session: _AdminSession.new),
      );
      expect(find.text('Admin console'), findsOneWidget);
    });

    testWidgets('App settings keeps it from a shop user', (tester) async {
      await _pump(
        tester,
        const AppSettingsScreen(),
        await baseOverrides(adminRoutes(), session: () => _AdminSession(platformAdmin: false)),
      );
      expect(find.text('Admin console'), findsNothing);
    });

    testWidgets('the overview reports what the platform holds', (tester) async {
      await _pump(
        tester,
        const AdminHomeScreen(),
        await baseOverrides(adminRoutes(), session: _AdminSession.new),
      );
      expect(find.text('12'), findsOneWidget);
      expect(find.text('2 new this week'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      // One row per section, with the store count repeated as its subtitle.
      expect(find.text('12 stores'), findsOneWidget);
      expect(find.text('Audit log'), findsOneWidget);
    });
  });

  group('working inside another shop', () {
    testWidgets('the shell keeps a banner up, naming the store', (tester) async {
      await _pump(
        tester,
        const Scaffold(body: AdminAccessBar()),
        await baseOverrides(adminRoutes(), session: () => _AdminSession(inOtherStore: true)),
      );
      expect(find.text('Admin access: Dhaka Mobile Zone'), findsOneWidget);
      expect(find.text('You are not a member of this store'), findsOneWidget);
      expect(find.text('Leave'), findsOneWidget);
    });

    testWidgets('and nothing shows in the user\'s own store', (tester) async {
      await _pump(
        tester,
        const Scaffold(body: AdminAccessBar()),
        await baseOverrides(adminRoutes(), session: _AdminSession.new),
      );
      expect(find.text('Leave'), findsNothing);
    });

    test('entering adds the store, leaving takes it away again', () async {
      final (container, tokens) = await _liveSession(adminRoutes());
      final session = container.read(sessionProvider.notifier);

      expect(container.read(adminStoreProvider), isNull);
      expect(container.read(platformAdminProvider), isTrue);

      await session.enterStoreAsAdmin(_otherStore);
      expect(container.read(sessionProvider).activeStoreId, _otherStore.id);
      expect(container.read(adminStoreProvider)?.name, _otherStore.name);
      // Persisted, so a restart does not strand the app in a store it cannot
      // explain.
      expect(tokens.stores.where((store) => store.viaAdmin).map((store) => store.id), [_otherStore.id]);

      await session.exitAdminStores();
      expect(container.read(sessionProvider).activeStoreId, _ownStore.id);
      expect(container.read(adminStoreProvider), isNull);
      expect(tokens.stores.any((store) => store.viaAdmin), isFalse);
    });

    test('a store list refresh does not drop the admin out of the store', () async {
      final (container, _) = await _liveSession({
        ...adminRoutes(),
        '/me': (_) => {
              'data': {
                'user': _adminUser.toJson(),
                'stores': [_ownStore.toJson()],
                'activeStoreId': _ownStore.id,
              },
            },
      });
      final session = container.read(sessionProvider.notifier);
      await session.enterStoreAsAdmin(_otherStore);

      // `/me` only ever lists memberships, and admin access is not one.
      await session.reloadMe();
      expect(container.read(sessionProvider).activeStoreId, _otherStore.id);
      expect(container.read(adminStoreProvider)?.name, _otherStore.name);
    });

    test('a store opened by an admin is flagged by the server too', () {
      StoreContext context({bool adminAccess = false}) => StoreContext.fromJson({
            'store': {'id': 's9', 'name': 'Dhaka Mobile Zone'},
            'role': 'owner',
            if (adminAccess) 'adminAccess': true,
            'permissions': {
              'sales': ['read', 'create', 'update', 'delete'],
            },
            'criteria': {'viewPurchasePrice': true, 'manageAllSales': true},
            'itemSettings': <String, Object>{},
          });
      expect(context(adminAccess: true).adminAccess, isTrue);
      expect(context().adminAccess, isFalse);
      // Access is an owner's: the shop screens behave as they do for the owner.
      expect(context(adminAccess: true).can('sales', 'delete'), isTrue);
    });
  });

  group('what the server tells the app', () {
    test('the platform-admin flag survives being saved and read back', () {
      expect(AppUser.fromJson(_adminUser.toJson()).platformAdmin, isTrue);
      expect(AppUser.fromJson({'id': 'u2', 'name': 'Shop', 'email': 'shop@example.com'}).platformAdmin, isFalse);
      expect(StoreSummary.fromJson(_otherStore.toJson()).viaAdmin, isTrue);
      expect(StoreSummary.fromJson(_ownStore.toJson()).viaAdmin, isFalse);
    });

    test('console rows parse', () {
      final store = AdminStore.fromJson({
        'id': 's9',
        'name': 'Dhaka Mobile Zone',
        'slug': 'dhaka-mobile',
        'createdAt': '2026-01-05T10:00:00.000Z',
        'memberCount': 3,
        'itemCount': 120,
        'salesCount': 44,
        'owner': {'id': 'u7', 'name': 'Shakib', 'email': 'shakib@example.com'},
      });
      expect(store.owner?.email, 'shakib@example.com');
      expect(store.memberCount, 3);

      final user = AdminUser.fromJson({
        'id': 'u7',
        'name': 'Shakib',
        'email': 'shakib@example.com',
        'role': 'CLIENT',
        'banned': true,
        'banReason': 'Chargebacks',
        'storeCount': 2,
      });
      expect(user.platformAdmin, isFalse);
      expect(user.banned, isTrue);
      expect(user.storeCount, 2);

      final event = AdminAuditEvent.fromJson({
        'id': 'e1',
        'type': 'admin_action',
        'createdAt': DateTime.now().toIso8601String(),
        'metadata': {'action': 'store_update', 'storeId': 's9'},
        'actor': {'id': 'u1', 'name': 'Ops', 'email': 'ops@example.com'},
      });
      expect(event.action, 'store_update');
      expect(event.actor?.name, 'Ops');
      // An event with no metadata reads as its own type rather than blank.
      expect(AdminAuditEvent.fromJson({'id': 'e2', 'type': 'sign_in'}).action, 'sign_in');
    });
  });
}
