import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth/device_profile.dart';
import 'auth/token_store.dart';
import 'local_data.dart';
import 'models/models.dart';
import 'network/api_client.dart';
import 'network/api_exception.dart';
import 'notifications/notification_service.dart';
import 'utils/json.dart';

/// Overridden in main() with instances loaded before the first frame.
final tokenStoreProvider = Provider<TokenStore>((ref) => throw UnimplementedError('tokenStoreProvider'));
final deviceProfileProvider = Provider<DeviceProfile>((ref) => throw UnimplementedError('deviceProfileProvider'));
final preferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('preferencesProvider'));

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(tokens: ref.watch(tokenStoreProvider), device: ref.watch(deviceProfileProvider));
});

/// Push notifications (docs/NOTIFICATIONS.md). Lives here, beside the API
/// client it needs, so the session controller can hand the device's token
/// back before signing out without the two files importing each other.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = NotificationService(api: ref.watch(apiClientProvider));
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});

// ── Session ────────────────────────────────────────────────────────────────

enum SessionStatus { signedOut, needsStore, ready }

class SessionState {
  const SessionState({
    required this.status,
    this.user,
    this.stores = const [],
    this.activeStoreId,
    this.notice,
  });

  final SessionStatus status;
  final AppUser? user;
  final List<StoreSummary> stores;
  final String? activeStoreId;

  /// One-shot message for the sign-in screen ("This device was signed out").
  final String? notice;

  StoreSummary? get activeStore {
    for (final store in stores) {
      if (store.id == activeStoreId) return store;
    }
    return null;
  }

  SessionState copyWith({
    SessionStatus? status,
    AppUser? user,
    List<StoreSummary>? stores,
    String? activeStoreId,
    String? notice,
    bool clearStore = false,
  }) =>
      SessionState(
        status: status ?? this.status,
        user: user ?? this.user,
        stores: stores ?? this.stores,
        activeStoreId: clearStore ? null : (activeStoreId ?? this.activeStoreId),
        notice: notice,
      );
}

class SessionController extends Notifier<SessionState> {
  TokenStore get _tokens => ref.read(tokenStoreProvider);
  ApiClient get _api => ref.read(apiClientProvider);

  @override
  SessionState build() {
    final api = ref.read(apiClientProvider);
    api.onSessionEnded = (reason) => _endLocally(reason.message);
    api.onAuthResult = (result) {
      if (!ref.mounted) return;
      state = _stateFromTokens(notice: null);
    };
    return _stateFromTokens();
  }

  SessionState _stateFromTokens({String? notice}) {
    final tokens = _tokens;
    if (!tokens.hasSession || tokens.user == null) {
      return SessionState(status: SessionStatus.signedOut, notice: notice);
    }
    final active = tokens.stores.any((s) => s.id == tokens.activeStoreId) ? tokens.activeStoreId : null;
    return SessionState(
      status: active == null ? SessionStatus.needsStore : SessionStatus.ready,
      user: tokens.user,
      stores: tokens.stores,
      activeStoreId: active,
      notice: notice,
    );
  }

  /// Step 1 of email sign-in.
  Future<void> sendOtp(String email) async {
    await _api.post('/auth/otp/send', body: {'email': email.trim().toLowerCase()}, public: true);
  }

  /// Step 2: verify the code, store tokens, decide where to go next.
  Future<void> verifyOtp(String email, String otp) async {
    final result = await _api.post(
      '/auth/otp/verify',
      body: {
        'email': email.trim().toLowerCase(),
        'otp': otp.trim(),
        'device': ref.read(deviceProfileProvider).toJson(_tokens.installationId),
      },
      public: true,
    );
    await _applyAuthResult(Map<String, dynamic>.from(result as Map));
  }

  Future<void> signInWithGoogleIdToken(String idToken) async {
    final result = await _api.post(
      '/auth/google',
      body: {'idToken': idToken, 'device': ref.read(deviceProfileProvider).toJson(_tokens.installationId)},
      public: true,
    );
    await _applyAuthResult(Map<String, dynamic>.from(result as Map));
  }

  Future<void> _applyAuthResult(Json result) async {
    await _tokens.saveAuthResult(result);
    state = _stateFromTokens();
  }

  /// Re-read the user and store list (store added/removed elsewhere).
  Future<void> reloadMe() async {
    final me = await _api.getJson('/me', noStore: true);
    await _tokens.saveUser(AppUser.fromJson(me.obj('user')));
    final stores = me.objList('stores').map(StoreSummary.fromJson).toList();
    await _tokens.saveStores(stores);
    if (_tokens.activeStoreId != null && !stores.any((s) => s.id == _tokens.activeStoreId)) {
      await _tokens.saveActiveStore(me.strOrNull('activeStoreId'));
    }
    state = _stateFromTokens();
  }

  Future<void> selectStore(String storeId) async {
    final switched = _tokens.activeStoreId != storeId;
    await _tokens.saveActiveStore(storeId);
    // Both in the same turn, so a screen watching the store and the change
    // counters rebuilds once.
    if (switched) ref.read(changesProvider.notifier).bumpAll();
    state = _stateFromTokens();
  }

  Future<void> setStores(List<StoreSummary> stores, {String? select}) async {
    final switched = select != null && _tokens.activeStoreId != select;
    await _tokens.saveStores(stores);
    if (select != null) await _tokens.saveActiveStore(select);
    if (switched) ref.read(changesProvider.notifier).bumpAll();
    state = _stateFromTokens();
  }

  Future<void> updateUser(AppUser user) async {
    await _tokens.saveUser(user);
    state = state.copyWith(user: user);
  }

  /// Signs out on the server (best effort) and wipes local data.
  Future<void> signOut() async {
    // While the session is still valid, so the server can actually record it:
    // a phone handed back to a shop assistant must stop receiving the owner's
    // notifications.
    try {
      await ref.read(notificationServiceProvider).unregister();
    } catch (_) {
      // Offline, or push was never on. Signing out still proceeds.
    }
    try {
      await _api.post('/auth/sign-out', noStore: true);
    } catch (_) {
      // Offline or already revoked: still sign out locally.
    }
    await _endLocally(null);
  }

  Future<void> _endLocally(String? notice) async {
    await _tokens.clear();
    // The app-lock PIN belongs to this sign-in; the next user sets their own.
    await _tokens.writeSecret('lock.pinHash', null);
    await wipeLocalData(ref.read(preferencesProvider));
    await _api.cache.clear();
    if (!ref.mounted) return;
    state = SessionState(status: SessionStatus.signedOut, notice: notice);
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

final activeStoreIdProvider = Provider<String?>((ref) => ref.watch(sessionProvider.select((s) => s.activeStoreId)));

// ── Store context (role, permissions, item settings) ──────────────────────

class StoreContextController extends AsyncNotifier<StoreContext> {
  @override
  Future<StoreContext> build() async {
    final storeId = ref.watch(activeStoreIdProvider);
    if (storeId == null) throw const ApiException(code: 'NO_ACTIVE_STORE', message: 'Select a store first.');
    final prefs = ref.read(preferencesProvider);
    final cacheKey = 'cache.storeContext.$storeId';
    final cached = prefs.getString(cacheKey);

    Future<StoreContext> fetch() async {
      final json = await ref.read(apiClientProvider).getJson('/stores/current');
      final context = StoreContext.fromJson(json);
      if (context.id.isEmpty) throw const ApiException(code: 'BAD_RESPONSE', message: 'Store details are missing.');
      await prefs.setString(cacheKey, jsonEncode(json));
      return context;
    }

    // A cached context without a store id is unusable (every permission
    // check would fail and hide the tabs); fetch instead.
    final usable = cached != null && StoreContext.fromJson(jsonDecode(cached) as Json).id.isNotEmpty;
    if (cached != null && usable) {
      // Show the cached context instantly, refresh in the background.
      unawaited(Future<void>(() async {
        try {
          final fresh = await fetch();
          if (ref.mounted) state = AsyncData(fresh);
        } catch (_) {}
      }));
      return StoreContext.fromJson(jsonDecode(cached) as Json);
    }
    return fetch();
  }

  Future<void> reload() async {
    final json = await ref.read(apiClientProvider).getJson('/stores/current');
    final storeId = ref.read(activeStoreIdProvider);
    await ref.read(preferencesProvider).setString('cache.storeContext.$storeId', jsonEncode(json));
    state = AsyncData(StoreContext.fromJson(json));
  }
}

final storeContextProvider = AsyncNotifierProvider<StoreContextController, StoreContext>(StoreContextController.new);

/// The loaded store context, or null while loading. Widgets use this for
/// permission checks: `ref.watch(storeProvider)?.can('sales', 'create')`.
final storeProvider = Provider<StoreContext?>((ref) => ref.watch(storeContextProvider).value);

// ── Change signals: lists reload when a resource they show was modified ───

/// Every resource [ChangeTracker] counts. `syncScopeResources` (live_sync.dart)
/// maps the server's scopes onto these names; `network_sync_test.dart` keeps
/// the two in step.
const changeResources = <String>[
  'items',
  'parties',
  'sales',
  'purchases',
  'returns',
  'warranty',
  'payments',
  'expenses',
  'loans',
  'staff',
  'onlineOrders',
  'notifications',
  'members',
  'apiKeys',
  'store',
];

class ChangeTracker extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {};

  void bump(Iterable<String> resources) {
    final next = Map<String, int>.from(state);
    for (final resource in resources) {
      next[resource] = (next[resource] ?? 0) + 1;
    }
    state = next;
  }

  /// Nothing on screen belongs to the store the app is now in: move every
  /// resource at once so each list, summary and detail reloads for it.
  void bumpAll() => bump(changeResources);
}

final changesProvider = NotifierProvider<ChangeTracker, Map<String, int>>(ChangeTracker.new);

extension ChangesRef on WidgetRef {
  /// A token that changes whenever any of [resources] changed; pass it to a
  /// list as its reload key.
  int changes(List<String> resources) {
    final map = watch(changesProvider);
    return resources.fold(0, (sum, r) => sum + (map[r] ?? 0));
  }

  void notifyChanged(List<String> resources) => read(changesProvider.notifier).bump(resources);
}
