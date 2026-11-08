# Push notifications

What the app does with a notification, and what has to be set up before it can.
The server side — scheduling, SMS, the admin dashboard — is
`../store-management/docs/mobile-api/NOTIFICATIONS.md`; the endpoints are
API_CONTRACT §13.

---

## 1. The shape of it

```
lib/core/notifications/
  firebase_options.dart    client config from --dart-define; null = push off
  channels.dart            the Android channels, matching the server's ids
  deep_links.dart          web path → app route, and the push payload
  notification_service.dart   the whole lifecycle, in one class
  push_controller.dart     the Riverpod layer: start, route, refresh
lib/features/notifications/
  notifications_screen.dart           the bell (existing)
  notification_detail_screen.dart     one notification (existing)
  notification_settings_screen.dart   this member's switches
```

`NotificationService` is created once (`notificationServiceProvider`, in
`core/providers.dart`, beside the API client it needs). `PushController`
(`pushProvider`) starts it when a signed-in session with a store appears, and
`app.dart` keeps it alive and refreshes the permission on resume.

## 2. Three rules it is built on

**It never breaks the app.** Every entry point swallows its own failures. No
Firebase project, a phone where the user said no, a broken Play Services
install, a desktop build — all of them end with push off and nothing else
affected. There is no state in which a till cannot take a sale because a
notification failed.

**One notification, once.** While the app is backgrounded or killed, Android
and iOS draw the message themselves from FCM's `notification` block, so the app
shows nothing. It only draws a notification in the foreground, where the
platforms do not — and on iOS not even then, because the system shows its own
banner there.

**A tap always lands somewhere.** The payload carries a *web* path, because the
server writes one notification for the dashboard and the app alike;
`deep_links.dart` maps it (docs/ARCHITECTURE.md §10). Anything unrecognised
opens the notifications list rather than nothing. A tap that opened the app
from cold arrives before the router exists, so it is held in `pendingRoute` and
flushed when the controller starts.

A notification about **another store** this user is a member of switches store
first and then navigates. One about a store they are *not* in opens the list:
the deep link would be refused anyway, and silently switching someone's store
on a message they cannot read is worse than doing nothing.

## 3. Permission

Asked for **once**, on the first ready session. After that the only thing that
asks again is the button on the settings screen — a prompt on every launch is
how an app gets its notifications turned off for good.

The settings screen shows one of four states and the one thing that helps:

| State | What it offers |
| --- | --- |
| Never asked | "Turn on", which shows the OS prompt |
| Allowed | Says so, and whether this phone is registered yet |
| Refused | Says it is in the phone's own Settings now. The OS refuses a second prompt, and a button that silently does nothing is worse than none |
| Unavailable | Says why: this build has no Firebase project, or this platform has no FCM client |

A kind the **owner** has turned off for the whole store is shown as
unavailable rather than as this person's choice, because otherwise the switch
would lie.

## 4. The token

Registered with `PUT /auth/devices/current/push-token` on every launch and
whenever Firebase rotates the address — the endpoint is idempotent, so that
costs one request and keeps `lastSeenAt` fresh. The app sends its language and,
where the platform gives a real IANA zone name, its time zone: those are what
let a scheduled notification arrive in the right language at the right local
hour.

`DELETE` on the same path runs on sign-out, **before** the session is
invalidated, so the server can actually record it. A phone handed back to a
shop assistant stops receiving the owner's notifications.

### Which address, and why it is a build-time choice

Firebase offers two addressing schemes and **they disable each other**:

| Scheme | Asked for with | Arrives on | Sent to FCM as |
| --- | --- | --- | --- |
| Installation ID | `register()` | `onRegistered` | `fid` |
| Registration token | `getToken()` (deprecated) | returned, then `onTokenRefresh` for rotations | `token` |

The switch is a native manifest flag, not a Dart one —
`firebase_messaging_installation_id_enabled` in `AndroidManifest.xml`,
`FirebaseMessagingInstallationIdEnabled` in `ios/Runner/Info.plist`. With it on,
`getToken()` throws "API disabled"; with it off, `register()` does. So a build
does one or the other and there is no runtime fallback.
`pushUsesInstallationId` in `lib/core/notifications/firebase_options.dart` is
the Dart half of that switch and **must agree with both native flags** — a
build where they disagree registers nothing and goes quiet with no visible
error. The app tells the server which it used (`provider`), and the server
addresses each device by what that device actually registered, so a mixed fleet
during an app rollout is fine.

It is currently the **registration token**. The Installation ID is where
Firebase is going, but on the devices tested here `register()` reaches the
network and comes back "FCM Registration failed" — `onRegistered` never fires,
so the shop simply gets nothing — while the token path registers first time. A
deprecated API that delivers beats a current one that does not. Flip all three
flags together when that changes.

The field is called `token` on both sides whichever scheme is in use.

No token is ever logged. `avoid_print` is on and a registration address is as
good as a phone number: it goes in a request body and nowhere else.

## 5. Channels

`channels.dart` creates one Android channel per group of kinds, with ids
matching the server's `kindProfile().channelId`. A channel is the unit Android
gives the **user** control over — once created, its importance and sound are
theirs to change — so the split matters: one channel for everything would mean
silencing a sales report also silences "a customer owes you money today".

| Channel | Importance | For |
| --- | --- | --- |
| `payments` | High | Money and dues |
| `orders` | High | Online orders |
| `account` | High | Subscription and account |
| `stock` | Default | Reorder-level alerts |
| `warranty` | Default | Claims and handovers |
| `reports` | Low | Daily and weekly summaries |
| `general` | Default | Notices, and anything this build has not been taught |

A kind the server adds later falls back to `general`, so a server deploy never
needs a matching app release.

## 6. Setting it up

### The build

Firebase **client** config comes from `env/*.json`, like everything else
(`lib/core/config/env.dart`), rather than from a bundled
`google-services.json`:

```jsonc
"FIREBASE_API_KEY": "AIza…",
"FIREBASE_APP_ID": "1:1234567890:android:abcdef",
"FIREBASE_PROJECT_ID": "my-store-12345",
"FIREBASE_SENDER_ID": "1234567890",
"FIREBASE_STORAGE_BUCKET": "",            // optional
"FIREBASE_IOS_API_KEY": "",               // only when iOS is its own Firebase app
"FIREBASE_IOS_APP_ID": "",
"FIREBASE_IOS_BUNDLE_ID": ""
```

Two reasons. A build with no Firebase project still compiles and runs, which is
what makes this safe to ship before the project exists. And dev, staging and
production differ by a file rather than by which `google-services.json` was
last copied in.

**None of it is secret.** These are the values the Firebase console prints in
its "Your apps" panel: they name the project, they do not authorise sending.
The credential that *can* send is a service account that never leaves the
server.

Values come from Firebase console → Project settings → Your apps. For Android
read them out of `google-services.json` (`api_key.current_key`,
`client_info.mobilesdk_app_id`, `project_info.project_number`); you do not need
to add the file to the repo.

### Android

Already in the repo: `POST_NOTIFICATIONS`, the default-channel meta-data, and
core library desugaring (which `flutter_local_notifications` requires). The
`google-services` Gradle plugin is deliberately **not** applied — the app
passes `FirebaseOptions` explicitly, so there is no `google-services.json` to
place.

### iOS (remaining manual work)

1. An APNs authentication key (.p8) uploaded to Firebase → Project settings →
   Cloud Messaging.
2. Push Notifications and Background Modes → Remote notifications, in the
   Xcode capabilities.
3. `FirebaseOptions` needs the iOS app id and bundle id if iOS is registered as
   its own Firebase app.

Until that is done, iOS builds behave exactly like a build with no Firebase
project: the bell works, push does not.

### Custom sounds

Every channel uses the system notification sound. To give one its own: add the
file as `android/app/src/main/res/raw/<name>.mp3` and `<name>.caf` to the iOS
bundle, then pass `sound` in `PushMessage` on the server
(`lib/services/push/fcm.ts`). Android ties a sound to a channel at creation
time, so changing one for a channel that already exists on a phone needs a new
channel id.

## 7. Testing it

`test/notifications_test.dart` covers the parts that are testable without a
device: payload parsing (including truncated, foreign and non-string
payloads), the route fallbacks, the channel map against the server's kind list,
the cold-start pending route, and the settings screen in each of its states.

A real end-to-end check needs a device and a Firebase project:

1. Sign in, open **More → Notifications settings**, turn notifications on.
2. `GET /api/mobile/v1/auth/devices` on the server should show the device; the
   store dashboard's Notifications page should count one registered phone.
3. From the dashboard, **Write to staff**. With the app in the foreground the
   notification is drawn by the app; backgrounded, by the system; killed, by the
   system, and the tap opens the app on the right screen.
4. Turn a kind off in the app, send that kind, and check the dashboard records
   the delivery as `skipped` with reason `preferences_off`.

## 8. Known limitations

* **No push on desktop.** `firebase_messaging` has no Windows, macOS or Linux
  client. Those builds show notifications in the bell only, and the settings
  screen says so.
* **"Accepted" is not "displayed".** The dashboard reports what FCM accepted.
  No push service reports more than that.
* **iOS needs the APNs key** before anything arrives, and a simulator never
  receives push at all.
