# Typed custom fields and stock by option (variants): design and status

The implementation reference for typed custom fields and for counting an item's stock per
combination of its option fields (Color x Size). `FEATURES.md` and
`../store-management/docs/mobile-api/API_CONTRACT.md` carry the rows as each phase lands.

## 0. What it is, in plain language

1. **A custom field has a type.** Text (a model note), Number (wattage), or Option: a list
   the shop defines once in item settings (Color: Green, Red, White, Black). An option field
   is a dropdown wherever a value is entered: the item form and the till's line sheet, on the
   web and in the app.
2. **An item can count its stock by its option fields.** A shirt in Color x Size keeps one
   stock count per combination it comes in (Green / M, Red / L…). A serial-tracked phone in
   Green and Red keeps each serial under its color.
3. **Every movement names its combination.** Opening stock, purchases, sales, returns,
   exchanges, warranty replacements and stock adjustments each say which combination the
   units came into or left, and the server refuses one that does not.
4. **Stock already there is shared out first.** An item that has stock when it starts
   counting by Color asks for that stock to be split across the colors, and does not save
   until the split adds up.

## 1. Model (server, `prisma/schema.prisma`)

| Where | What |
| --- | --- |
| `itemSettings.customFields[]` | `{ name, printInInvoice, type: "text" \| "number" \| "option", options: string[] }`. `type` defaults to `"text"`, so every field saved before types existed keeps working. Only an option field keeps options (1 to 50, each once, case-insensitively) |
| `Item.variantFields String[]` | The option fields its stock is split by, in order (0 to 3). Empty for every existing item, which keeps today's behaviour exactly |
| `ItemVariant` (`item_variants`) | `itemId, options ({Color: "Green", Size: "M"}), key (canonical, unique per item), label ("Green / M"), stock, status (active \| archived)` |
| `variantId` | On `SerialNumber`, `SaleItem` (with a `variantLabel` snapshot), `PurchaseItem`, `ReturnItem`, `PurchaseReturnItem`, `InventoryTransaction` (with `variantLabel`) and `WarrantyClaim` (the unit's, and `replacementVariantId`) |

**Invariants**

- `Item.currentStock` is the item's total: the sum of its active variants' stock. Low-stock
  alerts, reports, the dashboard, the catalog and the storefront keep reading one number.
- Stock only moves through `adjustStock` (`queries/inventory.ts`). For an item with variants
  it needs a `variantId` that is an active variant of that item, and it moves the variant and
  the total in the same transaction. For an item without variants it is unchanged.
- A serial belongs to one variant. A line of serials takes its variant from them.
- A sale line keeps the option values in `customFields` too, so invoices print "Color: Green"
  the way custom fields print today.

## 2. Phases

| Phase | Scope | Status |
| --- | --- | --- |
| 1 | Typed custom fields: settings schema and checks, the web and app editors, typed inputs in item forms and the sale line | **Done** |
| 2 | Variant stock on the server: models, `adjustStock`, its 17 callers, item writes with variants, serializers, API contract, tests | Next |
| 3 | App: item form and detail, POS, purchases, stock adjust, returns | After 2 |
| 4 | Web: the same screens | After 2, alongside 3 |

### Phase 1, as built

| Where | What |
| --- | --- |
| server | `customFieldSettingSchema` gains `type` and `options` (`lib/zod-schema/item-settings-schema.ts`); an option field needs at least one option, each once. `checkCustomFieldValues` (`lib/custom-field-values.ts`) runs in `createItem` / `updateItem`: a number field takes a number (Bangla digits read as ASCII), an option field one of its options, stored spelled as the setting spells it; anything else is a 400 naming the field. `readItemSettings(orgId)` reads a store's settings inside another query |
| web | Item settings: a Text / Number / Option switch per field and an options editor (chips, Enter or a comma-separated list to add). Item form: option fields are a select (with "None"), number fields take digits only. Sale lines: an option field's column is a select of the store's choices |
| app | `CustomFieldSetting.type/options`; item settings opens a sheet per field (name, type, options); `CustomFieldInput` gives the item form and the till's line sheet a text box, a number keyboard or a dropdown; `customFieldValue` saves an option spelled as the setting spells it and drops a value that is no longer an option, after naming it under the dropdown |
| app | Fixed on the way: saving item settings from the app sent only the fields the app models, so the warranty claim rules (claims on or off, replacement warranty, promised days, reserved stock, manager override) went back to their defaults. `ItemSettings` now keeps the server's record and lays its edits over it |

## 3. Out of scope for now

A different price or barcode per combination, low-stock alerts per combination, and the
storefront showing options (its orders move no stock; the combination is picked when an order
becomes a sale).
