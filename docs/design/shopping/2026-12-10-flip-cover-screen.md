# Shopping list and brands: Flip phone, cover screen (closed)

Date: 2026-12-10 · Device type: `flip-cover-screen` · Width class: extra-narrow (< 360 wide, often < 480 tall) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/shopping/presentation/pages/shopping_page.dart` - the list on `NotebookPage`: add field, to-buy lines grouped by catalogue category, done lines, mine / family
- `lib/features/shopping/presentation/pages/brands_page.dart` - brand preferences and avoided brands
- `lib/features/shopping/presentation/widgets/products_sheet.dart` (floating: choices), `brand_add_sheet.dart` (standard: a form)

**What the app does on this device today**

Height is the limit, not width: 349-530 dp tall leaves little under the 76 px handwritten title bar and the floating
nav (56 + gesture area). Width (316-450) is at the narrow end of compact; the narrowest estimate is under 320, below
anything the tests cover (see the README's test coverage).

**Findings for this device**

- None specific to this device: the layout below says why.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) | Can the app run there? |
|---|---|---|---|---|
| Galaxy Z Flip7 FlexWindow, 4.1" | 948 x 1048 | 316-395 | 349-437 | Only if the user turns it on: Settings > Advanced features > Labs > "Apps allowed on cover screen" lists a set of apps chosen by Samsung (the help page does not name them; this app is assumed not to be one), and "Get MultiStar" installs MultiStar, which per Samsung "allows you to run any app on the FlexWindow" through its Launcher widget, noting some apps "may not be optimized" |
| motorola razr ultra 2025 external, 4.0" | 1080 x 1272 | 360-450 | 424-530 | Motorola's help has a page on choosing apps for the external display; not checked in detail |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older Flip and razr cover screens (smaller panels) are not listed: no official page was checked for them.

Sources: [flip7](https://news.samsung.com/global/samsung-galaxy-z-flip7-a-pocket-sized-ai-powerhouse-with-a-new-edge-to-edge-flexwindow) · [flip7help](https://www.samsung.com/us/support/answer/ANS10006881/) · [razr](https://en-us.support.motorola.com/app/answers/detail/a_id/187404/~/specifications---motorola-razr-ultra-2025) · [razrext](https://en-ca.support.motorola.com/app/answers/detail/a_id/185329/~/customize-external-display---motorola-razr-ultra-2025)

Posture: Closed: one small screen, no hinge. *Assumption:* people open the phone for anything long, so the cover screen is for glances and one-tap actions.

Just the to-buy list with tick boxes, large rows, no product hints; add is a button that opens the main screen.

**Short height (under 480 px tall):** Under 480 px tall: pin the add field as a bottom bar above the keyboard instead of at the top.

Safe areas: Cameras sit inside the cover screen and cut into the content; Android reports them as `displayCutout` insets, so keep `SafeArea` on all four sides. *Untested:* where each model's cut-out falls.

Device notes:

- Design for **glance and continue**: show the one thing the user came for (a recipe step, a receipt total, today's
  market, a notification) and offer "Open on the main screen" for the rest; do not try to fit editors here.
- Needs a height breakpoint the app does not have yet: `shortBelow` 480 (see "Shared components").

## 3. Wireframe

```text
+--------------------------+
| To buy (6)               |
| ☐ Santan                 |
| ☐ Bawang merah           |
| ☐ Daging 1 kg            |
+--------------------------+
```

## 4. Navigation, scrolling and interaction

- Bottom nav in its compact (icon-only) size; one task per screen, with 'Open on the main screen' where the task needs room.
- Opened from Home and from a recipe (Add to shopping). Products are a floating sheet of choices; adding a brand is a standard sheet.
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- Tick boxes labelled with the item text; done state is not colour only (strike-through plus a section).
- Category headings are headings for screen readers.
- Check at the narrowest estimate in the size table (316 dp) and the shortest (349 dp) with 200% text; no test covers either today.

## 6. Shared components and design-system changes

- A masonry or two-column section layout for expanded reading pages (shared with Settings, Credits).
- A height breakpoint (`shortBelow` 480) beside `wideFrom` in `app_theme_constant.dart`.

## 7. Open questions and assumptions

- Is the shopping list used in the shop on the flip cover screen (a strong cover-screen use case)?
- Assumption: few users will run the app on a cover screen (on a Galaxy Z Flip7 it needs MultiStar; the razr's external-display app setting was not checked), so the glance layouts are a nice-to-have, not a requirement.
