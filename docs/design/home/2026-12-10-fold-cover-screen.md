# Home (shell, feed, Add, start-up screens): Foldable phone, cover screen (folded)

Date: 2026-12-10 · Device type: `fold-cover-screen` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/pages/home_page.dart` - the shell: `IndexedStack` of Home, Map, Receipts, Account; `FloatingNav` at the bottom under 600 px, the same widget vertical as a rail on a mist strip from 600; the nav shrinks while a list scrolls
- `lib/features/home/presentation/widgets/floating_nav.dart` - the frosted pill (`GlassBar`, 56 px slots) with the centre Add button
- `lib/features/home/presentation/pages/feed_page.dart` - the feed: cover header, search/filters, `InboxBell`, markets card, nearby places and recipes in a `SliverGrid` with `max(2, (width - 32) ~/ 220)` columns
- `lib/features/home/presentation/widgets/feed_card.dart` - the grid card (photo, kind tag, title, facts)
- `lib/features/home/presentation/add_sheet.dart` - Add: a floating sheet menu (receipt, meal, link, screenshot) whose link step is a text field inside the same sheet (`SheetSwitcher`)
- `lib/core/widgets/system_pages.dart` - `SplashPage` and `UpdateRequiredPage` (426 from the API)

**What the app does on this device today**

Identical to an upright phone: bottom `FloatingNav`, single-column pages, `WidePage` inactive.

**Findings for this device**

- None specific to this device: the layout below says why.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z Fold7 cover, 6.5" | 1080 x 2520 | 360-450 | 840-1050 |
| Pixel 10 Pro Fold outer, 6.4" | 1080 x 2364 | 360-450 | 790-985 |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older, narrower Fold covers (Fold 4-6) are not listed: no official spec page was checked for them.

Sources: [fold7](https://www.samsung.com/ca/smartphones/galaxy-z-fold7/specs/) · [pixel](https://store.google.com/product/pixel_10_pro_fold_specs?hl=en-US)

Posture: Folded flat: one screen, no hinge in view. The interesting moment is the **transition**: unfolding switches to the inner screen mid-task (*untested* on a device).

**Same layout as the [phone](./2026-12-10-phone.md)**: this screen is in the compact class (360-599 wide), which is what the phone layout is built for, so a separate design would only repeat it. Phone layout, for reference:

Keep today's design: cover header, search and filter chips, the markets card full width, the grid in 2 columns from 360 px, the floating nav at the bottom that shrinks while scrolling. Under 360 switch to the single-column card (extra-narrow layout).

Safe areas: Same as a phone. Samsung's cover has a thin bezel and a centred punch-hole at the top.

Device notes:

- Folding and unfolding must keep the task: the current tab (`IndexedStack` in `HomePage`), a half-typed form, the
  map camera and a sheet's step. Flutter rebuilds in place when Android does not recreate the activity; check that
  `MainActivity` keeps `screenSize|smallestScreenSize|screenLayout|orientation` in `configChanges` (Flutter's
  template default), else the activity restarts and the user loses what they typed.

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
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- At 200% text, feed card titles wrap to 2 lines and facts to 1 with an ellipsis; the single-column card under 360 px is what keeps them readable.
- The nav's Add button needs its label (`navAdd`) as a tooltip and semantics in the icon-only compact pill.
- Card photos are decorative when the title says what they show; the kind tag must be text, not colour only.

## 6. Shared components and design-system changes

- `app_theme_constant.dart`: add `narrowBelow = 360`, `shortBelow = 480` and `expandedFrom = 840` beside `wideFrom` (no magic numbers in pages).
- `feed_page.dart` `_columns`: 1 column under `narrowBelow`, and a maximum content width for the grid on expanded windows.
- A hinge helper in `core/widgets/` (reads `MediaQuery.displayFeatures`, gives the hinge's rect or null) used by the feed, map and list-detail layouts.

## 7. Open questions and assumptions

- Should Home open a detail pane beside the grid on wide windows, or always push a page as today?
- Is the flip cover screen a target at all? On a Galaxy Z Flip7 the app runs there only after the user sets up MultiStar.
