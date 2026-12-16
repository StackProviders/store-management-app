# Architecture

## 0. As built (differences from the plan below)

The sections below describe the target design. The shipped code keeps every
principle but takes simpler routes in a few places:

| Plan | As built | Why |
| --- | --- | --- |
| Drift (SQLite) per-store DB + FTS5 | `core/catalog.dart`: the `/catalog/sync` delta result kept in memory and persisted as `catalog_<storeId>.json`; token search in Dart that also matches across scripts (`core/utils/search_text.dart`: each word gets a rough romanization and its consonant skeleton, so "ফ্যান" finds "Fan" and "samsung" finds "স্যামসাং"), forgives a typo or two and a missing space, and reads Bangla digits | No codegen step; a shop catalog (thousands of items) searches in milliseconds in memory |
| freezed DTOs, `features/<x>/{data,application,presentation}` | Hand-written models in `core/models/models.dart` with lenient JSON readers; one screens file per feature | Same contract, much less boilerplate |
| Interceptor chain (§4) | One `ApiClient` with an interceptor that adds headers, refreshes single-flight (proactive + on 401), retries reads once, and reports blocking errors | Same behaviour in one place |
| `IdempotencyInterceptor` | `IdempotencyKey.forBody(body)` per form: same body → same key; edited body → new key | Retries replay instead of duplicating; edits never hit `409 IDEMPOTENCY_MISMATCH` |
| `SessionController` `restoring`/`locked` states | `SessionStatus` (signedOut / needsStore / ready) + `appLockProvider` + `appGateProvider` (`/config`: upgrade, maintenance, ban); `appRedirect()` in `app/router.dart` combines them | Each concern testable on its own |
| Drafts for long forms | POS cart autosaves to `draft.pos.<storeId>`; every form asks "Discard changes?" (`UnsavedChangesGuard`) | The POS is where an app kill costs money |

Added beyond the plan: global search (`/search`), hardware (USB/Bluetooth)
barcode scanners on POS / Items / Price checker (`HardwareScanListener`),
party statements and payment receipts as PDFs, due-reminder SMS
(`features/sms/`, docs/FEATURES.md §17), and a full Bangla translation
with Bangla digits.

**Push notifications** (`core/notifications/` + the settings screen in
`features/notifications/`, docs/NOTIFICATIONS.md): FCM, one
`NotificationService` that owns the whole lifecycle, and a per-member
preference screen. The Firebase *client* config comes from `env/*.json` like
every other per-environment value rather than from a bundled
`google-services.json`, so a build with no Firebase project still compiles and
simply has push off. The deep-link map moved from the notifications feature
into `core/notifications/deep_links.dart`, because a tap on a killed app is
routed before any screen exists; `features/notifications/notifications_screen.dart`
re-exports `appRouteForWebLink` so its old import sites still work.

**On-device visual search** (`core/visual_search/` + `features/visual_search/`,
docs/VISUAL_SEARCH.md): an optional ONNX model the shop downloads on request,
and a per-store vector index of product photos, so "find by photo" runs on the
phone and offline. It follows the same split as in-app updates (engine in
`core/`, sheet in `features/`) and the same file-based local storage as the
catalog cache: packed float32 vectors plus a small JSON index per store, not a
database. Nothing about it runs until the user opens photo search. The live
camera adds three plain-Dart parts, testable without a camera or a model:
`camera_frame.dart` (a frame to a tensor), `live_recognizer.dart` (when it may
say it knows) and `look_index.dart` (the shop's vectors from the server); the
`camera` package is only touched in `live_camera.dart`.

## 1. Principles

1. **The server owns business rules.** Totals, stock, serials, invoice numbers and permissions are decided by `/api/mobile/v1`. The app shows previews and validates early, but never trusts its own math for persistence.
2. **Feature-first modules.** Each feature folder has its own data, state and UI, and features talk to each other only through providers in `core/` or a feature's public `application/` providers.
3. **Permission-aware everywhere.** UI, routes and quick actions are filtered by `can(resource, action)` from the `StoreContext` returned by `GET /stores/current`.
4. **Fast by default.** Local cache first (Drift), network refresh second, optimistic updates for small mutations, one request per screen.
5. **Desktop-ready.** Layouts adapt by width (compact / medium / expanded), not by platform checks.

## 2. Folder layout

```
lib/
  main.dart                         # bootstrap(): env, FlutterError/PlatformDispatcher handlers, ProviderScope
  app/
    app.dart                        # MaterialApp.router (theme, l10n, router)
    router/
      router.dart                   # GoRouter + redirect (session state, store, permissions)
      routes.dart                   # typed route names/paths
      deep_links.dart               # web path → app route mapping (notifications, invitations)
    shell/
      app_shell.dart                # StatefulShellRoute scaffold: NavigationBar (phone) / NavigationRail (tablet, desktop)
      quick_actions_sheet.dart      # global FAB "+" sheet
      app_shortcuts.dart            # quick_actions (app-icon long-press)
    theme/
      app_theme.dart  color_tokens.dart  typography.dart  spacing.dart
  core/
    config/env.dart                 # String.fromEnvironment(...) wrappers
    network/
      api_client.dart               # Dio factory, base options, timeouts
      interceptors/                 # auth, store, app_version, idempotency, refresh (QueuedInterceptor), retry, logging
      api_envelope.dart             # {data, meta} / {error} parsing, Paginated<T>
      app_failure.dart              # sealed failures: Network, Timeout, Unauthenticated, Forbidden, NotFound, Conflict, Validation(fieldErrors), RateLimited, UpgradeRequired, Server
    auth/
      session_controller.dart       # state machine (§5)
      token_store.dart              # flutter_secure_storage wrapper (access, refresh, deviceId, installationId)
      app_lock_controller.dart      # biometric / PIN, background timer
    store/
      store_context.dart            # StoreContext model + can(), canViewPurchasePrice
      store_controller.dart         # active store, switching, cache partitioning
    db/
      app_database.dart             # Drift DB (one file per store: store_<id>.sqlite)
      tables/                       # items, categories, units, parties, sync_state, outbox
      catalog_sync.dart             # /catalog/sync delta algorithm (§7)
    l10n/                           # ARB files (app_en.arb, app_bn.arb) + generated
    utils/                          # money.dart (BDT int), dates.dart (Asia/Dhaka), debounce, validators
    widgets/                        # design system: AppScaffold, AppCard, MoneyText, StatusChip, EmptyState,
                                    # ErrorView, SkeletonList, SearchField, ScannerSheet, PermissionGate, ConfirmSheet…
    pdf/                            # invoice / receipt / statement builders (pdf package), shared fonts (Noto Sans Bengali)
    scanning/                       # mobile_scanner wrapper: single + continuous modes, beep/haptic
  features/
    auth/          onboarding, sign-in (OTP, Google), store picker, invitations
    home/          dashboard + seller home + quick actions grid
    items/         products, services, item form, serial manager, stock adjustment, visual search
    categories/    units/    item_settings/
    parties/       list, detail + timeline, form
    sales/         list, POS form, detail, invoice
    sales_returns/ purchases/  purchase_returns/
    payments/      in/out lists, payment form
    expenses/      loans/
    staff/         staff, salary payments, leaves
    online_orders/
    reports/
    sms/           preview-and-send sheet, SMS control panel, party card
    tools/         price_checker, warranty_checker
    notifications/
    store_settings/ members, invitations, api_keys, store profile
    account/       profile, email, linked accounts, devices, delete account
    settings/      app settings (theme, language, lock, printer)
    admin/         platform console: all stores, users, audit (docs/FEATURES.md 18)
```

Each `features/<name>/` follows the same shape:

```
data/           <name>_api.dart (endpoints) · dto/*.dart (freezed + json) · <name>_repository.dart
application/    providers: list notifier, detail family, form controller, mutations
presentation/   screens/*.dart · widgets/*.dart
```

## 3. Data flow

```
Screen (ConsumerWidget)
   │ watch
   ▼
AsyncNotifier / FutureProvider.family      ← invalidated after mutations
   │ calls
   ▼
Repository  ── reads Drift first (catalog, parties) ──► emits cached data immediately
   │                                               └──► refreshes from API, upserts Drift, emits again
   ▼
<Feature>Api (Dio) → /api/mobile/v1 → DTO (freezed) → domain model (often the DTO itself)
```

- **Lists:** `PagedListNotifier<T>` (shared): `loadFirst`, `loadMore`, `refresh`, filters as an immutable `freezed` object, debounced search (300 ms). It keeps `items + meta`.
- **Details:** `FutureProvider.autoDispose.family<Detail, String>` + `keepAlive` for 60s, so going back and forth is instant.
- **Mutations:** a controller method returns `Result<T, AppFailure>`. On success it invalidates the affected providers (`ref.invalidate(salesListProvider)`, `dashboardProvider`, `partyDetailProvider(id)`…). Small toggles (mark read, publish online, installment paid) are **optimistic** with rollback.

## 4. Networking

Interceptor order:

1. **AppVersionInterceptor:** `X-App-Version`, `X-Platform`, `Accept-Language`.
2. **AuthInterceptor:** `Authorization: Bearer` from memory (loaded from secure storage at boot).
3. **StoreInterceptor:** `X-Store-Id` from `StoreController` (skipped for `/auth`, `/me`, `/config`).
4. **IdempotencyInterceptor:** for POST requests marked `extra['idempotent'] = true`, adds `Idempotency-Key`. The key is generated once per *user action* (stored on the form controller), so a retry reuses it.
5. **RefreshInterceptor** (`QueuedInterceptor`): proactive refresh when the token expires in < 5 min. On `401 TOKEN_EXPIRED|UNAUTHENTICATED`, one refresh (single-flight `Completer`) then a replay. On refresh failure → `SessionController.signOut(reason)`.
6. **RetryInterceptor:** retries idempotent requests (GET, or POST with an `Idempotency-Key`) on connection errors / 502 / 503 / 504. Exponential backoff with jitter, max 3. Honors `Retry-After` on 429.
7. **LoggingInterceptor** (dev only): method, path, status, ms. **Never** headers or bodies.

Timeouts: connect 10s, receive 30s (60s for uploads and reports).

`AppFailure` → UI mapping lives in one place (`core/widgets/error_view.dart` and
`showFailureSnackBar`). `Validation` failures map `details.fieldErrors` onto form
fields.

### 4.1 Conditional GETs and offline copies (`core/network/http_cache.dart`)

Every store GET carries `If-None-Match` with the last ETag for that URL and
store. The server derives ETags from per-store change counters
(`../store-management/docs/mobile-api/SYNC.md`), so `304` means "nothing this
screen shows changed" and costs no data queries; the client swaps in the
cached body. Bodies live in a small memory LRU in front of one file per URL in
the app cache directory (40 MB cap), so a cold start revalidates instead of
downloading. When the network fails, GETs answer from the last copy (never
for `/check` / `/lookup` validations) and the offline bar says how old the
data is. Only JSON envelopes are cached; redirects and non-JSON bodies are
errors (`BAD_RESPONSE`), never empty successes. Signing out clears the cache.

### 4.2 Live sync (`core/sync/live_sync.dart`)

While the app is in the foreground with a store selected, `LiveSyncController`
long-polls `GET /sync?wait=20`. The server answers as soon as anything in the
store changes (another phone's sale, a web edit) with per-scope counters; the
controller bumps only the matching `changesProvider` resources, so only those
screens reload (and their reloads are mostly `304`s). Paged lists refresh in
place (`liveKey`: same length, same scroll position). Items/store changes also
run a catalog delta sync. Guarantees: polls never start closer than 2 s apart;
failures back off (network: 4 → 60 s; anything else: 60 s); a server without
`/sync` (404) is left alone; polling pauses in the background and catches up
on resume.

## 5. Session state machine

```
            ┌──────────────┐  boot: read secure storage
            │   unknown    │───────────────────────────────┐
            └──────┬───────┘                               │ no refresh token
                   │ tokens present                        ▼
                   ▼                                ┌─────────────┐
            ┌──────────────┐  refresh fails         │  signedOut  │◄── sign-out / revoked / reuse
            │  restoring   │───────────────────────►└──────┬──────┘
            └──────┬───────┘                               │ OTP / Google success
                   │ ok                                    ▼
                   ▼                                ┌─────────────┐
            ┌──────────────┐  no active store       │ needsStore  │──► store picker / create / accept invite
            │    ready     │◄───────────────────────└─────────────┘
            │ (user,store) │
            └──────┬───────┘
     background > N min + lock enabled
                   ▼
            ┌──────────────┐  biometric / PIN ok → ready
            │    locked    │
            └──────────────┘
```

The router's `redirect` reads only this state: `signedOut` → `/welcome`,
`needsStore` → `/stores`, `locked` → `/lock`, `ready` → requested route (or
`/home`). Cold start with valid tokens goes straight to Home using cached data
while `restoring` runs in the background, so the user sees no spinner.

## 6. Store context and permissions

```dart
final storeContextProvider = AsyncNotifierProvider<StoreContextNotifier, StoreContext>(…); // GET /stores/current (ETag)

extension StoreContextX on StoreContext {
  bool can(String resource, String action) => permissions[resource]?.contains(action) ?? false;
  bool get canViewPurchasePrice => criteria.viewPurchasePrice;
}
```

- A store's owner may change what manager, seller and viewer do (Store
  settings → Roles & permissions, server API_CONTRACT 3.1), so `permissions`
  is this store's, never the preset. `StoreContext.scope(resource, action)`
  says how far an action reaches (`all`, `own`, `none`) and `ownOnly(…)`
  whether lists hold only the member's own records; the server filters and
  refuses either way.
- `PermissionGate(resource:, action:, child:)` hides widgets.
- Routes declare `requires: (resource, action)`. The redirect sends forbidden routes to `/home` with a snackbar.
- The server enforces all of this as well. The client checks exist only so the UI stays clean.
- **Platform admins** (`user.platformAdmin` from `/me`) may open any store from
  the admin console. The server grants an owner's role for a store they are not
  a member of and marks the context `adminAccess`; the store joins the session's
  list as `viaAdmin`, so every screen behaves as it does for the shop's owner
  and `AdminAccessBar` names the store until they leave. Leaving removes that
  store's local data (docs/FEATURES.md 18).
- **Switching stores:** set the active store → swap the Drift DB file → invalidate every store-scoped provider (they all `ref.watch(activeStoreIdProvider)`) → navigate to `/home`. The previous store's cache stays on disk, so switching back is instant.

## 7. Local database and catalog sync (Drift)

Tables (per-store DB file):

| Table | Purpose |
| --- | --- |
| `items` | `ItemSummary` fields + `searchText` (normalized name + code + category names) + `updatedAt` |
| `categories`, `units` | Reference data |
| `parties` | Lightweight party rows for the POS customer picker |
| `sync_state` | `entity`, `lastServerTime`, `etag` |
| `outbox` | *(Phase 10, optional)* queued mutations with idempotency keys |

**Sync algorithm** (`catalog_sync.dart`): runs on store activation, app resume
(if > 5 min since the last sync) and pull-to-refresh on Items.

1. `GET /catalog/sync?since=<lastServerTime>` (omit `since` the first time).
2. Upsert `items`, `categories`, `units` in one transaction.
3. Delete local items whose id isn't in `ids`.
4. Save `serverTime` as `lastServerTime` (server clock, never the device clock).

POS search, barcode lookup and the price checker query Drift (FTS5 on
`searchText`), so results come back immediately even offline. Stock numbers in
the cache are for display. The server validates stock when a sale is saved.

## 8. Forms

- Plain `Form` + `TextEditingController`s owned by a form controller (Riverpod notifier) that holds the draft as a `freezed` object.
- Validators mirror the server zod schemas (`lib/zod-schema/*.ts`, `app/(dashboard)/(features)/(sales-purchase)/components/validations.ts`). Server `422 fieldErrors` are shown on the same fields.
- Drafts for long forms (POS sale, purchase, item) autosave to `shared_preferences` every 2s and restore after an app kill.
- Every save shows a progress state, disables double-tap, and keeps the same idempotency key until it succeeds or the user edits the form.

## 9. Money, numbers and dates

- `typedef Money = double;` in BDT major units **to the paisa** (৳4.20, ৳5.08), the same as the server (every money column is a `Float` kept to 2 places; rows from before were `Int` and read back unchanged). Every amount the app works out goes through `roundMoney`; line totals are rounded per line, then summed, exactly as the server does. Show money with `formatMoney`: whole taka read as before (৳1,250), paisa show both places (৳42.50). Only the headline totals of Home, the Stock page and the Sales page use `formatWholeMoney`, the nearest whole taka (NEXT_TASKS ৪৮); never a bill, a price or a due.
- A party's `balance` has one sign for every party, the shop's: above zero is owed **to** the shop, below zero is owed **by** it (a purchase on credit lowers a supplier's balance; the web draws below zero in red). API_CONTRACT §6 says a supplier's payable is positive; the server code says otherwise. Read it through `Party.due` / `hasDue` / `inAdvance`, never the raw sign.
- `typedef Qty = double;` for quantities and stock, to a thousandth (1.5 kg, 0.25 kg), through `roundQty` and `formatQuantity`. A serial-tracked item still moves in whole units. Unit conversion follows `unit-switcher.tsx` / `lib/item-form-utils.ts`.
- Stock is counted in an item's smallest unit (grams once "1 kg = 1000 gm" is set), but read and typed in the primary one: `stockAmount` shows 1500 gm as "1.5 kg" and keeps grams below one kg or when kg could only round them; the item form's stock boxes and the stock sheet take kg by default behind a kg | gm `StockUnitSwitch` and send grams (`toCountingUnit`). See `lib/core/utils/stock.dart`.
- Read money and quantities from JSON with `json.money()` / `json.qty()`, never `integer()` (it rounds ৳42.50 to ৳43). Send them with `jsonNumber()` / `jsonQty()`, which keep a whole number an `int` on the wire. Put them back into a text box with `moneyInputText()` / `quantityInputText()`, never `'$value'` (a double prints as `42.0`).
- A percentage discount stays in whole taka while the subtotal is whole taka (as it always was) and goes to the paisa once the subtotal has paisa (`percentOf`, mirrored by the web's `lib/decimal.ts`).
- Dates are sent as UTC ISO strings. Date-only filters are `yyyy-MM-dd` in **Asia/Dhaka** (the store timezone from `StoreContext`).
- Bangla digits are shown when the locale is `bn` (`intl` handles this). The
  other direction is explicit: an editable numeric field normalises ০-৯ to
  0-9 as they are typed (`core/utils/digit_input.dart`) and every number read
  out of a field goes through `parseMoney` / `parseQuantity` /
  `parseWholeNumber` (`core/utils/money.dart`), never `int.tryParse`, so a
  Bangla keyboard and a pasted ৳২,৫০০.৫০ both work. Money fields use
  `DigitsInputFormatter.money` (2 places), quantity fields
  `DigitsInputFormatter.quantity` / `QtyField` (3 places).

## 10. Deep links and notification routing

Notifications carry web paths. `deep_links.dart` maps them:

| Web path | App route |
| --- | --- |
| `/sales/:id` · `/sales/:id/edit` | `/sales/:id` |
| `/purchase/:id/edit` | `/purchases/:id` |
| `/parties/:id` | `/parties/:id` |
| `/items/products/:id` · `/items/products/edit/:id` | `/items/:id` |
| `/items/products` (only low-stock alerts link it) | `/items/stock/restock`: the Items list filtered to low or out of stock, active items |
| `/expenses/loans/:id` | `/loans/:id` |
| `/online-orders/:id` | `/online-orders/:id` |
| `/staff/:id` | `/staff/:id` |
| `/accept-invitation/:id` | `/invitations/:id` |
| anything else | `/notifications` |

Push payloads may name another store (`storeId`). The app switches store first,
then navigates — unless the user is not a member of it, in which case the
notifications list opens instead: the deep link would be refused anyway, and
silently switching someone's store on a message they cannot read is worse than
doing nothing.

The map lives in `core/notifications/deep_links.dart` rather than in the
notifications feature, because a tap that opens a killed app is routed before
any screen exists. A tap that arrives before the router does is held in
`NotificationService.pendingRoute` and flushed once the controller starts. See
docs/NOTIFICATIONS.md.

## 11. Error handling and resilience

- `runZonedGuarded` + `FlutterError.onError` + `PlatformDispatcher.instance.onError` → Sentry (Phase 10).
- Screen-level: `AsyncValue.when` → `SkeletonList` / `ErrorView(retry)` / content. Never a blank screen.
- Offline: `connectivity_plus` banner. Reads fall back to the cache. Writes show "You're offline. Changes weren't saved" and keep the draft (outbox later).
- `UPGRADE_REQUIRED` → blocking update screen. `503 MAINTENANCE` → maintenance screen with retry.

## 12. Testing

| Level | Tooling | What |
| --- | --- | --- |
| Unit | `flutter_test`, `mocktail` | DTO parsing against **contract fixtures** shared with the server, money/unit math, refresh single-flight, permission helpers, sync algorithm |
| Widget | `flutter_test` | Forms (validation, 422 mapping), permission gating, empty/error/loading states |
| Golden | `matchesGoldenFile` | Design-system widgets and key screens in light/dark and en/bn |
| Integration | `integration_test` against a seeded dev server | Sign-in → create item → POS sale → invoice share → return → report |

CI (GitHub Actions, metered on this private repo, so only these start by themselves):

| Event | Runs |
| --- | --- |
| Pull request (not docs-only) | `ci.yml`: `flutter analyze`, `flutter test`. A newer push cancels the running check. |
| Version tag `vX.Y.Z` pushed | `release.yml`: analyze, test, signed APKs → published release, then the Windows installer |
| Push to `main` | Nothing |
| By hand (Run workflow) | Any of them; `ios.yml` and `windows.yml` (unsigned iOS build, Windows zip) run only this way |

Releases: README "Publishing an update".

## 13. Performance checklist

- `const` constructors everywhere, `ListView.builder` / slivers, `RepaintBoundary` around charts.
- Images: ImageKit transforms (`tr:w-200` for lists, `w-800` for detail) + `cached_network_image` with `memCacheWidth`.
- Debounced search. Local FTS for items, server search only for sales/parties/other lists.
- Prefetch on Home: store context, catalog sync, dashboard, all in parallel.
- Keep startup under 1.5s to first frame on mid-range Android. Defer Firebase/Sentry init until after the first frame.
- Release builds use `--obfuscate --split-debug-info` and R8 (shrinking) on Android.

## 14. Desktop readiness (Phase 11)

- Breakpoints: compact < 600 (phone), medium 600–1023 (tablet), expanded ≥ 1024 (desktop). Shell: floating five-tab bar with a per-tab "+" → `NavigationRail` with the same "+" → full sidebar (docs/UI_UX.md §3).
- The sidebar is `AppFrame` in `MaterialApp.router`'s `builder`, above the router, because every page outside the tabs opens on the root navigator and would cover a sidebar kept inside the shell. Being above the router it navigates through `routerProvider` (no `GoRouter.of`), listens to the router delegate for the open page (deferring a change reported mid-build to the end of the frame), and keeps the pages under a `GlobalKey` so they survive the sidebar appearing.
- The **window bar** (`WindowBar`) sits above `AppFrame` and brings its own `Overlay` for tooltips and menus; pages get a `MediaQuery` shorter by its height. On Windows it replaces Windows' bar: `windows/runner/window_frame.cpp` answers `WM_NCCALCSIZE` (no bar), `WM_NCHITTEST` (edges to resize, the empty places Dart sent with `setAreas` to drag, the maximize button for the snap menu), keeps the smallest size, and stores the window's place in `HKCU\Software\StackProvider\My Store\WindowPlacement`. Dart talks to it through `NativeWindow` (channel `my_store/window`); where that channel doesn't answer (web, phones) nothing of it is shown.
- Whatever sits above the router beside the pages must leave the pages in a `Semantics(container: true)`, or an open page's route hides it from screen readers.
- Lists become **master–detail** (`MasterDetail`) when their own width reaches `Layout.split` (900), measured with a `LayoutBuilder` rather than the window. A record in the pane closes itself with `MasterDetail.close` (after a delete), which pops the page when it isn't in a pane.
- Pages over the tabs are capped at `Layout.readable` by `_page` in the router; `wide: true` opts out.
- Screenshots of the whole app (router, shell, sidebar) come from `shootApp` in `test/screens/harness.dart`, and `layout_test.dart`'s "whole app" group fails on any overflow in the tab bar or sidebar.
- Keyboard shortcuts: `KeyboardShortcuts`, above the router, also as a late key handler of the `FocusManager`, since a form that lets go of its field can leave the focus above every widget. The keys are listed in docs/UI_UX.md §3.
- USB barcode scanners act as keyboards. The POS search field accepts fast keystroke bursts ending in Enter as a scan.
- Plugins without desktop support are wrapped behind interfaces with desktop fallbacks (camera scan → manual/USB, biometric → OS auth or PIN).
- **Web build.** `dart:io` compiles for the web but its `Platform` throws there, so platform checks go through `AppPlatform` (`core/app_platform.dart`): `kIsWeb` first, `Platform` only natively, so native behaviour is unchanged. Code that needs files (catalog cache, HTTP cache, photo compression, CSV export, uploads, the on-device photo model) checks `kIsWeb` and falls back: memory-only caches, bytes instead of paths (`XFile`), the server's photo search. The API allows the browser through CORS (server `lib/api/mobile/cors.ts`, `MOBILE_WEB_ORIGINS`).

## 15. Conventions

- `flutter_lints` + strict analyzer (`strict-casts`, `strict-inference`, `strict-raw-types`).
- Files `snake_case.dart`, one public widget per file, screens end in `Screen`, sheets in `Sheet`.
- Never compare role names in UI code. Use `can()`.
- Money is `Money` (a double kept to the paisa) and always goes through `roundMoney` before it is shown, compared or sent. No `print`, no tokens in logs.
- Generated files (`*.g.dart`, `*.freezed.dart`, `*.drift.dart`) are committed, so CI and fresh clones build without running codegen first.
