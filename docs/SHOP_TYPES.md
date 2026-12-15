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

## The paddy and rice shop ("ধান-চাল", NEXT_TASKS ১৭)

The seventh type, for a trader who buys paddy from farmers and sells it to
mills by the truck. It is an add-on: every page, field and word below shows
only while `StoreContext.isPaddy` (the type is `paddy`), and the other six
types are exactly as they were. The server decides every weight and amount
(`../store-management/lib/paddy.ts`, API_CONTRACT 3.7); the app's
`lib/features/paddy/paddy_math.dart` is the same sums as a preview.

- **Words.** The people it buys from are কৃষক (farmers; suppliers and
  purchases underneath) and the people it sells to are মিল/পার্টি (mills;
  customers and sales underneath): `partyWords()` in
  `lib/core/party_labels.dart`. Nothing else about a party changes.
- **Units.** Stock is kept in kg and prices are said per maund. A variety is
  a product with two units, মণ over কেজি; the shop's maund is 40 kg until its
  owner changes it in More features (`StoreContext.maundKg`). A weight reads
  the way traders say it: 65 kg is "১ মণ ২৫ কেজি" (`formatMaunds`).
- **On from the start:** two units and today's price. **Off:** serial/IMEI,
  warranty, colour/size, photo search, MRP, barcode labels, installments,
  like any module the type's preset leaves out.
- **Its own switches**, off until the owner turns one on, and offered to no
  other type (`ModuleDef.onlyFor`): চালও কেনা-বেচা (`paddyRice`: the
  ready-made list offers rice too), দালালি কমিশন (`paddyCommission`),
  শতাংশে কাটতি (`paddyPercent`).
- **Items.** The ready-made list is the paddy varieties (মিনিকেট, ব্রি-২৮,
  ব্রি-২৯, স্বর্ণা, …). A new product starts as মণ over কেজি.
- **Buying from a farmer** is the ordinary purchase form
  (`lib/features/purchases`), so the payment sheet, dues and the supplier's
  advance (দাদন: money paid to a farmer ahead, then "অগ্রিম থেকে কাটুন") are
  the general ones. What differs is the line: it takes a weighing
  (`lib/features/paddy/paddy_purchase.dart`): gross weight, bags and the kilos
  off for each, kilos off per maund (ধলতা), a percentage once শতাংশে কাটতি is
  on, and the maund rate. The form, the purchase page and the printed memo
  show gross weight, what was deducted, net weight and the amount, one under
  the other. A weighed purchase opens for editing with its weighing; the
  server refuses any edit that does not send it again.
- **Selling to a mill** is by the truck (`paddy_trucks.dart`): Home's
  ট্রাকের হিসাব tile and More list the trucks with each one's profit; ট্রাকে
  বিক্রি makes one memo for one variety (loaded kilos at a rate per maund or
  per ton) with the truck number, driver, fare, labour and, once দালালি কমিশন
  is on, the commission per maund. Who pays the fare is chosen for each truck:
  ভাড়া আমার comes off that truck's profit, ভাড়া মিলের is only noted. The
  truck's page takes the mill's own weight and cut later, which fixes the
  amount, and prints the challan. A truck's memo is changed on the truck's
  page: the memo page offers no Edit for it. Cost and profit follow
  `showCostProvider`.
- **Today's rates** (আজকের দর, `paddy_reports.dart`): the today's-price tile
  and More open a page with two rates per maund for each variety, the buying
  rate (what a new purchase line starts at, `Item.buyRate`) and the selling
  rate (the sale price, what a new truck starts at). A variety's purchase
  price is its average cost; no rate moves it. Every other shop's today's
  price is the one-price page it was.
- **The day book** (ধান-চালের হিসাব, More): maunds bought and sold each day
  with the average rate, what is owed to farmers, what mills owe, the dadon
  farmers hold, and a way to the trucks for profit by truck.
- **An app from before this type** (below 3.3.0) is told a paddy shop is an
  ordinary one by the server, so it never asks its owner to pick a type and
  cannot change the type; it buys and sells there as in any shop.
