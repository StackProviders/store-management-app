# Invoices, invoice settings, default units, ad-hoc sale lines

Six asks, and they do not all live in this repo. `AGENTS.md` is explicit: the
server owns business rules, and an endpoint that does not exist is added in
`../store-management` first. Four of the six need that.

## 1. Where each ask lives

| # | Ask | Lives in | State today |
| --- | --- | --- | --- |
| 1 | Invoice / cash-memo PDF, medium size, printable, bn + en | **app** | A4 and 80 mm roll exist (`lib/core/pdf/invoice_pdf.dart`), both bilingual. No medium size, no cash memo. |
| 2 | Pick the cash memo in App settings | **app** | `AppPrefs.invoiceFormat` is `ask \| a4 \| roll80`, device-local. |
| 3 | Built-in units for a new store | **server** | `Unit` is per-org and nothing seeds it. A new store starts with **zero** units, so the item form's Unit dropdown is empty until someone adds one by hand. |
| 4 | Invoice settings: logo, which fields print, footer… | **server** then app | No invoice settings exist anywhere. The only print flags are `itemSettings.warranty.printInInvoice` and per-custom-field `printInInvoice`, both inside `organization.metadata`. |
| 5 | Those settings in the database, shared web ↔ app | **server** | Same as 4 — this *is* the storage half of 4. |
| 6 | Add a line to a sale without saving an item, no stock | **server** then app | `SaleItem.itemId` is **already nullable** in Prisma and `itemName` is a plain string, so the data model already allows it. What blocks it is validation: the mobile `saleLine` schema requires `itemId: objectId` (`lib/api/mobile/routes/sales.ts:46`), and the create action assumes every line has an item to move stock for. |

Two findings worth pulling out:

- **#6 is far cheaper than it looks.** No migration. It is a zod change, a
  stock-movement guard, and UI on both clients.
- **#3 is a real gap today**, not just a nicety. A brand-new store cannot pick
  a unit on the item form at all until it creates one.

## 2. The settings model

Invoice settings follow the shape `itemSettings` already uses — a key inside
`organization.metadata`, validated by a zod schema with defaults, returned by
`GET /stores/current` and written by `PATCH`. That is what makes web and app
agree by construction: one record, one schema, one default set.

```
organization.metadata.invoiceSettings
  paper          a4 | a5 | roll80 | roll58      default a5
  documentTitle  invoice | cash_memo | both     default invoice
  showLogo                                      default true
  showStoreAddress / showStorePhone             default true
  showCustomerPhone / showCustomerAddress       default true
  showBarcode                                   default true
  showAmountInWords                             default true
  showPaymentStatusStamp                        default true
  showSignatures                                default true
  showTotalQuantity                             default true
  footerNote     free text, bn or en            default ""
  termsNote      free text                      default ""
```

Everything defaults to what the current A4 invoice already prints, so an
existing store sees no change until someone edits the settings.

## 3. Order of work

Each step is useful on its own and nothing later breaks what came before.
Steps 1–4 are done; step 5 is what is left.

**Step 1 — app, no server needed. DONE.** The PDF itself: an A5 "medium" invoice and
a compact cash memo, both bilingual, plus the format picker in App settings.
Driven by an `InvoiceSettings` Dart model that **defaults to today's layout**
and reads `storeContext.invoiceSettings` when the server starts sending it. So
this step ships before the server work and gains the settings for free after.

**Step 2 — server. DONE.** `invoiceSettingsSchema` in `lib/zod-schema/`, read in
`GET /stores/current`, written by `PATCH /stores/current`, and honoured by
`toSaleInvoice()` so the web invoice and the app invoice stay one design.
Contract entry in `docs/mobile-api/API_CONTRACT.md`.

**Step 3 — server. DONE.** Seed the common units on store creation, and offer the
same set as a one-tap "add the usual units" for stores that already exist.
Candidate set, covering the shop types this app serves: pcs, box, carton,
dozen, pair, set, kg, gram, litre, ml, metre, foot, sq ft, roll, packet, bag.

**Step 4 — server. DONE.** `itemId` optional on a sale line; a line without one
moves no stock, reserves no serial, and earns no profit figure (there is no
cost to measure it against). Web parity in the sale form.

**Step 5 — app and web. MOSTLY DONE.** The invoice settings screen, the "add the usual units"
action, and the POS "quick line" that puts a one-off item on the bill.

## 4. What shipped, and what the server already had

Two things turned out to be cheaper than the plan assumed:

- **Ad-hoc sale lines needed no migration and almost no server code.**
  `SaleItem.itemId` was already nullable, and `queries/sales.ts` already
  guards every stock write with `if (item.itemId && item.itemId !== "")`,
  skipping the movement, the serials and the low-stock warning for a line
  without one. `assertItemsInOrg` already filtered empty ids. All that
  actually blocked it was validation: the mobile `saleLine` schema required
  `itemId`, and the two action signatures in `app/actions/sales.ts` typed it
  as `string`. Both now make it optional, with a `refine` that insists on an
  `itemName` when there is no item.
- **Unit seeding has one hook, not two.** better-auth's
  `organizationCreation.afterCreate` fires wherever a store is created — web
  or app — so `seedDefaultUnits` runs once in `lib/auth.ts`. Existing stores
  get the same set from `POST /units/defaults`, matched on short name so a
  store that already has "pcs" keeps the one it has.

### Step 5, as built

| Where | What |
| --- | --- |
| app | **Invoice settings screen** (`/invoice-settings`, in More → Store) over `GET`/`PUT /invoice-settings`, guarded against leaving with unsaved edits |
| app | **"Add the usual units"** on the Units screen and in its empty state, calling `POST /units/defaults` and saying how many were actually added |
| app | **POS additional item** (first shipped as the "one-off line"): name, price, quantity, straight onto the bill. `CartLine.isAdditional` sends no `itemId`, so no stock moves; the line wears an "Additional" chip. Tapping it edits the same three fields (warranty and custom fields stay with catalog lines). A search that matches no item offers *Add "name" to the cart*. While a name is typed, the sheet lists up to three catalog items it matches, in either script ("চার্জার" finds "Charger"), and tapping one puts that item on the bill instead. **Save to Items** opens the item form filled from the line, then swaps the line for the created item so the sale counts its stock |
| web | The invoice renderer now honours the settings: paper-independent toggles for the barcode, the paid stamp, the total quantity, and the customer's phone and address |

Fixing the web renderer also fixed a real bug: the store's address and phone
were **hard-coded to one shop** in `components/common/invoice.tsx`, so every
tenant's invoice printed "Chowmatha Bazar, Nandigram, Bogura". They now come
from `invoiceSettings.storeAddress` and `.storePhone`, and print nothing when
those are empty.

### Profit, after the fact

Shipping the one-off line exposed an older defect. `saleProfit` measured
revenue over the **whole invoice** but cost **per line**, and `lineCost`
treats a missing purchase price as a cost of zero. So a 500 taka repair
charge earned 500 taka of margin — and so did any catalog item whose cost had
never been entered.

`hasKnownCost` and `saleProfitOf` in `lib/sale-profit.ts` now count only the
lines whose cost is known, sharing an invoice-level discount across the
costed and uncosted lines in proportion to their line totals. An invoice
where every line has a cost is byte-for-byte unaffected, which the tests
assert directly. Stores with items missing a purchase price will see their
reported profit **fall** to the truthful figure.

### Still to build

A dedicated **invoice settings page on the web**. The settings are editable
from the app today and both clients read the same record, so the two already
agree — the web just has no screen of its own to change them from yet. The
web sale form also has no one-off line; the API accepts one, so it is UI only.
