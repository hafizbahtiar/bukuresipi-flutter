# Receipts and calories: Flip phone, unfolded

Date: 2026-12-10 · Device type: `flip-unfolded` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/receipts_tab.dart` - the Receipts tab: `PillSwitch` Receipts | Calories over a `PageView`
- `lib/features/receipts/presentation/pages/receipts_page.dart` - spending: `SpendChart` (12 months, budget line), the receipts list, `PlaceVisitsSheet`
- `lib/features/receipts/presentation/pages/receipt_page.dart` (1798 lines) - one receipt: photo, `PillSwitch` Receipt | Split bill over a `PageView`, lines, charges, e-invoice card, confirm
- `lib/features/receipts/presentation/pages/calories_page.dart` - the day's eaten lines and meals, target, days chart
- `lib/features/receipts/presentation/pages/meal_page.dart` - snap a meal: dishes, servings, time
- `lib/features/receipts/presentation/pages/einvoice_details_page.dart` - the user's e-invoice details kept on the phone (copy buttons)
- `lib/features/receipts/presentation/widgets/split_bill.dart` - people, portions (`_PortionSheet`), shares

**What the app does on this device today**

An ordinary tall phone: bottom nav, one column. In tabletop the app ignores the hinge, so anything at mid-height sits on the crease.

**Findings for this device**

- None specific to this device: the layout below says why.

Feature-wide findings (every device): [README](../README.md#receipts).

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

Today's design: Receipts | Calories switch, chart, list; the receipt page with photo on top, lines below, Split bill as the second side.

**Tabletop (Flex mode):** Book posture: photo on one side of the hinge, lines on the other (the expanded receipt layout), which is exactly the checking task. Tabletop: the photo in the top half, the editable lines in the bottom half.

Safe areas: Camera cut-out at the top; the crease at mid-height in tabletop (*untested*: its exact position).

Device notes:

- Same layout as a phone (the width class is identical); the only design addition is tabletop: something to look
  at in the top half (map, photo, recipe step), controls in the bottom half.
- Unfolding from the cover screen must restore the task (see the cover screen doc).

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

## 5. Accessibility, text scaling and narrow screens

- Money is read as numbers with 'RM' text; the chart needs a text summary (this month, highest month) for screen readers.
- Split shares must not rely on colour for paid / not paid.
- Line edits keep 48 px targets on the eaten ticks.

## 6. Shared components and design-system changes

- List-detail scaffold (shared).
- A photo + form side-by-side layout (receipt, meal) for wide or hinged windows.
- `SpendChart` label thinning under narrow widths.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Should Split bill become a side column on expanded screens, or stay a second side?
- Are receipts photographed on the cover screen (camera use while folded) a goal?
