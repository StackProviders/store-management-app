# Returns, Exchange & Warranty Service — design and workflow

Proposal for review. Nothing in this document is built yet. Once it is accepted it
becomes the implementation reference (same role as `PLAN.md` for a phase), and
`FEATURES.md` / `../store-management/docs/mobile-api/API_CONTRACT.md` get their rows.

Scope: one connected after-sales loop — customer brings a unit back → coverage is
checked → it is swapped, queued, repaired, refunded or rejected → the defective
unit goes to the supplier → the supplier's replacement comes in → the waiting
customer is handed their unit. Plus the plain exchange case (customer returns A
and takes B, pays the difference) on both the sales and purchase side.

---

## 0. What we're building, in plain language

1. **Return tracking with history.** For any sale or purchase, see what was
   returned, by whom, when, why — and *what went out instead*. "This customer
   returned this item and took that one" becomes one linked record, visible from
   the sale, the customer, and the item.
2. **Warranty is checked first, always.** Before anything else, the server
   decides: is this unit still under warranty? The answer (and the remaining
   days) is the gate for every free action.
3. **In warranty + stock available → swap now.** One tap: the customer walks out
   with a new unit, stock moves, the new serial is tied to the customer, and the
   replacement carries the *remaining* warranty of the original (store setting).
4. **In warranty + no stock → the warranty queue.** The claim is parked as
   *awaiting stock* against a specific item. When stock arrives from anywhere
   (purchase received, supplier replacement, resellable return, manual adjust-in)
   the claim flips to *ready for handover* and the shop gets a notification. Hand
   it over when the customer comes.
5. **Supplier side closes the loop.** The defective unit can be sent to the
   supplier as a *replacement* purchase-return; the unit that comes back is
   received as a zero-cost purchase, which is exactly the stock that releases the
   waiting claim.
6. **Production grade:** every state change is an auditable event, money and
   stock move only through the existing server primitives, permissions are
   enforced server-side, and every number in the reports comes from a stored
   record — never recomputed guesswork.

---

## 1. Where we are today

### 1.1 What already exists (verified in the repos)

| Piece | Where | Behaviour |
| --- | --- | --- |
| Warranty on a sold line | `SaleItem.warrantyLabel`, `SaleItem.warrantyDays` | Captured at POS from item settings presets. |
| Warranty checker | `queries/warranty.ts` `lookupWarranty` · `GET /warranty/lookup?q` · app `WarrantyScreen` (`lib/features/tools/tools_screens.dart:188`) | Search by serial / invoice / phone / name → computes expiry, days remaining, `active · expiring-soon · expired`. Read-only. |
| Sales return | `queries/sales-returns.ts` · `POST /sales-returns` · app `lib/features/returns/returns_screens.dart` | Per-line qty + `condition` (`resellable \| damaged \| defective`), restocks only resellable, un-sells those serials, `party.balance -= refund`, status forced to `completed`. |
| Purchase return | `queries/purchase-returns.ts` | Mirror image on the supplier side. |
| Returnable lookup | `getReturnableSale` / `getReturnablePurchase` | Sold qty minus already-returned qty, per item. |
| Stock movement | `adjustStock` in `queries/inventory.ts` | Single choke point. Writes `Item.currentStock` + an `InventoryTransaction` row. Types today: `sale, return, adjust-in, adjust-out, purchase, cancel, sales-return, purchase-return`. |
| Serial tracking | `SerialNumber` (`isSold`, `soldAt`, unique `[orgId, serialNo]`) | Flipped by `syncSerialNumberStatus`. |
| Money | `Sales` increments party balance by the **due** part only; `Payment` `IN` decrements / `OUT` increments the party balance; `SalesReturn` decrements it by the refund. | Already consistent — we reuse all of it. |
| Item settings | `organization.metadata.itemSettings` JSON (`lib/zod-schema/item-settings-schema.ts`) | Warranty presets + custom periods. No migration needed to extend. |
| Change tracking | `lib/sync/scopes.ts` → app `notifyChanged` | `returns` scope already exists and the app watches it. |

### 1.2 The gaps this plan closes

| Gap | Consequence today |
| --- | --- |
| A return has no link to what went out instead | Exchange is recorded as a return + an unrelated invoice. Nobody can answer "what did they take instead?" |
| Warranty has no *claim* record | The checker can only tell you a date. There is no case, no status, no queue, no history, no accountability. |
| No "waiting for stock" concept | The shop writes it in a notebook. Stock arrives and nobody remembers who was promised what. |
| A returned/defective unit can only be `damaged`/`defective` (written off) or restocked | A warranty unit is neither: it must leave the customer's hands without re-entering sellable stock, and may later go to the supplier. |
| No supplier-replacement loop | A free replacement from the supplier has to be faked as a purchase with no link to the claim it settles. |
| `ReturnItem` links `itemId` only, not the sale line | Returnable quantities are allocated across duplicate lines by a heuristic (`buildReturnedByItem`); different prices/warranties on two lines of the same item are indistinguishable. |
| A `SalesReturn` has no author | Sellers can delete their own invoices but no return — "a return carries no author" (`deleteSalesReturn`). |
| `SalesReturn` has no refund mode | A cash refund to a walk-in customer never reaches any ledger. |

---

## 2. Design decisions (and why)

| # | Decision | Why |
| --- | --- | --- |
| D1 | **A warranty claim is its own collection** (`warranty_claims`), not a status on a return. | A claim can live for weeks, change hands, go to the supplier, and end as a replacement *or* a repair *or* a refund *or* a rejection. A return is a one-shot document; a claim is a case with a lifecycle. |
| D2 | **A free warranty replacement creates no sales invoice.** | A ৳0 invoice inflates invoice counts and sales reports, burns an invoice number, and restarts the warranty clock. The claim record is the document; the app prints a *claim slip / handover slip* instead. (See §12 Q2 if you want the invoice anyway.) |
| D3 | **A paid exchange *is* a sale.** Return + new invoice are created in one transaction and cross-linked. | Revenue, stock, serials, warranty on the new line and the party ledger must all behave exactly like a normal sale — so reuse that code path rather than reinventing it. |
| D4 | **A unit under warranty service never re-enters sellable stock.** | It is broken. Restocking it would let POS sell it. The replacement going out is the only stock movement; that `-1` *is* the warranty cost. |
| D5 | **Coverage is decided by the server**, from the sale line's `warrantyDays` and `invoiceDate`. The client only renders it. | AGENTS.md rule: business rules are the server's. Also prevents "device clock" disputes. |
| D6 | **Out-of-warranty is not a dead end** — a manager can override with a reason (goodwill), but then the resolution must be a *paid* repair/replacement, which goes out as a normal sale. | Real shops do this; it must be visible and attributable, not a silent free giveaway. |
| D7 | **The queue is released by `adjustStock`,** the single stock choke point, not by a cron. | Whatever brings stock in (purchase, supplier replacement, resellable return, adjust-in) releases waiting claims in the same transaction. No polling, no drift. |
| D8 | **`Item.reservedStock` is a stored counter** written only by claim transitions, with a reconcile script. It counts units *on hand* earmarked for claims that are **ready to hand over** — so `currentStock − reservedStock` is always what POS may sell, and queueing a claim while stock is 0 reserves nothing. | POS needs "Available 3 (1 reserved)" without an extra aggregate query per item in the on-device catalog, and a counter that can go "negative available" would be unreadable. |
| D9 | **Replacement warranty = remaining days of the original**, store-configurable to `restart`. | Otherwise a customer could roll their warranty forever by claiming on the last day. |
| D10 | **Every state change writes a `warranty_claim_events` row** (who, when, from → to, note). | Audit, dispute handling, and the timeline UI all read one place. |
| D11 | **New `warranty` permission resource**, not reuse of `sales`. | A seller may open and hand over claims; only owner/manager may override coverage, refund or delete a claim. Gated with `StoreContext.can('warranty', …)` as the rules require. |
| D12 | **Additive schema only.** No field is renamed or removed; `isSold` stays in sync with the new serial `status`. | MongoDB + Prisma: additive fields need no migration, old documents keep working, and the web app keeps running unchanged while the app ships. |

---

## 3. Workflows

### 3.1 Warranty claim — the main flow

```
            ┌──────────────────────────────────────────────┐
            │ 1. IDENTIFY                                  │
            │ scan serial / IMEI, or type invoice no,      │
            │ phone, customer name                         │
            │ GET /warranty/claims/eligibility?q=…         │
            └───────────────────────┬──────────────────────┘
                                    ▼
            ┌──────────────────────────────────────────────┐
            │ 2. COVERAGE GATE  (server decides, FIRST)    │
            │ soldAt + warrantyDays → expiry, daysLeft     │
            └───────┬──────────────────────────┬───────────┘
                    │ in warranty              │ expired / none
                    ▼                          ▼
      ┌───────────────────────┐   ┌──────────────────────────────┐
      │ free actions unlocked │   │ red card. Manager may        │
      └───────────┬───────────┘   │ override (reason required)   │
                  │               │ → paid repair / paid         │
                  │               │   replacement = normal sale  │
                  │               └──────────────────────────────┘
                  ▼
      ┌─────────────────────────────────────────────────────────┐
      │ 3. OPEN CLAIM  → WC-1001, status `open`                 │
      │ issue text, photos, accessories, serial, qty            │
      │ serial status → `defective`   (stock untouched, D4)     │
      └───────────┬─────────────────────────────────────────────┘
                  ▼
      ┌─────────────────────────────────────────────────────────┐
      │ 4. RESOLUTION — the app shows live stock for this item   │
      └───┬──────────┬──────────────┬──────────────┬────────────┘
          │          │              │              │
   stock ≥ 1    no stock      needs repair     reject / refund
          │          │              │              │
          ▼          ▼              ▼              ▼
   ┌────────────┐ ┌──────────────┐ ┌───────────┐ ┌──────────────────┐
   │ REPLACE    │ │ QUEUE        │ │ IN REPAIR │ │ rejected (reason)│
   │ NOW        │ │ awaiting_    │ │ → resolved│ │ or refunded via  │
   │ pick serial│ │ stock        │ │  repaired │ │ a SalesReturn    │
   │ stock −1   │ │ promised to  │ └───────────┘ │ (type=warranty)  │
   │ `warranty- │ │ the customer │               └──────────────────┘
   │  out`      │ └──────┬───────┘
   │ → resolved │        │
   └────────────┘        ▼
              ┌──────────────────────────────────────────┐
              │ 5. optional: SEND TO SUPPLIER            │
              │ PurchaseReturn(type=replacement,claimId) │
              │ status `with_supplier` · stock untouched │
              └──────────────────┬───────────────────────┘
                                 ▼
              ┌──────────────────────────────────────────┐
              │ 6. STOCK ARRIVES (any source)            │
              │ adjustStock(+) → promoteWaitingClaims()  │
              │ oldest claim first → `ready_for_handover`│
              │ reserved +1 · Notification to the shop   │
              └──────────────────┬───────────────────────┘
                                 ▼
              ┌──────────────────────────────────────────┐
              │ 7. HAND OVER                             │
              │ pick serial · stock −1 · reserved −1     │
              │ (high priority first, then oldest)       │
              │ replacement warranty = remaining days    │
              │ → resolved / replaced · print slip       │
              └──────────────────────────────────────────┘
```

**Status machine**

```
open ──► in_repair ──────────────┐
  │                              ├──► resolved   (replaced | repaired | refunded)
  ├──► awaiting_stock ──► ready_for_handover ──┘
  │          ▲                   
  └──► with_supplier ────────────┘
open/awaiting_stock/with_supplier ──► rejected | cancelled
```

Allowed transitions are enforced server-side; an illegal transition is a `422`.

### 3.2 Exchange return (no warranty involved)

1. Returns → **New return** → scan/type invoice or serial (existing lookup).
2. **Mode switch: `Refund` · `Exchange`.** Refund is exactly today's flow.
3. Pick returned lines: qty, condition, serials → **credit R** (defaults to the
   line price, editable; the server caps it at the line's paid value).
4. **Exchange cart** — the POS picker (search, barcode scan, visual search),
   qty, unit, serial, warranty per line → **new value N**.
5. **Difference bar**: `N − R`.
   - `N > R` → "Customer pays ৳X" → method + amount (may be left as due for a party).
   - `N < R` → "Store owes ৳Y" → *keep as credit* (party balance) or *pay cash now*.
6. One submit → `POST /sales-returns` with `type: "exchange"` and the exchange
   cart. In **one** transaction the server: creates the return (restock +
   un-sell serials + `balance -= R`), creates the exchange invoice through the
   same writer as `createSale` (stock out, serials sold, warranty per line,
   `balance += due`), optionally creates the difference `Payment`, and
   cross-links the two documents.
7. Result: "Exchanged" with both documents, and an **exchange slip** PDF showing
   returned vs taken vs difference.

### 3.3 Purchase side

| Case | Flow |
| --- | --- |
| Supplier refund (today) | `PurchaseReturn(type=refund)` → stock out, supplier balance down. Unchanged. |
| Supplier replacement | `PurchaseReturn(type=replacement)` → stock out, supplier balance **untouched**, status `awaiting_replacement`. On arrival → `POST /purchase-returns/:id/receive-replacement` → a `Purchase(kind=warranty_replacement)` at ৳0 (or a stated cost) → stock in. |
| Replacement for a customer claim | Same as above but with `claimId` set, and `stockAffected = false` on the way out (D4: the unit was never in stock). The incoming replacement's `adjustStock(+1)` is what releases the waiting claim. |
| Supplier exchange (take B instead of A) | `PurchaseReturn(type=exchange)` + a new `Purchase` cross-linked, mirror of §3.2. |

### 3.4 Where it shows up (the "ecosystem" part)

| Screen | What is added |
| --- | --- |
| Sale detail | Per-line warranty chip (`active · 142 days left`), per-line **Claim** and **Return** actions, and a *Returns, exchanges & claims* section listing every linked document. |
| Item detail | **Claims** tab (defect rate, open claims), `Reserved for claims: 2` next to stock, warranty-cost line. |
| Party (customer) detail | **Returns & claims** tab: what they returned, what they took instead, open claims, promised dates. |
| Party (supplier) detail | Units currently with this supplier, replacement recovery rate. |
| Home | Card: `Warranty — 3 awaiting stock · 2 ready to hand over · 1 overdue promise`. |
| Notifications | "Stock arrived — AC Remote ready for Karim (WC-1043)", "Promise date passed for WC-1031". |
| POS | `Available 3 (1 reserved)` and a soft warning when selling into reserved stock. |
| Reports | *Returns & exchanges* (by type, top returned items, reasons, per-staff) and *Warranty service* (open/overdue, avg turnaround, warranty cost, claims per item, supplier recovery). |
| Warranty checker | Becomes the entry point: the result card gets a primary **Start claim** button and shows the claim history of that unit. |

---

## 4. Data model

### 4.1 New collection: `warranty_claims` (Prisma model `WarrantyClaim`)

| Field | Type | Notes |
| --- | --- | --- |
| `id` | ObjectId | |
| `orgId` | ObjectId | store scope, as everywhere |
| `claimNumber` | String | per-store sequential, `WC-1001` (same pattern as `ON-` in `queries/public-store.ts`), retried on collision |
| `saleId` · `saleItemId` · `invoiceNumber` | ObjectId · ObjectId · String | the sold line this claim is about, with the invoice number snapshot so no join is needed to show it |
| `itemId` · `itemName` | ObjectId · String | name snapshot, survives catalog edits |
| `serialNo` | String? | the unit brought in |
| `quantity` | Int @default(1) | for non-serial items |
| `partyId` | ObjectId? | null for walk-in |
| `customerName` · `customerPhone` | String? | snapshot from the sale |
| `soldAt` · `warrantyLabel` · `warrantyDays` · `expiryDate` | DateTime · String? · Int · DateTime | coverage inputs, frozen at open time |
| `coverage` | String | `in_warranty \| out_of_warranty \| none` |
| `coverageOverrideBy` · `coverageOverrideReason` | ObjectId? · String? | D6 |
| `issue` | String | what the customer reports |
| `images` | String[] | from `/uploads` |
| `accessories` | String? | "box, charger, cable" |
| `status` | String | `open \| in_repair \| awaiting_stock \| with_supplier \| ready_for_handover \| resolved \| rejected \| cancelled` |
| `resolution` | String? | `replaced \| repaired \| refunded \| rejected \| cancelled` |
| `replacementItemId` · `replacementQty` | ObjectId? · Int | what the customer is owed (may differ from the original item) |
| `replacementSerialNo` | String? | set at handover |
| `warrantyCarryOver` | String @default("remaining") | `remaining \| restart` (D9) |
| `replacementWarrantyDays` · `replacementExpiryDate` | Int? · DateTime? | computed at handover |
| `repairCost` | Int @default(0) | v1 repair: a status, timeline notes and this |
| `promisedDate` · `queuedAt` · `readyAt` · `handedOverAt` | DateTime? | queue + SLA |
| `priority` | String @default("normal") | `normal \| high` |
| `supplierPartyId` · `supplierClaimRef` | ObjectId? · String? | |
| `purchaseReturnId` · `replacementPurchaseId` | ObjectId? | the supplier loop |
| `sentToSupplierAt` · `receivedFromSupplierAt` | DateTime? | |
| `salesReturnId` | ObjectId? | when resolved as a refund |
| `openedByUserId` · `resolvedByUserId` | ObjectId? | accountability |
| `notes` | String? | |
| `createdAt` · `updatedAt` | DateTime | |

Indexes: `[orgId, status]`, `[orgId, createdAt]`, `[orgId, serialNo]`,
`[orgId, replacementItemId, status]`, `[orgId, claimNumber]` unique, `[saleId]`,
`[partyId]`.

### 4.2 New collection: `warranty_claim_events` (`WarrantyClaimEvent`)

`id`, `orgId`, `claimId`, `type` (`opened · coverage_checked · overridden ·
replaced · queued · ready · sent_to_supplier · received_from_supplier ·
handed_over · refunded · repaired · rejected · cancelled · note · reminder_sent`),
`fromStatus?`, `toStatus?`, `note?`, `userId?`, `metadata Json?`, `createdAt`.
Indexes: `[claimId, createdAt]`, `[orgId, createdAt]`.

### 4.3 Changes to existing collections — all additive

**`sales_returns` (`SalesReturn`)**

| Field | Type | Purpose |
| --- | --- | --- |
| `type` | String @default("refund") | `refund \| exchange \| warranty` |
| `refundMode` | String @default("credit") | `credit \| cash \| goods` — makes a walk-in cash refund visible in reports |
| `exchangeSaleId` | ObjectId? | the invoice for what went out instead |
| `exchangeDifference` | Int @default(0) | `+` customer paid, `−` store owed |
| `claimId` | ObjectId? | when the return came from a warranty claim |
| `userId` | ObjectId? | author of the return |
| `refundPaymentId` | ObjectId? | the `Payment OUT` a cash refund created, so deleting the return reverses the cash too |

New indexes: `[orgId, type]`, `[claimId]`, `[exchangeSaleId]`.

**`return_items` (`ReturnItem`)**

| Field | Type | Purpose |
| --- | --- | --- |
| `saleItemId` | ObjectId? | exact line link — removes the duplicate-line allocation heuristic |
| `unitPrice` | Int @default(0) | refund per unit becomes explicit |
| `warrantyLabel` · `warrantyDays` | String? · Int? | snapshot of what the returned unit carried |

**`sales` (`Sales`)**

| Field | Type | Purpose |
| --- | --- | --- |
| `kind` | String @default("regular") | `regular \| exchange` |
| `exchangeForReturnId` | ObjectId? | reverse link to the return (indexed) |

**`purchase_returns` (`PurchaseReturn`)**

| Field | Type | Purpose |
| --- | --- | --- |
| `type` | String @default("refund") | `refund \| replacement \| exchange` |
| `claimId` | ObjectId? | the customer claim it settles |
| `stockAffected` | Boolean @default(true) | `false` when the unit was never in stock (D4) |
| `replacementPurchaseId` · `exchangePurchaseId` | ObjectId? | |
| `sentAt` · `expectedAt` · `userId` | DateTime? · DateTime? · ObjectId? | |

`status` gains `sent`, `awaiting_replacement`, `replaced`, `refunded`.

**`purchases` (`Purchase`)**

| Field | Type | Purpose |
| --- | --- | --- |
| `kind` | String @default("regular") | `regular \| warranty_replacement \| exchange` |
| `replacementForReturnId` | ObjectId? | |

**`items` (`Item`)**

| Field | Type | Purpose |
| --- | --- | --- |
| `reservedStock` | Int @default(0) | units promised to awaiting claims (D8) |

**`serial_numbers` (`SerialNumber`)**

| Field | Type | Purpose |
| --- | --- | --- |
| `status` | String @default("in_stock") | `in_stock \| sold \| defective \| with_supplier \| scrapped \| replaced` |
| `saleId` · `claimId` | ObjectId? | per-unit history |
| `warrantyExpiresAt` | DateTime? | so a serial scan answers warranty instantly |

`isSold` is kept and written in lock-step (`isSold = status === "sold"`), so
nothing that reads it today changes.

**`inventory_transactions` (`InventoryTransaction`)**

| Field | Type | Purpose |
| --- | --- | --- |
| `serialNo` | String? | makes the per-unit timeline queryable |

New `type` values: `warranty-out` (replacement handed to a customer),
`warranty-in` (supplier replacement received), `exchange-out`, `exchange-in`.

**`organization.metadata.itemSettings.warranty`** (JSON, no migration)

```jsonc
"warranty": {
  "enabled": true, "printInInvoice": true, "periodIds": [...], "customPeriods": [...],
  "claimsEnabled": true,            // show the claim UI at all
  "replacementWarranty": "remaining", // remaining | restart  (D9)
  "defaultPromiseDays": 7,            // prefills the promise date when queueing
  "blockSaleOfReservedStock": false,  // soft warning by default
  "requireManagerForOverride": true   // D6
}
```

### 4.4 Indexes, backfill, sync

- **Indexes**: declared in the schema (`@@index`) and created by
  `pnpm db:push`. The TTL script (`scripts/create-mobile-api-indexes.mjs`) stays
  as it is — it only exists for TTL indexes Prisma cannot declare.
- **Reads need no migration, filters do.** Verified against the live database:
  Prisma's MongoDB connector applies a field's `@default` when a stored document
  doesn't have it (an old `sales_returns` row reads back as
  `type: "refund"`, `refundMode: "credit"`, an item as `reservedStock: 0`). But a
  **filter** never matches a missing field, so until the backfill runs,
  `?type=exchange`, the returns-by-type summary and `status`-based serial queries
  see nothing for older rows. Where that mattered — picking a replacement serial —
  the query asks `NOT: { status: { in: [unavailable…] } }` instead of
  `status: "in_stock"`, so legacy units stay selectable with or without the
  backfill (`UNAVAILABLE_SERIAL_STATUSES` in `lib/warranty.ts`).
- **Backfill** — `scripts/backfill-returns-warranty.mjs`, dry-run by default
  (`--apply` to write, `--reconcile` to recompute `reservedStock`), idempotent,
  safe to run while the app is live:
  1. `sales_returns`: `type: "refund"`, `refundMode: "credit"`, `exchangeDifference: 0`.
  2. `purchase_returns`: `type: "refund"`, `stockAffected: true`.
  3. `sales` / `purchases`: `kind: "regular"`.
  4. `items`: `reservedStock: 0`.
  5. `serial_numbers`: `status` from `isSold`; `saleId` filled best-effort from
     `sale_items.serialNo`.
  6. `return_items`: `unitPrice = round(refundAmount / quantity)`.
     `saleItemId` is left null on old rows on purpose — the reader allocates
     those by item in document order, exactly as before.
- **Sync**: add a `warranty` scope to `lib/sync/scopes.ts` + `MODEL_SCOPES`
  (`WarrantyClaim`, `WarrantyClaimEvent` → `["warranty"]`; claims that move stock
  also bump `items`). The app watches it with `ref.changes(['warranty'])`; extra
  keys in the versions map are already tolerated.

---

## 5. Money and stock rules (exact)

**Stock invariants**

- **S1** A unit under warranty service never re-enters sellable stock.
- **S2** Handing out a replacement is `adjustStock(−qty, type: "warranty-out")`,
  priced at the item's purchase price → that is the recorded warranty cost.
- **S3** Sending a claim unit to the supplier changes no stock
  (`stockAffected: false`); a plain supplier return still does.
- **S4** Receiving a supplier replacement is `adjustStock(+qty, type: "warranty-in")`
  at ৳0 (or the stated cost) — and this is what releases a waiting claim.
- **S5** `Item.reservedStock` is incremented only when a claim becomes
  `ready_for_handover` (stock exists for it) and decremented on handover,
  re-queue, cancel, reject or refund. Clamped to `[0, currentStock]` in one
  helper (`changeReservedStock`), and reconciled by the backfill script's
  `--reconcile` flag.

**Ledger rules** (all reuse existing primitives — no new money paths)

| Event | Party balance | Cash/ledger record |
| --- | --- | --- |
| Return, `refundMode: credit` | `− R` (today's behaviour) | none; the customer holds a credit |
| Return, `refundMode: cash`, party known | `− R` then `+ R` | `Payment OUT` of `R` (real cash out, allocatable in reports) |
| Return, `refundMode: cash`, walk-in | n/a | `refundMode` on the return is the only record — surfaced in the returns report as cash out |
| Exchange, `N` out vs `R` in | `− R` then `+ (N − collected)` | optional `Payment IN` for the collected difference, allocated to the exchange invoice |
| Free warranty replacement | **no change** | no invoice (D2); cost = stock `−1` at purchase price |
| Goodwill paid replacement (override) | normal sale | normal sale |
| Warranty refund | `− R` (+ optional `Payment OUT`) | a `SalesReturn(type: "warranty")` with condition `defective`, so no restock |
| Supplier free replacement | **no change** | `Purchase(kind: warranty_replacement)` at ৳0 |

Client-side math stays a preview; totals, refund caps, invoice numbers and
coverage are all recomputed on the server (AGENTS.md).

---

## 6. API contract additions

All store-scoped, under `/api/mobile/v1`, 🔁 = needs `Idempotency-Key`.
`CACHE_DEPS.warrantyClaims = ["warranty", "sales", "returns", "items", "purchases", "parties", "store"]`.

| Method | Path | Perm | Does |
| --- | --- | --- | --- |
| GET | `/warranty/claims/eligibility?q=` | `warranty:read` | **The coverage gate.** Resolves a serial / invoice / phone / name to candidate sold lines, each with coverage, days left, existing claims, and `replacement: { itemId, currentStock, reservedStock, availableSerials[], waitingAhead }`. |
| GET | `/warranty/claims?status&search&itemId&partyId&from&to&limit&offset` | `warranty:read` | List; `status=awaiting_stock,ready_for_handover` style multi-filter for the tabs. |
| GET | `/warranty/claims/summary?from&to` | `warranty:read` | Counts per status, overdue promises, avg turnaround, warranty cost. |
| GET | `/warranty/claims/:id` | `warranty:read` | Claim + timeline + live replacement stock. |
| POST | `/warranty/claims` 🔁 | `warranty:create` | Open: `{ saleId, saleItemId, serialNo?, quantity?, issue, images[], accessories?, priority?, coverageOverrideReason? }`. Server computes coverage; an override without `warranty:update` + manager → `403`. |
| POST | `/warranty/claims/:id/replace` 🔁 | `warranty:update` | Swap now: `{ replacementItemId?, replacementSerialNo?, note? }`. `409` when stock is insufficient (with the queue as the suggested action). |
| POST | `/warranty/claims/:id/queue` 🔁 | `warranty:update` | `{ replacementItemId, quantity?, promisedDate? }` → `awaiting_stock`, reserves stock. |
| POST | `/warranty/claims/:id/fulfill` 🔁 | `warranty:update` | Hand over a queued claim: `{ replacementSerialNo?, note? }`. |
| POST | `/warranty/claims/:id/repair` 🔁 | `warranty:update` | `{ note, cost? }` → `in_repair`, then `/resolve`. |
| POST | `/warranty/claims/:id/refund` 🔁 | `warranty:update` + `sales:create` | Creates the `SalesReturn(type: warranty)` and resolves. |
| POST | `/warranty/claims/:id/supplier-return` 🔁 | `warranty:update` + `purchase:create` | `{ supplierPartyId, supplierClaimRef?, expectedAt? }` → `PurchaseReturn(type: replacement, claimId, stockAffected: false)`. |
| POST | `/warranty/claims/:id/reject` · `/cancel` 🔁 | `warranty:update` | `{ reason }`. |
| POST | `/warranty/claims/:id/notes` 🔁 | `warranty:update` | Timeline note. |
| DELETE | `/warranty/claims/:id` | `warranty:delete` | Owner/manager only; reverses stock/reservation effects like `deleteSalesReturn` does. |
| GET | `/warranty/lookup?q` | `sales:read` | **Extended** (backwards compatible): each card gains `claims[]`, `replacedBy`, and matches replacement serials too. |

| Method | Path | Change |
| --- | --- | --- |
| POST | `/sales-returns` 🔁 | Body gains `type`, `refundMode`, `exchange: { items: [saleLine…], paymentMethod?, receivedAmount? }`, `claimId?`. Response gains `exchangeSaleId`. |
| GET | `/sales/:id/returnable` | Lines gain `saleItemId`, `warrantyDays`, `warrantyStatus`, `daysRemaining`, `claimable`, `openClaimId`. |
| GET | `/sales/:id` | Gains `returns: [{ id, type, totalRefundAmount, exchangeSaleId }]` and `claims: [{ id, claimNumber, status }]`. |
| POST | `/purchase-returns` 🔁 | Body gains `type`, `claimId?`, `expectedAt?`. |
| POST | `/purchase-returns/:id/receive-replacement` 🔁 | New: `{ items: [{ itemId, quantity, serialNo?, costPrice? }], invoiceDate? }` → creates the replacement `Purchase`, releases waiting claims. |
| GET | `/purchase-returns/suppliers/:partyId` | New (Phase D): the units with one supplier now (open replacement returns + claims sent with no purchase on record, each with `expectedAt`, `overdue`, `daysOverdue`) and `recovered` / `dueBack` / `recoveryRate`. |
| GET | `/items/:id` | Gains `reservedStock`, `openClaims` (built, Phase C); `defectRate` with the Phase E reports. |
| GET | `/sales-returns?partyId` · `/warranty/claims?partyId` | The customer's *Returns & claims* section reads these two filtered lists (their `total` is the count), so `GET /parties/:id` stays as it is. Each return row carries a brief `exchangeSale` (what was taken instead). |
| GET | `/sales-returns/:id` | `exchangeSale` carries its lines and payment, for the exchange slip. |
| GET | `/reports/returns` · `/reports/warranty` | New report endpoints for §3.4. |

Server-side refactor this needs (flagged as the main implementation risk):
`createSales` and `createSalesReturn` each open their own
`prisma.$transaction`. Prisma has no nested transactions, so the write bodies are
extracted to `writeSale(tx, …)` / `writeSalesReturn(tx, …)` and the existing
public functions become thin wrappers. Same for purchases. No behaviour change —
covered by the existing tests plus new ones.

---

## 7. Permissions

Add to `lib/permissions.ts` `statement`: `warranty: ["create", "update", "delete", "read"]`.

| Role | warranty |
| --- | --- |
| owner | create, update, delete, read |
| manager | create, update, delete, read |
| seller | create, update, read — may open a claim and hand one over, **may not** override coverage, refund or delete (checked by `canManageAllSales` inside the action, like sales returns) |
| viewer | read |

Roles are name-based, so no stored data changes. The app gates every button with
`StoreContext.can('warranty', …)`; the server re-checks (`403`), per the DoD.

---

## 8. App work (Flutter)

New `lib/features/warranty/`:

| File | Screen |
| --- | --- |
| `claims_list_screen.dart` | Tabs `Open · Awaiting stock · Ready · With supplier · Closed`, search (claim no / serial / phone), date range, summary strip, status chips — same `PagedListView` + `FilterBar` pattern as returns. |
| `claim_wizard_screen.dart` | Step 1 identify (scan-first, `scanOnce`), step 2 **coverage card** (big green/red state, days left, override sheet for managers), step 3 issue + photos, step 4 resolution picker with live stock (`Replace now` / `Queue` / `Repair` / `Refund` / `Reject`, each disabled with a reason when not possible), step 5 confirm + slip. |
| `claim_detail_screen.dart` | Header state banner (incl. the green "Stock arrived — hand over now"), customer, unit, coverage, replacement, supplier block, timeline, action bar per status. |
| `buildClaimSlipPdf` (in `core/pdf/documents_pdf.dart`, beside the money receipt) | A5 claim slip, which becomes the handover slip once a unit went out. |

Changed app files: `returns_screens.dart` (mode switch + exchange cart +
difference bar), `sale_detail_screen.dart` (line chips + actions + linked
documents), `item_detail_screen.dart` (claims tab, reserved stock),
`party_screens.dart` (returns & claims tab), `home_screen.dart` (warranty card),
`pos_screen.dart` (reserved-stock warning), `reports_screen.dart` (two reports),
`tools_screens.dart` (checker → **Start claim**), `app/router.dart`,
`app/icons.dart`, `core/providers.dart` (`warranty` change scope),
`l10n/app_en.arb` + `app_bn.arb` (every new string, both languages).

UI/UX commitments (from `UI_UX.md` + the DoD): scan-first everywhere a serial is
needed, one primary action per screen, money through `MoneyText`/`formatMoney`
(`int` BDT only), loading/empty/error/offline states, light + dark, EN + BN,
readable at 1.6× text, haptics on scan, and no action shown that the role cannot
perform.

---

## 9. Edge cases and invariants

| Case | Rule |
| --- | --- |
| Two claims, one unit of stock | Oldest `queuedAt` first; the second stays `awaiting_stock`. `waitingAhead` is shown in the UI. |
| Stock arrives then is sold before handover | The claim stays `ready_for_handover`; handover re-checks stock and returns `409` with "stock was sold, re-queue?" |
| Replacement item differs from the original | Allowed (`replacementItemId`); the value difference is recorded on the claim and, if money changes hands, it goes out as a normal sale. |
| Claim on an already-returned line | Blocked: `returnableQty` must be > 0 for that line, `422`. |
| Return of a line with an open claim | Blocked until the claim is resolved or cancelled, `422` (prevents double compensation). |
| Serial not in `serial_numbers` (older data) | Claim is still allowed on `saleItemId` + typed serial; the serial row is created lazily with `status: defective`. |
| Walk-in customer | No `partyId`; phone + name snapshot on the claim is the handle. Phone is required to queue a claim (otherwise nobody can be called). |
| Expired warranty, manager override | `coverage: out_of_warranty` + reason; free replacement is then **not** offered — only paid paths. |
| Deleting a sale that has claims | Blocked, `422`, like other linked-document rules. |
| Deleting a claim | Owner/manager only; reverses the reservation and any stock movement it made, writes a `cancelled` event. |
| Idempotency | Every POST above is `🔁`; replays return the stored response (existing middleware). |
| Offline | Claim actions are online-only in v1 (they need server stock truth). The lists are cached and read-only offline, like other screens. |

---

## 10. Phases

Delivered in this order; each phase is independently shippable and ends green.

| Phase | Work | Definition of Done |
| --- | --- | --- |
| **A — Server foundation** ✅ | Schema (§4), `prisma generate`, `lib/warranty.ts` (coverage + status machine), `queries/warranty-queue.ts` (audit trail, reserved stock, queue release), `queries/warranty-claims.ts`, the `writeSale` / `writeSalesReturn` extraction, the release hook in `adjustStock`, the `warranty` permission resource, `app/actions/warranty-claims.ts`, `lib/api/mobile/routes/warranty-claims.ts` + the extended sales/purchase-return routes, the `warranty` sync scope, `scripts/backfill-returns-warranty.mjs`, `API_CONTRACT.md` §7.1. | ✅ `tsc` clean, eslint clean, `tests/unit/warranty-claims.test.ts` (27 tests: coverage math, status machine, queue release and the 401/403/404/422 + eligibility gates) green, and the rest of the server suite unchanged (two pre-existing `transaction-form` failures are unrelated — they fail on an untouched checkout too). |
| **B — App: claims** 🟡 | `lib/features/warranty/*`, checker → claim, home card, notifications, `warranty` sync scope, EN+BN strings. | Claim can be opened, swapped, queued, handed over end-to-end on a device; seller vs viewer verified; `flutter analyze` + `flutter test` clean. **Built**: list, open flow (coverage gate, `canOverride`, then an explicit *what happens next* choice), detail with actions from the server's `nextStatuses` + role, scan-first serial pick, claim/handover slip, notification → claim, home card, checker → claim. Analyze + tests green (`test/warranty_test.dart`, slip in `test/pdf_test.dart`). **Left**: the on-device end-to-end run against a live server. |
| **C — App: exchange returns** 🟡 | Return mode switch, exchange cart, difference bar, exchange slip, cross-links on sale/item/party. | Exchange produces exactly one return + one invoice + correct balances, matching the same records on the web; both PDFs correct. **Built**: mode switch, exchange cart, difference bar, refund mode (`returns_screens.dart`); the return detail lists *items taken instead* with credit / new goods / difference and shares the A5 **exchange slip** (`buildExchangeSlipPdf`: returned vs taken vs the difference, collected now and what is left on account or kept as credit); sale detail *Returns, exchanges & claims*; item detail shows `reservedStock` in the stock card, an open-claims chip and an *Open warranty claims* card; the customer's party page has a *Returns & claims* section (claims, then returns with what was taken instead), gated by `warranty:read` / `sales:read`. Server: `GET /sales-returns/:id` `exchangeSale` now carries its lines and payment, `GET /sales-returns` takes `partyId` and gives each row a brief `exchangeSale`, `GET /items/:id` adds `reservedStock` + `openClaims` (`countActiveClaimsForItem`); the party page reads the two filtered lists instead of counts on `GET /parties/:id`; `defectRate` is left for the Phase E reports. A serial-tracked item taken instead is picked like at the POS — every serial in stock (the shared `SerialPicker`), or scanned — and its quantity is its serial count; a returned sale says so everywhere it is listed (`returnStatus` + `returnedAmount` on `GET /sales`, `/sales/:id` and the dashboard's recent sales), and the dashboard, the 30-day chart and `/sales/summary` count sales net of returns. Verified: `flutter analyze` + `flutter test` clean (`test/after_sales_links_test.dart`, `test/returns_exchange_test.dart`, exchange slip EN + BN in `test/pdf_test.dart`); server `tsc` clean, `tests/unit/exchange-returns.test.ts` + `warranty-claims.test.ts` green. **Left**: the on-device run against a live server (one return + one invoice + balances); the web comparison comes with Phase E. |
| **D — Supplier loop** 🟡 | Purchase return `type`, send-to-supplier, receive-replacement, queue release from a purchase, supplier screens. | A claim can go out to a supplier and come back and release the right waiting customer. **Built**: return type switch (refund / replacement + expected-back date), send-to-supplier from a claim, receive-replacement sheet on the return detail (`returns_screens.dart`, `claim_screens.dart`); a supplier's party page has a *With this supplier* section (`supplier_units_section.dart`, `purchase:read` only, hidden for a supplier with no replacement history): units there now, late ones first with *N days late*, each opening its claim (or the return), plus units out / overdue / **recovery rate** = units back ÷ units that should be back by now (not-yet-due units don't count against the supplier); the purchase-returns list has a one-tap *Awaiting replacement* filter (`type=replacement&status=awaiting_replacement`), and that status now has its own label. A **Warranty stock** register (`features/warranty/warranty_stock_screens.dart`, `/warranty/stock`, linked from More) puts the same loop in one page for every supplier: one row per unit through the three steps the shop actually runs, in its own words: **pending** (the default — the customer has been settled from stock and the unit they handed back is on the shelf), **sent** (it is with the supplier) and **completed** (their replacement is in stock). Tabs Pending / At supplier / Overdue / Completed, search, units in hand / out / back / recovery rate; a row's sheet draws the three steps as a journey with the next move spelled out, and offers *Send to supplier*, *Receive replacement* (which asks for the **new** serial — the stock arrival that completes the row and releases any waiting claim), *Open the claim* and *Open the return*; the FAB sends out a unit with no claim behind it through the existing replacement purchase return. This closes D4's loose end: a swap from stock settles the customer, and the unit they left behind is now tracked until the supplier has made it good. A claim carries that as `supplierState` (`none | to_send | with_supplier | received`, `supplierStateFor` in `lib/warranty.ts`) — a second axis beside the customer-facing status — so the claims list shows a resolved claim's unit as *Pending*, *At supplier* or *Replacement received* instead of only "Resolved", its *With supplier* tab filters on that axis rather than on status (which would miss every settled claim), and a supplier's free replacement purchase is badged **Warranty replacement** rather than a ৳0 paid bill. Server: `GET /warranty/stock` + `/summary` (`queries/warranty-stock.ts`, read-only — the rows are derived from the replacement returns and the claims, so the register cannot disagree with them); `holdsRecoverableUnit` in `lib/warranty.ts` decides which claims are holding a unit (`replaced` and `refunded` keep it; `repaired`, `rejected` and `cancelled` do not); `sendClaimToSupplier` now also accepts a **settled** claim, leaving its status alone — the supplier side is its own axis — and refuses when no purchase can be found to receive the replacement against. `issue` on a new claim is optional. `API_CONTRACT.md` §7.1–7.2. Server: `GET /purchase-returns/suppliers/:partyId` (`getSupplierReplacementSummary`; a claim's return counts under the supplier the claim was sent to, so no unit is listed twice). Verified: `flutter analyze` + `flutter test` clean (`test/supplier_loop_test.dart` 8 tests, `test/warranty_stock_test.dart` 18 tests); server `tsc` + eslint clean, `tests/unit/warranty-claims.test.ts` green (4 new) and `tests/unit/warranty-stock.test.ts` green (28 tests: row derivation, units held after a swap, overdue, short replacements, filters, pagination, the summary's recovery rate and the endpoint gates). **Left**: widget tests for the drafted type switch, receive-replacement and send-to-supplier sheets; the on-device run (claim → supplier → replacement received → the right waiting customer released). |
| **E — Reports + web parity** | `/reports/returns`, `/reports/warranty` + app screens; the same pages in the web dashboard so web and app stay at parity. | Numbers identical between web and app for the same date range. |

Then `FEATURES.md` gets the new rows and `PLAN.md` a "Phase 12: after-sales
service" entry pointing here.

---

## 11. Risks

| Risk | Mitigation |
| --- | --- |
| Extracting `writeSale` from `createSales` touches the most critical code in the app | Pure extraction, no behaviour change, done first and alone, with the existing test suite as the guard; reviewed as its own commit. |
| `reservedStock` drifting | Only two writers, both inside claim transactions, plus a `--reconcile` pass in the backfill script and a mismatch warning in the reports endpoint. |
| `promoteWaitingClaims` inside `adjustStock` slowing down big purchases | Runs only on positive changes, is a single indexed query on `[orgId, replacementItemId, status]`, and is capped per call; purchases already run in a 20 s transaction budget. |
| Status machine sprawl | Transitions are a single table in one place, enforced server-side, and every transition writes an event. |
| Scope creep into repair-shop territory (parts, labour, technicians) | v1 keeps `in_repair` as a status with a note and an optional cost — no parts/labour model. Revisit later if the shops ask. |
| Web dashboard falling behind the app | Phase E brings the web pages; until then the server is shared, so nothing breaks — the web just doesn't show claims. |

---

## 12. Decisions (accepted 2026-10-21)

| Question | Decision |
| --- | --- |
| Scope | **Accepted: build Phases A → E.** |
| Handover paperwork | **Claim slip only** (D2). A free warranty replacement creates no invoice. |
| Repair depth | **Simple:** `in_repair` status + timeline note + optional repair cost. No parts / labour / technician model in v1. |
| Web dashboard | **App first**; the web pages come in Phase E. The server is shared, so the web keeps working untouched until then. |
| Seller rights on returns | `SalesReturn.userId` is stored now (so the history shows an author), but reversing a return stays with owner/manager, exactly as today. Loosening it later is then a one-line change in `deleteSalesReturn`. |
| Promise reminders | In-app notification only — no SMS provider is configured in either repo. |
