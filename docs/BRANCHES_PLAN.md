# Branches: one owner, several shops (design and plan)

Status: **B1 built** (owner approved the approach, shared plans with the §4 branch
limits, and starting with B1). B2 onwards are not started. The server side is in
`../store-management/docs/mobile-api/API_CONTRACT.md` §3.2; `FEATURES.md` §2 has the app's row.

### B1 as built

- **Server:** `Organization.headOfficeId` / `branchCode`, `Item.masterItemId`; the
  `branches` resource (owner all, manager read); `limits.branches` (Free 0, Basic 1,
  Business 3, Pro 10, Unlimited none); a branch's features, limits and SMS pool come from
  its main store (`billingStoreIdFor`), member and product counts stay per shop; checkout
  from a branch is `409 BILLED_BY_MAIN_STORE`. `GET/POST /branches`, `POST /branches/link`
  (items matched by code, then name), `PATCH /branches/:id`, `DELETE /branches/:id/link`.
  A new branch copies items (stock 0), categories, units, settings and roles by default,
  customers and suppliers on request (dues never). A main store with branches can't be
  deleted until they are unlinked.
- **App:** Store settings → Branches (list, add, link, edit, unlink, plan line); the store
  picker lists each main store with its branches under it; the app bar shows the branch
  code; Plan & billing in a branch shows the main store's plan read-only, with a way to
  open the main store.
- **Not in B1:** the branch invoice prefix (`MIR-`), the all-branches overview (B2),
  transfers (B3), catalog push (B4), cross-branch reports and warranty lookup (B5), web
  screens (B6).

## 0. What it is, in plain language

A shop owner has a main shop and opens a second shop somewhere else (a branch). They want:

1. **One account, every shop.** Switch between the main shop and each branch in one tap.
2. **Each shop keeps its own money and stock.** Mirpur's cash, sales, dues and stock never
   mix with Uttara's. A seller in one branch sees only that branch.
3. **The owner sees everything together.** Today's sales, cash received, dues, expenses and
   profit of every branch, side by side, with a total.
4. **Stock moves between shops.** Send 5 fans (or 2 phones by serial) from the main shop to a
   branch; one shop's stock goes down, the other's goes up, serials and cost go with them.
5. **The catalog is set up once.** A new branch starts with the main shop's items, prices,
   categories, units and settings. Later price changes in the main shop can be pushed to the
   branches.

## 1. The approach: a branch is a full store, linked to the main store

Every record on the server is already kept per store (`orgId`). A branch is made a normal
store (an `Organization`) with a link to its main store. Everything a shop does today (POS,
serials, warranty, returns, purchases, SMS, reports, roles, online store) then works in a
branch on day one, without touching those rules.

What is new is only the **link** and the **owner tools across linked stores**: the branch
list, the all-branches overview, cross-branch stock, transfers and catalog push.

**Not chosen:** branches *inside* one store (a `branchId` on every sale, purchase, payment,
expense and stock count). It would share one catalog and one customer list, but it changes
every stock rule, serial rule, report, invoice series and permission check the live shop
depends on. That is a much larger, riskier change for the shop that is already selling.

## 2. How the owner uses it

| Where | What |
| --- | --- |
| More → **Branches** (owner) | The main store and its branches, each with today's sales. **Add branch**, **Link an existing store** (a second shop already created as its own store), rename, branch code, address, phone, unlink, delete |
| **Add branch** | Name, short code (`MIR`), address, phone. Copy from the main store: items with prices ✓, categories and units ✓, item and invoice settings ✓, roles ✓, customers ☐, suppliers ☐. Stock starts at 0: fill it with a transfer, a purchase or opening stock |
| **Store switcher** (app bar) | Groups the main store and its branches under one heading: *Shakib Electronics → Main · Mirpur · Uttara*. The active branch shows its name in the app bar |
| Home → **All branches** card (owner) | Today's total, then one row per branch: sales, received, due, expenses, profit. Tap for a date range and the full overview |
| Item detail → **In other branches** | Stock of this item in each branch (by variant when it has them), with **Transfer** |
| **Transfer stock** | Pick the branch to send to, scan or add items, quantity or serials, note → confirm. Both shops get the history; a delivery note (challan) PDF to print or share |
| Main store item form | **Also update in branches** (name, prices, images, categories) when saving |

Staff stay per shop: a seller invited to Mirpur works only in Mirpur. The owner is the owner
of every branch they create. A main-store manager can be added to a branch from the branch's
member list.

## 3. Server model (`../store-management/prisma/schema.prisma`)

| Where | What |
| --- | --- |
| `Organization.headOfficeId String? @db.ObjectId` | Set on a branch: the main store. Null for the main store and for every store that exists today. One level only (a branch of a branch is refused) |
| `Organization.branchCode String?` | Short code shown in the switcher and, if the owner turns it on, used as the invoice prefix (`MIR-0012`) |
| `Item.masterItemId String? @db.ObjectId` | In a branch: the main store's item this one was copied from or linked to. Null in the main store. Index `[orgId, masterItemId]`. This is how one product is recognised across shops for stock views, transfers and price push |
| `StockTransfer` (`stock_transfers`) | `number (TRF-…), fromOrgId, toOrgId, status (completed \| canceled), note, createdById, lines[{ fromItemId, toItemId, name, quantity, fromVariantId, toVariantId, variantLabel, serials[], unitCost }]`, indexes on both org ids |
| `InventoryTransaction.type` | Two new types: `transfer-out`, `transfer-in`, with `referenceId` = the transfer |

**Rules (server-owned, as every business rule here)**

- Stock moves only through `adjustStock` (`queries/inventory.ts`): one `transfer-out` in the
  sending shop and one `transfer-in` in the receiving shop, in **one** transaction. Sending
  more than is in stock is refused the same way a sale is.
- `transfer-in` carries the sender's cost (`unitCost`: the serial's purchase price, else the
  item's), so the receiving shop's profit on the later sale is right.
- A serial moves as a row: its `orgId`, `itemId` and `variantId` change to the receiving
  shop's. Only an `in_stock` serial can move. If the receiving shop already has a different
  unit with that serial number, the transfer is refused.
- A variant is matched by its option key; a combination the receiving item lacks is created.
- An item with no linked copy in the receiving shop is copied there first (fields as in
  "Add branch", stock 0), then received.
- The main store can't be deleted while it has branches. Deleting a branch deletes all its
  data (as deleting a store does today); its transfers stay in the other shop's history.

## 4. API (`/api/mobile/v1`)

| Method | Path | Permission | Notes |
| --- | --- | --- | --- |
| GET | `/branches` | `branches:read` | The group of the current store: main + branches the caller belongs to, with role and today's totals |
| POST | `/branches` | `branches:create` (main store only) | 🔁 `{ name, slug, code, address?, phone?, copy: { items, categories, units, settings, roles, customers, suppliers } }`. Creates the store through better-auth (caller becomes owner), then copies |
| POST | `/branches/link` | `branches:create` | 🔁 `{ storeId }`: link a store the caller already owns. Items are matched to the main store's by item code, then exact name; the rest stay unlinked and are listed back |
| PATCH | `/branches/:id` | `branches:update` | `{ name?, code?, address?, phone?, invoicePrefix? }` |
| DELETE | `/branches/:id/link` | `branches:delete` | Unlink: the branch becomes an ordinary store again. Its data is untouched |
| GET | `/branches/overview?from&to` | `branches:read` | Per branch: sales count and total, received, new due, expenses, profit (only with "see cost prices"), stock value, low-stock count; plus totals. Each branch is computed by the existing dashboard query run in that branch's store context, so it matches each branch's own Home exactly. Only branches where the caller has `report:read` |
| GET | `/items/:id/branch-stock` | `items:read` | Stock of the linked item in each branch the caller belongs to |
| GET | `/transfers` · `/transfers/:id` | `transfers:read` | Sent and received, either side |
| POST | `/transfers` | `transfers:create` | 🔁 `{ toStoreId, note?, lines[{ itemId, quantity, variantId?, serials? }] }`. Caller must be a member of both shops |
| POST | `/transfers/:id/cancel` | `transfers:create` | Moves everything back, if the receiving shop still has it |
| POST | `/branches/sync-catalog` | `branches:update` (main store) | 🔁 `{ itemIds \| "all", fields: [name, prices, images, categories, settings], branchIds }` |

`GET /stores/current` gains `branch: { headOfficeId, code, isMain, groupName }`, and
`GET /me` stores gain `headOfficeId` and `code`, so the switcher can group them.

**Permissions** (`lib/permissions.ts`): new resources `branches: [read, create, update,
delete]` and `transfers: [read, create]`. Presets: owner all; manager `branches:read`,
`transfers:read/create`; seller and viewer none. Editable per store like other roles.

**Plans** (`lib/billing/plans.ts`), proposed: a branch uses its **main store's plan** and SMS
pool, so the owner pays once. A new limit `branches`: Free 0, Basic 1, Business 3, Pro 10,
Unlimited no limit. Member and product limits stay per shop.

## 5. App (this repo)

| Where | What |
| --- | --- |
| `core/models` | `StoreBranch` on `StoreEntry` and `StoreContext`; `BranchOverview`, `StockTransfer` |
| `app/shell.dart` `StoreSwitcherTitle`, `/stores/switch` | Grouped list; branch code chip in the app bar |
| `features/branches/` (new) | Branches list, add / link wizard, branch settings, overview screen, transfer form (with continuous scan and serial scan), transfer list and detail, challan PDF |
| `features/home/` | All-branches card for `can('branches','read')` |
| `features/items/` | "In other branches" on item detail; "Also update in branches" on the main store's item form |
| l10n | English and Bangla strings |

Gating: every entry point is `store.can('branches', …)` / `can('transfers', …)`; a server
without the feature never reports those resources, so the app shows nothing new against an
old server.

## 6. Phases

| Phase | Scope | Size |
| --- | --- | --- |
| **B1** | Model fields, `/branches` list/create/link/update/unlink, catalog copy on create, plan inheritance and `branches` limit, `StoreContext.branch`; app: Branches screens, add/link wizard, grouped switcher, branch chip | L |
| **B2** | `/branches/overview`; app: All-branches card on Home and the overview screen | M |
| **B3** | Cross-branch stock, transfers (quantities, variants, serials, cancel), challan PDF | L |
| **B4** | Catalog push from the main store ("Also update in branches", sync screen) | M |
| **B5** | Reports across branches (sales report with a branch filter / all branches), warranty lookup across branches | M |
| **B6** | Web dashboard screens for the same features | L |

Each phase ships server + app + tests together, under the Definition of Done in `PLAN.md`
(zod schema, `requirePermission`, serializer and route tests for 401/403/404/422/happy path;
app loading/empty/error states, light/dark, Bangla, 1.6× text; seller and viewer checks;
`flutter analyze` and `flutter test` clean).

## 7. Benefits

- **Nothing that works today changes.** Every existing store has `headOfficeId = null`; the
  sale, stock, serial and warranty rules are not edited, only called.
- **A branch gets every feature immediately**, because it is a full store.
- **Clean books per shop.** Cash, dues, stock and staff stay separate, which is what an owner
  needs to see whether each shop makes money, and to stop one shop's staff seeing another's.
- **One view for the owner** without opening each shop.
- **Stock and serials stay traceable** across shops: a phone's history shows it was moved.
- **One subscription** for the whole business (if the plan proposal is accepted).

## 8. Side effects and risks

| Side effect | What it means | Mitigation |
| --- | --- | --- |
| Customers and dues are per shop | A customer who owes money at Mirpur doesn't show a due at Uttara | Copy the customer list on create (optional); B5 can add a cross-branch customer lookup |
| Items are copies | A price changed inside a branch stays local; a new item added in a branch is not in the main store | Push from main (B4) overwrites only the fields chosen; branch-only items stay branch-only |
| Serials and warranty per shop | A phone bought at Mirpur, brought to Uttara for warranty, isn't found by Uttara's lookup | B5: warranty lookup searches every branch the user belongs to |
| Invoice numbers per shop | Two shops can both print `INV-123456` | Optional branch prefix (`MIR-`) |
| More notifications for the owner | Low stock, dues, orders from every shop | Notification settings are already per member per store |
| Phone storage | Each shop's catalog is cached separately | Only shops actually opened are cached (as today) |
| Online store | Each branch has its own storefront and stock | Unchanged; the main store's site shows the main store's stock |
| Deleting a branch | Removes all its data, as deleting a store does | Two-step confirm typing the branch name; unlink instead keeps the data |
| Billing change | Branch plans come from the main store; existing separate stores keep their own until linked | Only applies after linking; admin console shows "branch of …" |
| Web dashboard | Branch screens arrive only in B6 | Until then the web still opens each branch as a normal store |
| Server deploy | Production doesn't auto-deploy and the new fields need `prisma db push` | App gates on the server's reported permissions, so nothing breaks before the server is live |
| Testing on the emulator | The local server uses the production database | Verify with route tests, widget tests and the screenshot harness; no test branches on live data without the owner's OK |

## 9. How the work is done

1. Branch both repos from their up-to-date `main` (`origin/main` here, `StackProvider/main`
   on the server), not from today's local preview branch with its unrelated changes.
2. Per phase: server first (schema, queries, routes, tests, `API_CONTRACT.md`), then the app
   (models, screens, l10n, tests), then this document's status column.
3. One PR per repo per phase, so each can be reviewed and deployed on its own.

## 10. Decisions for the owner

1. **Approach:** branch = linked store (recommended above), or branches inside one store?
2. **Plans:** branches share the main store's plan, with the branch limits in §4?
3. **Start with B1**, then B2 and B3?
