# UI / UX guide

The target is a shop owner or seller at a busy counter, one hand on the phone,
often on a mid-range Android with a weak connection. Every design decision
optimizes for **speed at the counter**, **zero confusion** and **trust in the numbers**.

## 1. Experience principles

1. **Two taps to money.** From any screen: FAB → New sale → scan → collect payment.
2. **Scan beats typing.** Every item, serial, invoice or warranty field has a scan button. Item searches (New sale, the item picker, the return exchange, the Items, Sales and Purchases lists, Search) show it only when a scan has something to find: the store tracks serial numbers, or some item has an item code (`itemScanProvider`). A USB reader typing into the field works either way.
3. **Never lose work.** Drafts autosave, saves are retry-safe, deletes offer undo or a confirmation sheet.
4. **Show the number that matters.** Totals, due amounts and stock are large, aligned and colored by meaning.
5. **Only show what the role can do.** Sellers never see disabled purchase or report buttons. Those buttons just aren't there.
6. **Instant feedback.** Skeletons rather than spinners, optimistic toggles, haptic on scan and on success.

## 2. Design system (mobile-first, not a copy of the web)

Code: `lib/app/theme.dart` (tokens, component themes), `lib/app/icons.dart`
(icon set), `lib/core/widgets/premium.dart` + `common.dart` (building blocks).
Review screens with the screenshot harness (`test/screens`, see README).

**Brand and surfaces**

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| Primary | `#047857` | `#34D399` | Actions, selection, links |
| Hero gradient | `#065F46 → #047857 → #04805B` | `#064536 → #065F46 → #0B6B50` | Home header, totals, receipts, lock screen, profile card |
| Canvas | `#DCE6DC` | `#171D1B` | Screen background: a soft green-grey, and its dark side, a deep grey with a little green (the owner's picks, 2026-12-16: the pale cold page with white cards glared and looked sky blue, near-black was hard on the eyes). No pure white or black surfaces, and no bluer green: it turns sky blue on a phone |
| Card | `#F3F8F1` + hairline `#C6D4C6` | `#222A27` + `#39443F` | Cards, list rows, sheets, text fields |
| Muted / subtle text | `#4A594C` / `#6F7F71` | `#AAB9B2` / `#7F8F88` | Secondary / tertiary lines |
| Success · Warning · Info · Danger · Violet | `#15803D` `#B45309` `#2563EB` `#C81E1E` `#7C3AED` | lighter tints | Status meaning; quick actions keep one color each |

Status chips are dot pills (`StatusChip`): `paid` success · `partial` warning ·
`unpaid` danger · `draft` warning · online orders pending→warning,
confirmed/processing→info, shipped→primary, delivered→success.

**Typography:** Plus Jakarta Sans (Latin and digits) with **Noto Sans Bengali**
for Bangla and the ৳ sign, both bundled (no runtime downloads). In Bangla,
Noto Sans Bengali leads and draws the whole line (it covers Latin, Western
digits and punctuation too), so one typeface carries a sentence. Tight
negative tracking on large numbers; money is always tabular.

| Use | Style |
| --- | --- |
| Hero number (today's sales, totals) | `displaySmall` w800, count-up animation |
| Screen title (tab roots) | `headlineSmall` w800 (`LargeTitle`) |
| Section title | `titleMedium` w800 (`SectionHeader`, with "See all ›") |
| List title / amount | `titleSmall` w700 / w800 tabular |
| Secondary line | `bodySmall` muted |

**Icons:** Phosphor (MIT; fonts in `assets/fonts/phosphor`), regular for
default, **fill** for selected tabs and emphasis, bold for small arrows.
Screens use `AppIcons.<meaning>` only, never Material `Icons`.

**Shape and spacing:** 4-pt grid; gutter 16. Radius 10 (chips) · 14 (fields,
buttons) · 20 (cards, rows) · 26–28 (hero cards, sheets). Touch targets ≥ 48 dp;
primary actions 54–56 dp, full width at the bottom.

**Depth:** three planes. The canvas is tinted; cards sit on it with a hairline
and a soft resting shadow (`AppPalette.cardShadow`, light mode only — on
a dark ground a shadow is invisible, so the dark theme separates surfaces by
colour instead); floating pieces (tab bar, create button, sticky bars) get the
wider `AppPalette.shadow`.

**Scaling:** any constant height that wraps text is written
`context.scaled(x)`, and lists of figures reflow (`SummaryStrip`) once
`context.textScale` passes 1.3. `AppSystemUi` caps the OS text size at 200%
and grows the app bar with it. `test/screens/layout_test.dart` is the net.

**Building blocks:** `AppCard`, `HeroCard`, `IconTile`, `InfoPill`,
`TonalIconButton`, `SectionHeader`, `CountUpMoney`, `TrendBadge`,
`PillSegments`, `GradientButton`, `SummaryStrip`, `PaidProgress`,
`SuccessBadge`, `ListRowCard`, `Shimmer`/`SkeletonList`, `InlineSpinner`,
`showAppSheet`, and:

| Part | Use |
| --- | --- |
| `AppListRow` | Every data row: thumbnail · title · secondary line · figure + status. Replaces `ListTile`, whose `trailing` clips an amount above a chip at large text. |
| `SettingsSection` + `SettingsRow` / `SettingsSwitchRow` | Grouped cards of settings-like rows. Every row keeps a leading tile so labels line up. |
| `DetailScaffold` | A detail screen whose heading is in the page; the app bar fades the name in only once it has scrolled away. |
| `LabeledField` | A field's label, always above it. `AppTextField`, `MoneyField`, `IntField`, `DateField`, `AppDropdownField` and `PhotoPickerField` all use it. |
| `Motion` / `Layout` | The durations, curves, breakpoints and touch targets everything else quotes. |
| `AuthPage` (`features/auth/auth_page.dart`) | Every sign-in page (number or email, code, password, new password, name, add a number): a light wash of the brand green from the top, the app's mark in the middle (88 on the first page with the app's name and one line, 56 on the steps with the step's title), the form and its one main button on a card, the quieter ways on as text links under it. The column is 440 wide at most, sits a little above the middle and scrolls when the keyboard is up. |

**Motion:** entrance fade + 6% lift, staggered 35 ms per row (`FadeSlideIn`,
first page only); press-scale 0.97 on tappable cards (`Pressable`); count-up
on headline numbers; shimmer skeletons; Android fade-forwards and iOS
Cupertino page transitions. Everything respects the OS "reduce motion" setting.

## 3. Navigation

Three layouts, picked by window width (`Layout.compact` 600, `Layout.medium` 1024).

### Phone (compact): five bottom tabs and a "+" for each tab's own thing

```
┌─────────────────────────────────────┐
│  Store ▾          🔔 3      👤       │  ← Home header: store switcher, notifications, account
│                                     │
│              content                │
│                                     │
│                     [ + New sale ]  │  ← the "+": what this tab adds
├─────────────────────────────────────┤
│ 🏠 Home  🧾 Sales  👥 Parties  📦 Items  ☰ More │
└─────────────────────────────────────┘
```

- **Tabs**: Home · Items · Sales · Parties · More. A tab is hidden when the role lacks its `read`. Purchases is not a tab: it opens from More, with its own "New purchase" button.
- **The "+"** (`ContextFab`, `lib/app/shell.dart`) sits at the bottom right, above the bar, and adds the tab's own thing in one tap:

  | Tab | "+" |
  | --- | --- |
  | Home, Sales | New sale |
  | Parties | Add customer or Add supplier, whichever list is showing |
  | Items | Add item |
  | More | none |

  A long press opens the whole create sheet (§4). Where the role may not add the tab's own thing, the "+" reads "Create" and opens that sheet with what it may add. Scrolling a list down folds it to just the "+", so it covers less of the rows; scrolling back up, or changing tab, opens it again. Tab lists end `tabScrollInset` above the bottom, so their last row scrolls clear of both the bar and the "+".
- **More** fits about one phone screen. The groups live in `lib/app/menu.dart`, shared with the desktop sidebar, and each entry shows only to a role that may open it:
  - A compact profile card: name, role · store, and Switch (a tap opens Account).
  - *Business* (tiles): Purchases, Payments (in and out are one page's tabs), Expenses, Loans, Sales returns, Purchase returns, Online orders (count badge), Reports.
  - *Tools and team* (tiles): Price checker, Warranty checker, Warranty service, Warranty stock, Staff, Leaves. The three warranty tiles show only while the store has warranty on (`warrantyProvider`); so does every other warranty action, chip and card, and the warranty routes sit behind `WarrantyGate`.
  - *Settings* (three rows, each with a line of what it holds): **Store settings** (store profile in a sheet, Members and invitations, Categories, Units, Item settings, Invoice settings, Customer SMS, API keys, leave or delete the store), **App settings** (notification settings, lock, theme, language, invoice format and scanning, sync, updates), **Account** (name, email, sign-in methods, devices).
  - Sign out, once. Notifications are the bell, not a row.
  - Home's buttons are the same features (`HomeTile.all`, from `appFeatures`): at most eight beside "More", picked and dragged into place on `/home-tiles`, kept on the phone. A new page needs an `AppFeature` with an `id`, and both More's search and Home have it.
  - Tiles are `MenuTile`s in a `TileGrid` (`lib/core/widgets/tile_grid.dart`, also Home's quick actions): four to a row on a phone, 320 wide included, three past 1.3× text, two past 1.6×, as many as fit on a tablet. A grid sets every name at one size (`LabelFit`): on one line when they all fit at 80% of the 12pt label or more (a 360-wide phone: "Payment out" and "New purchase" at about 10pt). Smaller than that is hard to read, so where they can't all fit (More's "Warranty checker", 320 wide, larger text) the names are set at that 80% size, where most still fit on one line (on a 411-wide phone all but "Warranty checker"), and the rest wrap between words (shrinking to 72% at most so no word is split). Every tile then keeps a two-line area with its name in the middle, so all tiles are one height, icons line up along a row, and a one-line name sits level with a two-line one beside it. Home's Overview sizes its figures' names the same way.
- **Each tab keeps its own stack** (`StatefulShellRoute`). Re-tapping the active tab pops to its root, or, at the root, scrolls its list to the top (`scrollToTop` in `app/shell.dart`).
- **More's search** (NEXT_TASKS ২৮) sits under the profile card, above the pages, and finds every feature (`lib/app/features.dart`) and every single setting (`lib/app/settings_index.dart`), never data, each marked ফিচার or সেটিং. Opening a setting opens its page with `?at=<its name>`: `SettingFinder` scrolls to that name and marks it for a moment. A new setting needs one line in the index, with the name its page shows; `test/settings_search_test.dart` opens every one.
- **A party on a bill** (NEXT_TASKS ৩২): the list that opens says whose it is (কাস্টমার) with a small ⇄ মহাজন button beside it, on sales, purchases and payments. Someone on both sides is read by who is to pay (পাবেন, দেবেন), never as an advance.
- **The tab bar** marks the chosen tab with the indicator pill, the filled icon and colour; labels keep one weight so nothing shifts. Each item is an equal share of the bar at full height, answers a press at once, and reads "Tab 2 of 5" to a screen reader.
- **In-screen tabs** (Products | Services, Customers | Suppliers, Received | Paid, a report's breakdown) are `PillTabBar` + `TabBarView` + `KeepAlivePage`: the chosen segment is tinted like the tab bar's indicator and an active chip, each tab can carry an icon and a count badge, the thumb follows a swipe, and each tab keeps its search, filters and scroll while the other is shown. Parties switch on a tap only, because a sideways swipe on a party row calls or collects.

### Tablet (medium)

A `NavigationRail` with the same five tabs and the same "+" at the bottom right; pages open over it.

### Desktop and browser (expanded): window bar, sidebar, tables

```
┌─────────────────────────────────────────────────────────────────────┐
│ ▣ SE Store ▾  ← ↻      [ Search…  Ctrl K ]   ● Online ☾ ? 🔔 ⚙ 👤 ─ □ ✕│
├──────────────┬──────────────────────────────┬───────────────────────┤
│ [ New sale ] │ Purchases    [+ New purchase]│ ✕  PUR-A-12       ⋮   │
│ Home         │ [search] [filters]           │ ৳15,800  Partial      │
│ Items        │ Supplier   Date  Total  St.  │ lines…                │
│ Sales      ◀ │ Karim T.   3 Dec ৳24,500 Paid│ payment…              │
│ Parties      │▌Nusrat J.  2 Dec ৳15,800 Part│                       │
│ BUSINESS     │ …                            │ [Share][Pay]          │
│  Purchases…  │                              │                       │
└──────────────┴──────────────────────────────┴───────────────────────┘
```

- **Window bar** (`WindowBar`, `lib/app/window_bar.dart`; the owner's pick ক, 2026-12-17): store switcher, back, refresh; search, in the middle of the window; online or not, light or dark, the keys, the bell, a settings menu and who is signed in (opens More). In the **Windows app it is the window's own bar**: Windows' bar is taken away (`windows/runner/window_frame.cpp`) because it followed Windows' colours and not the app's, and minimize, maximize and close are the app's. Windows is told where the bar is empty (`NativeWindow.setAreas`), so dragging, double click, right click and the snap menu are still its own work. There it shows on every page, also before sign-in and in a narrow window (then only the name and the three buttons). A browser gets it without the window buttons. The window opens where and as large as it was left, the first time 1360 × 860 in the middle, and no smaller than 800 × 540.
- **Sidebar** (`AppFrame`, `lib/app/app_frame.dart`): New sale, the four main pages (in the phone's tab order), then the menu groups (collapsible; the group holding the open page starts open, a settings hub counting the pages it holds) and the keys (F1). It sits above the router, so it frames every page, not just the tabs.
- **Lists are tables** (`TableLine` and `TableHead`, `lib/core/widgets/desktop_table.dart`) on Items, Sales, Parties, Purchases, Payments and Expenses once the content is `Layout.split` (900) wide, with the picked record open beside the list (`MasterDetail`). **Items and Parties open with their first record beside the list** (`openFirst`, the owner's pick); elsewhere the list has the whole width until one is picked. Esc or the record's ✕ closes it, and it stays closed until one is picked again. Rows call `MasterDetail.open`, which pushes the page instead on a phone; a record's app bar takes `MasterDetail.closeButton`.
- **Mouse and keys in a table**: a column title with a small arrow (`TableCol.onSort`) opens the order of the list; a right click opens what can be done with the line (`pickOption(at:)`, the same list as a long press on a phone); up, down and Enter go through the lines, and an open record follows them; down in a search box goes to the first line.
- **Popups open in the middle** (`showAppModal`, `lib/core/widgets/app_modal.dart`): a sheet from the bottom edge is a phone's. Never call `showModalBottomSheet`.
- **Add is in the header** (`AddAction`): a page says what it adds once; a phone shows it afloat at the bottom right, a computer in the header, always in the same place.
- **New sale is two panes**: the catalog (search, scan, photo search; a USB reader's code and Enter add the item) stays open on the left, and the bill builds up on the right. Ctrl+S takes the money, Enter in the amount completes the sale; then Ctrl+P prints (the main button on a computer) and Enter starts the next one.
- **Home** is an inset header, the figures in a grid, the quick actions in one row of cards, then the sections in two columns (charts and low stock; recent sales and the payment split).
- **Other pages stay readable**: every page opened over the tabs is centered at no more than `Layout.readable` (880) unless it is built for the whole window (`_page(wide: true)`: New sale, reports, the tables). Their `BottomActionBar` keeps a button's width, on the right.
- **Keys** (`lib/app/keyboard_shortcuts.dart`, above the router; the owner's picks, 2026-12-15): F2 or Ctrl+N New sale, Ctrl+K or `/` search (`/` types normally in a field), Ctrl+S presses the main filled button of the page's `BottomActionBar` (its save), Esc goes back from a page as the phone's back does (a page with unsaved changes still asks; a tab never leaves the app; dialogs, sheets and menus close themselves), F5 reads everything again, F1 lists them. Ctrl+S presses only what is on the page in front (`isInFront`): a tab hidden behind it, or under New sale, keeps its own top page and its buttons.
- **Focus you can see**: `Pressable` (house buttons, tiles) is reachable with Tab, presses with Enter or Space, shows a click cursor and a brand ring outside it while focused; Material buttons get a 2 px ring (ink on a filled button), rows and tiles a stronger `focusColor` tint. Rings show for keyboard use only.
- **Width used**: Home goes to two columns from a 1200 px window (the day's work left, the shop's other cards right), and neither column may end in empty space beside the other, whatever the shop has: `BalancedColumns` (`core/widgets/balanced_columns.dart`) measures the cards as they are and shares them out, keeping what ran out under the memos and who owes and what runs low on the right when that is as good; a list in the shorter column shows up to 12 rows instead of 5; a shop with little on Home gets the memos, or everything, over the full width. A new card on Home is one more `BalancedCell`. On a phone the order is the list's own, with who owes, what ran out and what runs low after the latest memos; Reports puts four figures to a row from `Layout.split`.

See ARCHITECTURE.md §14.

## 4. Quick actions

| Entry point | Actions (permission-filtered) |
| --- | --- |
| **The "+"** (phone and tablet, bottom right) | Tap: the tab's own thing (§3: New sale, Add customer / supplier, Add item). Long press: the create sheet below |
| **Create sheet** (the "+" long press; its tap where the role may not add the tab's own thing) | New sale · Scan & sell · Payment in · Payment out · Add expense · New purchase · Add item · Add party (`QuickAction.available`, `lib/app/shell.dart`). Scan & sell is for a store that tracks serial numbers (Item settings); a store that does not gets **Price checker** in its place, never both, switched as soon as the setting is saved. Price checker stays in More → Tools either way |
| **Sidebar New sale** (desktop) | New sale |
| **Home "Quick actions"** (`QuickActionGrid`, under the Overview) | The create sheet's list (Scan & sell or Price checker as above), in its order and colours, each on its own card: two rows of 4 on a phone, 320 wide included (3 to a row past 1.3× text, 2 past 1.6×), 4 + 4 on a tablet, one row on desktop. Seller home too. |
| **App-icon long-press** (`quick_actions`) | New sale · Scan & sell (or Price checker, as above) · Add expense |
| **Swipe on list rows** | Parties: call / WhatsApp / collect. Sales: share invoice / collect due. Expenses: delete (undo). |
| **Long-press on rows** | Context sheet: view, edit, share, duplicate (sale/purchase), delete |
| **Search everywhere** (Home app bar) | One field across the app's own pages and features (`appFeatures`, `lib/app/features.dart`; found by sound in either script), items (local), parties, invoices (server) with grouped results |
| **What you can do** (`/what-you-can-do`: More → Settings, and the empty search) | Every feature in one line with "Open"; one that is off has "Turn on" for the owner |

## 5. Screen blueprints

### 5.1 Home (owner / manager)

```
┌ (Shakib Electronics ▾)              🔍  🔔  (RU) ┐   ← gradient header
│ Good evening, Rahim                      ● Live │
│ Today's sales                                   │
│ ৳ 48,500                                        │
│ (Profit ৳6,200) (12.8% margin) (Returned ৳300)  │   ← today only; 0% margin before the first sale
└─────────────────────────────────────────────────┘
Overview
┌ Sales (month)      › ┐ ┌ Profit (month)       ┐   ← the name on one line across the tile,
│ [↗] ৳9.84L           │ │ [◎] ৳1.12L           │     the icon beside the figure; every name
│ ▲ +12.4% vs last month│ │ 11.4% margin         │     one size; the trend line never wraps
└──────────────────────┘ └──────────────────────┘
┌ Cash in hand         ┐ ┌ Customers owe ›      ┐   ← every figure on screen: 2 columns on a
┌ Expenses (month)     ┐ ┌ Purchases (month)    ┐     phone, 1 from 1.5× text, 3–4 on a tablet;
┌ Stock value                                    ┐     an odd tile out takes the whole row
Quick actions                                          ← the create sheet's actions the role may use
┌New sale┐ ┌Scan & sell┐ ┌Payment in┐ ┌Payment out┐     (`can(resource, action)`); Price checker in
                                                       Scan & sell's place when serials aren't tracked,
┌Add expense┐ ┌New purchase┐ ┌Add item┐ ┌Add party┐     each on a card: two rows
Recent sales                                     See all ›
Low stock · (1 out of stock ›) (2 running low ›) See all ›
Sales — last 30 days (bar) · Sales · purchases · expenses (area) · Payment status (pie)
```

The header holds **today** and nothing else: the month's growth beside today's
total read "৳0 ↘ −29.3%" on a morning with no sales. Every percentage goes
through `sharePercent` / `formatPercent`, so a figure with nothing to measure
against (no sales today, none yet this month) reads **0%**, never NaN, ∞ or
−100%, and a 0% trend badge is grey with a dash rather than a green arrow.
Things to act on (recent sales, low stock) come before the charts.

**While it loads** Home is laid out as it will be, so nothing moves when the
figures arrive: the real header (store, greeting, bell) with a bar for
today's total and the chips, the Overview's own tiles for the role (no profit
tiles without `viewPurchasePrice`) with names and icons in place and a bar
the size of a five-figure amount for each figure, and Recent sales as five
rows of a sale's height. Each bar is `_Pending`: a stand-in in the figure's
own style ("৳10,000", "+12.5%"), hidden and kept from screen readers, under a
shimmer. Before the store context has loaded, the role isn't known, so it is
the owner's tiles and chips. `test/home_loading_test.dart` pins every tile,
chip and section to its loaded place.

**Seller home:** greeting, "My sales today" card, quick actions (only a seller's), recent own sales,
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

**Collect sheet:** method chips (Cash · bKash · Nagad · Bangla QR · Bank),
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
- **Every field's label sits above it** (`LabeledField`) and stays there. Material's floating label moves while you type, notches the outline and renders differently on a disabled field — two dropdowns side by side did not line up. A required field is marked `*`.
- Numeric fields use the number keyboard and show the ৳ prefix. Money is formatted as you type.
- Inline validation on blur. Server `422` errors land on the same fields.
- Leaving with unsaved changes asks "Discard changes?"

### 5.6 Scanner

Full-screen camera with a framing box, torch toggle, front/back switch, a
**continuous mode** counter ("3 scanned"), and a beep plus haptic per read.
Scans that aren't found offer "Search instead" or "Create item with this code".
- **Ready before it is asked for, sharp where it matters** (`lib/core/scan_camera.dart`, `ScanCamera.kt`, NEXT_TASKS ৪৭; Android). Once the app is open, a shop that scans has the phone's camera service and the code reader loaded, without opening a camera. The box on screen is the camera's focus and light area from the first frame and stays so as the phone moves. While nothing is read the lens searches there again at 0.7, 2.5 and 5 s; a tap focuses under the finger, and 4 s later the box has it back. The camera opens zoomed as far as the phone's lens needs (1 to 1.8x) for a label to fill the box at a distance it can focus at. A code counts when its middle is in the box, the nearest to the middle of the box first.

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
- Supports system text scaling up to 200% without clipping. `test/screens/layout_test.dart` enforces it: every main screen at 1.0 / 1.3 / 1.6 / 2.0× and at 412 / 360 / 320 dp wide, in both languages, failing on any layout exception. Run it before calling a screen done.
- Contrast meets WCAG AA in both themes.
- Languages: **English** and **বাংলা** (ARB). Numbers, dates and currency follow the locale. Invoice PDFs embed Noto Sans Bengali so Bangla names render correctly.
- RTL isn't required (en/bn are both LTR), but use `EdgeInsetsDirectional` anyway.

## 8. Invoices and documents

- Built on-device from `GET /sales/:id/invoice` (`InvoiceData`, the same structure as web `lib/invoice-utils.ts`) so mobile and web invoices match.
- Formats: A4/A5 PDF (share/save/print) and **80 mm / 58 mm thermal** (Bluetooth ESC/POS printer, later in Phase 10).
- Header: store logo, name, address, phone. Lines: item, serial, warranty (if the store has warranty on and `printInInvoice`), custom fields (max 3 flagged `printInInvoice`). Totals, paid, due, footer note.

## 9. App icon, splash, store listing

- App name **My Store**. Icon (`python tool/make_icons.py .`, needs Pillow): an open goods box with an M on it (the owner's pick, 2026-12-16). Only the app's own greens (§2): on the tile the ground goes from `brand` `#059669` to `#065F46`, the box is white, its flaps `mint` `#6EE7B7`, the M `#065F46`; on a light ground the box is `brandDeep` `#064E3B`, the flaps `brandBright` `#10B981`, the M white; in one colour the M is cut out. The script draws the mark from its measures, with a heavier drawing up to 32 px. Android: the rounded tile as the legacy icon; adaptive icon = the green ground + the mark in the safe zone + a one-colour mark for themed icons; a white mark as the notification icon. iOS: full-bleed green square with the mark. Web: rounded tile as favicon and "any" icons, full-bleed maskable and Apple touch icons. Windows: `app_icon.ico` at every shell size. The launch screens (Android, iOS) are the mark on `#065F46`. `assets/branding/logo.png` is the in-app logo (the sign-in pages). The website's icons come from the same script (second argument `../store-management`). Vector files, the name beside the mark (English and Bangla) and one-colour versions: `design/logo` (its `source/logo.js` holds the same measures as the script: change both or neither).
- Splash: `flutter_native_splash`, brand color, logo only, no text. Under 1s.
- Screenshots (Phase 10): Home, POS, scan, invoice share, reports, dark mode.
