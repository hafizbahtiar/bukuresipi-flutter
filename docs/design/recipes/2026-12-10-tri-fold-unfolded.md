# Recipes (detail, editor, What can I cook?): Tri-fold phone, fully unfolded

Date: 2026-12-10 · Device type: `tri-fold-unfolded` · Width class: expanded (>= 840 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/recipes/presentation/pages/recipe_detail_page.dart` - `CoverAppBar` photo, `DetailTabs` (ingredients with Serves N -/+, steps, variants), allergens, add to shopping, visibility
- `lib/features/recipes/presentation/pages/recipe_edit_page.dart` (1468 lines) - `PillSwitch` sections over a `PageView`: name, ingredient lines (Optional chip, picks), steps
- `lib/features/recipes/presentation/pages/pantry_page.dart` - What can I cook?: ingredient chips input, results with cook now / missing
- `lib/features/recipes/presentation/widgets/ingredient_picker.dart`, `line_pick_sheet.dart` (pickers: floating sheet), `recipe_variants.dart` (variant sheet)

**What the app does on this device today**

Wide mode at tablet width: the rail, and `WidePage` showing a 720 px paper column centred on mist; on the Mate XT
about 170-300 px of empty mist each side. Two hinges cross the screen (*assumed* near one third and two thirds).

**Findings for this device**

- Ingredients and steps are tabs, so cooking means switching back and forth; a wide window has room for both.
- The editor's `PageView` sections are phone-shaped; one section at a time wastes the width.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| HUAWEI Mate XT triple screen, 10.2", landscape | 3184 x 2232 | 1061-1327 | 744-930 |
| Galaxy Z TriFold main, 10.0", landscape | 2160 x 1584 | 720-900 | 528-660 |

The TriFold's estimate straddles 840: at a high display density it is a **medium** window, short and wide, not a
tablet. Check its real width before choosing a layout for it.

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device.

Sources: [matext](https://consumer.huawei.com/en/phones/mate-xt-ultimate-design/specs/) · [trifold](https://news.samsung.com/global/introducing-galaxy-z-trifold-the-shape-of-whats-next-in-mobile-innovation) · [trifoldhelp](https://www.samsung.com/us/support/answer/ANS10010265/)

Posture: Flat landscape with two hinges. *Untested assumption:* their positions and whether either phone reports them to the app.

Two panes without tabs: ingredients (with Serves -/+ and Add to shopping) on the left, steps on the right, the cover as a header across both or as the left pane's top. Editor: lines left, steps right, both visible.

**Hinge and postures:** Tabletop (flip half-open on the counter) is the cooking posture: the current step large in the top half, ingredients and the step buttons in the bottom half. Book posture: ingredients left of the hinge, steps right (the expanded layout).

Safe areas: Two creases (*untested*: exact positions); camera cut-outs not checked.

Device notes:

- The first device where **two or three panes** pay off: list | detail on reading features; map | panel | detail
  on Places.
- Align pane edges with the thirds (the hinges) instead of centring one 720 px column across both creases.

## 3. Wireframe

```text
+----+------------------+--------------------------+
| ⌂  | [ cover ]        | STEPS                    |
| 🗺 | Serves (-) 4 (+) | 1. Tumis bawang ...      |
| +  | • 1 kg daging    | 2. Masukkan daging ...   |
| 🧾 | • 5 bawang       | 3. ...                   |
| 👤 | [Add to list]    |                          |
+----+------------------+--------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail; list-detail panes where this doc says so, else the readable column; pointer hover on rows and cards.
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
- Assumption: tri-fold dp sizes are estimates from the makers' pixel counts, not measured on a device; whether either phone reports its hinges to the app is untested.
