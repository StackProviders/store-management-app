# Shop types and modules

Step 1 of the My Store upgrade plan ("সহজ করা"). Decided by the product owner on
the plan page (StockDesk rounds 1–3, and My Store answers খ৫, খ৬, খ৯ of
2026-12-08). Do not add a type, module or home tile without their yes.

## The rule

A store is one of seven kinds of shop: electronics & mobile, grocery, pharmacy,
rod & cement, clothes & shoes, paddy & rice (its own section below), other.
Each kind comes with a preset of
**modules** (feature blocks). The owner switches any module on or off in
**More → আরও ফিচার**.

What is on = the type's preset + what the owner switched on − what they
switched off. The server computes it (`../store-management/lib/shop-profile.ts`)
and sends it as `modules` in `GET /stores/current` (API_CONTRACT 3.3). The app
shows a module's pages only while it is listed; the plan still decides whether
a page can be used.

| Module | On from the start for | Where it shows in the app |
| --- | --- | --- |
| IMEI & serial (`serial`) | electronics | serial switch and list in the item form, Scan & sell |
| Warranty (`warranty`) | electronics | warranty pages, item warranty, home tiles |
| Colour/size (`variants`) | electronics, clothing | variant stock in the item form |
| Photo search (`photoSearch`) | electronics, clothing | camera buttons (Items, POS, pickers, price checker) |
| MRP (`mrp`), Wholesale (`wholesale`) | pharmacy, grocery / grocery, rod & cement | item form prices |
| Two units (`dualUnit`) | pharmacy, grocery, rod & cement, paddy & rice | second unit in the item form |
| Shop loans (`shopLoan`), Salary & leave (`salary`) | nobody | More menu |
| Online orders, API keys, Detailed permissions | nobody ("for bigger shops") | More menu, store settings, roles |

`serial`, `warranty`, `mrp` and `wholesale` **are** item settings: switching
one in Item settings is switching the module.

Modules approved for step 5 (installments, batch, expiry, generic names,
shelf, loose goods, quick sale, today's price, challan, site dues, barcode
labels) are already in the server's presets; the app lists each once its pages
exist.

## Opening a shop

`/stores/new`, three steps: name and phone → kind of shop → what is on. The
store is created when the type is picked (`POST /stores` with `shopType` and
`phone`; no slug), so the last step shows what the server turned on. A typed
shop starts with its own Bangla units and product groups.

An existing store from before types is asked its type once, on Home, by its
owner. Until then it shows everything it showed before. A branch is the kind
of shop its main store is.

## Home

Today's sales with the cash that came in and what went on credit (staff: only
their own), then six tiles: মাল কেনা, বাকির খাতা, স্টক, the type's two, আরও.
A type tile whose page is not built yet is filled from মেমো, খরচ, হিসাব, ফেরত.
Whoever uses the phone can pick others and put them in their own order
(NEXT_TASKS ৩১): hold a tile, or App settings → হোমের বাটন সাজান. It is kept
on the phone for each shop, and "আগের মতো" goes back to these.
Under the tiles the day's work, each card as short as it can be (NEXT_TASKS ২১):
the drawer, what is expiring or running out, the new shop's steps still to do,
one line for all branches. Then the latest memos. A trial is one quiet line at
the bottom until its last week, when it moves to the top. Charts and the
month's figures are in Reports (হিসাব).

More features lists the modules by the work they are for (`ModuleGroup`), with
a search box. A new module also needs its page and the names people type for it
in `_modulePages` (`lib/app/features.dart`): the search and "কী কী করা যায়" list
it from there.

## Roles

The app offers মালিক (owner) and কর্মচারী (seller). Manager and viewer, and the
Roles & permissions page, appear once "Detailed permissions" is on.

## The paddy and rice shop ("ধান-চাল", NEXT_TASKS ১৭, ২৯)

The seventh type, for a trader who buys paddy and rice from the people around
and sells it on. The owner decided on 2026-12-15 that it works like any other
shop: customers and suppliers, ordinary purchases and sales. What is its own:

- **Units.** A new product starts as মণ over কেজি (40 kg), priced by the
  maund and counted in kilos; the ready-made list is paddy, then rice.
- **On from the start:** two units and today's price.
- **It buys first** (`StoreContext.buysFirst`): Purchases has the tab Sales
  has elsewhere, the big button adds a purchase, and Sales is a page of its
  own (`/sales-list`), opened from Home's first tile and More. A member who
  may not see purchases keeps the Sales tab.
- **Whose list opens first** is the other way round: a purchase opens on
  customers, a sale on suppliers (`billParties`, API_CONTRACT 3.8). The owner
  changes it in Store settings, as in any shop.

Version 3.3.0 also had purchases weighed by the bag, trucks to mills, a day
book and three switches. They are gone from the app and nothing was deleted: a
purchase weighed then still opens, prints and is edited by its weight
(`lib/features/paddy`), and a truck's memo is a memo. The server keeps their
routes for 3.3 phones.
