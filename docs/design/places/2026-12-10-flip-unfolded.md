# Places (map, saved list, place and branch pages, edits, reviews): Flip phone, unfolded

Date: 2026-12-10 · Device type: `flip-unfolded` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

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

An ordinary tall phone: bottom nav, one column. In tabletop the app ignores the hinge, so anything at mid-height sits on the crease.

**Findings for this device**

- The map, the panel's edge or the sheet's handle can land on the hinge; nothing reads `displayFeatures`.

Feature-wide findings (every device): [README](../README.md#places).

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

Today's design: full-screen map, search bar on top, `MapSheet` from the bottom (peek, half, full) with place, market or nearby content; Saved as a list page; place detail with the cover and tabs.

**Tabletop (Flex mode):** Tabletop (flip half-open): map in the top half, the sheet fixed to the bottom half (its 'half' state = exactly the bottom half), like Google Maps in Flex mode. Book posture (fold, tri-fold two panels): panel on the left half, map on the right half, the panel's width = the hinge's x. Tri-fold fully open: panes on the thirds.

Safe areas: Camera cut-out at the top; the crease at mid-height in tabletop (*untested*: its exact position).

Device notes:

- Same layout as a phone (the width class is identical); the only design addition is tabletop: something to look
  at in the top half (map, photo, recipe step), controls in the bottom half.
- Unfolding from the cover screen must restore the task (see the cover screen doc).

## 3. Wireframe

```text
+------------------------------+
| [ 🔍 Search places      ]  ≡ |
|      · map ·    📍           |
|   📍         ·       📍      |
|------------------------------|
|  ───  Nasi Kandar Pelita     |
|  4.6 · Says halal · 1.2 km   |
|  [Directions] [Save]         |
+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Map is a Home tab; `?market=` and a branch's 'See on map' open it focused (`HomeOpen.mapFocus`). Pins open the sheet; the sheet's 'Open' pushes the place page. Edit pages use `EditTabs`; owner tools live only on Edit place/branch. Forms (review, report, merge) use the standard sheet; choices (visibility, saved by, market) the floating sheet.

## 5. Accessibility, text scaling and narrow screens

- Pins need semantics (name, distance) reachable without the map: the sheet's nearby list is the accessible path, keep it on every size.
- Halal stays a quoted claim with its source in text; the JAKIM tag is text plus icon.
- The sheet's drag handle needs a button alternative (tap to expand) for switch and keyboard users.

## 6. Shared components and design-system changes

- `MapSheet`: a `sideFrom` breakpoint = `expandedFrom` (840) instead of `wideFrom`, and a tabletop state that docks it to the hinge.
- `cover_picker_sheet.dart` on `SliverGridDelegateWithMaxCrossAxisExtent` instead of a fixed count.
- The shared list-detail scaffold for Saved and the three-pane map on >= 1200.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- On a tri-fold fully open, should the third pane be the selected place or the Saved list?
- Which edits (if any) should be possible on a flip cover screen: none, or only Save / Directions?
