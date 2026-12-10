# Home (shell, feed, Add, start-up screens): Flip phone, unfolded

Date: 2026-12-10 · Device type: `flip-unfolded` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/pages/home_page.dart` - the shell: `IndexedStack` of Home, Map, Receipts, Account; `FloatingNav` at the bottom under 600 px, the same widget vertical as a rail on a mist strip from 600; the nav shrinks while a list scrolls
- `lib/features/home/presentation/widgets/floating_nav.dart` - the frosted pill (`GlassBar`, 56 px slots) with the centre Add button
- `lib/features/home/presentation/pages/feed_page.dart` - the feed: cover header, search/filters, `InboxBell`, markets card, nearby places and recipes in a `SliverGrid` with `max(2, (width - 32) ~/ 220)` columns
- `lib/features/home/presentation/widgets/feed_card.dart` - the grid card (photo, kind tag, title, facts)
- `lib/features/home/presentation/add_sheet.dart` - Add: a floating sheet menu (receipt, meal, link, screenshot) whose link step is a text field inside the same sheet (`SheetSwitcher`)
- `lib/core/widgets/system_pages.dart` - `SplashPage` and `UpdateRequiredPage` (426 from the API)

**What the app does on this device today**

An ordinary tall phone: bottom nav, one column. In tabletop the app ignores the hinge, so anything at mid-height sits on the crease.

**Findings for this device**

- Nothing reacts to a hinge: in book posture or on a tri-fold, a grid column can sit on the crease.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z Flip7 main, 6.9" | 1080 x 2520 | 360-450 | 840-1050 |
| motorola razr ultra 2025 main, 7.0" | 1224 x 2992 | 408-510 | 997-1247 |
| Half-open (tabletop) | same width | each half about half the height | horizontal hinge mid-screen |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device.

Sources: [flip7](https://news.samsung.com/global/samsung-galaxy-z-flip7-a-pocket-sized-ai-powerhouse-with-a-new-edge-to-edge-flexwindow) · [razr](https://en-us.support.motorola.com/app/answers/detail/a_id/187404/~/specifications---motorola-razr-ultra-2025) · [fold](https://developer.android.com/guide/topics/large-screens/make-apps-fold-aware)

Posture: Flat: a tall phone. **Tabletop** (half-open, standing on a table): per Android's fold-aware guide, `HALF_OPENED` with a horizontal orientation. *Untested assumption:* both phones report it this way.

**Same layout as the [phone](./2026-12-10-phone.md)**: this screen is in the compact class (360-599 wide), which is what the phone layout is built for, so a separate design would only repeat it. Phone layout, for reference:

Keep today's design: cover header, search and filter chips, the markets card full width, the grid in 2 columns from 360 px, the floating nav at the bottom that shrinks while scrolling. Under 360 switch to the single-column card (extra-narrow layout).

**Tabletop (Flex mode):** Book posture: pad the grid's middle gap to the hinge and keep the markets card on one side. Tabletop (flip): the feed is not a tabletop task; keep the plain layout and let the hinge fall between rows (rows are short, a few px of crease is tolerable).

Safe areas: Camera cut-out at the top; the crease at mid-height in tabletop (*untested*: its exact position).

Device notes:

- Same layout as a phone (the width class is identical); the only design addition is tabletop: something to look
  at in the top half (map, photo, recipe step), controls in the bottom half.
- Unfolding from the cover screen must restore the task (see the cover screen doc).

## 3. Wireframe

```text
+------------------------------+
| [ cover photo, title       ] |
| 🔍 Search   [All][Places]... |
| [ Pasar malam tonight  >   ] |
| +-----------+ +-----------+  |
| |  photo    | |  photo    |  |
| | Title     | | Title     |  |
| +-----------+ +-----------+  |
|    (⌂  🗺  ( + )  🧾  👤)     |
+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Tabs keep their scroll position (`IndexedStack`); the nav hides its size on scroll and returns at rest. Add opens the floating sheet everywhere; the link step's field keeps the floating sheet (a menu with one step, by the sheet rule in `CLAUDE.md`).

## 5. Accessibility, text scaling and narrow screens

- At 200% text, feed card titles wrap to 2 lines and facts to 1 with an ellipsis; the single-column card under 360 px is what keeps them readable.
- The nav's Add button needs its label (`navAdd`) as a tooltip and semantics in the icon-only compact pill.
- Card photos are decorative when the title says what they show; the kind tag must be text, not colour only.

## 6. Shared components and design-system changes

- `app_theme_constant.dart`: add `narrowBelow = 360`, `shortBelow = 480` and `expandedFrom = 840` beside `wideFrom` (no magic numbers in pages).
- `feed_page.dart` `_columns`: 1 column under `narrowBelow`, and a maximum content width for the grid on expanded windows.
- A hinge helper in `core/widgets/` (reads `MediaQuery.displayFeatures`, gives the hinge's rect or null) used by the feed, map and list-detail layouts.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Should Home open a detail pane beside the grid on wide windows, or always push a page as today?
- Is the flip cover screen a target at all? On a Galaxy Z Flip7 the app runs there only after the user sets up MultiStar.
