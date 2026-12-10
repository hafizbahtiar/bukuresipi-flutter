# Recipes (detail, editor, What can I cook?): Tri-fold phone, folded (one panel)

Date: 2026-12-10 · Device type: `tri-fold-folded` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/recipes/presentation/pages/recipe_detail_page.dart` - `CoverAppBar` photo, `DetailTabs` (ingredients with Serves N -/+, steps, variants), allergens, add to shopping, visibility
- `lib/features/recipes/presentation/pages/recipe_edit_page.dart` (1468 lines) - `PillSwitch` sections over a `PageView`: name, ingredient lines (Optional chip, picks), steps
- `lib/features/recipes/presentation/pages/pantry_page.dart` - What can I cook?: ingredient chips input, results with cook now / missing
- `lib/features/recipes/presentation/widgets/ingredient_picker.dart`, `line_pick_sheet.dart` (pickers: floating sheet), `recipe_variants.dart` (variant sheet)

**What the app does on this device today**

Identical to a standard phone: bottom `FloatingNav`, single column, `WidePage` inactive. The Mate XT's narrowest estimate (336) is under 360.

**Findings for this device**

- None specific to this device: the layout below says why.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z TriFold cover, 6.5" | 1080 x 2520 | 360-450 | 840-1050 |
| HUAWEI Mate XT single screen, 6.4" | 1008 x 2232 | 336-420 | 744-930 |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. *Assumption:* the Mate XT runs this Android app at all (its software and app store were not checked).

Sources: [trifold](https://news.samsung.com/global/introducing-galaxy-z-trifold-the-shape-of-whats-next-in-mobile-innovation) · [trifoldhelp](https://www.samsung.com/us/support/answer/ANS10010265/) · [matext](https://consumer.huawei.com/en/phones/mate-xt-ultimate-design/specs/)

Posture: Folded flat: one screen, no hinge in view. As with book folds, the important case is opening it mid-task.

**Same layout as the [phone](./2026-12-10-phone.md)**: this screen is in the compact class (360-599 wide), which is what the phone layout is built for, so a separate design would only repeat it. Phone layout, for reference:

Today's design: cover photo, tabs Ingredients / Steps / Variants, Serves -/+ above the ingredient list, Add to shopping as the main action. The editor keeps its sections.

Safe areas: Same as a phone (punch-hole top centre or top-left).

Device notes:

- No layout of its own: the panel is a phone-sized screen. The doc exists to record that, and the continuity rule
  (fold, unfold, keep the task) shared with the book-fold cover screen.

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
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- Steps at 200% text must not truncate; each step is a card that grows.
- Serves -/+ buttons need labels ('Fewer people', 'More people') and a 48 px target.
- Allergens list is text, with 'only if you add it' in words for optional lines.

## 6. Shared components and design-system changes

- A two-pane detail layout (shared with place detail) for >= 840.
- A 'cooking view' widget (step pager) reused by the cover screen and tabletop posture.

## 7. Open questions and assumptions

- Should the screen stay awake while a recipe's steps are open?
- Is a cooking view on the flip cover screen wanted, or should recipes only open on the main screen?
