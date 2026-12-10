# Family: Foldable phone, inner screen (unfolded)

Date: 2026-12-10 · Device type: `fold-inner-screen` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/family/presentation/pages/family_page.dart` - the family: name, members with avatars and roles, invite link, leave / remove / hand over (sheets and dialogs)
- `lib/features/family/presentation/pages/family_join_page.dart` - an invite link's landing page
- `lib/features/family/presentation/ask.dart` - the name sheet (standard sheet), asked before creating or joining

**What the app does on this device today**

>= 600 wide, so the app is in its "wide" mode: the rail on the left (`FloatingNav(vertical: true)` on a mist
strip) and `WidePage` columns that fill the space beside the rail (under 720 there is no side margin). Nothing in the
app reads the hinge (`MediaQuery.displayFeatures` is never used).

**Findings for this device**

- None specific to this device: the layout below says why.

Feature-wide findings (every device): [README](../README.md#family).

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

**Galaxy Z Fold inner (673-841, medium):** Same column in `WidePage`.

**Pixel Fold inner on its side (840, expanded):** Same column, or the right pane of Account's list-detail when opened from Account.

**Hinge and postures:** No special layout; keep the column on one side of the hinge in book posture.

Safe areas: The hinge is a crease inside the screen; the camera sits in the content area on these inner screens (exact place not checked, keep `SafeArea`).

Device notes:

- Medium is the class to design for here; when the width reaches 840 (Pixel at a small display size, either phone on
  its side) follow the expanded layout.
- In book posture split along the hinge: a pane on each half, never a card or a text line across it.

## 3. Wireframe

No sketch: the readable column applies unchanged beside the rail.

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
- Opened from Account; the join page from an App Link; the name sheet before create or join.

## 5. Accessibility, text scaling and narrow screens

- Member roles in text, not only a crown icon.
- Destructive actions (remove, leave) confirm with `showBaseDialog` danger tone.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- None beyond the shared ones in the README.
