import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/json.dart';

/// Persists the device session in the OS keystore (Android Keystore / iOS
/// Keychain). iOS uses `first_unlock_this_device` so tokens never migrate to
/// another phone through a backup. See docs/mobile-api/AUTH.md §5.
class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
              mOptions: MacOsOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
            );

  final FlutterSecureStorage _storage;

  static const _kAccess = 'access_token';
  static const _kAccessExpires = 'access_expires_at';
  static const _kRefresh = 'refresh_token';
  static const _kDeviceId = 'device_id';
  static const _kInstallation = 'installation_id';
  static const _kUser = 'user_json';
  static const _kStores = 'stores_json';
  static const _kActiveStore = 'active_store_id';
  static const _kSupplierShops = 'supplier_shops_json';
  static const _kPhonePrompted = 'phone_prompted_users';

  String? accessToken;
  DateTime? accessTokenExpiresAt;
  String? refreshToken;
  String? deviceId;
  String installationId = '';
  AppUser? user;
  List<StoreSummary> stores = const [];
  String? activeStoreId;

  /// Shops that let this person in as their supplier (NEXT_TASKS ২০).
  List<SupplierShop> supplierShops = const [];

  /// Accounts already asked for a mobile number on this device (plan step 3:
  /// asked once). Kept on sign-out, so signing in again doesn't ask again.
  Set<String> _phonePrompted = {};

  bool get hasSession => refreshToken != null && refreshToken!.isNotEmpty;

  /// Reads everything once at startup so the first frame knows the session.
  Future<void> load() async {
    Map<String, String> values;
    try {
      values = await _storage.readAll();
    } catch (_) {
      // A keystore reset (e.g. new device lock) makes old entries unreadable.
      await _storage.deleteAll();
      values = const {};
    }
    accessToken = values[_kAccess];
    accessTokenExpiresAt = DateTime.tryParse(values[_kAccessExpires] ?? '');
    refreshToken = values[_kRefresh];
    deviceId = values[_kDeviceId];
    activeStoreId = values[_kActiveStore];
    _phonePrompted = (values[_kPhonePrompted] ?? '').split(',').where((id) => id.isNotEmpty).toSet();

    final existingInstallation = values[_kInstallation];
    if (existingInstallation == null || existingInstallation.isEmpty) {
      installationId = const Uuid().v4();
      await _storage.write(key: _kInstallation, value: installationId);
    } else {
      installationId = existingInstallation;
    }

    try {
      final rawUser = values[_kUser];
      user = rawUser == null ? null : AppUser.fromJson(jsonDecode(rawUser) as Json);
      final rawStores = values[_kStores];
      stores = rawStores == null
          ? const []
          : (jsonDecode(rawStores) as List).whereType<Map<String, dynamic>>().map(StoreSummary.fromJson).toList();
      final rawShops = values[_kSupplierShops];
      supplierShops = rawShops == null
          ? const []
          : (jsonDecode(rawShops) as List).whereType<Map<String, dynamic>>().map(SupplierShop.fromJson).toList();
    } catch (_) {
      user = null;
      stores = const [];
      supplierShops = const [];
    }
  }

  /// Saves the result of sign-in or refresh (`AuthResult` on the server).
  Future<void> saveAuthResult(Json result) async {
    accessToken = result.str('accessToken');
    accessTokenExpiresAt = DateTime.tryParse(result.str('accessTokenExpiresAt'));
    refreshToken = result.str('refreshToken');
    deviceId = result.str('deviceId');
    user = AppUser.fromJson(result.obj('user'));
    stores = result.objList('stores').map(StoreSummary.fromJson).toList();
    supplierShops = result.objList('supplierShops').map(SupplierShop.fromJson).toList();
    final serverStore = result.strOrNull('activeStoreId');
    if (activeStoreId == null || !stores.any((s) => s.id == activeStoreId)) {
      activeStoreId = serverStore;
    }
    await Future.wait([
      _storage.write(key: _kAccess, value: accessToken),
      _storage.write(key: _kAccessExpires, value: accessTokenExpiresAt?.toUtc().toIso8601String()),
      _storage.write(key: _kRefresh, value: refreshToken),
      _storage.write(key: _kDeviceId, value: deviceId),
      _storage.write(key: _kUser, value: jsonEncode(user!.toJson())),
      _storage.write(key: _kStores, value: jsonEncode(stores.map((s) => s.toJson()).toList())),
      _storage.write(key: _kActiveStore, value: activeStoreId),
      _storage.write(key: _kSupplierShops, value: jsonEncode(supplierShops.map((s) => s.toJson()).toList())),
    ]);
  }

  Future<void> saveUser(AppUser value) async {
    user = value;
    await _storage.write(key: _kUser, value: jsonEncode(value.toJson()));
  }

  Future<void> saveStores(List<StoreSummary> value) async {
    stores = value;
    await _storage.write(key: _kStores, value: jsonEncode(value.map((s) => s.toJson()).toList()));
  }

  Future<void> saveSupplierShops(List<SupplierShop> value) async {
    supplierShops = value;
    await _storage.write(key: _kSupplierShops, value: jsonEncode(value.map((s) => s.toJson()).toList()));
  }

  Future<void> saveActiveStore(String? storeId) async {
    activeStoreId = storeId;
    await _storage.write(key: _kActiveStore, value: storeId);
  }

  /// Wipes the session but keeps the installation id (it identifies this install).
  Future<void> clear() async {
    accessToken = null;
    accessTokenExpiresAt = null;
    refreshToken = null;
    deviceId = null;
    user = null;
    stores = const [];
    activeStoreId = null;
    supplierShops = const [];
    await Future.wait([
      for (final key in [_kAccess, _kAccessExpires, _kRefresh, _kDeviceId, _kUser, _kStores, _kActiveStore, _kSupplierShops])
        _storage.delete(key: key),
    ]);
  }

  bool phonePrompted(String userId) => _phonePrompted.contains(userId);

  Future<void> markPhonePrompted(String userId) async {
    _phonePrompted = {..._phonePrompted, userId};
    await _storage.write(key: _kPhonePrompted, value: _phonePrompted.join(','));
  }

  // App lock PIN (salted hash only) lives in the same keystore.
  Future<String?> readSecret(String key) => _storage.read(key: key);
  Future<void> writeSecret(String key, String? value) =>
      value == null ? _storage.delete(key: key) : _storage.write(key: key, value: value);
}
