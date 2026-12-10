# Recipes (detail, editor, What can I cook?): Foldable phone, inner screen (unfolded)

Date: 2026-12-10 · Device type: `fold-inner-screen` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/recipes/presentation/pages/recipe_detail_page.dart` - `CoverAppBar` photo, `DetailTabs` (ingredients with Serves N -/+, steps, variants), allergens, add to shopping, visibility
- `lib/features/recipes/presentation/pages/recipe_edit_page.dart` (1468 lines) - `PillSwitch` sections over a `PageView`: name, ingredient lines (Optional chip, picks), steps
- `lib/features/recipes/presentation/pages/pantry_page.dart` - What can I cook?: ingredient chips input, results with cook now / missing
- `lib/features/recipes/presentation/widgets/ingredient_picker.dart`, `line_pick_sheet.dart` (pickers: floating sheet), `recipe_variants.dart` (variant sheet)

**What the app does on this device today**

>= 600 wide, so the app is in its "wide" mode: the rail on the left (`FloatingNav(vertical: true)` on a mist
strip) and `WidePage` columns that fill the space beside the rail (under 720 there is no side margin). Nothing in the
app reads the hinge (`MediaQuery.displayFeatures` is never used).

**Findings for this device**

- Ingredients and steps are tabs, so cooking means switching back and forth; a wide window has room for both.
- The editor's `PageView` sections are phone-shaped; one section at a time wastes the width.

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

**Galaxy Z Fold inner (673-841, medium):** One column in `WidePage`; keep tabs. The pantry page's results grid can show 2 result cards per row.

**Pixel Fold inner on its side (840, expanded):** Two panes without tabs: ingredients (with Serves -/+ and Add to shopping) on the left, steps on the right, the cover as a header across both or as the left pane's top. Editor: lines left, steps right, both visible.

**Hinge and postures:** Tabletop (flip half-open on the counter) is the cooking posture: the current step large in the top half, ingredients and the step buttons in the bottom half. Book posture: ingredients left of the hinge, steps right (the expanded layout).

Safe areas: The hinge is a crease inside the screen; the camera sits in the content area on these inner screens (exact place not checked, keep `SafeArea`).

Device notes:

- Medium is the class to design for here; when the width reaches 840 (Pixel at a small display size, either phone on
  its side) follow the expanded layout.
- In book posture split along the hinge: a pane on each half, never a card or a text line across it.

## 3. Wireframe

```text
+----+------------------------------+
| ⌂  | [ cover ]  Rendang tok       |
| 🗺 | [Ingredients][Steps]         |
| +  | Serves (-) 4 (+)             |
| 🧾 | • 1 kg daging                |
+----+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
- Detail pages fly the card photo into the cover (`CoverAppBar.flight`). Variants and ingredient pickers are floating sheets; the editor saves with its own action.

## 5. Accessibility, text scaling and narrow screens

- Steps at 200% text must not truncate; each step is a card that grows.
- Serves -/+ buttons need labels ('Fewer people', 'More people') and a 48 px target.
- Allergens list is text, with 'only if you add it' in words for optional lines.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- A two-pane detail layout (shared with place detail) for >= 840.
- A 'cooking view' widget (step pager) reused by the cover screen and tabletop posture.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Should the screen stay awake while a recipe's steps are open?
- Is a cooking view on the flip cover screen wanted, or should recipes only open on the main screen?
