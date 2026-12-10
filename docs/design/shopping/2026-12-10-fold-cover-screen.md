# Shopping list and brands: Foldable phone, cover screen (folded)

Date: 2026-12-10 · Device type: `fold-cover-screen` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/shopping/presentation/pages/shopping_page.dart` - the list on `NotebookPage`: add field, to-buy lines grouped by catalogue category, done lines, mine / family
- `lib/features/shopping/presentation/pages/brands_page.dart` - brand preferences and avoided brands
- `lib/features/shopping/presentation/widgets/products_sheet.dart` (floating: choices), `brand_add_sheet.dart` (standard: a form)

**What the app does on this device today**

Identical to an upright phone: bottom `FloatingNav`, single-column pages, `WidePage` inactive.

**Findings for this device**

- None specific to this device: the layout below says why.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z Fold7 cover, 6.5" | 1080 x 2520 | 360-450 | 840-1050 |
| Pixel 10 Pro Fold outer, 6.4" | 1080 x 2364 | 360-450 | 790-985 |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older, narrower Fold covers (Fold 4-6) are not listed: no official spec page was checked for them.

Sources: [fold7](https://www.samsung.com/ca/smartphones/galaxy-z-fold7/specs/) · [pixel](https://store.google.com/product/pixel_10_pro_fold_specs?hl=en-US)

Posture: Folded flat: one screen, no hinge in view. The interesting moment is the **transition**: unfolding switches to the inner screen mid-task (*untested* on a device).

**Same layout as the [phone](./2026-12-10-phone.md)**: this screen is in the compact class (360-599 wide), which is what the phone layout is built for, so a separate design would only repeat it. Phone layout, for reference:

Today's layout: add field, mine / family switch, categories with lines and product hints, done lines at the bottom.

Safe areas: Same as a phone. Samsung's cover has a thin bezel and a centred punch-hole at the top.

Device notes:

- Folding and unfolding must keep the task: the current tab (`IndexedStack` in `HomePage`), a half-typed form, the
  map camera and a sheet's step. Flutter rebuilds in place when Android does not recreate the activity; check that
  `MainActivity` keeps `screenSize|smallestScreenSize|screenLayout|orientation` in `configChanges` (Flutter's
  template default), else the activity restarts and the user loses what they typed.

## 3. Wireframe

```text
+------------------------------+
| [ Add an item...       ] [+] |
| [Mine | Family]              |
| SAYUR                        |
| ☐ Bawang merah               |
| ☐ Serai  · Brand A           |
+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Opened from Home and from a recipe (Add to shopping). Products are a floating sheet of choices; adding a brand is a standard sheet.
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- Tick boxes labelled with the item text; done state is not colour only (strike-through plus a section).
- Category headings are headings for screen readers.

## 6. Shared components and design-system changes

- A masonry or two-column section layout for expanded reading pages (shared with Settings, Credits).

## 7. Open questions and assumptions

- Is the shopping list used in the shop on the flip cover screen (a strong cover-screen use case)?
