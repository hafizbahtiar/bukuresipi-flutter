# Receipts and calories: Flip phone, cover screen (closed)

Date: 2026-12-10 · Device type: `flip-cover-screen` · Width class: extra-narrow (< 360 wide, often < 480 tall) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/receipts_tab.dart` - the Receipts tab: `PillSwitch` Receipts | Calories over a `PageView`
- `lib/features/receipts/presentation/pages/receipts_page.dart` - spending: `SpendChart` (12 months, budget line), the receipts list, `PlaceVisitsSheet`
- `lib/features/receipts/presentation/pages/receipt_page.dart` (1798 lines) - one receipt: photo, `PillSwitch` Receipt | Split bill over a `PageView`, lines, charges, e-invoice card, confirm
- `lib/features/receipts/presentation/pages/calories_page.dart` - the day's eaten lines and meals, target, days chart
- `lib/features/receipts/presentation/pages/meal_page.dart` - snap a meal: dishes, servings, time
- `lib/features/receipts/presentation/pages/einvoice_details_page.dart` - the user's e-invoice details kept on the phone (copy buttons)
- `lib/features/receipts/presentation/widgets/split_bill.dart` - people, portions (`_PortionSheet`), shares

**What the app does on this device today**

Height is the limit, not width: 349-530 dp tall leaves little under the 76 px handwritten title bar and the floating
nav (56 + gesture area). Width (316-450) is at the narrow end of compact; the narrowest estimate is under 320, below
anything the tests cover (see the README's test coverage).

**Findings for this device**

- Under 360 dp the chart's 12 bars are under about 25 px each and the month labels crowd.

Feature-wide findings (every device): [README](../README.md#receipts).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) | Can the app run there? |
|---|---|---|---|---|
| Galaxy Z Flip7 FlexWindow, 4.1" | 948 x 1048 | 316-395 | 349-437 | Only if the user turns it on: Settings > Advanced features > Labs > "Apps allowed on cover screen" lists a set of apps chosen by Samsung (the help page does not name them; this app is assumed not to be one), and "Get MultiStar" installs MultiStar, which per Samsung "allows you to run any app on the FlexWindow" through its Launcher widget, noting some apps "may not be optimized" |
| motorola razr ultra 2025 external, 4.0" | 1080 x 1272 | 360-450 | 424-530 | Motorola's help has a page on choosing apps for the external display; not checked in detail |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older Flip and razr cover screens (smaller panels) are not listed: no official page was checked for them.

Sources: [flip7](https://news.samsung.com/global/samsung-galaxy-z-flip7-a-pocket-sized-ai-powerhouse-with-a-new-edge-to-edge-flexwindow) · [flip7help](https://www.samsung.com/us/support/answer/ANS10006881/) · [razr](https://en-us.support.motorola.com/app/answers/detail/a_id/187404/~/specifications---motorola-razr-ultra-2025) · [razrext](https://en-ca.support.motorola.com/app/answers/detail/a_id/185329/~/customize-external-display---motorola-razr-ultra-2025)

Posture: Closed: one small screen, no hinge. *Assumption:* people open the phone for anything long, so the cover screen is for glances and one-tap actions.

Glance only: this month's spend vs budget, today's kcal, and the last receipt's total; tap = open on the main screen. Hide the chart's labels except the current month.

**Short height (under 480 px tall):** Under 480 px tall: the chart shrinks to a single total line; the receipt page shows the lines first and the photo behind a 'Photo' button.

Safe areas: Cameras sit inside the cover screen and cut into the content; Android reports them as `displayCutout` insets, so keep `SafeArea` on all four sides. *Untested:* where each model's cut-out falls.

Device notes:

- Design for **glance and continue**: show the one thing the user came for (a recipe step, a receipt total, today's
  market, a notification) and offer "Open on the main screen" for the rest; do not try to fit editors here.
- Needs a height breakpoint the app does not have yet: `shortBelow` 480 (see "Shared components").

## 3. Wireframe

```text
+--------------------------+
| December                 |
| RM 412 / RM 600  ▓▓▓▓░░  |
| Today 1 450 kcal         |
| Last: Pelita  RM 18.40   |
+--------------------------+
```

## 4. Navigation, scrolling and interaction

- Bottom nav in its compact (icon-only) size; one task per screen, with 'Open on the main screen' where the task needs room.
- Receipts is a Home tab; a receipt opens as a page (`/receipts/:id`); e-invoice details are a page; portions and place visits are floating sheets (choices), adding a person is a dialog field.
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- Money is read as numbers with 'RM' text; the chart needs a text summary (this month, highest month) for screen readers.
- Split shares must not rely on colour for paid / not paid.
- Line edits keep 48 px targets on the eaten ticks.
- Check at the narrowest estimate in the size table (316 dp) and the shortest (349 dp) with 200% text; no test covers either today.

## 6. Shared components and design-system changes

- List-detail scaffold (shared).
- A photo + form side-by-side layout (receipt, meal) for wide or hinged windows.
- `SpendChart` label thinning under narrow widths.
- A height breakpoint (`shortBelow` 480) beside `wideFrom` in `app_theme_constant.dart`.

## 7. Open questions and assumptions

- Should Split bill become a side column on expanded screens, or stay a second side?
- Are receipts photographed on the cover screen (camera use while folded) a goal?
- Assumption: few users will run the app on a cover screen (on a Galaxy Z Flip7 it needs MultiStar; the razr's external-display app setting was not checked), so the glance layouts are a nice-to-have, not a requirement.
