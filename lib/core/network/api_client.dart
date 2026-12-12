import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:uuid/uuid.dart';

import '../../l10n/l10n.dart';
import '../auth/device_profile.dart';
import '../auth/token_store.dart';
import '../config/env.dart';
import '../models/models.dart';
import '../utils/json.dart';
import 'api_exception.dart';
import 'http_cache.dart';

/// Single HTTP client for /api/mobile/v1.
///
/// * Adds `Authorization`, `X-Store-Id`, `X-App-Version`, `X-Platform`.
/// * Refreshes the 24h access token before it expires and, on a 401, refreshes
///   once (single-flight across concurrent requests) and replays the request.
/// * Retries GETs once on network errors.
/// * Makes every store GET conditional ([HttpCache]): `If-None-Match` with the
///   last ETag, `304` → the cached body. Offline, GETs fall back to the last
///   known body and [onOfflineData] lets the UI say so.
/// * Converts every failure into an [ApiException].
class ApiClient {
  ApiClient({required this.tokens, required this.device, HttpCache? cache, @visibleForTesting HttpClientAdapter? adapter})
      : cache = cache ?? HttpCache() {
    final options = BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      // The browser can't time the upload of a body-less request (every GET),
      // and Dio warns on each one; there the receive timeout bounds requests.
      sendTimeout: kIsWeb ? null : const Duration(seconds: 60),
      responseType: ResponseType.json,
      // 304 Not Modified is a success: the interceptor swaps in the cached body.
      validateStatus: (status) => status != null && ((status >= 200 && status < 300) || status == 304),
      // The API never redirects. A redirect means a wrong base URL or a login
      // wall in front of it, so it must fail instead of landing on an HTML page.
      followRedirects: false,
    );
    _dio = Dio(options);
    _refreshDio = Dio(options);
    if (adapter != null) _dio.httpClientAdapter = adapter;
    _dio.interceptors.add(InterceptorsWrapper(onRequest: _onRequest, onResponse: _onResponse, onError: _onError));
  }

  final TokenStore tokens;
  final DeviceProfile device;
  final HttpCache cache;
  late final Dio _dio;
  late final Dio _refreshDio;

  /// A GET failed for lack of network and its last known body was shown instead.
  void Function(DateTime savedAt)? onOfflineData;

  /// A response came from the server (the network works again).
  void Function()? onServerReached;

  /// Called when the server says this device's session is over (revoked,
  /// reused refresh token, banned). The session controller signs out locally.
  void Function(ApiException reason)? onSessionEnded;

  /// Called after a successful token refresh with the server's AuthResult.
  void Function(Json result)? onAuthResult;

  /// Called for errors that block the whole app: UPGRADE_REQUIRED,
  /// MAINTENANCE and ACCOUNT_BANNED (the app gate shows a full-screen notice).
  void Function(ApiException error)? onBlocked;

  /// `en` or `bn`; follows the app language setting.
  String language = 'en';

  Future<void>? _refreshing;
  static const _uuid = Uuid();

  Map<String, String> get _clientHeaders => {
        'X-App-Version': device.appVersion,
        'X-Platform': device.platform,
        'Accept-Language': language,
      };

  bool get _accessExpiringSoon {
    final expires = tokens.accessTokenExpiresAt;
    if (tokens.accessToken == null || expires == null) return true;
    return expires.isBefore(DateTime.now().add(const Duration(minutes: 5)));
  }

  Future<void> _onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    options.headers.addAll(_clientHeaders);
    final isPublic = options.extra['public'] == true;
    if (!isPublic) {
      if (tokens.hasSession && _accessExpiringSoon) {
        try {
          await refreshTokens();
        } catch (error) {
          handler.reject(DioException(requestOptions: options, error: ApiException.from(error)));
          return;
        }
      }
      final token = tokens.accessToken;
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      // A memo made offline goes to the shop it was made in, even after the
      // phone has switched shops (plan step 4খ).
      final storeId = options.extra['noStore'] == true ? null : (options.extra['storeId'] as String? ?? tokens.activeStoreId);
      if (storeId != null) options.headers['X-Store-Id'] = storeId;
      if (options.method == 'GET' && options.extra['cache'] != false) {
        final key = '${storeId ?? '-'}|${options.uri}';
        final cached = await cache.read(key);
        options.extra['cacheKey'] = key;
        if (cached != null) {
          options.extra['cached'] = cached;
          options.headers['If-None-Match'] = cached.etag;
        }
      }
    }
    handler.next(options);
  }

  void _onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    final options = response.requestOptions;
    final key = options.extra['cacheKey'] as String?;
    final cached = options.extra['cached'] as CachedBody?;
    // Every 2xx with a body is a JSON envelope; anything else (an HTML page
    // from a proxy or captive portal) is an error, never an empty success.
    final data = response.data;
    final status = response.statusCode ?? 0;
    if (status >= 200 && status < 300 && status != 204 && data != null && data != '' && data is! Map && data is! List) {
      handler.reject(DioException(
        requestOptions: options,
        response: response,
        type: DioExceptionType.badResponse,
        error: ApiException(code: 'BAD_RESPONSE', message: currentL10n.errServer, status: status),
      ));
      return;
    }
    onServerReached?.call();
    if (response.statusCode == 304 && cached != null) {
      // Nothing this request reads changed on the server.
      response
        ..statusCode = 200
        ..data = cached.decode()
        ..extra['cache'] = 'revalidated';
    } else if (response.statusCode == 200 && key != null && (data is Map || data is List)) {
      final etag = response.headers.value('etag');
      if (etag != null && response.data != null) {
        cache.write(key, CachedBody(etag: etag, body: jsonEncode(response.data), storedAt: DateTime.now()));
      }
    }
    handler.next(response);
  }

  /// Validation lookups must never answer from an old copy.
  bool _offlineCopyAllowed(RequestOptions options) =>
      options.extra['offline'] != false && !options.path.contains('/check') && !options.path.contains('/lookup');

  Future<void> _onError(DioException error, ErrorInterceptorHandler handler) async {
    final options = error.requestOptions;
    final response = error.response;
    final apiError = error.error is ApiException ? error.error as ApiException : ApiException.from(error);

    // Expired / unknown access token → refresh once and replay.
    if (response?.statusCode == 401 &&
        options.extra['public'] != true &&
        options.extra['retried'] != true &&
        (apiError.code == 'TOKEN_EXPIRED' || apiError.code == 'UNAUTHENTICATED')) {
      final sent = (options.headers['Authorization'] as String?)?.replaceFirst('Bearer ', '');
      try {
        // Another request may already have rotated the token.
        if (sent == null || sent == tokens.accessToken) await refreshTokens();
        final retry = options.copyWith(extra: {...options.extra, 'retried': true});
        retry.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
        final replayed = await _dio.fetch<dynamic>(retry);
        handler.resolve(replayed);
        return;
      } catch (refreshError) {
        handler.reject(DioException(requestOptions: options, response: response, error: ApiException.from(refreshError)));
        return;
      }
    }

    if (apiError.isBlocking || apiError.code == 'ACCOUNT_BANNED') onBlocked?.call(apiError);
    if (_endsSession(apiError)) onSessionEnded?.call(apiError);

    // One quiet retry for reads on flaky networks.
    if (apiError.isNetwork && options.method == 'GET' && options.extra['netRetried'] != true) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      try {
        final replayed = await _dio.fetch<dynamic>(options.copyWith(extra: {...options.extra, 'netRetried': true}));
        handler.resolve(replayed);
        return;
      } catch (_) {}
    }

    // Still offline: show the last copy rather than an error screen.
    final cached = options.extra['cached'] as CachedBody?;
    if (apiError.isNetwork && options.method == 'GET' && cached != null && _offlineCopyAllowed(options)) {
      final saved = cached.decode();
      if (saved is Map || saved is List) {
        onOfflineData?.call(cached.storedAt);
        handler.resolve(Response<dynamic>(
          requestOptions: options,
          statusCode: 200,
          data: saved,
          extra: {'cache': 'offline'},
        ));
        return;
      }
    }

    _noteError(options, response?.statusCode, apiError);
    handler.reject(DioException(
      requestOptions: options,
      response: response,
      type: error.type,
      error: apiError,
    ));
  }

  /// The last 10 failed calls, oldest first, sent with a problem report
  /// (API_CONTRACT §18): what failed and how, never a body, query or header.
  final recentErrors = <Json>[];

  void _noteError(RequestOptions options, int? status, ApiException error) {
    final note = <String, dynamic>{
      'at': DateTime.now().toIso8601String().substring(0, 19),
      'method': options.method,
      'path': options.path.split('?').first,
      'status': status ?? 0,
      'code': error.code,
    };
    // The same failure again (sync while offline) only moves its time, so it
    // can't push the one that matters out of the ten.
    final last = recentErrors.lastOrNull;
    if (last != null && last['method'] == note['method'] && last['path'] == note['path'] && last['code'] == note['code']) {
      recentErrors.removeLast();
    }
    recentErrors.add(note);
    if (recentErrors.length > 10) recentErrors.removeAt(0);
  }

  bool _endsSession(ApiException error) => const {
        'DEVICE_REVOKED',
        'REFRESH_TOKEN_REUSED',
        'INVALID_REFRESH_TOKEN',
        'ACCOUNT_BANNED',
      }.contains(error.code);

  /// Rotates the refresh token. Concurrent callers share one network call.
  Future<void> refreshTokens() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<void> _doRefresh() async {
    final refresh = tokens.refreshToken;
    if (refresh == null) {
      throw ApiException(code: 'UNAUTHENTICATED', message: currentL10n.errSignInAgain, status: 401);
    }
    try {
      final response = await _refreshDio.post<dynamic>(
        '/auth/refresh',
        data: {'refreshToken': refresh, 'installationId': tokens.installationId},
        options: Options(headers: _clientHeaders),
      );
      final data = Map<String, dynamic>.from((response.data as Map)['data'] as Map);
      await tokens.saveAuthResult(data);
      onAuthResult?.call(data);
    } on DioException catch (error) {
      final apiError = ApiException.from(error);
      if (apiError.isBlocking || apiError.code == 'ACCOUNT_BANNED') onBlocked?.call(apiError);
      if (apiError.status == 401 || apiError.code == 'ACCOUNT_BANNED') {
        onSessionEnded?.call(apiError);
      }
      throw apiError;
    }
  }

  // ── Request helpers (unwrap `{ data }`) ────────────────────────────────

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool public = false,
    bool noStore = false,
    bool cache = true,
    String? idempotencyKey,
    Duration? receiveTimeout,
    String? storeId,
  }) async {
    try {
      final response = await _dio.request<dynamic>(
        path,
        data: body,
        queryParameters: query == null ? null : _cleanQuery(query),
        options: Options(
          method: method,
          extra: {'public': public, 'noStore': noStore, 'cache': cache, 'storeId': ?storeId},
          headers: {'Idempotency-Key': ?idempotencyKey},
          receiveTimeout: receiveTimeout,
        ),
      );
      if (response.statusCode == 204 || response.data == null || response.data == '') return null;
      final data = response.data;
      if (data is Map && data.containsKey('data')) return data['data'];
      return data;
    } catch (error) {
      throw ApiException.from(error);
    }
  }

  Map<String, dynamic> _cleanQuery(Map<String, dynamic> query) {
    final out = <String, dynamic>{};
    query.forEach((key, value) {
      if (value == null) return;
      if (value is String && value.isEmpty) return;
      if (value is List) {
        if (value.isEmpty) return;
        out[key] = value.join(',');
        return;
      }
      out[key] = value.toString();
    });
    return out;
  }

  Future<Json> getJson(String path, {Map<String, dynamic>? query, bool public = false, bool noStore = false, bool cache = true}) async {
    final data = await _send('GET', path, query: query, public: public, noStore: noStore, cache: cache);
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  /// [cache] false reads fresh past the HTTP cache, for a list the store's
  /// change counters don't follow (a party's access log).
  Future<List<Json>> getList(String path, {Map<String, dynamic>? query, bool noStore = false, bool cache = true}) async {
    final data = await _send('GET', path, query: query, noStore: noStore, cache: cache);
    if (data is List) {
      return data.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return const [];
  }

  /// List endpoints keep `meta`, so read the raw envelope.
  Future<PageResult<T>> getPage<T>(
    String path,
    T Function(Json) parse, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.get<dynamic>(path, queryParameters: query == null ? null : _cleanQuery(query));
      return PageResult.fromJson(Map<String, dynamic>.from(response.data as Map), parse);
    } catch (error) {
      throw ApiException.from(error);
    }
  }

  /// [storeId] sends the request to that shop instead of the open one.
  Future<dynamic> post(
    String path, {
    Object? body,
    bool public = false,
    bool noStore = false,
    String? idempotencyKey,
    Duration? receiveTimeout,
    String? storeId,
  }) =>
      _send('POST', path,
          body: body ?? const <String, dynamic>{},
          public: public,
          noStore: noStore,
          idempotencyKey: idempotencyKey,
          receiveTimeout: receiveTimeout,
          storeId: storeId);

  /// POST create with an idempotency key (generated if not provided).
  Future<dynamic> create(String path, Object body, {String? idempotencyKey, bool noStore = false, String? storeId}) =>
      post(path, body: body, idempotencyKey: idempotencyKey ?? newIdempotencyKey(), noStore: noStore, storeId: storeId);

  Future<dynamic> patch(String path, {Object? body, bool noStore = false}) =>
      _send('PATCH', path, body: body ?? const <String, dynamic>{}, noStore: noStore);

  Future<dynamic> put(String path, {Object? body, bool noStore = false}) =>
      _send('PUT', path, body: body ?? const <String, dynamic>{}, noStore: noStore);

  Future<dynamic> delete(String path, {bool noStore = false}) => _send('DELETE', path, noStore: noStore);

  static String newIdempotencyKey() => _uuid.v4();

  /// Public app configuration (minimum version, maintenance, store links).
  Future<Json> getConfig() => getJson('/config', public: true);

  /// Where a public endpoint that answers with a redirect points, without
  /// following it. `GET /app/releases/latest/download?platform=windows` is one:
  /// it redirects to a short-lived link for the Windows installer.
  Future<String> redirectLocation(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query == null ? null : _cleanQuery(query),
        options: Options(
          extra: {'public': true, 'noStore': true, 'cache': false},
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status >= 300 && status < 400,
        ),
      );
      final location = response.headers.value('location');
      if (location == null || location.isEmpty) {
        throw ApiException(code: 'BAD_RESPONSE', message: currentL10n.errServer, status: response.statusCode ?? 0);
      }
      return location;
    } catch (error) {
      throw ApiException.from(error);
    }
  }

  /// `GET /sync`: the store's change counters. With [token] and [wait] it is a
  /// long-poll: the server holds the request until something changes (→ the
  /// new counters) or [wait] seconds pass (→ `null`, nothing changed).
  Future<Json?> pollSync({String? token, int wait = 0, CancelToken? cancelToken}) async {
    try {
      final response = await _dio.get<dynamic>(
        '/sync',
        queryParameters: wait > 0 ? {'wait': '$wait'} : null,
        cancelToken: cancelToken,
        options: Options(
          extra: const {'cache': false, 'offline': false, 'netRetried': true},
          headers: {'If-None-Match': ?token},
          receiveTimeout: Duration(seconds: wait + 20),
        ),
      );
      if (response.statusCode == 304) return null;
      final data = response.data;
      final body = data is Map ? data['data'] : null;
      if (body is! Map || body['token'] is! String) {
        throw ApiException(code: 'BAD_RESPONSE', message: currentL10n.errServer, status: response.statusCode);
      }
      return Map<String, dynamic>.from(body);
    } catch (error) {
      throw ApiException.from(error);
    }
  }

  /// A picked or compressed file as a multipart part: streamed from disk in
  /// the native builds, read into memory in the browser, which has no path.
  static Future<MultipartFile> _multipartFile(XFile file, String filename) async => kIsWeb
      ? MultipartFile.fromBytes(await file.readAsBytes(), filename: filename)
      : MultipartFile.fromFile(file.path, filename: filename);

  /// Multipart upload to /uploads (purpose decides the server folder).
  Future<String> uploadFile(XFile file, {required String purpose}) async {
    final form = FormData.fromMap({
      'purpose': purpose,
      'file': await _multipartFile(file, file.name),
    });
    final data = await _send('POST', '/uploads', body: form, receiveTimeout: const Duration(seconds: 90));
    final json = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    final url = json.strOrNull('url');
    if (url == null) throw ApiException(code: 'UPLOAD_FAILED', message: currentL10n.errUploadFailed);
    return url;
  }

  /// Adds a paper to a saved party (API_CONTRACT 3.4): an NID side ([slot]
  /// `front` or `back`), a page of other papers, or a file field the owner
  /// added. A photo is shrunk before it gets here. Returns the party.
  Future<Json> uploadPartyDocument(String partyId, XFile file, {required String field, String? slot, String? name}) async {
    final form = FormData.fromMap({
      'field': field,
      'slot': ?slot,
      if ((name ?? '').trim().isNotEmpty) 'name': name!.trim(),
      'file': await _multipartFile(file, file.name),
    });
    final data = await _send('POST', '/parties/$partyId/documents', body: form, receiveTimeout: const Duration(seconds: 90));
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  /// A problem report or idea (API_CONTRACT §18), opened as a GitHub issue by
  /// the server. [photos] are already shrunk. Returns the issue number.
  Future<int> sendFeedback({
    required String type,
    required String title,
    required String description,
    required Json context,
    required List<XFile> photos,
  }) async {
    final form = FormData.fromMap({
      'type': type,
      'title': title,
      'description': description,
      'context': jsonEncode(context),
      'photos': [for (final (i, photo) in photos.indexed) await _multipartFile(photo, 'photo-${i + 1}.jpg')],
    });
    final data = await _send('POST', '/feedback', body: form, receiveTimeout: const Duration(seconds: 90));
    return data is Map ? Map<String, dynamic>.from(data).integer('number') : 0;
  }

  /// Photo search (multipart `image`). Returns `[{ item: ItemSummary, score }]`.
  Future<List<Json>> visualSearch(XFile image) async {
    final form = FormData.fromMap({
      'image': await _multipartFile(image, 'search.jpg'),
    });
    final data = await _send('POST', '/items/visual-search', body: form, receiveTimeout: const Duration(seconds: 90));
    if (data is List) return data.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
    return const [];
  }

  /// Photo search from a vector this device already computed
  /// (docs/VISUAL_SEARCH.md, API_CONTRACT `/items/visual-search`).
  ///
  /// The preferred path when the on-device model is installed: it sends a few
  /// kilobytes instead of a photo, asks nothing heavy of the server, and ranks
  /// against every item the catalog has indexed — including products this
  /// device has never displayed, which a local index cannot cover.
  Future<List<Json>> visualSearchByEmbedding(List<double> embedding) async {
    final data = await _send(
      'POST',
      '/items/visual-search',
      body: {'embedding': embedding.toList()},
      receiveTimeout: const Duration(seconds: 30),
    );
    if (data is List) return data.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
    return const [];
  }
}

/// The `Idempotency-Key` for one user action (docs/ARCHITECTURE.md §8).
///
/// Retrying the same body reuses the key, so a save that reached the server
/// but lost its response is replayed instead of creating a duplicate. Editing
/// the form changes the body, which starts a new key (the server would reject
/// the old key with `409 IDEMPOTENCY_MISMATCH`).
class IdempotencyKey {
  String? _key;
  String? _fingerprint;

  String forBody(Object? body) {
    final fingerprint = jsonEncode(body);
    if (_key == null || fingerprint != _fingerprint) {
      _key = ApiClient.newIdempotencyKey();
      _fingerprint = fingerprint;
    }
    return _key!;
  }

  /// Forget the key after a successful save (the next save is a new action).
  void reset() {
    _key = null;
    _fingerprint = null;
  }
}
