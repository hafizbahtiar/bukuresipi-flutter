# Home (shell, feed, Add, start-up screens): Flip phone, cover screen (closed)

Date: 2026-12-10 · Device type: `flip-cover-screen` · Width class: extra-narrow (< 360 wide, often < 480 tall) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/pages/home_page.dart` - the shell: `IndexedStack` of Home, Map, Receipts, Account; `FloatingNav` at the bottom under 600 px, the same widget vertical as a rail on a mist strip from 600; the nav shrinks while a list scrolls
- `lib/features/home/presentation/widgets/floating_nav.dart` - the frosted pill (`GlassBar`, 56 px slots) with the centre Add button
- `lib/features/home/presentation/pages/feed_page.dart` - the feed: cover header, search/filters, `InboxBell`, markets card, nearby places and recipes in a `SliverGrid` with `max(2, (width - 32) ~/ 220)` columns
- `lib/features/home/presentation/widgets/feed_card.dart` - the grid card (photo, kind tag, title, facts)
- `lib/features/home/presentation/add_sheet.dart` - Add: a floating sheet menu (receipt, meal, link, screenshot) whose link step is a text field inside the same sheet (`SheetSwitcher`)
- `lib/core/widgets/system_pages.dart` - `SplashPage` and `UpdateRequiredPage` (426 from the API)

**What the app does on this device today**

Height is the limit, not width: 349-530 dp tall leaves little under the 76 px handwritten title bar and the floating
nav (56 + gesture area). Width (316-450) is at the narrow end of compact; the narrowest estimate is under 320, below
anything the tests cover (see the README's test coverage).

**Findings for this device**

- The grid never drops below 2 columns (`_columns` in `feed_page.dart`): under 360 dp each card is under about 150 px, too narrow for a title plus two facts.
- At 349-530 dp tall, the feed's cover header, search and filters fill the screen before the first card.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) | Can the app run there? |
|---|---|---|---|---|
| Galaxy Z Flip7 FlexWindow, 4.1" | 948 x 1048 | 316-395 | 349-437 | Only if the user turns it on: Settings > Advanced features > Labs > "Apps allowed on cover screen" lists a set of apps chosen by Samsung (the help page does not name them; this app is assumed not to be one), and "Get MultiStar" installs MultiStar, which per Samsung "allows you to run any app on the FlexWindow" through its Launcher widget, noting some apps "may not be optimized" |
| motorola razr ultra 2025 external, 4.0" | 1080 x 1272 | 360-450 | 424-530 | Motorola's help has a page on choosing apps for the external display; not checked in detail |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older Flip and razr cover screens (smaller panels) are not listed: no official page was checked for them.

Sources: [flip7](https://news.samsung.com/global/samsung-galaxy-z-flip7-a-pocket-sized-ai-powerhouse-with-a-new-edge-to-edge-flexwindow) · [flip7help](https://www.samsung.com/us/support/answer/ANS10006881/) · [razr](https://en-us.support.motorola.com/app/answers/detail/a_id/187404/~/specifications---motorola-razr-ultra-2025) · [razrext](https://en-ca.support.motorola.com/app/answers/detail/a_id/185329/~/customize-external-display---motorola-razr-ultra-2025)

Posture: Closed: one small screen, no hinge. *Assumption:* people open the phone for anything long, so the cover screen is for glances and one-tap actions.

One column of horizontal cards (photo 96 px square on the left, title and one fact on the right); the cover header collapses to its 56 px bar from the start; the nav is the compact pill with icons only; the bell and search move into the bar.

**Short height (under 480 px tall):** Under 480 px tall (a flip cover screen, a phone on its side): start the cover header collapsed (no 360 px photo), keep the nav in its compact size, and let the Add button stay reachable in the bar (it is the app's main action).

Safe areas: Cameras sit inside the cover screen and cut into the content; Android reports them as `displayCutout` insets, so keep `SafeArea` on all four sides. *Untested:* where each model's cut-out falls.

Device notes:

- Design for **glance and continue**: show the one thing the user came for (a recipe step, a receipt total, today's
  market, a notification) and offer "Open on the main screen" for the rest; do not try to fit editors here.
- Needs a height breakpoint the app does not have yet: `shortBelow` 480 (see "Shared components").

## 3. Wireframe

```text
+--------------------------+
| Bukuresipi        🔔  🔍 |
+--------------------------+
| [img] Nasi Kandar Pelita |
|       4.6 · 1.2 km       |
| [img] Rendang tok        |
|       Recipe · 45 min    |
|           ...            |
|   (⌂  🗺  +  🧾  👤)      |
+--------------------------+
```

## 4. Navigation, scrolling and interaction

- Bottom nav in its compact (icon-only) size; one task per screen, with 'Open on the main screen' where the task needs room.
- Tabs keep their scroll position (`IndexedStack`); the nav hides its size on scroll and returns at rest. Add opens the floating sheet everywhere; the link step's field keeps the floating sheet (a menu with one step, by the sheet rule in `CLAUDE.md`).
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- At 200% text, feed card titles wrap to 2 lines and facts to 1 with an ellipsis; the single-column card under 360 px is what keeps them readable.
- The nav's Add button needs its label (`navAdd`) as a tooltip and semantics in the icon-only compact pill.
- Card photos are decorative when the title says what they show; the kind tag must be text, not colour only.
- Check at the narrowest estimate in the size table (316 dp) and the shortest (349 dp) with 200% text; no test covers either today.

## 6. Shared components and design-system changes

- `app_theme_constant.dart`: add `narrowBelow = 360`, `shortBelow = 480` and `expandedFrom = 840` beside `wideFrom` (no magic numbers in pages).
- `feed_page.dart` `_columns`: 1 column under `narrowBelow`, and a maximum content width for the grid on expanded windows.
- A hinge helper in `core/widgets/` (reads `MediaQuery.displayFeatures`, gives the hinge's rect or null) used by the feed, map and list-detail layouts.
- A height breakpoint (`shortBelow` 480) beside `wideFrom` in `app_theme_constant.dart`.

## 7. Open questions and assumptions

- Should Home open a detail pane beside the grid on wide windows, or always push a page as today?
- Is the flip cover screen a target at all? On a Galaxy Z Flip7 the app runs there only after the user sets up MultiStar.
- Assumption: few users will run the app on a cover screen (on a Galaxy Z Flip7 it needs MultiStar; the razr's external-display app setting was not checked), so the glance layouts are a nice-to-have, not a requirement.
