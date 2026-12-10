# Achievements (badges): Foldable phone, inner screen (unfolded)

Date: 2026-12-10 · Device type: `fold-inner-screen` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/achievements/presentation/pages/badges_page.dart` - 6 badges in a `GridView` with a fixed `crossAxisCount: 2`; a tap opens `_TiersSheet` (floating: info)

**What the app does on this device today**

>= 600 wide, so the app is in its "wide" mode: the rail on the left (`FloatingNav(vertical: true)` on a mist
strip) and `WidePage` columns that fill the space beside the rail (under 720 there is no side margin). Nothing in the
app reads the hinge (`MediaQuery.displayFeatures` is never used).

**Findings for this device**

- The same fixed 2 columns in a 720 px `WidePage` make each badge about 340 px: oversized art.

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

**Galaxy Z Fold inner (673-841, medium):** 3 columns via a maximum cross-axis extent (about 200 px per badge).

**Pixel Fold inner on its side (840, expanded):** 3 columns in the readable column (6 badges = 2 rows), no larger than 200 px each.

**Hinge and postures:** With 2 columns in book posture the gap lands on the hinge if the grid is centred on it; otherwise no change.

Safe areas: The hinge is a crease inside the screen; the camera sits in the content area on these inner screens (exact place not checked, keep `SafeArea`).

Device notes:

- Medium is the class to design for here; when the width reaches 840 (Pixel at a small display size, either phone on
  its side) follow the expanded layout.
- In book posture split along the hinge: a pane on each half, never a card or a text line across it.

## 3. Wireframe

No sketch: the readable column applies unchanged beside the rail.

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
- Opened from Account; the 'New badge' push opens it.

## 5. Accessibility, text scaling and narrow screens

- Each badge announces name, tier and progress ('Explorer, Bronze, 3 of 5 places').
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- `SliverGridDelegateWithMaxCrossAxisExtent` instead of a fixed count.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- None beyond the shared ones in the README.
