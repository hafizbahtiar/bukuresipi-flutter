# Receipts and calories: Foldable phone, cover screen (folded)

Date: 2026-12-10 · Device type: `fold-cover-screen` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/receipts_tab.dart` - the Receipts tab: `PillSwitch` Receipts | Calories over a `PageView`
- `lib/features/receipts/presentation/pages/receipts_page.dart` - spending: `SpendChart` (12 months, budget line), the receipts list, `PlaceVisitsSheet`
- `lib/features/receipts/presentation/pages/receipt_page.dart` (1798 lines) - one receipt: photo, `PillSwitch` Receipt | Split bill over a `PageView`, lines, charges, e-invoice card, confirm
- `lib/features/receipts/presentation/pages/calories_page.dart` - the day's eaten lines and meals, target, days chart
- `lib/features/receipts/presentation/pages/meal_page.dart` - snap a meal: dishes, servings, time
- `lib/features/receipts/presentation/pages/einvoice_details_page.dart` - the user's e-invoice details kept on the phone (copy buttons)
- `lib/features/receipts/presentation/widgets/split_bill.dart` - people, portions (`_PortionSheet`), shares

**What the app does on this device today**

Identical to an upright phone: bottom `FloatingNav`, single-column pages, `WidePage` inactive.

**Findings for this device**

- None specific to this device: the layout below says why.

Feature-wide findings (every device): [README](../README.md#receipts).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z Fold7 cover, 6.5" | 1080 x 2520 | 360-450 | 840-1050 |
| Pixel 10 Pro Fold outer, 6.4" | 1080 x 2364 | 360-450 | 790-985 |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older, narrower Fold covers (Fold 4-6) are not listed: no official spec page was checked for them.

Sources: [fold7](https://www.samsung.com/ca/smartphones/galaxy-z-fold7/specs/) · [pixel](https://store.google.com/product/pixel_10_pro_fold_specs?hl=en-US)

Posture: Folded flat: one screen, no hinge in view. The interesting moment is the **transition**: unfolding switches to the inner screen mid-task (*untested* on a device).

**Same layout as the [phone](./2026-12-10-phone.md)**: this screen is in the compact class (360-599 wide), which is what the phone layout is built for, so a separate design would only repeat it. Phone layout, for reference:

Today's design: Receipts | Calories switch, chart, list; the receipt page with photo on top, lines below, Split bill as the second side.

Safe areas: Same as a phone. Samsung's cover has a thin bezel and a centred punch-hole at the top.

Device notes:

- Folding and unfolding must keep the task: the current tab (`IndexedStack` in `HomePage`), a half-typed form, the
  map camera and a sheet's step. Flutter rebuilds in place when Android does not recreate the activity; check that
  `MainActivity` keeps `screenSize|smallestScreenSize|screenLayout|orientation` in `configChanges` (Flutter's
  template default), else the activity restarts and the user loses what they typed.

## 3. Wireframe

```text
+------------------------------+
| [Receipts | Calories]        |
| ▁▃▅▂▇▆▃▅▄▆▇█  RM 412         |
| Pelita        RM 18.40  >    |
| Kopitiam      RM  9.00  >    |
+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Receipts is a Home tab; a receipt opens as a page (`/receipts/:id`); e-invoice details are a page; portions and place visits are floating sheets (choices), adding a person is a dialog field.
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- Money is read as numbers with 'RM' text; the chart needs a text summary (this month, highest month) for screen readers.
- Split shares must not rely on colour for paid / not paid.
- Line edits keep 48 px targets on the eaten ticks.

## 6. Shared components and design-system changes

- List-detail scaffold (shared).
- A photo + form side-by-side layout (receipt, meal) for wide or hinged windows.
- `SpendChart` label thinning under narrow widths.

## 7. Open questions and assumptions

- Should Split bill become a side column on expanded screens, or stay a second side?
- Are receipts photographed on the cover screen (camera use while folded) a goal?
