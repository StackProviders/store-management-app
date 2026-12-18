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
import 'utils/money.dart';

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
    this.supplierShops = const [],
    this.notice,
    this.phonePrompted = true,
    this.askPassword = false,
  });

  final SessionStatus status;
  final AppUser? user;
  final List<StoreSummary> stores;
  final String? activeStoreId;

  /// Shops that let this person in as their supplier (NEXT_TASKS ২০). With no
  /// store of their own, these pages are the whole app for them.
  final List<SupplierShop> supplierShops;

  /// This account was already asked for a mobile number on this device.
  final bool phonePrompted;

  /// The account has no login number and hasn't been asked for one yet
  /// (plan step 3: asked once after sign-in, "পরে" skips it).
  bool get askPhone {
    final user = this.user;
    return status != SessionStatus.signedOut && user != null && user.knowsPhone && user.phoneNumber == null && !phonePrompted;
  }

  /// Just signed in with a code and the account has no password: offered
  /// once per code sign-in, "পরে করব" skips it (round ত৬).
  final bool askPassword;

  /// Signed in, but the name is still the number: asked before anything else.
  bool get needsName => status != SessionStatus.signedOut && (user?.needsName ?? false);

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
    bool? phonePrompted,
    bool? askPassword,
  }) =>
      SessionState(
        status: status ?? this.status,
        user: user ?? this.user,
        stores: stores ?? this.stores,
        activeStoreId: clearStore ? null : (activeStoreId ?? this.activeStoreId),
        supplierShops: supplierShops,
        notice: notice,
        phonePrompted: phonePrompted ?? this.phonePrompted,
        askPassword: askPassword ?? this.askPassword,
      );
}

class SessionController extends Notifier<SessionState> {
  /// Where to go back to when the admin leaves a store they opened from the
  /// console. Only for this run of the app; a restart falls back to the first
  /// store the user is a member of.
  String? _storeBeforeAdmin;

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
      supplierShops: tokens.supplierShops,
      notice: notice,
      phonePrompted: tokens.phonePrompted(tokens.user!.id),
      askPassword: _askPassword && tokens.user!.hasPassword == false,
    );
  }

  /// Set by a code sign-in, kept here so a token refresh or store switch
  /// rebuilding the state doesn't drop the offer.
  bool _askPassword = false;

  Json get _device => ref.read(deviceProfileProvider).toJson(_tokens.installationId);

  /// Step 1 of mobile-number sign-in (plan step 3): an SMS code to [phone].
  Future<void> sendPhoneCode(String phone) async {
    await _api.post('/auth/phone/send', body: {'phone': phone.trim()}, public: true);
  }

  /// Step 2: check the code. A number nobody used yet becomes a new account.
  Future<void> verifyPhone(String phone, String code) async {
    final result = await _api.post(
      '/auth/phone/verify',
      body: {'phone': phone.trim(), 'code': code.trim(), 'device': _device},
      public: true,
    );
    await _applyAuthResult(Map<String, dynamic>.from(result as Map), byCode: true);
  }

  // ── Password (round ত) ───────────────────────────────────────────────────

  /// `{phone}` or `{email}`, as the password routes take them.
  Json _who({String? phone, String? email}) => phone != null ? {'phone': phone.trim()} : {'email': email!.trim().toLowerCase()};

  /// Has this number or email a password? False from a server without them.
  Future<bool> hasPassword({String? phone, String? email}) async {
    try {
      final result = await _api.post('/auth/password/status', body: _who(phone: phone, email: email), public: true);
      return result is Map && result['hasPassword'] == true;
    } on ApiException catch (error) {
      if (error.status == 404) return false;
      rethrow;
    }
  }

  Future<void> signInWithPassword({String? phone, String? email, required String password}) async {
    final result = await _api.post(
      '/auth/password/sign-in',
      body: {..._who(phone: phone, email: email), 'password': password, 'device': _device},
      public: true,
    );
    await _applyAuthResult(Map<String, dynamic>.from(result as Map));
  }

  /// Forgot the password: a code by SMS or email.
  Future<void> sendPasswordReset({String? phone, String? email}) async {
    await _api.post('/auth/password/forgot', body: _who(phone: phone, email: email), public: true);
  }

  /// The code and a new password, then in with it (the server signed every device out).
  Future<void> resetPassword({String? phone, String? email, required String code, required String newPassword}) async {
    await _api.post(
      '/auth/password/reset',
      body: {..._who(phone: phone, email: email), 'code': code.trim(), 'newPassword': newPassword},
      public: true,
    );
    await signInWithPassword(phone: phone, email: email, password: newPassword);
  }

  /// Sets a first password, or changes it with [current].
  Future<void> savePassword(String newPassword, {String? current}) async {
    await _api.post('/me/password', body: {'newPassword': newPassword, 'currentPassword': ?current}, noStore: true);
    _askPassword = false;
    final user = state.user;
    if (user != null) await updateUser(AppUser.fromJson({...user.toJson(), 'hasPassword': true}));
    state = state.copyWith(askPassword: false);
  }

  /// "পরে করব" on the set-password page.
  void skipPasswordPrompt() {
    _askPassword = false;
    state = state.copyWith(askPassword: false);
  }

  /// The name asked once after the first login by number.
  Future<void> saveName(String name) async {
    final result = await _api.patch('/me', body: {'name': name.trim()}, noStore: true);
    await updateUser(AppUser.fromJson(Json.from(result as Map)));
  }

  /// A code to add or change this account's login number.
  Future<void> sendAddPhoneCode(String phone) async {
    await _api.post('/me/phone/send', body: {'phone': phone.trim()}, noStore: true);
  }

  Future<void> verifyAddPhone(String phone, String code) async {
    final result = await _api.post('/me/phone/verify', body: {'phone': phone.trim(), 'code': code.trim()}, noStore: true);
    await updateUser(AppUser.fromJson(Json.from(result as Map)));
    // A shop may have let this number in as its supplier (NEXT_TASKS ২০).
    try {
      await reloadMe();
    } catch (_) {
      // The number is saved; the rest is read again on the next refresh.
    }
  }

  /// Asks to delete the account (API_CONTRACT 3). An account made from a
  /// number gets a code by SMS and this returns true; one with an email gets
  /// a confirmation link by email and this returns false.
  Future<bool> requestAccountDeletion() async {
    final result = await _api.delete('/me', noStore: true);
    return result is Map && result['status'] == 'code_sent';
  }

  /// Deletes an account made from a number with the SMS code, then signs out
  /// here: the server has already ended every session of the account.
  Future<void> confirmAccountDeletion(String code, {String? notice}) async {
    await _api.post('/me/delete/confirm', body: {'code': code.trim()}, noStore: true);
    try {
      await ref.read(notificationServiceProvider).unregister();
    } catch (_) {
      // The account is gone, so the server may refuse; nothing to undo.
    }
    await _endLocally(notice);
  }

  /// "পরে" on the add-number page: not asked again on this device.
  Future<void> skipPhonePrompt() async {
    final user = state.user;
    if (user == null) return;
    await _tokens.markPhonePrompted(user.id);
    state = state.copyWith(phonePrompted: true);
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
    await _applyAuthResult(Map<String, dynamic>.from(result as Map), byCode: true);
  }

  Future<void> signInWithGoogleIdToken(String idToken) async {
    final result = await _api.post(
      '/auth/google',
      body: {'idToken': idToken, 'device': ref.read(deviceProfileProvider).toJson(_tokens.installationId)},
      public: true,
    );
    await _applyAuthResult(Map<String, dynamic>.from(result as Map));
  }

  Future<void> _applyAuthResult(Json result, {bool byCode = false}) async {
    await _tokens.saveAuthResult(result);
    _askPassword = byCode;
    state = _stateFromTokens();
  }

  /// Re-read the user and store list (store added/removed elsewhere).
  Future<void> reloadMe() async {
    final me = await _api.getJson('/me', noStore: true);
    await _tokens.saveUser(AppUser.fromJson(me.obj('user')));
    final stores = me.objList('stores').map(StoreSummary.fromJson).toList();
    // A store opened from the admin console is access, not membership, so
    // `/me` never lists it. Keep it until the admin leaves it, or this reload
    // (a pull-to-refresh on the store picker, accepting an invitation) would
    // drop them out of the store they are working in.
    if (me.containsKey('supplierShops')) await _tokens.saveSupplierShops(me.objList('supplierShops').map(SupplierShop.fromJson).toList());
    final viaAdmin = _tokens.stores.where((s) => s.viaAdmin && !stores.any((own) => own.id == s.id));
    final merged = [...stores, ...viaAdmin];
    await _tokens.saveStores(merged);
    // Against the merged list, not the server's: a store open through admin
    // access is a store the app is legitimately in, and switching away from it
    // here would drop the admin out of it mid-task.
    if (_tokens.activeStoreId != null && !merged.any((s) => s.id == _tokens.activeStoreId)) {
      await _tokens.saveActiveStore(me.strOrNull('activeStoreId'));
    }
    state = _stateFromTokens();
  }

  /// The shops this person supplies, as the supplier pages just read them.
  Future<void> setSupplierShops(List<SupplierShop> shops) async {
    String ids(List<SupplierShop> list) => list.map((shop) => '${shop.id} ${shop.name} ${shop.logo}').join('|');
    if (ids(shops) == ids(_tokens.supplierShops)) return;
    await _tokens.saveSupplierShops(shops);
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

  /// Opens a store the signed-in user is not a member of, as a platform
  /// admin (API_CONTRACT 16.1). It joins the store list marked `viaAdmin`, so
  /// the whole app works in it exactly as it does in the user's own stores and
  /// the switcher can go back and forth.
  Future<void> enterStoreAsAdmin(StoreSummary store) async {
    final current = _tokens.activeStoreId;
    if (current != null && current != store.id && !(_tokens.stores.any((s) => s.id == current && s.viaAdmin))) {
      _storeBeforeAdmin = current;
    }
    final entry = store.viaAdmin ? store : StoreSummary(id: store.id, name: store.name, slug: store.slug, logo: store.logo, role: store.role, viaAdmin: true);
    await _tokens.saveStores([..._tokens.stores.where((s) => s.id != entry.id), entry]);
    await selectStore(entry.id);
  }

  /// Leaves every admin-opened store and returns to the user's own, so no
  /// screen is left holding another shop's data.
  Future<void> exitAdminStores() async {
    final own = _tokens.stores.where((s) => !s.viaAdmin).toList();
    final left = _tokens.stores.where((s) => s.viaAdmin).toList();
    final back = own.any((s) => s.id == _storeBeforeAdmin) ? _storeBeforeAdmin : (own.isEmpty ? null : own.first.id);
    _storeBeforeAdmin = null;
    await _tokens.saveStores(own);
    await _tokens.saveActiveStore(back);
    // The shop's catalog, drafts and cached screens were never the admin's to
    // keep on this phone. The HTTP cache is keyed by a hash, so it cannot be
    // cleared per store: everything goes, and the admin's own store simply
    // revalidates on the next screen.
    for (final store in left) {
      await wipeStoreData(ref.read(preferencesProvider), store.id);
    }
    if (left.isNotEmpty) await _api.cache.clear();
    ref.read(changesProvider.notifier).bumpAll();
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

/// The signed-in user administers the platform, so App settings offers the
/// admin console (API_CONTRACT 16). The server re-checks on every call.
final platformAdminProvider = Provider<bool>((ref) => ref.watch(sessionProvider.select((s) => s.user?.platformAdmin ?? false)));

/// The store the app is in, when it was opened from the admin console rather
/// than being one of the user's own (API_CONTRACT 16.1). Null otherwise.
final adminStoreProvider = Provider<StoreSummary?>((ref) {
  final store = ref.watch(sessionProvider.select((s) => s.activeStore));
  return store != null && store.viaAdmin ? store : null;
});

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

/// The store gives warranties (Store settings → Item settings → Enable
/// warranty). Off unless the store saved it on, as the server reads it. With it
/// off every warranty screen, action and label is hidden; the data stays, and
/// comes back when it is turned on. The server refuses new claims meanwhile.
final warrantyProvider = Provider<bool>((ref) => ref.watch(storeProvider.select((store) => store?.itemSettings.warrantyEnabled ?? false)));

/// "Find products by photo" is on (More features, API_CONTRACT 3.3). Its
/// camera buttons show only then; the plan still decides whether it works.
final photoSearchProvider = Provider<bool>((ref) => ref.watch(storeProvider.select((store) => store?.isOn('photoSearch') ?? true)));

/// The loaded store context, or null while loading. Widgets use this for
/// permission checks: `ref.watch(storeProvider)?.can('sales', 'create')`.
final storeProvider = Provider<StoreContext?>((ref) => ref.watch(storeContextProvider).value);

/// The store tracks serial numbers (Store settings → Item settings). A store
/// that never saved the setting reads it on, as the server does; a store
/// created since starts with it off (API_CONTRACT: POST /stores).
final serialTrackingProvider = Provider<bool>((ref) => ref.watch(storeProvider.select((store) => store?.itemSettings.serialNoTracking ?? true)));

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
  'labels',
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

/// `GET /parties/:id/advance`, fresh: how much of a party's advance a new
/// bill can be paid from: what a customer paid ahead, or what the shop paid a
/// supplier ahead. Nothing when it cannot be read, so the bill is simply
/// taken as before.
Future<Money> usableAdvance(WidgetRef ref, String partyId) async {
  try {
    final json = await ref.read(apiClientProvider).getJson('/parties/$partyId/advance', cache: false);
    return roundMoney((json['usable'] as num?)?.toDouble() ?? 0);
  } on Object {
    return 0;
  }
}

extension ChangesRef on WidgetRef {
  /// A token that changes whenever any of [resources] changed; pass it to a
  /// list as its reload key.
  int changes(List<String> resources) {
    final map = watch(changesProvider);
    return resources.fold(0, (sum, r) => sum + (map[r] ?? 0));
  }

  void notifyChanged(List<String> resources) => read(changesProvider.notifier).bump(resources);
}
