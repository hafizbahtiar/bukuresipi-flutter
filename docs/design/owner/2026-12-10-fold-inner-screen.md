# Owner tools: Foldable phone, inner screen (unfolded)

Date: 2026-12-10 · Device type: `fold-inner-screen` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/owner/presentation/pages/owner_page.dart` - the dashboard: stats, meters (cap sheet), links to every tool
- `owner_users_page.dart` (search, a user's actions: message, ban, delete - standard sheets), `owner_places_page.dart` (grouped restaurants, search + filters) -> `owner_place_group_page.dart` (`CoverAppBar`, outlets) -> `owner_place_page.dart` (`DetailTabs`: Details, Saved by, Reports)
- `owner_reports_page.dart`, `owner_review_reports_page.dart`, `owner_hidden_page.dart`, `owner_rating_bursts_page.dart`, `owner_testers_page.dart`, `owner_shares_page.dart`, `owner_messages_page.dart`, `owner_ai_page.dart`
- `owner_ingredients_page.dart` (gaps), `owner_ingredient_list_page.dart`, `owner_ingredient_page.dart` (`DetailTabs`), `owner_ingredient_edit_page.dart` (`EditTabs`), `owner_catalogue_page.dart` (makers, brands, products, edit sheet)
- Owner edits of places happen in `places/.../branch_edit_page.dart` and `place_edit_page.dart` (see places)

**What the app does on this device today**

>= 600 wide, so the app is in its "wide" mode: the rail on the left (`FloatingNav(vertical: true)` on a mist
strip) and `WidePage` columns that fill the space beside the rail (under 720 there is no side margin). Nothing in the
app reads the hinge (`MediaQuery.displayFeatures` is never used).

**Findings for this device**

- Every tool is list -> push detail -> back: on a wide window these are the strongest list-and-detail candidates in the app.

Feature-wide findings (every device): [README](../README.md#owner).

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

**Galaxy Z Fold inner (673-841, medium):** Same in `WidePage`; detail pages keep `DetailTabs`.

**Pixel Fold inner on its side (840, expanded):** List-detail for every tool: the list (users, places, reports, ingredients, catalogue rows) on the left 360-420 px, the selected item's page on the right; forms open as side sheets or in the detail pane. The places group page shows its outlets and the selected outlet's tabs side by side.

**Hinge and postures:** List-detail split on the hinge; otherwise one column.

Safe areas: The hinge is a crease inside the screen; the camera sits in the content area on these inner screens (exact place not checked, keep `SafeArea`).

Device notes:

- Medium is the class to design for here; when the width reaches 840 (Pixel at a small display size, either phone on
  its side) follow the expanded layout.
- In book posture split along the hinge: a pane on each half, never a card or a text line across it.

## 3. Wireframe

No sketch: the readable column applies unchanged beside the rail.

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
- Owner pages are routes under `/owner` (standard transition; photo cards fly into the group page's cover). Forms are standard sheets; choices floating sheets; ⋮ opens `showActionSheet`.

## 5. Accessibility, text scaling and narrow screens

- Tables of numbers (meters, stats) read with their labels.
- Reported counts and states are words plus icons.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- List-detail scaffold (shared); its first users could be Owner > Places and Users.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Does the owner use a tablet or a fold for owner work? That decides whether list-detail is worth building here first.
