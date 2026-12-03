import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../app_platform.dart';
import '../network/api_client.dart';
import 'channels.dart';
import 'deep_links.dart';
import 'firebase_options.dart';

/// Everything to do with push, in one place.
///
/// The app has exactly one of these ([NotificationService]), created by
/// `core/providers.dart`, and it owns the whole lifecycle: starting Firebase,
/// asking for permission, registering the FCM token with the API, showing a
/// notification while the app is in the foreground, and turning a tap into a
/// route.
///
/// Three things it is written to guarantee:
///
/// * **It never breaks the app.** Every entry point swallows its own
///   failures. A shop with no Firebase project, a phone where the user said
///   no, a Play Services install that is broken — all of them end with push
///   off and the rest of the app untouched. There is no state in which a till
///   cannot take a sale because a notification failed.
/// * **One notification, once.** While the app is backgrounded or killed,
///   Android and iOS display the message themselves from FCM's `notification`
///   block, so this class shows nothing. It only draws a notification in the
///   foreground, where the platforms do not.
/// * **A tap always lands somewhere.** The payload carries a web path, which
///   `deep_links.dart` maps to an app route; anything unrecognised opens the
///   notifications list rather than nothing.
///
/// No token is ever logged. `avoid_print` is on, and a registration token is
/// as good as an address: it goes in a request body and nowhere else.

/// What the OS currently allows.
enum PushPermission {
  /// Never asked.
  notRequested,

  /// Allowed.
  granted,

  /// Refused. The app says so once, in Settings, and does not nag.
  denied,

  /// iOS "provisional" — delivered quietly until the user decides.
  provisional,

  /// This build or platform cannot do push at all.
  unavailable,
}

@immutable
class PushStatus {
  const PushStatus({
    this.permission = PushPermission.notRequested,
    this.tokenRegistered = false,
    this.started = false,
  });

  final PushPermission permission;

  /// The server has this installation's current token.
  final bool tokenRegistered;

  /// [NotificationService.start] has run (successfully or not).
  final bool started;

  bool get active => permission == PushPermission.granted || permission == PushPermission.provisional;

  PushStatus copyWith({PushPermission? permission, bool? tokenRegistered, bool? started}) => PushStatus(
        permission: permission ?? this.permission,
        tokenRegistered: tokenRegistered ?? this.tokenRegistered,
        started: started ?? this.started,
      );
}

/// Local-notification ids are an int; a stable hash of the notification id
/// keeps "the same alert" replacing itself instead of stacking up.

int _localIdFor(String key) => key.isEmpty ? 0 : key.hashCode & 0x7fffffff;

/// Handles a message that arrived while the app was not running.
///
/// Must be a top-level function with this annotation: Android spins up a
/// separate Dart isolate for it, with none of the app's state. It deliberately
/// does almost nothing — the message carries a `notification` block, so the
/// system has already drawn it, and anything this isolate wrote would be
/// invisible to the running app anyway. It exists because registering a
/// background handler is what makes a data-carrying message wake the app at
/// all, and because having one makes the "why is nothing happening in the
/// background" question answerable.
@pragma('vm:entry-point')
Future<void> handleBackgroundMessage(RemoteMessage message) async {
  developer.log(
    'Background push: ${message.data['kind'] ?? 'unknown'}',
    name: 'push',
  );
}

class NotificationService {
  NotificationService({
    required this.api,
    FlutterLocalNotificationsPlugin? local,
    @visibleForTesting FirebaseMessaging? messaging,
  })  : _local = local ?? FlutterLocalNotificationsPlugin(),
        _messagingOverride = messaging;

  final ApiClient api;
  final FlutterLocalNotificationsPlugin _local;
  final FirebaseMessaging? _messagingOverride;

  /// How long to wait before asking Firebase again, per attempt.
  ///
  /// Widening, and finite: a phone that cannot reach Google at all should not
  /// spend its battery finding that out every ten seconds.
  static const _registerRetryDelays = [
    Duration(seconds: 15),
    Duration(seconds: 60),
    Duration(minutes: 4),
  ];

  /// How long one `register()` call gets before it is treated as lost.
  ///
  /// Shorter than the first retry delay, so a call that never comes back is
  /// reported rather than sitting silently behind the next attempt.
  static const _registerTimeout = Duration(seconds: 10);

  FirebaseMessaging? _messaging;
  String? _registeredToken;
  Timer? _registerRetry;
  final List<StreamSubscription<Object>> _subscriptions = [];

  PushStatus status = const PushStatus();

  /// Called with the app route a tapped notification should open.
  ///
  /// Set by the app shell. Taps that arrive before it is set are held in
  /// [pendingRoute] — a notification that opened the app from cold arrives
  /// before the router exists.
  void Function(String route, String? storeId)? onOpenRoute;

  /// A notification arrived while the app was in the foreground; the UI
  /// refreshes the bell and its badge.
  void Function(PushPayload payload)? onForegroundMessage;

  /// A tap whose route could not be delivered yet.
  String? pendingRoute;
  String? pendingStoreId;

  /// Whether this build and platform could do push if the user allowed it.
  bool get available => pushSupportedPlatform && firebaseOptions() != null;

  /// Start push for a signed-in user.
  ///
  /// Safe to call repeatedly — on sign-in, on resume, after the user turns
  /// notifications on in settings. The expensive parts happen once.
  Future<PushStatus> start({bool requestPermission = true}) async {
    if (!available) {
      status = status.copyWith(permission: PushPermission.unavailable, started: true);
      return status;
    }

    try {
      await _ensureFirebase();
      await _ensureLocalNotifications();

      final messaging = _messaging;
      if (messaging == null) {
        status = status.copyWith(permission: PushPermission.unavailable, started: true);
        return status;
      }

      final settings = requestPermission
          ? await messaging.requestPermission()
          : await messaging.getNotificationSettings();
      status = status.copyWith(permission: _permissionFrom(settings), started: true);

      if (!status.active) {
        // The user said no. Nothing else is attempted: asking again on every
        // launch is how an app gets its notifications turned off for good.
        return status;
      }

      // On iOS the FCM token is only available once APNs has issued one.
      // A null here is normal on first launch; `onTokenRefresh` follows.
      await _attach(messaging);
      await _registerCurrentToken(messaging);
      await _handleColdStart(messaging);
    } catch (error, stack) {
      // Play Services missing, a bad google-services config, a network that
      // is down: push stays off and the app carries on.
      developer.log('Push start failed', error: error, stackTrace: stack, name: 'push');
      status = status.copyWith(started: true);
    }

    return status;
  }

  /// Ask the OS again, for the "turn on notifications" button in settings.
  Future<PushStatus> requestPermission() => start();

  /// Re-read the permission without prompting (the user may have changed it
  /// in system settings while the app was backgrounded).
  Future<PushStatus> refreshPermission() async {
    if (!available) return status;
    try {
      final messaging = _messaging ?? _messagingOverride;
      if (messaging == null) return status;
      final settings = await messaging.getNotificationSettings();
      final permission = _permissionFrom(settings);
      status = status.copyWith(permission: permission);
      if (status.active && _registeredToken == null) {
        await _registerCurrentToken(messaging);
      }
    } catch (_) {
      // Keep whatever we knew.
    }
    return status;
  }

  /// Hand the token back before signing out.
  ///
  /// Called **while the session is still valid**, so the server can actually
  /// record it: a phone handed back to a shop assistant must stop receiving
  /// the owner's notifications.
  Future<void> unregister() async {
    final token = _registeredToken;
    _registeredToken = null;
    status = status.copyWith(tokenRegistered: false);

    try {
      await api.delete('/auth/devices/current/push-token', noStore: true);
    } catch (error) {
      // Offline, or the session is already gone. The server also clears the
      // tokens when a device is revoked, so this is belt and braces.
      developer.log('Could not clear the push token on the server', name: 'push');
    }

    if (token != null) {
      try {
        await _messaging?.unregister();
      } catch (_) {
        // The next sign-in registers whatever address Firebase then issues.
      }
    }
  }

  /// Stop listening. Called when the provider is disposed.
  Future<void> dispose() async {
    _registerRetry?.cancel();
    _registerRetry = null;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }

  // ── Internals ──────────────────────────────────────────────────────────

  Future<void> _ensureFirebase() async {
    if (_messagingOverride != null) {
      _messaging = _messagingOverride;
      return;
    }
    if (_messaging != null) return;

    final options = firebaseOptions();
    if (options == null) return;

    // The default app, deliberately: `FirebaseMessaging` only ever works
    // against it, so a named app could be initialised and then never used.
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: options);
    }
    _messaging = FirebaseMessaging.instance;

    // Registered here rather than in `main()` because Firebase itself is
    // started after the first frame (docs/ARCHITECTURE.md §13: startup under
    // 1.5s on mid-range Android). The handle is stored natively, so once this
    // has run the OS can wake the app for a message even from cold.
    FirebaseMessaging.onBackgroundMessage(handleBackgroundMessage);
  }

  bool _localReady = false;

  Future<void> _ensureLocalNotifications() async {
    if (_localReady) return;
    _localReady = true;

    await _local.initialize(
      settings: const InitializationSettings(
        // The white My Store mark: the status bar draws only an icon's alpha.
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        // FCM's own `requestPermission` is what asks on iOS, so the plugin
        // must not also prompt: two dialogs for one decision.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: _onLocalTap,
    );

    if (AppPlatform.isAndroid) {
      final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      for (final channel in appNotificationChannels) {
        await android?.createNotificationChannel(channel.toAndroid());
      }
    }

    // iOS: let the system show its own banner in the foreground, so this
    // class never draws a second one over it.
    if (AppPlatform.isIOS) {
      await _messaging?.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    }
  }

  PushPermission _permissionFrom(NotificationSettings settings) {
    switch (settings.authorizationStatus) {
      case AuthorizationStatus.authorized:
        return PushPermission.granted;
      case AuthorizationStatus.provisional:
        return PushPermission.provisional;
      case AuthorizationStatus.denied:
      // The user turned it off and the OS will not ask again; the settings
      // screen sends them to system settings rather than re-prompting.
      case AuthorizationStatus.deniedPermanently:
        return PushPermission.denied;
      case AuthorizationStatus.notDetermined:
        return PushPermission.notRequested;
    }
  }

  Future<void> _attach(FirebaseMessaging messaging) async {
    if (_subscriptions.isNotEmpty) return;

    // The address rotates whenever the OS decides to, and the server must
    // always hold the current one or the notification goes nowhere.
    //
    // Which stream announces a rotation depends on the addressing this build
    // uses; [pushUsesInstallationId] explains why that is fixed at build time.
    // `onRegistered` also carries the *first* address, which is why
    // [_registerCurrentToken] only sends one itself on the token path.
    final rotations = pushUsesInstallationId
        ? messaging.onRegistered
        // ignore: deprecated_member_use
        : messaging.onTokenRefresh;
    _subscriptions.add(rotations.listen((address) => unawaited(_sendToken(address))));

    _subscriptions.add(FirebaseMessaging.onMessage.listen(_onForeground));
    _subscriptions.add(FirebaseMessaging.onMessageOpenedApp.listen(_onOpened));
  }

  /// Ask Firebase for this device's address, and keep asking.
  ///
  /// The answer arrives on a stream (attached first, above) rather than as a
  /// return value, which is also how a later rotation arrives — so there is one
  /// code path for both and no way to end up registered without having told
  /// the server.
  ///
  /// **Why it retries.** Registration needs the internet, and the shop phone
  /// that opens the till at 8am often has no signal yet. Worse, the failure is
  /// usually silent: the call returns fine and the SDK gives up on its own in
  /// the background ("FCM Registration failed. Won't retry"), so the only
  /// evidence is that the stream never fires. Waiting for the next app launch
  /// would mean a shop going a whole day without notifications because of ten
  /// seconds of bad signal at opening time.
  ///
  /// So: ask again, on a widening delay, for as long as the app is open and
  /// still unregistered. [_registerRetryDelays] gives up after a few minutes
  /// rather than polling forever — coming back to the app retries anyway
  /// ([refreshPermission], called when the app is resumed).
  Future<void> _registerCurrentToken(FirebaseMessaging messaging, {int attempt = 0}) async {
    _registerRetry?.cancel();
    _registerRetry = null;

    // The next attempt is armed *before* the call, not after it. Registering
    // crosses a platform channel into Google Play services, and a device that
    // cannot reach it can leave that call pending rather than failing — which
    // would strand the whole ladder on a line that never returns, and with it
    // the rest of [start].
    if (attempt < _registerRetryDelays.length) {
      _registerRetry = Timer(_registerRetryDelays[attempt], () {
        // The stream may have answered while this was waiting.
        if (_registeredToken != null || !status.active) return;
        unawaited(_registerCurrentToken(messaging, attempt: attempt + 1));
      });
    }

    try {
      if (pushUsesInstallationId) {
        // Answers on `onRegistered`, including the first time.
        await messaging.register().timeout(_registerTimeout);
      } else {
        // Deprecated in favour of `register()`, and still the only one of the
        // two that Google Play services will actually complete on the devices
        // this ships to — see [pushUsesInstallationId].
        //
        // This one returns the address instead of announcing it:
        // `onTokenRefresh` fires only on a later rotation, never for the first
        // token, so ignoring the return value here would mean never telling
        // the server anything.
        // ignore: deprecated_member_use
        final token = await messaging.getToken().timeout(_registerTimeout);
        if (token != null) await _sendToken(token);
      }
    } catch (error) {
      // Expected and recoverable: no network yet, or on iOS an APNs token that
      // has not been issued on a first launch. Not expected and *not*
      // recoverable: the two addressing APIs disable each other, so a build
      // whose native flag disagrees with [pushUsesInstallationId] throws "API
      // disabled" here every time, and no retry can help it.
      developer.log(
        'Could not register with Firebase Cloud Messaging',
        error: error,
        name: 'push',
      );
    }
  }

  /// Tell the server where to reach this installation.
  ///
  /// The address is either a Firebase Installation ID or a classic FCM
  /// registration token, which the server has to send to differently — so
  /// [pushProviderName] goes with it and says which. The field is called
  /// `token` on both sides whichever it is.
  ///
  /// A PUT, and idempotent on the server, so calling it again on every launch
  /// costs one request and keeps `lastSeenAt` fresh. The locale and zone go
  /// with it: they are what let a scheduled notification arrive in the right
  /// language at the right local hour.
  Future<void> _sendToken(String token) async {
    if (token == _registeredToken) return;
    try {
      await api.put('/auth/devices/current/push-token', body: {
        'token': token,
        'provider': pushProviderName,
        'locale': api.language,
        // Left out rather than sent as null — which is almost always, on
        // Android. The server reads an absent zone as "use the store's"; a
        // null is a different thing for it to validate, and getting that
        // wrong costs the device every notification it was ever going to get.
        'timezone': ?_localTimezone(),
      });
      _registeredToken = token;
      status = status.copyWith(tokenRegistered: true);
      _registerRetry?.cancel();
      _registerRetry = null;
    } catch (error) {
      // Offline: the next launch or token refresh tries again.
      status = status.copyWith(tokenRegistered: false);
      developer.log('Could not register for push', name: 'push');
    }
  }

  /// The device's IANA zone name, when the platform gives one.
  ///
  /// Usually it does not. `DateTime.timeZoneName` is whatever the platform
  /// calls the zone, and on Android that is an offset or an abbreviation
  /// (`+06`, `BST`) that no server can resolve to a zone — so anything not
  /// obviously a zone name is dropped here and the store's own zone decides
  /// when a scheduled notification goes out. That is the right answer for a
  /// shop whose staff are all in one place; a travelling user would need a
  /// real zone-name plugin.
  String? _localTimezone() {
    final name = DateTime.now().timeZoneName;
    return name.contains('/') ? name : null;
  }

  Future<void> _handleColdStart(FirebaseMessaging messaging) async {
    final initial = await messaging.getInitialMessage();
    if (initial != null) _onOpened(initial);
  }

  /// A message arrived with the app on screen.
  ///
  /// The platforms do not display anything in this state, so the app does —
  /// through the local plugin, in the channel the kind belongs to, with the
  /// payload attached so a tap routes the same way as any other.
  void _onForeground(RemoteMessage message) {
    if (!PushPayload.looksLikeOurs(message.data)) return;
    final payload = PushPayload.fromData(message.data);
    onForegroundMessage?.call(payload);

    if (!AppPlatform.isAndroid) return;

    final notification = message.notification;
    final title = notification?.title ?? '';
    final body = notification?.body ?? '';
    if (title.isEmpty && body.isEmpty) return;

    final channel = channelForKind(payload.kind);
    unawaited(_local.show(
      id: _localIdFor(payload.notificationId.isEmpty ? '${payload.kind}:$title' : payload.notificationId),
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: channel.importance,
          priority: channel.importance == Importance.high ? Priority.high : Priority.defaultPriority,
        ),
      ),
      payload: jsonEncode(payload.toJson()),
    ).catchError((Object error) {
      developer.log('Could not show a notification', name: 'push');
    }));
  }

  /// A notification the system drew was tapped.
  void _onOpened(RemoteMessage message) {
    if (!PushPayload.looksLikeOurs(message.data)) return;
    _route(PushPayload.fromData(message.data));
  }

  /// One the app drew itself was tapped.
  void _onLocalTap(NotificationResponse response) {
    final raw = response.payload;
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) _route(PushPayload.fromData(decoded));
    } catch (_) {
      // A payload we cannot read: open the list rather than nothing.
      _route(const PushPayload(notificationId: '', storeId: '', kind: 'custom'));
    }
  }

  /// Route a payload as a tap would.
  ///
  /// Exposed so the cold-start path — a tap that arrives before the router
  /// exists — is a test rather than a thing discovered by tapping a
  /// notification on a killed app.
  @visibleForTesting
  void handlePayload(PushPayload payload) => _route(payload);

  void _route(PushPayload payload) {
    final route = payload.appRoute();
    final storeId = payload.storeId.isEmpty ? null : payload.storeId;
    final handler = onOpenRoute;
    if (handler == null) {
      // Opened from cold: the router does not exist yet. The shell picks this
      // up as soon as it does.
      pendingRoute = route;
      pendingStoreId = storeId;
      return;
    }
    handler(route, storeId);
  }

  /// Hand over anything that arrived before the router was listening.
  void flushPending() {
    final route = pendingRoute;
    if (route == null) return;
    final storeId = pendingStoreId;
    pendingRoute = null;
    pendingStoreId = null;
    onOpenRoute?.call(route, storeId);
  }
}
