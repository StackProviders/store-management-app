# Implementation plan

Two repos move together:

- **S:** server work in `../store-management` (Mobile API under `lib/api/mobile`, docs in `docs/mobile-api/`)
- **A:** app work in this repo

A phase is **done** only when its server routes, app screens and tests have
shipped together and the Definition of Done (bottom) holds.

## Key decisions (and why)

| Decision | Why |
| --- | --- |
| A dedicated **`/api/mobile/v1`** Hono sub-app inside the web repo | Reuses the existing `queries/*` and `app/actions/*`, so there is exactly one implementation of every business rule. Versioned and separate from the public storefront API (`/api/v1`) and better-auth (`/api/auth`). |
| Writes call the **existing server actions** | They already do normalization, `revalidatePath`, storefront revalidation and notifications. Mobile writes then refresh the web dashboard too. |
| `withAuth` **AsyncLocalStorage fast path** | Every query works unchanged for mobile requests, with ~5 fewer auth DB round trips per call. |
| **Device sessions that never expire** = 24h access token (better-auth session via bearer) + rotating refresh token with reuse detection | Meets "never log out" while keeping leaked tokens short-lived, detectable and instantly revocable. See `../store-management/docs/mobile-api/AUTH.md`. |
| **Biometric / PIN app lock** on by default | With no expiry, the phone itself is the security boundary. |
| **Riverpod 3 + go_router + dio + drift + freezed** | Mainstream, well-maintained, testable, and works on desktop later. |
| **On-device catalog cache** with delta sync | Instant search, scan and price check even on a bad connection, which is the biggest speed win at the counter. |
| **Idempotency keys** on every create | Retrying "Complete sale" on a flaky connection never creates two invoices. |
| Invoice PDF **rendered on-device** from server `InvoiceData` | Works offline after loading, shares to WhatsApp directly, matches the web invoice structure. |

## Phase overview

| # | Phase | Server (S) | App (A) | Size |
| --- | --- | --- | --- | --- |
| 0 | Foundations | API skeleton, envelopes, errors, `/config` | Project, theme, router shell, API client, l10n, CI | M |
| 1 | Auth & stores | Device auth, refresh rotation, `/me`, stores, rate limits, devices card on web | Sign-in, session, store picker/switcher, app lock, permission-aware shell | L |
| 2 | Catalog | Items, categories, units, item settings, stock, serials, uploads (fixed), catalog sync | Items, forms, serial manager, scanning, visual search, price checker, local cache | L |
| 3 | Parties & payments | Parties, timeline, due invoices, payments | Parties, party detail, payments in/out | M |
| 4 | Sales (POS) | Sales CRUD, summary, invoice data, returns, warranty | POS, sale detail, invoice PDF/share/print, returns, warranty checker | XL |
| 5 | Purchases | Purchases CRUD, returns | Purchase form (bulk serial receive), returns | L |
| 6 | Expenses & loans | Expenses, loans, installments, principal | Expenses, loans, calendar, documents | M |
| 7 | Dashboard & reports | `/dashboard` aggregate, reports | Home (owner + seller variants), charts, reports, CSV export | M |
| 8 | Staff, online orders, notifications | Staff, leaves, orders, notifications, FCM fan-out | Staff, leaves, orders, notifications, push | L |
| 9 | Store & account management | Members, invitations, store settings, API keys, account | Store settings, members, invites, account, devices | M |
| 10 | Hardening & release | Load test, security review, monitoring | Performance, a11y, Bangla, Sentry, store listings, optional offline outbox, thermal printing | L |
| 11 | Desktop | — (same API) | Windows/macOS: adaptive layouts, shortcuts, USB scanner, printing | M |

Recommended order is top to bottom. After Phase 1, phases 2/3 and later 6/8/9
can run in parallel if there are two developers.

**Status (2026-10-12):** server and app for Phases 0–9 are built, including
Bangla. Still open:

- **Needs outside setup:** FCM push (Firebase project + `google-services.json` /
  APNs key; server `features.push`), Google sign-in client IDs per platform,
  Play Console / App Store Connect listings and the release keystore.
- **Phase 10:** Sentry, Bluetooth ESC/POS printing (printer models), offline
  outbox (optional), store screenshots; Android flavors (dev/prod) and iOS
  launch screen branding.
- **Phase 11:** desktop. The shell already switches to a navigation rail on wide
  screens and USB scanners work in the POS, Items and Price checker.

Per-area detail is in the status table at the top of [FEATURES.md](FEATURES.md).

---

## Phase 0: Foundations

**S**
- [ ] `lib/api/mobile/` skeleton (see `docs/mobile-api/README.md` §2), mounted in `app/api/[[...route]]/route.ts` at `/mobile/v1`, with no CORS on these routes.
- [ ] `http.ts` envelopes, `errors.ts` (AppError + message mapper), `validate.ts` (ObjectId, pagination, date helpers), `request-id`, `app-version`, `strip-cookies` middleware.
- [ ] `GET /config` (min/latest version, store URLs, feature flags).
- [ ] Route test harness (`mobileApi.request()` + seeded DB) and the first contract fixture.

**A**
- [ ] Install the Flutter SDK, then `flutter create . --org com.stackprovider --project-name store_management_app --platforms android,ios` (README).
- [ ] `flutter pub upgrade --major-versions`, commit the lockfile.
- [ ] Env via `--dart-define-from-file` (`env/dev.json`, `env/prod.json`). Android flavors / iOS schemes for dev and prod (different app id suffix `.dev`, icon badge).
- [ ] Theme tokens (UI_UX §2), light/dark, Roboto + Noto Sans Bengali.
- [ ] Core widgets: `AppScaffold`, `AppCard`, `MoneyText`, `StatusChip`, `EmptyState`, `ErrorView`, `SkeletonList`, `SearchField`, `ConfirmSheet`, `PermissionGate`.
- [ ] go_router + `StatefulShellRoute` with 5 placeholder tabs + FAB sheet. Adaptive NavigationBar/Rail.
- [ ] Dio client with all interceptors (ARCHITECTURE §4), `AppFailure`, `Paginated<T>`, `PagedListNotifier`.
- [ ] l10n (en, bn) with `gen-l10n`. Money/date utils with tests.
- [ ] App icon, splash, `analysis_options` strict, GitHub Actions (analyze + test + debug APK).

**Done when:** the app launches to a themed shell in both themes and languages, `GET /config` round-trips, and CI is green on both repos.

## Phase 1: Auth & stores

**S**
- [ ] `bearer()` plugin + `session.additionalFields.deviceId` in `lib/auth.ts`, `Session.deviceId` in Prisma.
- [ ] `MobileDevice`, `ApiRateLimit` models + TTL index script.
- [ ] `/auth/otp/send`, `/auth/otp/verify`, `/auth/google`, `/auth/refresh` (rotation, 30s reuse grace, reuse → revoke), `/auth/sign-out`, `/auth/devices` (+ DELETE), push-token route.
- [ ] `authenticate` (24h hard max age, device-bound, banned check), `storeContext` (X-Store-Id → membership → AsyncLocalStorage), `requirePermission`, `rateLimit`.
- [ ] `withAuth` fast path (`lib/auth-context.ts`). Web behavior unchanged, verified by the existing tests.
- [ ] `GET /me`, `GET /stores/current` (StoreContext + permissions + criteria + item settings, ETag), `POST /stores`, `/me/invitations`, accept/reject.
- [ ] Web: **Settings → Security → Mobile devices** card (list + revoke).
- [ ] Ban hook: admin ban revokes all devices.
- [ ] Tests: rotation, reuse detection, grace window, revoked device, web cookie rejected on mobile routes, other store's id → 404, rate limits.

**A**
- [ ] Welcome → email → OTP (6 boxes, paste/autofill, resend timer) → success. Google sign-in (`serverClientId`).
- [ ] `TokenStore` (secure storage options per AUTH.md §5), `SessionController` state machine, refresh interceptor (single-flight, proactive).
- [ ] Store picker (stores + pending invitations + create store), store switcher in the app bar, per-store Drift DB.
- [ ] Permission-aware tabs, More menu, FAB actions, and route guards from `StoreContext.can()`.
- [ ] App lock: biometric/PIN setup after first sign-in, background timeout, lock screen.
- [ ] Devices screen (list, revoke, this device). Sign out (server + full local wipe).
- [ ] Error screens: upgrade required, banned, maintenance.

**Done when:** a user signs in once and is still signed in after killing the app, 8+ days offline, and a token rotation. Revoking the device from the web signs the app out on its next request. A seller sees only seller tabs and actions.

## Phase 2: Catalog

**S**
- [ ] Items: list, search (ranked), count, detail, create, update, delete, publish, stock adjustment, transactions, check-code, check-serial, visual search (multipart).
- [ ] Categories, units, item settings (ETag).
- [ ] `GET /catalog/sync` (delta + live `ids`).
- [ ] Serializers: `ItemSummary`, `ItemDetail` (embeddings stripped, purchase price gated).
- [ ] `/uploads` with purpose allowlist, magic bytes, size limits, `UploadedFile` ownership. **Also fix web `POST/DELETE /api/upload`** (any signed-in user can currently delete any file; folder is unvalidated).

**A**
- [ ] Drift tables + `catalog_sync` + FTS search.
- [ ] Items tab (products/services, filters, stock badges), product and service detail, item form (all fields, images, custom fields, units), categories, units, item settings.
- [ ] Scanner (single + continuous), serial manager with auto-commit, stock adjustment sheet.
- [ ] Visual search (camera → matches). **Price checker** (scan → instant, offline).
- [ ] Image pipeline: pick → compress → upload → show progress → retry.

**Done when:** you can create a serial-tracked product with photos on the phone, scan it in the price checker offline, and the web dashboard shows it immediately.

## Phase 3: Parties & payments

**S:** parties CRUD, `/parties/:id/transactions`, `/parties/:id/due-invoices`, payments list/summary/CRUD (idempotent creates).
**A:** parties tab (segments, search, balance chips, swipe call/WhatsApp/collect), party detail with timeline, party form (+ import contact), payments in/out lists and form (due invoices), receipt PDF share.
**Done when:** collecting a due from a customer updates their balance on both the app and the web.

## Phase 4: Sales (POS)

**S:** sales list/summary/detail/create/update/delete (via actions, idempotent), `/sales/:id/invoice`, `/sales/:id/returnable`, sales returns (list, summary, detail, create, delete), `/warranty/lookup`.
**A:**
- [ ] Sales list with summary, filters and search (invoice / party / item / serial).
- [ ] **POS** (UI_UX §5.2): customer/walk-in, local search + continuous scan + visual search, qty stepper, unit switcher, wholesale rule, serial per unit, warranty, custom fields, discount, collect sheet, draft/complete, autosave draft.
- [ ] Sale detail, edit, delete. **Invoice PDF** (A4/A5) print / share / save.
- [ ] Sales returns (pick sale → returnable lines → conditions → refund), warranty checker (scan serial).

**Done when:** a 3-line sale with one serial-tracked item is created on the phone in under 30 seconds, the invoice is shared to WhatsApp, a partial return restores stock, and all totals match the web to the taka.

## Phase 5: Purchases

**S:** purchases list/summary/detail/create/update/delete, `/purchases/:id/invoice`, returnable, purchase returns.
**A:** purchase list, form (supplier, cost prices, **bulk serial receive** with continuous scan, due date, paid amount), detail + PDF, purchase returns.

## Phase 6: Expenses & loans

**S:** expenses CRUD, loans (list, create, detail, delete), installment pay/unpay, principal repay/reopen.
**A:** expenses list/filters/form (camera receipt), loans list with summary, loan detail (installments, calendar, principal panel, documents, history), loan form with schedule preview.

## Phase 7: Dashboard & reports

**S:** `GET /dashboard` (parallel aggregate, sections param), `/reports/sales`, `/reports/filter-options`. Profit and cost gated.
**A:** Home (owner/manager KPIs, charts, low stock, recent sales, quick grid), Seller home, Reports (filters, KPIs, trend, breakdowns, top tables, CSV share).

## Phase 8: Staff, online orders, notifications

**S:** staff, salary payments, leaves, online orders (list, count, detail, status, delete), notifications. **FCM fan-out** in `sendOrgNotification` / `sendNotificationToUser` (firebase-admin, stale-token cleanup).
**A:** staff list/detail/form, salary payment, leaves (approve/reject), online orders (status tabs, badge, detail, status update), notifications list + push (foreground banner, tap → deep link, store switch if needed). Firebase project setup (Android + iOS APNs key).

## Phase 9: Store & account management

**S:** members (list, role, remove), invitations (list, create, cancel), store settings (name, slug, logo), leave/delete store, API keys, account (profile, change email, linked accounts, delete account).
**A:** the matching screens (FEATURES.md §1–2), plus invitation deep link.

## Phase 10: Hardening & release

**S:** load test hot paths (dashboard, item search, catalog sync, create sale) at 5× expected traffic, a security review against the README §4 checklist, monitoring and alerts on 5xx and 429 rates.
**A:**
- [ ] Performance pass (startup < 1.5s, 60 fps lists, image sizes), accessibility pass (text scale 1.6×, TalkBack/VoiceOver), complete Bangla translations.
- [ ] Sentry (release + dist + symbols), crash-free target ≥ 99.5%.
- [ ] Optional: **offline outbox** for sales/expenses (queued with idempotency keys, synced on reconnect, conflict UI), **Bluetooth thermal printing** (58/80 mm ESC/POS).
- [ ] Android: Play Console listing, AAB, R8, data safety form, internal → closed → production tracks.
- [ ] iOS: App Store Connect, privacy manifest, TestFlight → release.
- [ ] In-app update prompt driven by `/config`.

## Phase 11: Desktop (Windows, then macOS)

- [ ] `flutter create . --platforms windows,macos`. Secure storage on desktop.
- [ ] Adaptive layouts: sidebar + master–detail at ≥ 1024 px.
- [ ] Keyboard shortcuts, USB scanner support in the POS field, system printing.
- [ ] Desktop fallbacks for camera scan, biometrics and push.
- [ ] MSIX installer (Windows), notarized DMG (macOS).

---

## Definition of Done (every phase)

- [ ] Server: every new route has a zod schema, a `requirePermission`, a serializer and route tests for 401/403/404/422/happy path. Contract fixtures are updated.
- [ ] App: screens handle loading / empty / error / offline, work in light and dark mode, in English and Bangla, and at 1.6× text.
- [ ] Permissions verified with a **seller** and a **viewer** account (hidden UI and server 403).
- [ ] Money matches the web exactly for the same records.
- [ ] `flutter analyze` clean, tests green, CI green on both repos.
- [ ] FEATURES.md rows for the phase marked ✅ (add a "Status" column when work starts).

## Risks & mitigations

| Risk | Mitigation |
| --- | --- |
| Queries rely on `next/headers` and `redirect()` | AsyncLocalStorage fast path in `withAuth`, plus `storeContext` rejecting missing stores before any query runs |
| Heavy Prisma payloads (embeddings, deep includes) slow mobile | Serializers whitelist fields. Lists use summary DTOs. Measure response sizes in route tests. |
| Duplicate sales on bad networks | Idempotency keys + server replay |
| Never-expiring sessions abused if a phone is lost | Device revoke from the web, app lock, refresh-token reuse detection |
| Business logic drifting between web and app | Mobile calls the same actions and queries. Contract fixtures fail both repos together. |
| Vercel serverless cold starts | Existing `/api/health` keep-alive. Mobile shows cached data instantly while requests run. |
| Plugin gaps on desktop | Interfaces with fallbacks (ARCHITECTURE §14) |
| Package versions in `pubspec.yaml` written without an SDK | Phase 0 runs `flutter pub upgrade --major-versions` and fixes any breaking API changes before feature work |

## Open questions (answer before the matching phase)

1. **Phase 0:** Android package id `com.stackprovider.store_management_app`. Do you want something shorter (e.g. `com.stackprovider.store`)? This can't change after release.
2. **Phase 1:** iOS in the first release, or Android first?
3. **Phase 4/10:** which thermal printer models are used in the shops (58 mm vs 80 mm, Bluetooth vs USB)?
4. **Phase 8:** is there an existing Firebase project, or should a new one be created?
5. **Phase 10:** is an offline sale queue needed for launch, or is online-only acceptable at first?
