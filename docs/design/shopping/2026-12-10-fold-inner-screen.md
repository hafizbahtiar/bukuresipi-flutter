# Shopping list and brands: Foldable phone, inner screen (unfolded)

Date: 2026-12-10 · Device type: `fold-inner-screen` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/shopping/presentation/pages/shopping_page.dart` - the list on `NotebookPage`: add field, to-buy lines grouped by catalogue category, done lines, mine / family
- `lib/features/shopping/presentation/pages/brands_page.dart` - brand preferences and avoided brands
- `lib/features/shopping/presentation/widgets/products_sheet.dart` (floating: choices), `brand_add_sheet.dart` (standard: a form)

**What the app does on this device today**

>= 600 wide, so the app is in its "wide" mode: the rail on the left (`FloatingNav(vertical: true)` on a mist
strip) and `WidePage` columns that fill the space beside the rail (under 720 there is no side margin). Nothing in the
app reads the hinge (`MediaQuery.displayFeatures` is never used).

**Findings for this device**

- One long column of categories; a wide window could show them side by side (a checklist read top to bottom is still fine).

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

**Galaxy Z Fold inner (673-841, medium):** One column in `WidePage` (a checklist reads best as one column).

**Pixel Fold inner on its side (840, expanded):** Two columns of categories (a masonry of category cards) inside a wider column (up to about 1100 px); the add field pinned at the top; Brands as a side pane when opened from the list.

**Hinge and postures:** No special layout; in book posture with two category columns, the column gap goes on the hinge.

Safe areas: The hinge is a crease inside the screen; the camera sits in the content area on these inner screens (exact place not checked, keep `SafeArea`).

Device notes:

- Medium is the class to design for here; when the width reaches 840 (Pixel at a small display size, either phone on
  its side) follow the expanded layout.
- In book posture split along the hinge: a pane on each half, never a card or a text line across it.

## 3. Wireframe

No sketch: the readable column applies unchanged beside the rail.

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
- Opened from Home and from a recipe (Add to shopping). Products are a floating sheet of choices; adding a brand is a standard sheet.

## 5. Accessibility, text scaling and narrow screens

- Tick boxes labelled with the item text; done state is not colour only (strike-through plus a section).
- Category headings are headings for screen readers.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- A masonry or two-column section layout for expanded reading pages (shared with Settings, Credits).
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Is the shopping list used in the shop on the flip cover screen (a strong cover-screen use case)?
