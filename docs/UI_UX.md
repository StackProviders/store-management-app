# UI / UX guide

The target is a shop owner or seller at a busy counter, one hand on the phone,
often on a mid-range Android with a weak connection. Every design decision
optimizes for **speed at the counter**, **zero confusion** and **trust in the numbers**.

## 1. Experience principles

1. **Two taps to money.** From any screen: FAB → New sale → scan → collect payment.
2. **Scan beats typing.** Every item, serial, invoice or warranty field has a scan button.
3. **Never lose work.** Drafts autosave, saves are retry-safe, deletes offer undo or a confirmation sheet.
4. **Show the number that matters.** Totals, due amounts and stock are large, aligned and colored by meaning.
5. **Only show what the role can do.** Sellers never see disabled purchase or report buttons. Those buttons just aren't there.
6. **Instant feedback.** Skeletons rather than spinners, optimistic toggles, haptic on scan and on success.

## 2. Design tokens (matches the web brand)

Web source: `../store-management/app/globals.css` (shadcn/Tailwind v4 tokens, Roboto).

| Token | Light | Dark | Notes |
| --- | --- | --- | --- |
| Primary (seed) | `#009966` (emerald-600, web `--primary`) | tonal from seed (≈ `#34D399` emphasis) | `ColorScheme.fromSeed(seedColor: Color(0xFF009966))` |
| Background | `#FFFFFF` | `#0A0A0A` (web `--background` dark) | |
| Surface container | `#F5F5F5` | `#1C1C1C` | Cards, sheets |
| Error / destructive | `#E7000B` | `#FF6467` | Delete, overdue, out of stock |
| Success | `#00A63E` | `#05DF72` | Paid, delivered, in warranty |
| Warning | `#F59E0B` | `#FBBF24` | Partial, low stock, expiring soon |
| Info | `#2B7FFF` | `#51A2FF` | Draft, processing |
| Chart palette | web `--chart-1…5` | web dark `--chart-1…5` | Same colors as the web charts |

**Semantic status chips** (one widget, `StatusChip`):
`paid` success · `partial` warning · `unpaid` error · `draft` info · `completed`
success · `cancelled` neutral · online-order statuses map pending→warning,
confirmed/processing→info, shipped→primary, delivered→success, cancelled→neutral.

**Typography:** Roboto (Latin, same as the web) + **Noto Sans Bengali** fallback.
Material 3 type scale. Money uses `FontFeature.tabularFigures()` so columns line up.

| Use | Style |
| --- | --- |
| Screen title | `titleLarge` |
| KPI number | `headlineMedium`, tabular, w600 |
| List title / amount | `titleMedium` / `titleMedium` tabular w600 |
| Secondary line | `bodyMedium` onSurfaceVariant |
| Chip / label | `labelMedium` |

**Spacing:** 4-pt grid: 4, 8, 12, 16, 20, 24, 32. Screen gutter 16 (phone) / 24 (tablet+).
**Radius:** 8 (inputs, chips) · 12 (cards) · 20 (bottom sheets top corners) · full (FAB, avatars).
**Touch targets:** ≥ 48×48 dp. Primary actions ≥ 52 dp high, full width at the bottom.
**Elevation:** flat, tonal surfaces. Shadows only on the FAB and sticky bottom bars.
**Motion:** 150–250 ms standard easing. Shared-axis transitions between list and detail. No motion when the OS "reduce motion" setting is on.

## 3. Navigation

### Phone (compact)

```
┌─────────────────────────────────────┐
│  Store ▾          🔔 3      👤       │  ← app bar: store switcher, notifications, account
│                                     │
│              content                │
│                                     │
│                              ( + )  │  ← FAB: quick create sheet
├─────────────────────────────────────┤
│  🏠 Home  🧾 Sales  📦 Items  👥 Parties  ☰ More │
└─────────────────────────────────────┘
```

- **Tabs** are hidden when the role lacks `read` (a viewer still sees all; a seller sees Home, Sales, Items, Parties, More).
- **More** is a grouped menu, mirroring the web sidebar groups:
  - *Transactions*: Purchases, Purchase returns, Sales returns, Payments in / out, Expenses, Loans
  - *Tools*: Price checker, Warranty checker
  - *Online store*: Online orders (badge)
  - *Workspace*: Staff, Leaves, Reports
  - *Store*: Store settings, Members, Item settings, Categories, Units, API keys
  - *You*: Account, Devices, App settings (theme, language, app lock, printer), Help, Sign out
- **Each tab keeps its own stack** (`StatefulShellRoute`). Re-tapping the active tab scrolls to the top, then pops to the root.

### Tablet / desktop (medium, expanded)

`NavigationRail` (medium), then a full sidebar with the same groups as the web
(expanded). Lists become master–detail. See ARCHITECTURE.md §14.

## 4. Quick actions

| Entry point | Actions (permission-filtered) |
| --- | --- |
| **FAB "+" sheet** (Home, Sales, Items, Parties) | New sale · Scan item · Payment in · Payment out · Add expense · New purchase · Add item · Add party |
| **Home quick grid** (2×3) | New sale · Scan · Price check · Payment in · Add expense · Add item |
| **App-icon long-press** (`quick_actions`) | New sale · Scan & sell · Price check · Add expense |
| **Swipe on list rows** | Parties: call / WhatsApp / collect. Sales: share invoice / collect due. Expenses: delete (undo). |
| **Long-press on rows** | Context sheet: view, edit, share, duplicate (sale/purchase), delete |
| **Search everywhere** (Home app bar) | One field across items (local), parties, invoices (server) with grouped results |

## 5. Screen blueprints

### 5.1 Home (owner / manager)

```
Good evening, Rahim                         (Shakib Electronics ▾)
┌──────── Today ────────┐ ┌──── This month ─────┐
│ ৳ 48,500   ▲ 12%     │ │ ৳ 9,84,000  ▲ 4.2% │   ← swipeable KPI cards
│ Profit ৳ 6,200        │ │ Profit ৳ 1,12,300  │
└───────────────────────┘ └─────────────────────┘
Hand cash ৳ 32,000 · Due ৳ 1,45,000 · Inventory ৳ 21,40,000
[ New sale ] [ Scan ] [ Price check ]
[ Payment in ] [ Expense ] [ Add item ]
Sales vs purchases (bar)          — 7D | 30D | 12M —
Revenue trend (area) · Payment methods (pie)
Low stock (5)                                   See all ›
Recent sales                                     See all ›
```

**Seller home:** greeting, "My sales today" card, quick grid, recent own sales,
and low stock only if `items:read` (that endpoint is used, not the dashboard).

### 5.2 New sale (POS): the most important screen

```
← New sale                                   Draft ▾  ⋮
Customer: [ Walk-in ▾ ]  (search party / add new)
┌ Search or scan item ───────────────── 📷 🔍 ┐   ← autofocus; camera = continuous scan
└──────────────────────────────────────────────┘
Redmi Note 13 (8/256)                    ৳ 24,500
  IMEI 86xxxxxxxxx  · 1 Year warranty     − 1 +
Charger 33W                       2 × ৳ 650 = ৳ 1,300
  pcs ⇄ box                               − 2 +
… (swipe a line left to remove → Undo)
───────────────────────────────────────────────
Subtotal ৳ 25,800 · Discount ৳ 300
┌─────────────────────────────────────────────┐
│ Total ৳ 25,500                [ Collect ▸ ] │   ← sticky bottom bar
└─────────────────────────────────────────────┘
```

**Collect sheet:** method chips (Cash · bKash · Nagad · Card · Bank · Other),
received amount with quick buttons (Exact · ৳500 · ৳1000 · custom), live
"Change / Due" line, notes, attach photo, then **Complete sale**. Success
screen: big check, then **Share invoice (WhatsApp)** · **Print** · **New sale**.

Rules carried over from the web:
- Wholesale price applies automatically when qty ≥ `minWholesaleQty` (when wholesale is enabled in item settings).
- Serial-tracked items need a serial per unit. Scanning a serial adds that item with the serial set.
- Unit switcher converts price and qty using `conversionRate`.
- Warranty presets and custom fields come from item settings.
- Price can't go above `maxSalePrice` when it's set (validation message, same as the web).

### 5.3 Lists (sales, purchases, payments, expenses, parties, items)

- Sticky header: search field + filter button (shows the active filter count) + date-range chip.
- Summary strip (totals for the current filter) above the list, collapsing on scroll.
- Rows: title (invoice no / name), secondary line (party · date), trailing amount + status chip.
- Infinite scroll with a skeleton footer. Pull to refresh. The empty state has an illustration and a primary action ("Create your first sale").

### 5.4 Detail screens

Header card (key number + status) → sections (lines, payments, notes,
attachments) → bottom action bar (primary action, e.g. **Collect due** /
**Share invoice**, plus an overflow menu).

### 5.5 Forms

- Full-screen, sectioned, with sticky **Save** at the bottom. Advanced fields sit in collapsible sections ("More pricing", "Stock", "Custom fields").
- Numeric fields use the number keyboard and show the ৳ prefix. Money is formatted as you type.
- Inline validation on blur. Server `422` errors land on the same fields.
- Leaving with unsaved changes asks "Discard changes?"

### 5.6 Scanner

Full-screen camera with a framing box, torch toggle, front/back switch, a
**continuous mode** counter ("3 scanned"), and a beep plus haptic per read.
Scans that aren't found offer "Search instead" or "Create item with this code".

## 6. Feedback patterns

| Situation | Pattern |
| --- | --- |
| Loading a screen | Skeleton matching the layout (`skeletonizer`) |
| Saving | Button shows progress and blocks double tap. Success → haptic + snackbar or success screen. |
| Deleting | Confirmation bottom sheet stating the consequence ("Stock for 2 items will be restored"). Undo for low-risk deletes. |
| Errors | Inline for fields. Snackbar with **Retry** for actions. `ErrorView` with retry for screens. |
| Offline | Persistent slim banner. Cached data marked "Last updated 10:42". |
| Permission denied (rare, server side) | Snackbar "You don't have permission to …" + refresh store context |

## 7. Accessibility and localization

- Every icon button has a tooltip / semantics label. Status isn't conveyed by color alone (chip text and icon too).
- Supports system text scaling up to 200% without clipping (test the goldens at 1.0 and 1.6).
- Contrast meets WCAG AA in both themes.
- Languages: **English** and **বাংলা** (ARB). Numbers, dates and currency follow the locale. Invoice PDFs embed Noto Sans Bengali so Bangla names render correctly.
- RTL isn't required (en/bn are both LTR), but use `EdgeInsetsDirectional` anyway.

## 8. Invoices and documents

- Built on-device from `GET /sales/:id/invoice` (`InvoiceData`, the same structure as web `lib/invoice-utils.ts`) so mobile and web invoices match.
- Formats: A4/A5 PDF (share/save/print) and **80 mm / 58 mm thermal** (Bluetooth ESC/POS printer, later in Phase 10).
- Header: store logo, name, address, phone. Lines: item, serial, warranty (if `printInInvoice`), custom fields (max 3 flagged `printInInvoice`). Totals, paid, due, footer note.

## 9. App icon, splash, store listing

- Icon: brand emerald background with a white storefront glyph. Adaptive icon on Android, with a monochrome layer for themed icons.
- Splash: `flutter_native_splash`, brand color, logo only, no text. Under 1s.
- Screenshots (Phase 10): Home, POS, scan, invoice share, reports, dark mode.
