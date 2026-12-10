# Credits: Flip phone, unfolded

Date: 2026-12-10 · Device type: `flip-unfolded` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/credits/presentation/pages/credits_page.dart` - photo, data and library credits grouped on `NotebookPage` (Open Food Facts, Overture, OSM, Unsplash cover)

**What the app does on this device today**

An ordinary tall phone: bottom nav, one column. In tabletop the app ignores the hinge, so anything at mid-height sits on the crease.

**Findings for this device**

- None specific to this device: the layout below says why.

Feature-wide findings (every device): [README](../README.md#credits).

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

Today's page.

**Tabletop (Flex mode):** Keep the column on one side of the hinge in book posture.

Safe areas: Camera cut-out at the top; the crease at mid-height in tabletop (*untested*: its exact position).

Device notes:

- Same layout as a phone (the width class is identical); the only design addition is tabletop: something to look
  at in the top half (map, photo, recipe step), controls in the bottom half.
- Unfolding from the cover screen must restore the task (see the cover screen doc).

## 3. Wireframe

No sketch: the phone layout applies unchanged.

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Opened from Settings > Credits.

## 5. Accessibility, text scaling and narrow screens

- Licence names spelled out (CC BY-SA, ODbL) with links.

## 6. Shared components and design-system changes

- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- None beyond the shared ones in the README.
