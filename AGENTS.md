# Agent instructions

Flutter client for Store Management. The backend lives in the sibling repo
`../store-management` (Next.js + Hono + Prisma/MongoDB + better-auth).

Before working on a feature, read:

1. `docs/PLAN.md`: which phase the work belongs to and its Definition of Done.
2. `docs/FEATURES.md`: the web behavior to match (and the web files to read for details).
3. `docs/ARCHITECTURE.md` and `docs/UI_UX.md`: structure, conventions, design tokens.
4. `../store-management/docs/mobile-api/API_CONTRACT.md`: the only endpoints the app may call. If one is missing, add it on the server first (following `../store-management/docs/mobile-api/README.md`), then use it here.

Rules:

- Business rules (totals, stock, serials, invoice numbers, permissions) are decided by the server. Client math is a preview only.
- Money is BDT major units to the paisa (`Money`, a double kept to 2 places through `roundMoney`); quantities to a thousandth (`Qty`, `roundQty`). See `docs/ARCHITECTURE.md` §9.
- Gate UI with `StoreContext.can(resource, action)`, never role-name comparisons.
- Never log tokens, OTPs or request bodies. No `print`.
- Every create POST sends an `Idempotency-Key` (handled by the API client).
- Run `flutter analyze` and `flutter test` before calling work done.
