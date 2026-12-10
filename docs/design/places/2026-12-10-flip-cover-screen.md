# Places (map, saved list, place and branch pages, edits, reviews): Flip phone, cover screen (closed)

Date: 2026-12-10 · Device type: `flip-cover-screen` · Width class: extra-narrow (< 360 wide, often < 480 tall) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/places/presentation/pages/places_map_page.dart` - the Map tab: MapLibre map, search bar, pins (yours large, others small), markets layer; `MapSheet` (`widgets/map_sheet.dart`) as a bottom sheet with `peek`/half/full under 600 px and as a 400 px left panel (`sidePanelWidth`) from 600
- `lib/features/places/presentation/widgets/map_place_sheets.dart`, `market_sheet.dart`, `nearby_sheet.dart`, `map_search.dart`, `map_legend.dart` - what the sheet or panel shows
- `lib/features/places/presentation/pages/places_list_page.dart` - Saved: search, All/Mine/Family and Been there / Want to try filters, rows with taped photos
- `lib/features/places/presentation/pages/place_detail_page.dart` - a saved place: `CoverAppBar`, `DetailTabs`, `DetailSection`s (branches, halal, prices, reviews), actions
- `lib/features/places/presentation/pages/branch_page.dart` - one outlet with its photo or the place's
- `lib/features/places/presentation/pages/branch_edit_page.dart` (1363 lines, `EditTabs`: details, pin, hours/days, owner tools) and `place_edit_page.dart`
- `lib/features/places/presentation/pages/reviews_page.dart` - reviews list with votes and reports
- `lib/features/places/presentation/pages/pin_picker_page.dart` - full-screen map to drop a pin
- Sheets: `review_sheet.dart`, `place_report_sheet.dart`, `report_review_sheet.dart`, `merge_sheet.dart` (forms: standard sheet), `visibility_choice.dart`, `saved_by.dart`, `cover_picker_sheet.dart` (3-column grid), `market_sheet.dart` (floating)

**What the app does on this device today**

Height is the limit, not width: 349-530 dp tall leaves little under the 76 px handwritten title bar and the floating
nav (56 + gesture area). Width (316-450) is at the narrow end of compact; the narrowest estimate is under 320, below
anything the tests cover (see the README's test coverage).

**Findings for this device**

- Under 600 the sheet's `peek` plus the search bar take a fixed share of height; at 349-530 dp tall there is almost no map left.

Feature-wide findings (every device): [README](../README.md#places).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) | Can the app run there? |
|---|---|---|---|---|
| Galaxy Z Flip7 FlexWindow, 4.1" | 948 x 1048 | 316-395 | 349-437 | Only if the user turns it on: Settings > Advanced features > Labs > "Apps allowed on cover screen" lists a set of apps chosen by Samsung (the help page does not name them; this app is assumed not to be one), and "Get MultiStar" installs MultiStar, which per Samsung "allows you to run any app on the FlexWindow" through its Launcher widget, noting some apps "may not be optimized" |
| motorola razr ultra 2025 external, 4.0" | 1080 x 1272 | 360-450 | 424-530 | Motorola's help has a page on choosing apps for the external display; not checked in detail |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older Flip and razr cover screens (smaller panels) are not listed: no official page was checked for them.

Sources: [flip7](https://news.samsung.com/global/samsung-galaxy-z-flip7-a-pocket-sized-ai-powerhouse-with-a-new-edge-to-edge-flexwindow) · [flip7help](https://www.samsung.com/us/support/answer/ANS10006881/) · [razr](https://en-us.support.motorola.com/app/answers/detail/a_id/187404/~/specifications---motorola-razr-ultra-2025) · [razrext](https://en-ca.support.motorola.com/app/answers/detail/a_id/185329/~/customize-external-display---motorola-razr-ultra-2025)

Posture: Closed: one small screen, no hinge. *Assumption:* people open the phone for anything long, so the cover screen is for glances and one-tap actions.

Map full screen with only the search icon and a 'list' button; a pin tap opens the place as a full-height sheet page (no half state); Saved is a plain list with 1-line rows (name, distance). Editing places is not offered on this screen (open on the main screen).

**Short height (under 480 px tall):** Under 480 px tall: the sheet has two states (peek, full), never half; the search bar collapses to an icon; landscape phones (>= 600 wide but ~360 tall) use the side panel, which suits a short screen better than a bottom sheet.

Safe areas: Cameras sit inside the cover screen and cut into the content; Android reports them as `displayCutout` insets, so keep `SafeArea` on all four sides. *Untested:* where each model's cut-out falls.

Device notes:

- Design for **glance and continue**: show the one thing the user came for (a recipe step, a receipt total, today's
  market, a notification) and offer "Open on the main screen" for the rest; do not try to fit editors here.
- Needs a height breakpoint the app does not have yet: `shortBelow` 480 (see "Shared components").

## 3. Wireframe

```text
+--------------------------+
| 🔍                    ☰  |
|        · map ·  📍       |
|    📍        ·           |
| [ Nasi Kandar  1.2km > ] |
+--------------------------+
```

## 4. Navigation, scrolling and interaction

- Bottom nav in its compact (icon-only) size; one task per screen, with 'Open on the main screen' where the task needs room.
- Map is a Home tab; `?market=` and a branch's 'See on map' open it focused (`HomeOpen.mapFocus`). Pins open the sheet; the sheet's 'Open' pushes the place page. Edit pages use `EditTabs`; owner tools live only on Edit place/branch. Forms (review, report, merge) use the standard sheet; choices (visibility, saved by, market) the floating sheet.
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- Pins need semantics (name, distance) reachable without the map: the sheet's nearby list is the accessible path, keep it on every size.
- Halal stays a quoted claim with its source in text; the JAKIM tag is text plus icon.
- The sheet's drag handle needs a button alternative (tap to expand) for switch and keyboard users.
- Check at the narrowest estimate in the size table (316 dp) and the shortest (349 dp) with 200% text; no test covers either today.

## 6. Shared components and design-system changes

- `MapSheet`: a `sideFrom` breakpoint = `expandedFrom` (840) instead of `wideFrom`, and a tabletop state that docks it to the hinge.
- `cover_picker_sheet.dart` on `SliverGridDelegateWithMaxCrossAxisExtent` instead of a fixed count.
- The shared list-detail scaffold for Saved and the three-pane map on >= 1200.
- A height breakpoint (`shortBelow` 480) beside `wideFrom` in `app_theme_constant.dart`.

## 7. Open questions and assumptions

- On a tri-fold fully open, should the third pane be the selected place or the Saved list?
- Which edits (if any) should be possible on a flip cover screen: none, or only Save / Directions?
- Assumption: few users will run the app on a cover screen (on a Galaxy Z Flip7 it needs MultiStar; the razr's external-display app setting was not checked), so the glance layouts are a nice-to-have, not a requirement.
