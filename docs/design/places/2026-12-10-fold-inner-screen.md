# Places (map, saved list, place and branch pages, edits, reviews): Foldable phone, inner screen (unfolded)

Date: 2026-12-10 · Device type: `fold-inner-screen` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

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

>= 600 wide, so the app is in its "wide" mode: the rail on the left (`FloatingNav(vertical: true)` on a mist
strip) and `WidePage` columns that fill the space beside the rail (under 720 there is no side margin). Nothing in the
app reads the hinge (`MediaQuery.displayFeatures` is never used).

**Findings for this device**

- The map's side panel turns on at 600 dp: rail (~80) + panel (412 with its inset) leave the map about width - 490, i.e. roughly 170-330 px on a fold inner screen or a Mate XT's two panels. A strip, not a map.
- Place detail is a 720 px column on mist: branches, reviews and prices are stacked though there is room side by side.
- The map, the panel's edge or the sheet's handle can land on the hinge; nothing reads `displayFeatures`.

Feature-wide findings (every device): [README](../README.md#places).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z Fold7 main, 8.0", upright | 1968 x 2184 | 656-820 | 728-910 |
| Pixel 10 Pro Fold inner, 8.0", upright | 2076 x 2152 | 692-865 | 717-897 |

Both are almost square, so on their side the numbers swap. Most of the range is medium (600-839); the top of the
Pixel's range, or either phone on its side, can reach expanded (>= 840).

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device.

Sources: [fold7](https://www.samsung.com/ca/smartphones/galaxy-z-fold7/specs/) · [pixel](https://store.google.com/product/pixel_10_pro_fold_specs?hl=en-US) · [classes](https://developer.android.com/develop/ui/views/layout/use-window-size-classes)

Posture: Flat: one continuous screen. Half-open **book posture**: per Android's fold-aware guide, a `FoldingFeature`
with state `HALF_OPENED` and a vertical orientation; a half-open device always reports `isSeparating` true, and the
angle is not exposed. *Untested assumption:* both phones report it as the guide describes.

Sources: [fold](https://developer.android.com/guide/topics/large-screens/make-apps-fold-aware)

**Galaxy Z Fold inner (673-841, medium):** Keep the **bottom sheet** (not the side panel) until 840 px, sized to at most 60% of the height with the rail on the left; the map stays a real map. In book posture or on a tri-fold's two panels, switch to the side panel **only if** it can take one half: panel on one side of the hinge, map on the other. Saved and place detail: one column in `WidePage`.

**Pixel Fold inner on its side (840, expanded):** Side panel as today (400 px) with the map beside it; a selected place opens in the panel, its detail sections scroll inside it. From 1200 px (tri-fold, large tablet) a third pane: list or nearby in the first panel, the map in the middle, the selected place's detail on the right. Saved: list-detail (list left, the place page right). Place detail as its own page: two columns (info and branches left; reviews and prices right).

**Hinge and postures:** Tabletop (flip half-open): map in the top half, the sheet fixed to the bottom half (its 'half' state = exactly the bottom half), like Google Maps in Flex mode. Book posture (fold, tri-fold two panels): panel on the left half, map on the right half, the panel's width = the hinge's x. Tri-fold fully open: panes on the thirds.

Safe areas: The hinge is a crease inside the screen; the camera sits in the content area on these inner screens (exact place not checked, keep `SafeArea`).

Device notes:

- Medium is the class to design for here; when the width reaches 840 (Pixel at a small display size, either phone on
  its side) follow the expanded layout.
- In book posture split along the hinge: a pane on each half, never a card or a text line across it.

## 3. Wireframe

```text
+----+---------------------------------+
| ⌂  | [ 🔍 Search places          ]   |
| 🗺 |        · map ·       📍         |
| +  |   📍          ·                 |
| 🧾 |---------------------------------|
| 👤 |  ─── Nasi Kandar Pelita  [Save] |
+----+---------------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
- Map is a Home tab; `?market=` and a branch's 'See on map' open it focused (`HomeOpen.mapFocus`). Pins open the sheet; the sheet's 'Open' pushes the place page. Edit pages use `EditTabs`; owner tools live only on Edit place/branch. Forms (review, report, merge) use the standard sheet; choices (visibility, saved by, market) the floating sheet.

## 5. Accessibility, text scaling and narrow screens

- Pins need semantics (name, distance) reachable without the map: the sheet's nearby list is the accessible path, keep it on every size.
- Halal stays a quoted claim with its source in text; the JAKIM tag is text plus icon.
- The sheet's drag handle needs a button alternative (tap to expand) for switch and keyboard users.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- `MapSheet`: a `sideFrom` breakpoint = `expandedFrom` (840) instead of `wideFrom`, and a tabletop state that docks it to the hinge.
- `cover_picker_sheet.dart` on `SliverGridDelegateWithMaxCrossAxisExtent` instead of a fixed count.
- The shared list-detail scaffold for Saved and the three-pane map on >= 1200.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- On a tri-fold fully open, should the third pane be the selected place or the Saved list?
- Which edits (if any) should be possible on a flip cover screen: none, or only Save / Directions?
