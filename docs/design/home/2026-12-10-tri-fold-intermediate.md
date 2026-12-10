# Home (shell, feed, Add, start-up screens): Tri-fold phone, intermediate (two panels)

Date: 2026-12-10 · Device type: `tri-fold-intermediate` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/pages/home_page.dart` - the shell: `IndexedStack` of Home, Map, Receipts, Account; `FloatingNav` at the bottom under 600 px, the same widget vertical as a rail on a mist strip from 600; the nav shrinks while a list scrolls
- `lib/features/home/presentation/widgets/floating_nav.dart` - the frosted pill (`GlassBar`, 56 px slots) with the centre Add button
- `lib/features/home/presentation/pages/feed_page.dart` - the feed: cover header, search/filters, `InboxBell`, markets card, nearby places and recipes in a `SliverGrid` with `max(2, (width - 32) ~/ 220)` columns
- `lib/features/home/presentation/widgets/feed_card.dart` - the grid card (photo, kind tag, title, facts)
- `lib/features/home/presentation/add_sheet.dart` - Add: a floating sheet menu (receipt, meal, link, screenshot) whose link step is a text field inside the same sheet (`SheetSwitcher`)
- `lib/core/widgets/system_pages.dart` - `SplashPage` and `UpdateRequiredPage` (426 from the API)

**What the app does on this device today**

Wide mode: the rail, `WidePage` (it fills the space beside the rail under 720 and caps at 720 above). The one hinge
runs down the middle, through `WidePage`'s column.

**Findings for this device**

- Beside the rail the feed gets 2-3 columns (`(width - 32) ~/ 220`); fine, but the grid has no hinge-aware gap.
- Nothing reacts to a hinge: in book posture or on a tri-fold, a grid column can sit on the crease.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| HUAWEI Mate XT dual screen, 7.9" | 2048 x 2232 | 683-853 | 744-930 |
| Galaxy Z TriFold | n/a | n/a | n/a: Samsung's pages list only the 6.5" cover and the 10" main screen, no two-panel state |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device.

Sources: [matext](https://consumer.huawei.com/en/phones/mate-xt-ultimate-design/specs/) · [trifold](https://news.samsung.com/global/introducing-galaxy-z-trifold-the-shape-of-whats-next-in-mobile-innovation)

Posture: Flat in two panels with one visible hinge in the middle. *Untested assumption:* whether the Mate XT reports that hinge to Android apps at all.

Rail on the left (labels under icons); the feed fills the rest in 2-3 columns (220 px minimum, as today); the markets card spans the grid. With a vertical hinge, give the grid an even column count so the gap between columns lands on the hinge (pad that gap to the hinge width).

**Hinge and postures:** Book posture: pad the grid's middle gap to the hinge and keep the markets card on one side. Tabletop (flip): the feed is not a tabletop task; keep the plain layout and let the hinge fall between rows (rows are short, a few px of crease is tolerable).

Safe areas: The hinge is the constraint: content across the middle sits on a crease (*untested*: its exact x and width).

Device notes:

- A medium window with a hinge in the middle: two equal panes, one each side, is the natural layout (list | detail,
  map | panel).
- Where the OS reports no hinge, choose layouts whose split point already sits mid-screen, so they still read well.

## 3. Wireframe

```text
+----+--------------------------------+
| ⌂  | [ cover / title             ]  |
| 🗺 | 🔍 Search    [chips]           |
| +  | [ markets card               ] |
| 🧾 | +--------+ +--------+ +------+ |
| 👤 | | card   | | card   | | card | |
|    | +--------+ +--------+ +------+ |
+----+--------------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
- Tabs keep their scroll position (`IndexedStack`); the nav hides its size on scroll and returns at rest. Add opens the floating sheet everywhere; the link step's field keeps the floating sheet (a menu with one step, by the sheet rule in `CLAUDE.md`).

## 5. Accessibility, text scaling and narrow screens

- At 200% text, feed card titles wrap to 2 lines and facts to 1 with an ellipsis; the single-column card under 360 px is what keeps them readable.
- The nav's Add button needs its label (`navAdd`) as a tooltip and semantics in the icon-only compact pill.
- Card photos are decorative when the title says what they show; the kind tag must be text, not colour only.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- `app_theme_constant.dart`: add `narrowBelow = 360`, `shortBelow = 480` and `expandedFrom = 840` beside `wideFrom` (no magic numbers in pages).
- `feed_page.dart` `_columns`: 1 column under `narrowBelow`, and a maximum content width for the grid on expanded windows.
- A hinge helper in `core/widgets/` (reads `MediaQuery.displayFeatures`, gives the hinge's rect or null) used by the feed, map and list-detail layouts.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Should Home open a detail pane beside the grid on wide windows, or always push a page as today?
- Is the flip cover screen a target at all? On a Galaxy Z Flip7 the app runs there only after the user sets up MultiStar.
- Assumption: tri-fold dp sizes are estimates from the makers' pixel counts, not measured on a device; whether either phone reports its hinges to the app is untested.
