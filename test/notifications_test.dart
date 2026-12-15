// Push notifications (docs/NOTIFICATIONS.md, API_CONTRACT §13).
//
// Three things are worth pinning here, because none of them is visible by
// reading the code:
//
//  * **A tap always lands somewhere.** The payload is built by the server and
//    travels through Google's servers, so it can arrive truncated, stale or
//    from something that is not us at all. Every one of those cases must end
//    on a screen rather than in an exception.
//  * **The payload carries no customer.** The in-app row holds the name and
//    the amount; the push carries ids and a route. A regression here is a
//    privacy leak that no screen would show.
//  * **Push being unavailable is a normal state.** No Firebase project, a
//    desktop build, a user who said no — the settings screen has to say which
//    one it is and offer the one thing that helps.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/config/env.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/network/http_cache.dart';
import 'package:store_management_app/core/notifications/channels.dart';
import 'package:store_management_app/core/notifications/deep_links.dart';
import 'package:store_management_app/core/notifications/firebase_options.dart';
import 'package:store_management_app/core/notifications/notification_service.dart';
import 'package:store_management_app/features/notifications/notification_settings_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/harness.dart';

Map<String, Object> _prefs({
  bool push = true,
  Map<String, Object> kinds = const {},
  bool storeEnabled = true,
  Map<String, Object> storeKinds = const {},
  bool pushAvailable = true,
  bool schedulesAvailable = true,
}) =>
    {
      'data': {
        'preferences': {
          'push': push,
          'inapp': true,
          'kinds': kinds,
          'quietHours': {'enabled': false, 'start': '22:00', 'end': '07:00'},
          'timezone': 'Asia/Dhaka',
          'language': 'en',
        },
        'store': {'enabled': storeEnabled, 'kinds': storeKinds, 'customerSms': false},
        'kinds': NotificationPrefsView.defaultKinds,
        'capabilities': {'push': pushAvailable, 'schedules': schedulesAvailable},
      },
    };

Future<void> _pump(WidgetTester tester, Widget screen, List<Object> overrides) async {
  tester.view.physicalSize = const Size(412, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return Material(child: child!);
        },
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('a push payload', () {
    test('reads what the server sends', () {
      final payload = PushPayload.fromData(const {
        'notificationId': '0123456789abcdef01234567',
        'storeId': 'aaaaaaaaaaaaaaaaaaaaaaaa',
        'kind': 'payment_reminder',
        'route': '/sales/0123456789abcdef01234567',
        'source': 'store-management',
        'saleId': '0123456789abcdef01234567',
      });

      expect(payload.kind, 'payment_reminder');
      expect(payload.appRoute(), '/sales/0123456789abcdef01234567');
      // Anything the server attached beyond the known keys is kept as extras.
      expect(payload.extra, {'saleId': '0123456789abcdef01234567'});
    });

    test('survives a payload with almost nothing in it', () {
      final payload = PushPayload.fromData(const {'notificationId': 'abc'});
      expect(payload.kind, 'custom');
      expect(payload.storeId, '');
      // No route: the notification itself is the destination.
      expect(payload.appRoute(), '/notifications/abc');
    });

    test('falls back to the list when there is nothing to open', () {
      expect(PushPayload.fromData(const {}).appRoute(), '/notifications');
      // A web path this build has no screen for is not a dead tap either.
      expect(
        PushPayload.fromData(const {'route': '/some/page/the/app/lacks'}).appRoute(),
        '/notifications',
      );
    });

    test('coerces non-string values rather than throwing', () {
      // FCM only moves strings, but a console test message or a future server
      // version can still hand us a number.
      final payload = PushPayload.fromData(const {'notificationId': 123, 'kind': 'low_stock', 'lowCount': 4});
      expect(payload.notificationId, '123');
      expect(payload.extra['lowCount'], '4');
    });

    test('ignores a message that is not ours', () {
      // A console test, or another app sharing the sender id.
      expect(PushPayload.looksLikeOurs(const {'hello': 'world'}), isFalse);
      expect(PushPayload.looksLikeOurs(const {'source': 'store-management'}), isTrue);
      expect(PushPayload.looksLikeOurs(const {'notificationId': 'abc'}), isTrue);
    });

    test('never carries a customer into the payload it round-trips', () {
      final payload = PushPayload.fromData(const {
        'notificationId': 'n1',
        'storeId': 's1',
        'kind': 'payment_reminder',
        'route': '/sales/0123456789abcdef01234567',
      });
      final encoded = payload.toJson().toString();
      expect(encoded.contains('Rahim'), isFalse);
      // Only ids and a route, which is all the server puts there.
      expect(payload.toJson().keys, containsAll(['notificationId', 'storeId', 'kind', 'route']));
    });
  });

  group('the notification service', () {
    NotificationService service() => NotificationService(
          api: ApiClient(tokens: TokenStore(), device: device, cache: HttpCache(directory: () async => throw const FileSystemException('memory only'))),
        );

    test('is unavailable without a Firebase project, rather than half-on', () {
      final push = service();
      expect(push.available, isFalse);
      // Nothing is attempted, so nothing can fail: no platform channel is
      // touched and the status says why.
      expect(push.status.started, isFalse);
    });

    test('holds a tap that arrives before the router exists', () {
      final push = service();
      push.handlePayload(PushPayload.fromData(const {
        'notificationId': 'n1',
        'storeId': 's1',
        'kind': 'payment_reminder',
        'route': '/sales/0123456789abcdef01234567',
      }));

      // Opened from cold: there is nowhere to send it yet.
      expect(push.pendingRoute, '/sales/0123456789abcdef01234567');
      expect(push.pendingStoreId, 's1');

      final opened = <(String, String?)>[];
      push.onOpenRoute = (route, storeId) => opened.add((route, storeId));
      push.flushPending();

      expect(opened, [('/sales/0123456789abcdef01234567', 's1')]);
      // Delivered once, not on every later flush.
      push.flushPending();
      expect(opened, hasLength(1));
    });

    test('routes straight through once the router is listening', () {
      final push = service();
      final opened = <String>[];
      push.onOpenRoute = (route, _) => opened.add(route);

      push.handlePayload(PushPayload.fromData(const {'notificationId': 'n2', 'kind': 'low_stock'}));

      expect(push.pendingRoute, isNull);
      expect(opened, ['/notifications/n2']);
    });

    test('starting without Firebase reports unavailable and touches nothing', () async {
      final push = service();
      final status = await push.start();
      expect(status.permission, PushPermission.unavailable);
      expect(status.started, isTrue);
      expect(status.tokenRegistered, isFalse);
    });
  });

  group('deep links', () {
    test('maps the web paths a notification can carry', () {
      expect(appRouteForWebLink('/sales/0123456789abcdef01234567'), '/sales/0123456789abcdef01234567');
      expect(appRouteForWebLink('/items/products/0123456789abcdef01234567'), '/items/0123456789abcdef01234567');
      expect(appRouteForWebLink('/online-orders/0123456789abcdef01234567'), '/online-orders/0123456789abcdef01234567');
      expect(appRouteForWebLink('/reports'), '/reports');
      // Every link to the bare products list is a low-stock alert for more
      // than one item, so it opens the list of what needs restocking.
      expect(appRouteForWebLink('/items/products'), '/items/stock/restock');
      expect(appRouteForWebLink('/items/services'), '/items');
      expect(appRouteForWebLink(null), isNull);
      expect(appRouteForWebLink('/nothing/here'), isNull);
    });

    test('keeps the days a report summary counted', () {
      // The figures in a daily or monthly summary are for a particular range.
      // Drop it and the screen opens on this month instead, showing different
      // numbers from the message that was just tapped.
      expect(
        appRouteForWebLink('/reports?from=2026-10-01&to=2026-10-31'),
        '/reports?from=2026-10-01&to=2026-10-31',
      );
    });

    test('ignores a range it cannot trust', () {
      // The link is written by the server but travels through FCM, so a date
      // is checked rather than passed straight into an API query.
      expect(appRouteForWebLink('/reports?from=yesterday&to=today'), '/reports');
      expect(appRouteForWebLink('/reports?from=2026-10-01'), '/reports');
      expect(appRouteForWebLink("/reports?from=2026-10-01'&to=2026-10-31"), '/reports');
    });
  });

  group('notification channels', () {
    test('every kind the server knows lands in a real channel', () {
      // The ids are the server's own (`lib/notifications/kinds.ts`); a kind
      // whose channel does not exist would be a silent notification.
      for (final kind in NotificationPrefsView.defaultKinds) {
        final channel = channelForKind(kind);
        expect(appNotificationChannels.map((one) => one.id), contains(channel.id), reason: kind);
      }
    });

    test('money and orders interrupt; summaries do not', () {
      expect(channelForKind('payment_reminder').importance, Importance.high);
      expect(channelForKind('order_status').importance, Importance.high);
      expect(channelForKind('daily_report').importance, Importance.low);
    });

    test('a kind this build has not been taught still shows', () {
      // A server deploy that adds a kind must not need an app release.
      expect(channelForKind('something_new_entirely').id, fallbackChannel.id);
      expect(channelById(null).id, fallbackChannel.id);
    });
  });

  group('firebase configuration', () {
    test('is off when the build carries none', () {
      // `flutter test` runs with no dart-defines, which is exactly the state a
      // build without a Firebase project is in: push must simply be absent.
      expect(Env.pushConfigured, isFalse);
      expect(firebaseOptions(), isNull);
    });
  });

  group('preferences', () {
    test('round-trip through the API shape', () {
      final view = NotificationPrefsView.fromJson(
        (_prefs(push: false, kinds: const {'low_stock': false}, storeKinds: const {'daily_report': false})['data']
            as Map)
            .cast<String, dynamic>(),
      );

      expect(view.preferences.push, isFalse);
      expect(view.preferences.wants('low_stock'), isFalse);
      // A kind nobody has an opinion about defaults to on.
      expect(view.preferences.wants('payment_reminder'), isTrue);
      // The owner's switch sits above the member's.
      expect(view.storeAllows('daily_report'), isFalse);
      expect(view.storeAllows('payment_reminder'), isTrue);

      final json = view.preferences.toJson();
      expect(json['push'], false);
      expect((json['kinds']! as Map)['low_stock'], false);
      expect((json['quietHours']! as Map)['start'], '22:00');
    });

    test('an empty record is all defaults', () {
      const prefs = NotificationPrefs();
      expect(prefs.push, isTrue);
      expect(prefs.wants('anything'), isTrue);
      expect(prefs.quietHoursEnabled, isFalse);
    });

    test("reads the owner's low-stock wait, 15 minutes when not set", () {
      final data = (_prefs()['data']! as Map).cast<String, dynamic>();
      expect(NotificationPrefsView.fromJson(data).lowStockDelayMinutes, 15);
      final store = {...(data['store'] as Map).cast<String, dynamic>(), 'lowStockDelayMinutes': 30};
      expect(NotificationPrefsView.fromJson({...data, 'store': store}).lowStockDelayMinutes, 30);
    });

    test('a store with notifications off blocks every kind', () {
      final view = NotificationPrefsView.fromJson(
        (_prefs(storeEnabled: false)['data']! as Map).cast<String, dynamic>(),
      );
      expect(view.storeAllows('payment_reminder'), isFalse);
    });
  });

  group('the notification settings screen', () {
    testWidgets('says push is unavailable instead of offering a dead switch', (tester) async {
      // No Firebase in a test build, so this is the real unavailable path.
      final base = await baseOverrides({'/notifications/preferences': (_) => _prefs()});
      await _pump(tester, const NotificationSettingsScreen(), base);

      expect(find.text('Notifications are not available'), findsOneWidget);
      final toggle = tester.widget<Switch>(
        find.descendant(
          of: find.ancestor(of: find.text('Notify my phone'), matching: find.byType(ListTile)),
          matching: find.byType(Switch),
        ),
      );
      expect(toggle.onChanged, isNull);
    });

    testWidgets('shows a switch per kind, and the store overriding one', (tester) async {
      final base = await baseOverrides({
        '/notifications/preferences': (_) => _prefs(storeKinds: const {'daily_report': false}),
      });
      await _pump(tester, const NotificationSettingsScreen(), base);

      expect(find.text('Payments due'), findsOneWidget);
      expect(find.text('Low stock'), findsOneWidget);
      // The one the owner turned off says so, and cannot be changed here.
      expect(find.text('Turned off for the whole store'), findsOneWidget);
      final dailyToggle = tester.widget<Switch>(
        find.descendant(
          of: find.ancestor(of: find.text('Daily summary'), matching: find.byType(ListTile)),
          matching: find.byType(Switch),
        ),
      );
      expect(dailyToggle.onChanged, isNull);
      expect(dailyToggle.value, isFalse);
    });

    testWidgets('warns when the whole store has notifications off', (tester) async {
      final base = await baseOverrides({
        '/notifications/preferences': (_) => _prefs(storeEnabled: false),
      });
      await _pump(tester, const NotificationSettingsScreen(), base);
      expect(find.text('Turned off for this store'), findsOneWidget);
    });

    testWidgets('warns when the server has no scheduler', (tester) async {
      final base = await baseOverrides({
        '/notifications/preferences': (_) => _prefs(schedulesAvailable: false),
      });
      await _pump(tester, const NotificationSettingsScreen(), base);
      expect(find.text('Reminders are not running'), findsOneWidget);
    });

    testWidgets('saves only when something changed', (tester) async {
      final saved = <Map<String, dynamic>>[];
      final base = await baseOverrides({
        '/notifications/preferences': (options) {
          if (options.method == 'PUT') {
            saved.add(Map<String, dynamic>.from(options.data as Map));
            return {'data': {'preferences': options.data}};
          }
          return _prefs();
        },
      });
      await _pump(tester, const NotificationSettingsScreen(), base);

      final save = find.widgetWithText(FilledButton, 'Save settings');
      expect(save, findsOneWidget);
      // Nothing edited yet: the button is there but does nothing.
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.tap(find.descendant(
        of: find.ancestor(of: find.text('Low stock'), matching: find.byType(ListTile)),
        matching: find.byType(Switch),
      ));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);

      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(saved, hasLength(1));
      expect((saved.single['kinds']! as Map)['low_stock'], false);
    });

    testWidgets('offers quiet hours only once they are switched on', (tester) async {
      final base = await baseOverrides({'/notifications/preferences': (_) => _prefs()});
      await _pump(tester, const NotificationSettingsScreen(), base);

      expect(find.text('From'), findsNothing);
      await tester.tap(find.descendant(
        of: find.ancestor(of: find.text('Hold alerts overnight'), matching: find.byType(ListTile)),
        matching: find.byType(Switch),
      ));
      await tester.pumpAndSettle();

      expect(find.text('From'), findsOneWidget);
      expect(find.text('22:00'), findsOneWidget);
      expect(find.text('07:00'), findsOneWidget);
    });
  });
}
