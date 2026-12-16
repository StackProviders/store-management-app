// Screenshot harness: renders real screens against canned API responses, with
// the app's fonts and icons loaded, and writes PNGs for visual review.
//
//   flutter test --tags screenshots --run-skipped --update-goldens
//
// Output: test/screens/goldens/*.png (git-ignored; a design review tool, not a regression suite).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/app_frame.dart';
import 'package:store_management_app/app/keyboard_shortcuts.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/app/window_bar.dart';
import 'package:store_management_app/core/app_gate.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/network/http_cache.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/sync/live_sync.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/auth/app_lock.dart';
import 'package:store_management_app/l10n/l10n.dart';

const phoneSize = Size(412, 892);

/// A laptop window: what the Windows and browser builds are used at.
const desktopSize = Size(1280, 800);

Future<void> loadAppFonts() async {
  Future<ByteData> bytes(String path) async => ByteData.sublistView(Uint8List.fromList(await File(path).readAsBytes()));
  final families = <String, List<String>>{
    'PlusJakartaSans': ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'].map((w) => 'assets/fonts/PlusJakartaSans-$w.ttf').toList(),
    'NotoSansBengali': ['Regular', 'Medium', 'SemiBold', 'Bold'].map((w) => 'assets/fonts/NotoSansBengali-$w.ttf').toList(),
    'PhosphorRegular': ['assets/fonts/phosphor/Phosphor-Regular.ttf'],
    'PhosphorFill': ['assets/fonts/phosphor/Phosphor-Fill.ttf'],
    'PhosphorBold': ['assets/fonts/phosphor/Phosphor-Bold.ttf'],
    // Material's own glyphs (checkbox ticks, framework defaults).
    'MaterialIcons': ['${Platform.environment['FLUTTER_ROOT'] ?? r'C:\Users\mdmin\develop\flutter'}/bin/cache/artifacts/material_fonts/materialicons-regular.otf'],
  };
  for (final entry in families.entries) {
    // The Material glyphs live in the SDK cache, whose path differs per
    // machine and CI runner; a family whose files aren't there is skipped
    // rather than failing the run.
    final present = entry.value.where((path) => File(path).existsSync()).toList();
    if (present.isEmpty) continue;
    final loader = FontLoader(entry.key);
    for (final path in present) {
      loader.addFont(bytes(path));
    }
    await loader.load();
  }
}

/// Answers API calls from [routes] (path → body, or a function of the request).
///
/// A handler that returns `(status, body)` answers with that status, so a test
/// can exercise what the user sees when the server refuses.
class FakeServer implements HttpClientAdapter {
  FakeServer(this.routes);
  final Map<String, Object Function(RequestOptions)> routes;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.uri.path.replaceFirst(RegExp(r'^.*/api/mobile/v1'), '');
    final handler = routes[path] ?? routes.entries.where((e) => e.key.endsWith('*') && path.startsWith(e.key.substring(0, e.key.length - 1))).firstOrNull?.value;
    if (handler == null) {
      return ResponseBody.fromString(jsonEncode({'error': {'code': 'NOT_FOUND', 'message': 'No fake for $path'}}), 404,
          headers: {Headers.contentTypeHeader: ['application/json']});
    }
    final answer = handler(options);
    final (status, body) = answer is (int, Object) ? answer : (200, answer);
    return ResponseBody.fromString(jsonEncode(body), status, headers: {Headers.contentTypeHeader: ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}

const device = DeviceProfile(name: 'Pixel', platform: 'android', osVersion: '15', appVersion: '1.0.0');

final demoUser = const AppUser(id: 'u1', name: 'Rahim Uddin', email: 'rahim@example.com', emailVerified: true);
const demoStores = [StoreSummary(id: 's1', name: 'Shakib Electronics', role: 'owner'), StoreSummary(id: 's2', name: 'Dhanmondi Branch', role: 'manager')];

Map<String, List<String>> ownerPermissions() {
  const all = ['read', 'create', 'update', 'delete'];
  return {
    for (final r in ['sales', 'items', 'parties', 'payment', 'purchase', 'warranty', 'expenses', 'report', 'staff', 'onlineOrders', 'categories', 'units', 'organization', 'member', 'invitation', 'branches'])
      r: all,
    // Roles & permissions: an owner opens and changes them.
    'roles': ['read', 'update'],
  };
}

/// A member of the demo store. [role] mirrors the server's own criteria
/// (`lib/permissions.ts`): an owner or a manager may see purchase prices and
/// manage every member's invoices, a seller neither.
///
/// The demo shop sells phones with warranties, so it has warranty turned on
/// (Item settings → Enable warranty); [warranty] false is a shop without.
/// [canAddItems] false is a seller whose shop took away adding products.
StoreContext demoStore({
  bool owner = true,
  String? role,
  bool warranty = true,
  StoreBilling billing = StoreBilling.unrestricted,
  bool canAddItems = true,
  /// Where the store sits in a group of branches (plan step 5).
  StoreBranchInfo? branch,
  InvoiceSettings invoiceSettings = InvoiceSettings.defaults,
}) {
  final actual = role ?? (owner ? 'owner' : 'seller');
  final privileged = actual == 'owner' || actual == 'manager';
  return StoreContext(
    id: 's1',
    name: 'Shakib Electronics',
    role: actual,
    memberId: 'm1',
    permissions: privileged
        ? ownerPermissions()
        : {
            // Sells, on credit too, but may not fix or cancel a memo
            // (plan answer ঘ৫).
            'sales': ['read', 'create'],
            // May add a product sold off the list, not change one.
            'items': canAddItems ? ['read', 'create'] : ['read'],
            'parties': ['read', 'create'],
            'payment': ['read', 'create'],
            'expenses': ['read', 'create'],
            // A seller runs the counter: opens claims and hands replacements
            // over, but cannot delete one (server: lib/permissions.ts).
            'warranty': ['read', 'create', 'update'],
          },
    viewPurchasePrice: privileged,
    manageAllSales: privileged,
    itemSettings: ItemSettings.fromJson({
      'warranty': {'enabled': warranty},
    }),
    billing: billing,
    branch: branch,
    invoiceSettings: invoiceSettings,
  );
}

class FakeSession extends SessionController {
  @override
  SessionState build() => SessionState(status: SessionStatus.ready, user: demoUser, stores: demoStores, activeStoreId: 's1');
}

class FakeStoreContext extends StoreContextController {
  FakeStoreContext(this.store);
  final StoreContext store;
  @override
  Future<StoreContext> build() async => store;
}

/// A store context that never arrives: the screen as it is while it loads.
class LoadingStoreContext extends StoreContextController {
  @override
  Future<StoreContext> build() => Completer<StoreContext>().future;
}

class FakeLiveSync extends LiveSyncController {
  @override
  LiveSyncState build() => const LiveSyncState(connected: true);
}

class FakeGate extends AppGateController {
  @override
  AppGateState build() => const AppGateState();
}

Future<List<Object>> baseOverrides(
  Map<String, Object Function(RequestOptions)> routes, {
  StoreContext? store,
  Map<String, Object> prefs = const {},
  AppGateController Function()? gate,
  /// A different signed-in user (a platform admin, a store opened from the
  /// admin console). Riverpod refuses two overrides of one provider, so this
  /// replaces the default [FakeSession] rather than being added beside it.
  SessionController Function()? session,
  /// A store context other than [store]'s, such as one still loading.
  StoreContextController Function()? storeContext,
  /// Whether the phone has a network. Fixed here: tests have no
  /// connectivity plugin to ask.
  bool online = true,
  /// What answers the app, when not [routes].
  HttpClientAdapter? server,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  final api = ApiClient(
    tokens: TokenStore(),
    device: device,
    cache: HttpCache(directory: () async => throw const FileSystemException('memory only')),
    adapter: server ?? FakeServer(routes),
  );
  return [
    preferencesProvider.overrideWithValue(preferences),
    tokenStoreProvider.overrideWithValue(TokenStore()),
    deviceProfileProvider.overrideWithValue(device),
    apiClientProvider.overrideWithValue(api),
    sessionProvider.overrideWith(session ?? FakeSession.new),
    storeContextProvider.overrideWith(storeContext ?? () => FakeStoreContext(store ?? demoStore())),
    liveSyncProvider.overrideWith(FakeLiveSync.new),
    appGateProvider.overrideWith(gate ?? FakeGate.new),
    onlineProvider.overrideWith((ref) => Stream.value(online)),
  ];
}

/// Pumps [screen] in an app of [size] (a phone unless told otherwise) and
/// writes `goldens/<name>.png`.
Future<void> shoot(
  WidgetTester tester,
  String name,
  Widget screen, {
  required List<Object> overrides,
  bool dark = false,
  Locale locale = const Locale('en'),
  Size size = phoneSize,
  double textScale = 1.0,
  Future<void> Function(WidgetTester tester)? interact,
}) async {
  _sizeView(tester, size);
  setMoneyLanguage(locale.languageCode);
  setDateLanguage(locale.languageCode);
  final key = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            setCurrentL10n(context.l10n);
            // The same app-wide rules the real app applies (text-size
            // ceiling, app-bar height, scroll behaviour), so a screenshot
            // shows what a phone shows; [textScale] is the phone's own
            // text-size setting.
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
              child: AppSystemUi(child: child!),
            );
          },
          home: screen,
        ),
      ),
    ),
  );
  await _settle(tester, interact);
  await expectLater(find.byKey(key), matchesGoldenFile('goldens/$name.png'));
}

/// Pumps the whole app at [location] — the real router, the tab shell and,
/// in a desktop window, the sidebar — and writes `goldens/<name>.png`.
Future<void> shootApp(
  WidgetTester tester,
  String name, {
  required String location,
  required List<Object> overrides,
  Size size = phoneSize,
  bool dark = false,
  Locale locale = const Locale('en'),
  /// Pixels per point, when not the device's own.
  double? ratio,
  Future<void> Function(WidgetTester tester)? interact,
}) async {
  _sizeView(tester, size, ratio: ratio);
  setMoneyLanguage(locale.languageCode);
  setDateLanguage(locale.languageCode);
  final key = GlobalKey();
  late GoRouter router;
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: RepaintBoundary(
        key: key,
        child: Consumer(builder: (context, ref, _) {
          router = ref.watch(routerProvider);
          return MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
            // As in `app.dart`: the sidebar frames every page.
            builder: (context, child) {
              setCurrentL10n(context.l10n);
              return AppSystemUi(child: WindowBar(router: router, child: AppFrame(child: child!)));
            },
          );
        }),
      ),
    ),
  );
  router.go(location);
  await _settle(tester, interact);
  await expectLater(find.byKey(key), matchesGoldenFile('goldens/$name.png'));
}

/// Phones at 2.5x with a status bar and gesture inset; a desktop window at
/// 1x with neither.
void _sizeView(WidgetTester tester, Size size, {double? ratio}) {
  final desktop = size.width >= 1024;
  ratio ??= desktop ? 1.0 : 2.5;
  tester.view.physicalSize = size * ratio;
  tester.view.devicePixelRatio = ratio;
  if (!desktop) {
    tester.view.padding = FakeViewPadding(top: 40 * ratio, bottom: 20 * ratio);
    tester.view.viewPadding = FakeViewPadding(top: 40 * ratio, bottom: 20 * ratio);
  }
  addTearDown(tester.view.reset);
}

/// Lets requests resolve and entrance / count-up animations finish, then
/// runs [interact] and lets that settle too.
Future<void> _settle(WidgetTester tester, Future<void> Function(WidgetTester tester)? interact) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
  if (interact != null) {
    await interact(tester);
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }
}

/// Catalog pre-filled from [demoCatalogItems] and [demoCategories] (no file or network).
List<Map<String, Object?>> demoCatalogItems = const [];
List<Map<String, Object?>> demoCategories = const [];

class FakeCatalog extends CatalogController {
  @override
  CatalogState build() => CatalogState(
        items: demoCatalogItems.map(Item.fromJson).toList(),
        categories: demoCategories.map(Category.fromJson).toList(),
        loaded: true,
        lastSyncedAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );
}

/// An app lock that is off, so the router goes where it is sent.
class FakeUnlocked extends AppLockController {
  @override
  AppLockState build() => const AppLockState(enabled: false, hasPin: false, locked: false, timeoutMinutes: 5);
}

/// Lets requests resolve on real time and animations run on fake time.
Future<void> settleApp(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// The whole app as it starts, signed in and on Home: the real router, the
/// tab shell and its redirects, against [routes] and the demo catalog.
/// Returns the router, to send it where a notification tap would.
Future<GoRouter> pumpRoutedApp(
  WidgetTester tester, {
  required Map<String, Object Function(RequestOptions)> routes,
  StoreContext? store,
  Size size = const Size(412, 1600),
  /// A session other than the signed-in [FakeSession] (signed out, …).
  SessionController Function()? session,
  /// What the phone already holds (a cart, memos not yet sent, …).
  Map<String, Object> prefs = const {},
  /// Stand-ins for the phone's own parts (a printer, WhatsApp, …).
  List<Object> extra = const [],
  bool online = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides(routes, store: store, session: session, prefs: prefs, online: online);
  late GoRouter router;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...overrides,
        catalogProvider.overrideWith(FakeCatalog.new),
        appLockProvider.overrideWith(FakeUnlocked.new),
        ...extra,
      ].cast(),
      child: Consumer(builder: (context, ref, _) {
        router = ref.watch(routerProvider);
        return MaterialApp.router(
          theme: buildTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
          builder: (context, child) {
            setCurrentL10n(context.l10n);
            // As in the app: the keyboard's keys reach every page.
            return KeyboardShortcuts(router: router, child: WindowBar(router: router, child: child!));
          },
        );
      }),
    ),
  );
  await settleApp(tester);
  return router;
}
