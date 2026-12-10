# Recipes (detail, editor, What can I cook?): Flip phone, unfolded

Date: 2026-12-10 · Device type: `flip-unfolded` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/recipes/presentation/pages/recipe_detail_page.dart` - `CoverAppBar` photo, `DetailTabs` (ingredients with Serves N -/+, steps, variants), allergens, add to shopping, visibility
- `lib/features/recipes/presentation/pages/recipe_edit_page.dart` (1468 lines) - `PillSwitch` sections over a `PageView`: name, ingredient lines (Optional chip, picks), steps
- `lib/features/recipes/presentation/pages/pantry_page.dart` - What can I cook?: ingredient chips input, results with cook now / missing
- `lib/features/recipes/presentation/widgets/ingredient_picker.dart`, `line_pick_sheet.dart` (pickers: floating sheet), `recipe_variants.dart` (variant sheet)

**What the app does on this device today**

An ordinary tall phone: bottom nav, one column. In tabletop the app ignores the hinge, so anything at mid-height sits on the crease.

**Findings for this device**

- Serves -/+ and Add to shopping sit in the scrolling content; on a 1000+ dp tall phone they scroll far from reach.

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

Today's design: cover photo, tabs Ingredients / Steps / Variants, Serves -/+ above the ingredient list, Add to shopping as the main action. The editor keeps its sections.

**Tabletop (Flex mode):** Tabletop (flip half-open on the counter) is the cooking posture: the current step large in the top half, ingredients and the step buttons in the bottom half. Book posture: ingredients left of the hinge, steps right (the expanded layout).

Safe areas: Camera cut-out at the top; the crease at mid-height in tabletop (*untested*: its exact position).

Device notes:

- Same layout as a phone (the width class is identical); the only design addition is tabletop: something to look
  at in the top half (map, photo, recipe step), controls in the bottom half.
- Unfolding from the cover screen must restore the task (see the cover screen doc).

## 3. Wireframe

```text
+------------------------------+
| [ cover photo             ]  |
| Rendang tok                  |
| [Ingredients][Steps][Vari.]  |
| Serves  (-) 4 (+)            |
| • 1 kg daging                |
| • 5 biji bawang merah        |
| [ Add to shopping list ]     |
+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Detail pages fly the card photo into the cover (`CoverAppBar.flight`). Variants and ingredient pickers are floating sheets; the editor saves with its own action.

## 5. Accessibility, text scaling and narrow screens

- Steps at 200% text must not truncate; each step is a card that grows.
- Serves -/+ buttons need labels ('Fewer people', 'More people') and a 48 px target.
- Allergens list is text, with 'only if you add it' in words for optional lines.

## 6. Shared components and design-system changes

- A two-pane detail layout (shared with place detail) for >= 840.
- A 'cooking view' widget (step pager) reused by the cover screen and tabletop posture.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Should the screen stay awake while a recipe's steps are open?
- Is a cooking view on the flip cover screen wanted, or should recipes only open on the main screen?
