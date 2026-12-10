# Receipts and calories: Tri-fold phone, fully unfolded

Date: 2026-12-10 · Device type: `tri-fold-unfolded` · Width class: expanded (>= 840 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/receipts_tab.dart` - the Receipts tab: `PillSwitch` Receipts | Calories over a `PageView`
- `lib/features/receipts/presentation/pages/receipts_page.dart` - spending: `SpendChart` (12 months, budget line), the receipts list, `PlaceVisitsSheet`
- `lib/features/receipts/presentation/pages/receipt_page.dart` (1798 lines) - one receipt: photo, `PillSwitch` Receipt | Split bill over a `PageView`, lines, charges, e-invoice card, confirm
- `lib/features/receipts/presentation/pages/calories_page.dart` - the day's eaten lines and meals, target, days chart
- `lib/features/receipts/presentation/pages/meal_page.dart` - snap a meal: dishes, servings, time
- `lib/features/receipts/presentation/pages/einvoice_details_page.dart` - the user's e-invoice details kept on the phone (copy buttons)
- `lib/features/receipts/presentation/widgets/split_bill.dart` - people, portions (`_PortionSheet`), shares

**What the app does on this device today**

Wide mode at tablet width: the rail, and `WidePage` showing a 720 px paper column centred on mist; on the Mate XT
about 170-300 px of empty mist each side. Two hinges cross the screen (*assumed* near one third and two thirds).

**Findings for this device**

- Receipt review shows the photo and the read lines one after the other; checking a line against the photo means scrolling, though the width could hold both.

Feature-wide findings (every device): [README](../README.md#receipts).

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

List-detail: the month's chart and the receipts list on the left (360-420 px), the selected receipt on the right with its photo and lines side by side; Split bill as a column beside the lines instead of a second page. Calories: the days chart left, the chosen day's lines right.

**Hinge and postures:** Book posture: photo on one side of the hinge, lines on the other (the expanded receipt layout), which is exactly the checking task. Tabletop: the photo in the top half, the editable lines in the bottom half.

Safe areas: Two creases (*untested*: exact positions); camera cut-outs not checked.

Device notes:

- The first device where **two or three panes** pay off: list | detail on reading features; map | panel | detail
  on Places.
- Align pane edges with the thirds (the hinges) instead of centring one 720 px column across both creases.

## 3. Wireframe

```text
+----+----------------+-----------------+--------------+
| ⌂  | ▁▃▅▇█ RM 412   | [receipt photo] | Nasi   7.50  |
| 🗺 | > Pelita 18.40 |                 | Teh    2.40  |
| +  |   Kopi    9.00 |                 | SST    0.60  |
| 🧾 |                |                 | Total 18.40  |
+----+----------------+-----------------+--------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail; list-detail panes where this doc says so, else the readable column; pointer hover on rows and cards.
- Receipts is a Home tab; a receipt opens as a page (`/receipts/:id`); e-invoice details are a page; portions and place visits are floating sheets (choices), adding a person is a dialog field.

## 5. Accessibility, text scaling and narrow screens

- Money is read as numbers with 'RM' text; the chart needs a text summary (this month, highest month) for screen readers.
- Split shares must not rely on colour for paid / not paid.
- Line edits keep 48 px targets on the eaten ticks.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- List-detail scaffold (shared).
- A photo + form side-by-side layout (receipt, meal) for wide or hinged windows.
- `SpendChart` label thinning under narrow widths.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Should Split bill become a side column on expanded screens, or stay a second side?
- Are receipts photographed on the cover screen (camera use while folded) a goal?
- Assumption: tri-fold dp sizes are estimates from the makers' pixel counts, not measured on a device; whether either phone reports its hinges to the app is untested.
