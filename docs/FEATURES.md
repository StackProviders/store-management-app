# Feature parity matrix: web → mobile

Built by reading the web app (`../store-management/app/(dashboard)`,
`app/actions/*`, `queries/*`, `lib/permissions.ts`, `prisma/schema.prisma`).
Every row is something the web does today. **Phase** refers to `PLAN.md`.

**Roles** (the presets in `lib/permissions.ts`; a store's owner may change
what manager, seller and viewer do, see §2 Roles & permissions):

| Role | Can do |
| --- | --- |
| **owner** | Everything |
| **manager** | Everything except deleting the store |
| **seller** | Create/update parties, categories, units, items and sales. Read and update online orders. No purchases, payments, expenses, staff or reports. Sees **only their own sales**, and may **delete only those** (`sales:delete` + the server's `canManageSale`). Not sales returns: reversing one needs `criteria.manageAllSales`. |
| **viewer** | Read only |

**Purchase price, cost and profit** are visible only to owner/manager
(`canViewPurchasePrice`) unless the owner turns "See cost prices and profit"
on for another role. The app hides these fields; the API also never sends them.

Legend: ✅ parity · ➕ mobile-only improvement

## Implementation status (2026-10-12)

✅ built · ⏳ waiting on outside setup or a decision · — not started

| § | Area | Status | Notes |
| --- | --- | --- | --- |
| 1 | Auth, onboarding, account | ✅ | Email OTP, Google (needs `GOOGLE_SERVER_CLIENT_ID`), store picker, invitations (+ `/invitations/:id` deep link), account, linked sign-in methods, devices, app lock, app settings (theme, language, invoice format, scan feedback). Upgrade-required / maintenance / suspended screens from `/config`. Magic link: — (needs App Links / Universal Links). |
| 2 | Store management | ✅ | Store settings, members, invitations, leave/delete, API keys, item settings. |
| 3 | Home | ✅ | Owner/manager dashboard and seller home, charts, quick grid, global search ➕, update-available prompt. |
| 4 | Items / catalog | ✅ | On-device catalog (offline search/scan), forms, serial manager, stock adjustment, photo search in Items, POS, Price checker and item picker, "create item with this code" on unknown scans, USB/Bluetooth scanners ➕, stock counted by option (Color × Size) ➕ ahead of the web (docs/VARIANT_STOCK_PLAN.md). |
| 5 | Parties | ✅ | Swipe call / collect, long-press actions, statement PDF ➕, customer SMS ➕ (§17). Import from phone contacts: — (needs a contacts plugin). |
| 6 | Sales (POS) | ✅ | Hardware scanner input, cart autosave and restore ➕, keep-or-discard on leave, invoice PDF A4 / 80 mm, returns, warranty checker. |
| 7 | Purchases | ✅ | Bulk serial receive, PDF, returns. |
| 8 | Payments | ✅ | Due-invoice allocation, receipt PDF ➕. |
| 9 | Expenses and loans | ✅ | Installment calendar, principal repay / reopen. |
| 10 | Staff | ✅ | Salary payments, leaves. |
| 11 | Online store | ✅ | Status tabs, pending badge. Push on new order: ⏳ (FCM). |
| 12 | Reports | ✅ | Filters, KPIs, trend, breakdowns, CSV share. PDF summary: —. |
| 13 | Tools, notifications | ✅ | In-app notifications with deep links. FCM push: ⏳ needs a Firebase project (`PLAN.md` open question 4) and `features.push` on the server. |
| 14 | Mobile-only | ✅ | App shortcuts, FAB sheet, offline banner, idempotent saves, Bangla UI with Bangla digits, dark mode. Bluetooth ESC/POS printing: ⏳ (printer models, open question 3). Offline sale outbox: — (out of scope, §15). Desktop: — (Phase 11). |
| 15 | Live data | ✅ | Real-time updates from other devices and the web (`/sync` long-poll, "Live" badge on Home), conditional GETs (`304` when unchanged), lists refresh in place, last-known data offline with its age shown. |
| 17 | Customer SMS ➕ | ✅ | Text a customer about what they owe, a bill they just ran up, or a payment just taken (bulksmsbd), each with a preview-and-confirm sheet showing the resolved message, its recipient and its billable parts. One control panel: a master switch, a switch per message, and editable English and Bangla wording with placeholder insertion. Bangla by default. Audited per party. Mobile-only: the web has no SMS feature. Needs `BULKSMSBD_API_KEY` / `BULKSMSBD_SENDER_ID` in the server env. |
| 18 | Platform administration | ✅ | Mobile-only, and new ground: the web dashboard has no admin screen. Console in App settings for a better-auth `admin` user (all stores, all users, audit log), and owner-level access to any store with a banner up for as long as it lasts. Needs `PLATFORM_ADMIN_USER_IDS` in the server env to make the first administrator. |
| 16 | Look and feel | ✅ | Mobile-first design system (UI_UX.md §2): gradient hero headers, floating glass tab bar, card rows, count-up numbers, shimmer loading, Phosphor icons, Plus Jakarta Sans + Noto Sans Bengali, premium launcher icon, banking-style lock screen. |

---

## 1. Auth, onboarding, account (Phase 1, 9)

| Web | Mobile screen | Capabilities | Notes |
| --- | --- | --- | --- |
| `/auth/sign-in` (email OTP, magic link, Google) | **Welcome → Sign in** | ✅ Email OTP with 6-box code input, OS autofill, long-press Paste and a Paste button (finds the code in pasted email text; Bangla digits accepted); tapping the boxes always reopens the keyboard · ✅ Google (native sheet) · magic link later | One sign-in per device, then never again (AUTH.md) |
| `/auth/sign-up` | (same flow) | ✅ OTP creates the account on first use | |
| `/account/stores` | **Store picker** | ✅ List stores with role badge · ✅ create store · ✅ pending invitations (accept/reject) | Shown when there's no active store or from the switcher |
| `/accept-invitation/[id]` | **Invitation** (deep link) | ✅ Accept / reject | ➕ Push "You were invited to X" |
| `/account/settings` (name, avatar, email change, linked accounts, sessions, delete account) | **Account** | ✅ Name · ✅ avatar (camera/gallery, crop) · ✅ change email (verification mail) · ✅ linked Google account · ✅ delete account (verification mail) | 2FA and passkey cards exist in web components but those plugins aren't enabled on the server. **Out of scope** until the server enables them. |
| Settings → Security → Sessions | **Devices** | ✅ List signed-in devices · ✅ revoke · ✅ "this device" marker | ➕ The web also gets a "Mobile devices" card (server Phase 1) |
| — | **App lock** ➕ | Biometric / PIN, re-lock after N minutes in the background | Default ON. This compensates for sessions that never expire. |
| — | **App settings** ➕ | Theme (system/light/dark) · language (English/বাংলা) · default printer · scan beep/vibrate · haptics | |

## 2. Store (organization) management (Phase 9)

| Web | Mobile | Capabilities | Perm |
| --- | --- | --- | --- |
| Organization switcher (sidebar) | **Store switcher** (Home app bar + More) | ✅ Switch instantly: per-store cache, `X-Store-Id` header | member |
| `/organization` name / slug / logo cards | **Store settings** | ✅ Name · ✅ slug · ✅ logo upload | `organization:update` |
| Members card | **Members** | ✅ List · ✅ change role · ✅ remove | `member:update/delete` |
| Invitations card | **Invite member** | ✅ Invite by email + role · ✅ cancel pending | `invitation:create/cancel` |
| — | ➕ **Roles & permissions** (Store settings, under Members) | Per store, what manager, seller and viewer may do with each feature: View / Add / Edit / Delete, each **None**, **Own** (only records that member created: sales and sales returns, purchases and purchase returns, payments, expenses and loans, warranty claims) or **All** · "See cost prices and profit" · reset a role to its default · the owner role is shown locked · a manager sees it read-only · the server checks every change (422 names the action) and enforces it everywhere, web included (server API_CONTRACT 3.1). The web dashboard has no editor yet | `roles:read` / `roles:update` |
| — | ➕ **Branches** (Store settings, under Roles; docs/BRANCHES_PLAN.md) | A shop in another place is a full store linked to a main store: its own stock, cash, sales, staff and invoices, under the main store's plan (Free 0, Basic 1, Business 3, Pro 10 branches, Unlimited any) · list the group with each shop's code, phone, address and your role, open any shop you work in · the main store's owner adds a branch (name, 2–6 letter code, phone, address; starts with the main store's items at stock 0, categories, units, settings and roles, customers and suppliers if chosen, never dues), links a store they already own (items matched by code, then name), edits or unlinks one (it keeps everything and needs its own plan) · a main store with branches can't be deleted until they are unlinked · the store switcher lists branches under their main store, the app bar shows the code · Plan & billing in a branch shows the main store's plan read-only (server API_CONTRACT 3.2). No web screens yet | `branches:read` (owner, manager); changes: owner of the main store |
| Leave / delete organization | Store settings → danger zone | ✅ Leave · ✅ delete (type the store name to confirm) | member / `organization:delete` |
| `/developers` + API keys card | **API keys** (read-mostly) | ✅ List · ✅ create (key shown once, copy) · ✅ delete | Same rule as web |
| Item settings sheet (custom fields, warranty presets, optional fields) | **Item settings** | ✅ Toggle serial tracking, MRP, wholesale, tax, description, category · ✅ warranty presets and custom periods · ➕ **Enable warranty** off (the default, as the server reads it) hides warranty everywhere: the Warranty checker / service / stock tiles and sidebar entries, the sale menu's Warranty claim, warranty chips on sale and cart lines, an item's warranty and claims, Home's warranty card, a customer's claims, a supplier's units and the warranty notification kind; warranty pages reached by link say it is off (`WarrantyGate`), a new sale carries no warranty and the invoice prints none, and the server takes no new claims. Nothing is deleted; it all returns when warranty is turned on, live · ✅ custom fields (max 8, max 3 printed on invoices), each typed Text, Number or Option with its list of choices (docs/VARIANT_STOCK_PLAN.md) | `items:update` |

## 3. Home / dashboard (Phase 7; quick actions from Phase 2)

| Web (`/overview` parallel routes) | Mobile **Home** | Notes |
| --- | --- | --- |
| `@stats`: revenue, growth, profit, expenses, purchases, hand cash, today revenue/profit, inventory value, total due, low stock count | ✅ Header: today's sales, ➕ today's profit and margin (0% before the first sale). ✅ **Overview** grid of the month's figures, every one on screen (2 columns on a phone), month growth on the sales tile (0% while the month has no sales). Profit and inventory value only for owner/manager. | One `GET /dashboard` call |
| `@bar_stats`, `@area_stats`, `@pie_stats` | ✅ Charts (`fl_chart`): sales vs purchases bars, revenue trend area, payment-method pie | Tap a chart → Reports with the same range |
| `@min_stock` | ✅ Low-stock list → item detail / "Purchase" shortcut | |
| `@sales` recent sales | ✅ Last 5 sales → sale detail | |
| — | ➕ **Quick actions** (under the Overview): the create sheet's actions on Home, each on its own card, two rows on a phone: New sale · Scan & sell · Payment in · Payment out · Add expense · New purchase · Add item · Add party (filtered by permission, same list as the sheet). A store that does not track serial numbers gets Price checker in Scan & sell's place (Item settings → Serial number tracking, off for new stores); Price checker stays in More → Tools either way | Some are also on the app-icon long-press menu |
| — | ➕ **Seller home**: sellers lack `report:read`, so they see "My sales today" (`/sales/summary`), recent own sales, quick actions | |
| — | ➕ Pull to refresh, last-updated stamp, offline banner | |

## 4. Items / catalog (Phase 2)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/items`, `/items/products` (workspace: list + detail panel, filters, tabs) | **Items** tab → Products / Services segments | ✅ Search (instant, on-device cache) · ✅ filter by category, status, type · ➕ Products and Services are swipeable tabs, each keeping its own search, filters and scroll · ➕ **Stock** filter: low, out, or ➕ *low or out of stock*; `/items/stock/<filter>` opens the list with it (and Active) already set, from Home's "See all", Home's out-of-stock / running-low shortcuts and low-stock notifications, and each row then names its alert level · ➕ **Tracking** filter: items kept serial by serial, or stock kept as a count (serial-tracked rows carry a Serial marker) · ✅ sort (➕ name A–Z / Z–A, newest / oldest added, recently updated, price, stock; remembered on the device) · ✅ stock badges (low / out) · ✅ infinite list · ➕ scan to find |
| `/items/products/[id]` (detail, gallery, stock, serials, transactions) | **Product detail** | ✅ Image gallery (pinch zoom) · ✅ prices (purchase price role-gated) · ✅ stock and min alert · ➕ an item kept in two units reads in the unit stock is counted in with the other under it (**498 meter** · ≈ 1.63 Box), and the rate it sells at beside the price it is bought at (৳4,550 per Box · ৳16 per meter) · ✅ serial numbers: the card lists only what is still sellable (so the count and the chips agree), with ➕ **All serial numbers** opening the full register — every unit with its state (in stock · sold · defective · at supplier · replaced · written off), a count per state, search and scan-to-find · ✅ inventory history (`/items/:id/transactions`) · ✅ publish online toggle · ✅ edit / delete |
| Item editor modal / `/items/products/[id]/edit` | **Item form** (full screen, sectioned) | ✅ Name, code (➕ scan barcode into the field, live availability check) · ✅ type · ✅ sale / purchase / MRP / wholesale price + min wholesale qty · ✅ max sale/purchase price · ✅ category multi-select · ✅ primary/secondary unit + conversion · ✅ opening stock, min stock alert, stock management toggle · ✅ tax rate · ✅ description · ✅ custom fields (from item settings; an option field is a dropdown, a number field a number keyboard) · ✅ serial tracking · ✅ images (camera/gallery, compress, reorder) · ✅ status draft/active/inactive · ➕ **count stock by option**: pick up to 3 option fields and the choices this item comes in, then share the stock on hand across the combinations (a serial-tracked item gives each unit its combination instead) |
| Serial number manager modal (auto-commit scanned serials) | **Serial manager** | ✅ Continuous scan with auto-commit (mirrors web `serial-number-manager` auto-commit) · ✅ manual entry · ✅ duplicate check (`/serials/check`) · ✅ remove (blocked when sold, `assertSerialsRemovable`) |
| Stock adjustment modal | **Adjust stock** sheet | ✅ +/− quantity, reason (➕ **All (n)** fills in the whole shelf; ➕ the field names the unit the count is kept in and converts as it is typed, so 500 meter shows ≈ 1.64 Box before it is saved) · ✅ serials for tracked items: adding scans the new units in, ➕ reducing opens the units in stock to tick off (search, select all, scan), since the server only takes back a serial it holds unsold · ➕ when a serial-tracked item's count disagrees with its serials, the item page says what each number is and offers **Recount stock** (`items:update`), which sets the count to the units that have a serial and records the correction in the stock history |
| `/items/services` | Services segment + detail + form | ✅ Sold like a product · ➕ the form asks only name, service charge (may be left empty and typed at the sale), category, tax and description (NEXT_TASKS ৪১) |
| `/items/categories` (+ detail, create, edit) | **Categories** | ✅ CRUD · ✅ item count · ✅ sort order (➕ drag to reorder) · ✅ items in category |
| `/items/units` (+ detail, create, edit) | **Units** | ✅ CRUD (full / short name) · ✅ usage count · ✅ unit setup dialog for primary/secondary |
| — (app only so far) | **Stock by option** ➕ | ➕ An item's stock counted per combination of its option fields (Color, or Color × Size): the item page shows what each holds, the till and the purchase form pick one per line, a scanned serial fills it in, stock adjustments move one combination, and `currentStock` stays their sum so every list, report and low-stock alert reads one number (docs/VARIANT_STOCK_PLAN.md) |
| — (app only so far) | **Barcode labels** ➕ (`/labels`, module `barcodeLabel`) | ➕ One list for the whole shop of the labels waiting to be printed, filled from products (several ticked at once), a purchase (offered right after it is saved; one label for each piece) or typed by hand · ➕ papers: 24, 30, 40 or 65 to an A4, an own grid, label-printer rolls; cut lines, start at any place of a used sheet, "Fill the page" · ➕ what a label shows is set for the shop · ➕ every size / colour has its own barcode, which is that size when scanned at the till, on a purchase or a transfer |
| Visual search (find item by photo) | **Camera search** ➕ | ✅ Take a photo → ranked matches, from Items, POS and the price checker · ➕ **on-device search**: an optional AI model the shop downloads once (never at install, sign-in or first run) and then matches photos offline, with the server search still offered beside every failure and "no match" (docs/VISUAL_SEARCH.md) · ➕ **live camera** on phones with that model: point at a product and it says which one, one tap picks it or puts it on the bill, barcodes are read on the way, and a product it does not know is taught by picking its name once |

## 5. Parties (Phase 3)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/parties` (list, customer/supplier filter, search) | **Parties** tab | ✅ Segments: Customers / Suppliers, each with its count · ✅ search ➕ by name, phone or area, in either script · ✅ balance chips (receivable/payable) · ➕ filters **To collect** (suppliers: **To pay**) · **Advance** · **Settled**, each with its count, and a total for the money ones · ➕ sort: newest, name, biggest balance (remembered) · ➕ swipe: call / WhatsApp / record payment. The list is held on the phone (`party_directory.dart`) because `GET /parties` filters by name only |
| `/parties/[id]` (detail, activity timeline, transactions table) | **Party detail** | ✅ Header: avatar, contact, balance · ✅ activity timeline (sales, purchases, payments) · ✅ transactions with row actions · ➕ one-tap "Collect payment" / "Pay" · ➕ share statement (PDF) |
| Party editor modal / `/parties/[id]/edit` | **Party form** | ✅ Type, name, phone, email, address, image, status · ➕ import from phone contacts |

## 6. Sales: POS (Phase 4)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/sales` (list, filters, summary cards, mobile cards) | **Sales** tab | ✅ Summary cards (total, received, due; profit role-gated) · ✅ filters: date range, status, payment status, party, search (invoice / party / item / serial) · ✅ infinite list · ✅ draft rows highlighted |
| `/sales/create` (transaction form: party autocomplete, item autocomplete, units, serials, warranty, custom fields, discount, payment, attachments) | **New sale (POS)** | ✅ Customer: party search or walk-in (name, phone, address) · ✅ add items by search (local cache), **barcode scan (continuous)**, camera visual search · ✅ quantity stepper · ✅ unit switcher (primary/secondary, `unit-switcher.tsx` logic) · ✅ wholesale price auto when qty ≥ min wholesale qty · ✅ serial number pick/scan per line · ✅ warranty per line (presets + custom) · ✅ custom fields · ✅ discount · ✅ payment: method (Cash · bKash · Nagad · Bangla QR · Bank; older Card/Other records still show), received amount → paid/partial/unpaid · ✅ notes, image/document attachment · ✅ save as draft or complete · ➕ sticky cart total bar, haptic feedback on scan, undo remove line |
| `/sales/[id]/edit` | **Edit sale** | ✅ Same form, pre-filled |
| Sales sheet / row actions (view, edit, delete, print) | **Sale detail** | ✅ Lines, totals, payment, party · ✅ edit / delete (role; a seller's own invoices) · ✅ list long-press: view / share / collect / edit / delete · ✅ **invoice PDF**: print (system or Bluetooth thermal printer later), share (WhatsApp etc.), save · ✅ start a return |
| `/sales/returns`, `/sales/returns/new` | **Sales returns** | ✅ List + summary · ✅ new return: pick sale (search/scan invoice) → returnable lines → qty, condition (resellable/damaged/defective), refund, serial · ✅ detail · ✅ delete (owner/manager: `criteria.manageAllSales`) |
| `/sales/warranty` (Warranty checker) | **Warranty** (Tools, one entry) | ✅ Search by serial / invoice / phone / name, ➕ or the claim number · ➕ scan serial or IMEI · ➕ three piles with one next step on each row: for the customer, to send to the supplier, at the supplier · ➕ the full claims list and the warranty stock register behind the ⋮ · ➕ what goes back is in a card per supplier it was bought from, all ticked, **sent in one go**, with a list to print, share or WhatsApp · ➕ **Write what came** on a supplier's card (or their page): tick units, then for each *gave another* (new serial, another model, extra charge, how many), *repaired it*, *took it off the account* (amount) or *gave nothing*, saved together |
| — (app only so far) | **Taking an item in** (Warranty, or a line of a sale) | ➕ How long is left, who bought it and when · ➕ what is wrong by tapping · ➕ **Replace** (scan or pick the new serial) or **Repair**; give later, another model with extra money, refund (owner/manager), refuse, or just keep it · ➕ everything is written in one call, then the customer's slip · ➕ a line that sold several serials is taken in unit by unit |
| — (app only so far) | **Warranty stock** (More) | ➕ Every defective unit in the supplier loop, across all suppliers, in three steps: **pending** (replaced from stock — the unit the customer handed back is on your shelf), **at supplier**, **completed** · ➕ tabs + search by item, supplier, serial, claim or purchase · ➕ units in hand, out, back, recovery rate · ➕ a unit's sheet draws the three steps and says the next move; **Send to supplier**, **Write what came**, what the supplier did once it is done, the purchase a replacement came on, take the last step back when it was a mistake, open its claim or its return (`purchase:read`; sending needs `warranty:update`, writing what came `purchase:create`, taking back `purchase:delete`) |

## 7. Purchases (Phase 5)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/purchase` (list, filters, summary) | **Purchases** (More) | ✅ Same filters and summary as sales |
| `/purchase/create`, `/purchase/[id]/edit` | **New / edit purchase** | ✅ Supplier · ✅ items with cost price · ✅ serial entry with continuous scan (bulk receive) · ✅ reference no, invoice date, due date · ✅ paid amount → payment status · ✅ status · ➕ **warranty goods on the same memo**: the supplier's owed replacements are one tap away, ticked in with their new serials at ৳0 (or what was charged) and saved with the bought goods; on an edit they sit apart and one taken off is owed again |
| Purchase detail / print | **Purchase detail** | ✅ Lines, totals · ✅ PDF share/print · ✅ start a return · ➕ a supplier's free warranty replacement is badged **Warranty replacement** in the list and on the detail, instead of reading as an ordinary ৳0 paid bill, and so is each such line on a bill with bought goods (it opens the claim) |
| `/purchase/returns`, `/purchase/returns/new` | **Purchase returns** | ✅ List, summary, new (from returnable purchase), detail, delete |
| — | **Replacement returns** | ✅ Type switch refund / replacement with an expected-back date · ✅ *Awaiting replacement* filter · ✅ receive the supplier's replacement (zero-cost purchase → stock in) · ➕ the whole supplier loop in one page: **Warranty stock** (§6) |

## 8. Payments (Phase 3)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/payment/in`, `/payment/out` (list, filters, editor modal) | **Payments** (More) → In / Out tabs | ✅ Filters: party, method, date · ✅ summary |
| Payment editor (party combobox, due invoices) | **Record payment** | ✅ Party · ✅ due invoices for that party · ✅ amount, method, date, reference, receipt no, description, image · ✅ edit / delete · ➕ share receipt PDF |
| Payment detail, sale / purchase detail | **Payment ↔ invoice links** | ✅ Pick which sales (in) or purchases (out) a payment settles; picking fills the amount, a typed amount spreads oldest-first, the rest stays an advance · ✅ editing keeps or changes the split · ✅ payment detail lists the invoices it paid · ✅ sale / purchase detail lists its payment history · ✅ transaction ID field for bKash / Nagad / Bangla QR / Bank |

## 9. Expenses and loans (Phase 6)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/expenses` (list, filters, editor modal) | **Expenses** | ✅ ➕ The month (‹ ›, or any range): what the shop spent, by kind (a tap filters the list), the owner's own spending and loans paid back apart; every expense under its day · ✅ CRUD with attachments (camera receipt) · ➕ **Add expense**: an amount and one tap for what, today and cash unless changed, the rest folded under More details; save and add another; shop or personal (`expenses:update`); the shop's own kinds, as on the website (NEXT_TASKS ৪৯) |
| `/expenses/loans` (cards, summary) | **Loans** | ✅ Summary cards · ✅ loan cards (installment / cot / bank) |
| `/expenses/loans/[id]` (installments, calendar, principal panel, documents, history) | **Loan detail** | ✅ Installment list (mark paid/unpaid → linked expense) · ✅ calendar view · ✅ principal repay / reopen (cot/bank) · ✅ documents gallery · ✅ history |
| Loan editor modal | **New loan** | ✅ Title, type, total/principal, frequency, count, start date, interest (percent/amount), notes, attachments · ✅ schedule preview before save |

## 10. Staff (Phase 8)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/staff` (cards, summary, section tabs) | **Staff** | ✅ Summary (`/staff/stats`) · ✅ staff cards (linked member's name/photo) |
| `/staff/[id]` | **Staff detail** | ✅ Profile (designation, phone, salary, type, join date, status) · ✅ salary payments (record → auto expense, delete) · ✅ leaves |
| Staff editor modal | **Staff form** | ✅ Pick an assignable member · ✅ HR fields |
| `/staff/leaves` + leave editor | **Leaves** | ✅ List / filter · ✅ create · ✅ approve / reject · ✅ delete |

## 11. Online store (Phase 8)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/online-orders` | **Online orders** | ✅ Status tabs (pending, confirmed, processing, shipped, delivered, cancelled) · ✅ search · ✅ pending badge on More and the app icon · ➕ push on new order |
| `/online-orders/[id]` | **Order detail** | ✅ Customer (➕ tap to call / map) · ✅ items · ✅ update status and payment status · ✅ delete |
| Item "publish online" | Item detail toggle | ✅ (Phase 2) |

## 12. Reports (Phase 7)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/reports` (filters, KPI cards, trend chart, breakdown charts, performance tables, CSV export) | **Reports** | ✅ Filters: date range presets, group by day/week/month, customer, category, item, payment method/status · ✅ KPIs (cost/profit role-gated) · ✅ trend chart · ✅ breakdowns · ✅ top products / customers tables · ✅ CSV export → share sheet · ➕ PDF summary share |

## 13. Tools and notifications (Phases 2, 4, 8)

| Web | Mobile | Capabilities |
| --- | --- | --- |
| `/tools/price-checker` | **Price checker** | ✅ Search · ➕ **scan barcode → instant price** (offline from the local cache) · ✅ sale / wholesale / MRP / stock (purchase price role-gated) |
| `/sales/warranty` | **Warranty checker** | See §6 |
| Notification bell (list, unread, mark read) + web push | **Notifications** | ✅ List, unread badge, mark one/all read, tap → deep link · ✅ **FCM push** (loan installment due, new online order, etc.: everything `sendOrgNotification` sends) |

## 14. Mobile-only improvements (summary)

| ➕ Improvement | Where |
| --- | --- |
| App-icon shortcuts: New sale, Scan & sell (Price checker when serials aren't tracked), Add expense | `quick_actions` |
| A "+" on each tab for what that tab adds (New sale, Add customer / supplier, Add item); long press → the quick create sheet (permission-filtered) | Shell (`ContextFab`) |
| Continuous barcode/QR/IMEI scanning with beep + haptic (native beep on Android, follows media volume) · 1080p camera, auto zoom steps while nothing reads, pinch / slider zoom, tap to focus · scan from a gallery photo or a full-resolution camera shot | POS, purchase, serial manager, price/warranty checker, items search |
| Offline catalog: instant search and scan, works without a network | Drift cache + `/catalog/sync` |
| Safe retries: idempotent saves, no duplicate invoices on flaky networks | API client |
| Invoice and statement PDFs shared to WhatsApp | Sale/purchase/payment/party |
| Call / WhatsApp a party from lists and details | `url_launcher` |
| Biometric / PIN app lock | Security |
| Bangla UI + BDT formatting | l10n |
| Dark mode, large-text and screen-reader friendly | Design system |
| Desktop layout (sidebar + master-detail + keyboard shortcuts + USB scanner) | Phase 11 |

## 15. Explicitly out of scope (for now)

- Two-factor auth and passkeys: web components exist, but the server plugins aren't enabled.
- Visual-search **re-indexing** (`reindexItemImagesAction`): an admin/batch task, stays on web.
- Developer docs page content (`/developers`): the app only manages API keys.
- Offline **creation** of sales (an outbox for queued sales). Planned as an optional Phase 10 item after the online flow is solid, because invoice numbering and stock checks are server-side.

## 17. Customer SMS ➕ (mobile-only)

The web app has no SMS feature; this is the app's own, with its endpoints added
to the mobile API (`../store-management/docs/mobile-api/API_CONTRACT.md` §15).
Bangla is the default language, and the shipped Bangla wording is what a
Bangladeshi shopkeeper would send rather than a translation of the English.

| Mobile | Capabilities | Perm |
| --- | --- | --- |
| **Party detail → Due reminder** card | ✅ Text a customer their balance · ✅ last-send line (sent / failed, with the gateway's reason) · ✅ full history per party, each row labelled with which message it was. Hidden unless the customer owes money and the store has that message on; a customer with no usable phone number keeps the card but not the button, and says why | `parties:update` |
| **Parties list** long-press → Send SMS | ✅ The same sheet from the list | `parties:update` |
| **At the counter** (checkout sheet) | ✅ A **Payment date** switch, folded away and off by default, that takes when the customer promised to settle — offering the next midday in the shop's own timezone, with both the date and the time editable · ✅ a **Text the customer** switch, off by default, that sends the message on confirm with no second approval step · both appear only while the bill is unpaid, and the message switch only where this store would really text this customer | `sales:create` · `parties:update` |
| **After a sale** (POS success sheet) | ✅ "Text the customer" when the sale left a due and nothing was sent at the counter · ✅ opt-in receipt for a sale paid in full · the message names the bill total, what was paid and what is still owed, and `{due}` is that bill's own balance so the three figures agree · offered only for a saved customer with a usable number, never for a walk-in or a draft | `parties:update` |
| **When collecting a payment** | ✅ A **Text the customer** switch on the payment form, off by default, for money coming in from a customer this store would text; on save it sends what was taken and what is still owed | `parties:update` |
| **Preview and confirm sheet** | ✅ The message as the **server** resolved it · ✅ editable before sending · ✅ English / বাংলা toggle · ✅ live character count, part count and a unicode badge naming the character that forced it · ✅ the recipient number as the gateway will dial it | `parties:update` |
| **More → Customer SMS** | ✅ A master switch, then one switch per moment in the shop's day (due reminder, sale with a due, paid-in-full receipt, payment received; ➕ in a shop with warranty, *warranty item is ready*, off until switched on, which the server sends by itself when a waiting customer's unit comes in, and the claim says they were told) that reads as **disabled** while the master is off · ✅ default language · ✅ English and Bangla wording behind a disclosure — a sale left unpaid keeps its wordings (with or without a promised date, or on installments) under its one switch · ✅ tap-to-insert placeholders scoped to what that message can fill, and a live worked example · ✅ server-side validation (422 lands on the field) · read-only for a member who may not edit | read: `parties:read` · edit: `organization:update` |
| **Sale detail** | ✅ Shows what the customer promised, in the shop's own timezone | `sales:read` |
| **Notifications** | ✅ An owner or manager is told when a customer promises a payment date, and again on the day it comes due: who, how much, by when, and the number to ring, in the store's own language (Bangla by default) · ✅ tapping one opens a **details page** with that bill's customer, balance and promise, and Call / Customer / Collect payment one tap away | owner · manager |
| **On the promised day** | ✅ The shop is notified, and the customer is texted that it is due today — once per bill, skipped if it was settled meanwhile, and switchable off (`Due today reminder`). The only message the app sends without someone tapping Send | — |

**Notifications were invisible, and are not any more.** Store-wide
notifications are written with `userId: undefined`, which Prisma leaves out of
the document entirely; the read filter asked for `userId: null`, and on
MongoDB that does not match a missing field. Every store-wide notification
ever written was therefore hidden in the app — months of low-stock alerts, and
then the promised-payment ones — and the bell badge sat at zero. Fixed in
`queries/notifications.ts`, which now matches both shapes so the history
appears without a migration. The same trap would have made the day-of sweep
find nothing; both are pinned by tests.

**A promised payment date.** Taking one at the counter is a switch that starts
folded away and off: most bills are settled on the spot, and a date nobody
asked for would be a promise the shop never took. Switched on it offers the
**next midday in the shop's timezone** — today's if midday has not passed,
tomorrow's if it has, so the default is never a moment already gone — and both
the date and the time can be changed. It travels as UTC and is chosen and shown
as the shop's wall clock (`core/utils/dates.dart`), so "12:00" means midday in
the shop even on a phone set to another timezone (an emulator on UTC, say).
A sale that carries one uses the dated SMS wording, and tells the store's
owners and managers that a promise was made.

**A failed SMS never touches the money.** The sale or the payment is saved by
its own request and committed first; the message is a separate request on top
of it, offered after the fact. Dismissing the sheet changes nothing, and a
gateway that is down, an unwhitelisted IP or an empty SMS balance cannot fail
or undo work at the counter. Every attempt is recorded either way.

**Money and alphabet.** An SMS of GSM-7 characters carries 160 per part; any
Bangla letter (or a `৳`) makes the whole message unicode at 70 per part, and
the gateway charges per part. `lib/core/utils/sms_text.dart` mirrors the
server's measurement so the counter keeps up with typing, and the same cases
are pinned in both repos' tests. `{due}` is `Tk 1,25,000` in English and
`৳১,২৫,০০০` in Bangla for exactly this reason.

**Not sending twice.** A sale or a payment gets one message, ever; a due
reminder may be repeated but not with the same words inside two minutes. Every
send also carries an `Idempotency-Key`, so a retried request replays one
response.

**Numbers typed in বাংলা.** Every numeric field normalises Bangla digits
(০-৯) to 0-9 as they arrive (`DigitsInputFormatter`), and every number read
back out of a field is parsed with `parseWholeNumber` / `parseDecimal`, which
read both scripts. Before this, a phone set to বাংলা typed amounts that never
appeared (`FilteringTextInputFormatter.digitsOnly` is `[0-9]` only), and the
three fields that had no formatter at all — a party's opening balance, a custom
warranty period, a loan's interest — accepted Bangla digits, displayed them,
and then failed their own validator or silently saved 0.

## 18. Platform administration (mobile-only)

Who runs the service, as opposed to who runs a shop. The web dashboard has no
such screen: better-auth's `admin()` plugin was configured but nothing used it,
so this is the first place the role means anything. Server contract:
`../store-management/docs/mobile-api/API_CONTRACT.md` §16.

**Who is an administrator.** A user whose better-auth `user.role` is `admin`
(`lib/platform-admin.ts` on the server). Everyone who signs up is `CLIENT`.
Store roles — owner, manager, seller, viewer — say nothing about it: a shop
owner is not an administrator of this service. `GET /me` reports
`user.platformAdmin`, and that is what puts **App settings → Platform → Admin
console** on the screen. Nothing else about the app changes.

**The console** (`features/admin/admin_screens.dart`, `/admin`):

| Screen | What it holds |
| --- | --- |
| Overview | Stores, users, devices, sales today and over 30 days, products, pending invitations |
| Stores | Every store with its owner, member, product and invoice counts. Search, and sort by newest / name / members |
| Store | Profile and totals, the member list with role changes and removals, rename, and delete (type the name) |
| Users | Every account, filtered to all / admins / suspended. Search by name or email |
| User | Their stores, their app devices, active sessions; grant or withdraw administration, suspend or restore, sign out everywhere |
| Audit log | What administrators changed and when (`SecurityEvent`), newest first |

**Opening any store.** "Open this store" on a store's page is the whole point
of the feature: the server grants an owner's role for a store the admin is not
a member of (`X-Store-Id` + `viaPlatformAdmin`), so the app that follows is the
ordinary app — POS, items, parties, reports, store settings, deletes — with an
owner's permissions. The store joins the session's store list marked `viaAdmin`,
so the switcher goes back and forth, and a **violet bar across the top of every
tab** names the store and says "You are not a member of this store" until the
admin taps Leave. `GET /stores/current` reports the same thing as
`adminAccess: true`, so the bar cannot be missing while the app is editing
somebody else's shop.

Leaving takes the store out of the session and removes what this device kept of
it: the cached store context, the drafts started in it, its catalog file, its
photo-search vectors, and (because those files are keyed by a hash, not by
store) the whole conditional-GET cache. The admin's own store revalidates on the
next screen.

**What it does not do.** API keys stay the shop's own — they belong to the user
who created them, so an admin sees and creates only their own in that store.
An admin is not a member, so there is nothing to "leave" in Store settings, and
no invitation is accepted on their behalf.

**Guard rails.** Self-protection is on the server, and the app shows what it
decides: an admin cannot ban their own account or sign themselves out from
another account's page, the only administrator cannot withdraw their own role
(`409 LAST_ADMIN`), and a store cannot be left without an owner
(`409 LAST_OWNER`). Deleting a store needs its name typed, and says in the
sheet that items, invoices, parties, reports and members all go with it. Every
admin write is recorded as a `SecurityEvent` — including the moment a store was
opened — and the audit log is in the console.

**Reachability.** A platform admin may own no shop at all. The router therefore
allows `/admin*` while the session has no active store, and the store picker
carries an "Admin console" button, so an admin is never stranded on the picker
with nothing to pick.
