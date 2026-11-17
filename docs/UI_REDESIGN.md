# UI redesign — plan and record

A full pass over the app's interface: one design system instead of several
local styles, every screen built from the same parts, and the layout defects
that only show up on a small phone or at large text removed.

The brand stays (emerald, Plus Jakarta Sans + Noto Sans Bengali, Phosphor icons) —
it has to match the web app. What changes is how consistently it is applied,
how the surfaces are built, and how the layouts behave outside the one phone
size the screens were drawn for.

`docs/UI_UX.md` stays the specification. This file records what the redesign
found, what it changed, and how it is verified.

## 1. What the audit found

Evidence: the screenshot harness (`test/screens`) rendered every main screen at
four text scales (1.0 / 1.3 / 1.6 / 2.0), three phone widths (412 / 360 / 320)
and both languages, collecting layout exceptions.

### 1.1 Layout defects (reproducible)

| # | Where | Breaks at | Cause |
| --- | --- | --- | --- |
| D1 | Home KPI strip | text ≥ 1.3× | `SizedBox(height: 150)` around `KpiCard`; the card's text grows, the box does not |
| D2 | Home low-stock rail | text ≥ 2.0× | `SizedBox(height: 118)` around a text card |
| D3 | Sales list rows | text ≥ 1.6× | `ListTile.trailing` column (amount + status chip) taller than the tile |
| D4 | Purchase list rows | text ≥ 1.6× | same pattern |
| D5 | Sale detail hero | text ≥ 2.0× | "Received … / Due …" `Row` with two unflexed `Text`s |
| D6 | Party detail | text ≥ 2.0× | unflexed `Row` in the form footer |
| D7 | **Any screen's loading state on a 360×640 or smaller phone** | **always** | `SkeletonList` is a fixed 7-row `Column`; it does not fit a short viewport |
| D8 | Tab-root app bars | text ≥ 1.6× | `toolbarHeight: 60` fixed while `LargeTitle` scales |
| D9 | Floating tab bar | text ≥ 1.6× | `height: 68` fixed while the labels scale |

D7 is the worst of these: it fires on ordinary phones at ordinary text size,
every time a detail screen loads.

### 1.2 Consistency defects

| # | Where | Problem |
| --- | --- | --- |
| C1 | App settings | Bare `ListTile`s straight on the canvas, while Account, Devices and More group the same kind of rows into cards. Radio rows have no leading icon, so their labels sit at a different x than every other row. |
| C2 | Global search | Results sit on the canvas with no card, unlike every other list in the app. |
| C3 | Detail screens | The app bar title and the hero card repeat the same string (item name, party name). |
| C4 | Party detail | Three competing primary actions stacked (Call / WhatsApp inside the hero, then a full-width Collect payment), where every other detail screen uses one bottom action bar. |
| C5 | Section headings | Three different treatments in use: `SectionLabel` (uppercase, tracking), `SectionHeader` (title + "See all"), and bare `Text` with a hand-written style. |
| C6 | Forms | Sections are flat `SectionLabel` + fields on canvas in the item form, but `Card`-wrapped in others. |
| C7 | Loading | Some screens use `SkeletonList`, some a bare `CircularProgressIndicator`. |

### 1.3 Platform gaps

| # | Problem |
| --- | --- |
| P1 | No edge-to-edge opt-in and no system navigation-bar styling; Android draws its own bar colour behind the floating tab bar |
| P2 | `android:enableOnBackInvokedCallback` missing, so Android 13+ predictive back never runs |
| P3 | No `values-night-v31`, so the Android 12+ splash uses light colours in dark mode |
| P4 | Text scaling is unbounded: the OS can ask for 2.0× and the app has no ceiling |
| P5 | No mouse/trackpad drag scrolling configured for the desktop build |

## 2. The redesign

### 2.1 Foundation (`lib/app/theme.dart`)

* **Depth.** Cards stop being flat outlines on tinted canvas. Light mode gets a
  three-step elevation scale (`Shadows.sm/md/lg`) so cards, sheets and floating
  bars read as stacked planes; dark mode keeps hairlines and raises the surface
  colour instead (shadows are invisible on near-black).
* **Dark surfaces.** The canvas lifts off pure black and each surface step is
  separated enough to be visible: cards now read against the page in dark mode.
* **Motion tokens.** `Motion.fast/base/slow` + `Motion.easeOut/emphasized`
  replace the ~15 hand-written durations.
* **Density.** `Layout.gutter`, `Layout.rowHeight`, `Layout.breakpoint*` in one
  place, and `context.scaled(x)` for any box that wraps text.
* **Type.** Unchanged scale, but `LargeTitle` and app bars size themselves from
  the text scaler instead of a constant.

### 2.2 Parts (`lib/core/widgets/`)

* `AppScreen` — one scaffold for every screen: title or large title, actions,
  optional search + filters + summary header, bottom action bar, correct safe
  areas and tab-bar padding, consistent loading and error states.
* `ListSection` / `SettingsSection` — the grouped-card pattern that More and
  Account already use, available everywhere (fixes C1, C2).
* `FormSection` — a titled card for form groups (fixes C6).
* `DetailHeader` — hero + status + primary figure for detail screens, with the
  app bar title reduced to context, not a repeat (fixes C3).
* `SkeletonList` becomes viewport-aware and never overflows (fixes D7).
* `SummaryStrip` cells reflow instead of clipping (fixes D3/D4 family).

### 2.3 Screens

Each tab root and detail screen is rebuilt on `AppScreen`, keeping its
behaviour and server contract exactly as it is. Visual changes are limited to
layout, grouping, density and state handling.

### 2.4 Platform

* Edge-to-edge with transparent system bars, and overlay styles that follow the
  theme (P1).
* Predictive back on Android 13+ (P2) and a dark splash (P3).
* Text scaling clamped to 1.0–1.6 at the app root, with the layouts fixed so
  1.6 genuinely fits (P4).
* Trackpad/mouse drag in `ScrollConfiguration` for desktop (P5).

## 3. What shipped

Everything in §1 is addressed. Where the fix needs knowing about:

| Was | Now |
| --- | --- |
| D1 D2 | Home's KPI tiles become a two-column grid past 1.3× text instead of a fixed-height rail; the low-stock rail and both charts scale with the text |
| D3 D4 | Transaction rows are `AppListRow`, not `ListTile`; the amount lines up with the title and the column is free to be as tall as it needs. Sales, purchases, payments, expenses, parties, items and search all use it |
| D5 D6 | The hero's "Received / Due" line wraps; the party hero's Call and WhatsApp buttons scale and ellipsize |
| D7 | `SkeletonList` measures the space it is given and shows as many rows as fit |
| D8 D9 | `AppSystemUi` grows the app bar with the text size; the tab bar uses `context.scaled` and `tabScrollInset` |
| C1 | App settings, Account, Devices and sign-in methods are all `SettingsSection` + `SettingsRow`. The theme choice is a `PillSegments` control rather than three radio rows that broke the label alignment |
| C2 | Search results sit on `ListRowCard`s like every other list |
| C3 | `DetailScaffold` on the item and party screens: the app bar title fades in only after the page's own heading scrolls away |
| C4 | Collect payment moved to the party screen's bottom action bar; Call and WhatsApp stay on the hero |
| C6 | `LabeledField` gives every field a label that stays above it, with `*` on required ones; `AppDropdownField` replaced the last six hand-built dropdowns |
| C7 | Screen loading is `SkeletonList`; in-list waiting is `InlineSpinner` |
| P1 P2 P3 | Edge-to-edge with transparent bars and theme-aware icons (`systemOverlayFor`, `heroOverlay`); `enableOnBackInvokedCallback`; `values-night-v31` |
| P4 P5 | Text size capped at 200% and the layouts fixed to fit it; pointer-drag scrolling for desktop |

Also in this pass: a resting shadow for cards in light mode and a lighter set
of dark surfaces so cards stop vanishing into the page; `Motion` and `Layout`
token sets; a denser POS line (the amount and the stepper share one column, so
the whole cart and its totals fit on one screen); and a fixture that used
`quantity` where the server sends `change`, which made every stock-history row
read `0`.

## 4. Verification

* `test/screens/layout_test.dart` renders every main screen at 1.0 / 1.3 /
  1.6 / 2.0× text and at 412 / 360 / 320 dp wide, in English and Bangla, and
  fails on any layout exception. It runs in the normal `flutter test` suite
  and is the regression test for §1.1 — 71 cases, all green.
* `test/screens/screens_test.dart` (the screenshot harness) is the visual
  review tool: `flutter test --tags screenshots --run-skipped --update-goldens`.
* `flutter analyze` and `flutter test` stay clean.
