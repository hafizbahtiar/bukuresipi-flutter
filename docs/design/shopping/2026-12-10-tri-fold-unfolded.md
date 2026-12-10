# Shopping list and brands: Tri-fold phone, fully unfolded

Date: 2026-12-10 · Device type: `tri-fold-unfolded` · Width class: expanded (>= 840 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/shopping/presentation/pages/shopping_page.dart` - the list on `NotebookPage`: add field, to-buy lines grouped by catalogue category, done lines, mine / family
- `lib/features/shopping/presentation/pages/brands_page.dart` - brand preferences and avoided brands
- `lib/features/shopping/presentation/widgets/products_sheet.dart` (floating: choices), `brand_add_sheet.dart` (standard: a form)

**What the app does on this device today**

Wide mode at tablet width: the rail, and `WidePage` showing a 720 px paper column centred on mist; on the Mate XT
about 170-300 px of empty mist each side. Two hinges cross the screen (*assumed* near one third and two thirds).

**Findings for this device**

- One long column of categories; a wide window could show them side by side (a checklist read top to bottom is still fine).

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

Two columns of categories (a masonry of category cards) inside a wider column (up to about 1100 px); the add field pinned at the top; Brands as a side pane when opened from the list.

**Hinge and postures:** No special layout; in book posture with two category columns, the column gap goes on the hinge.

Safe areas: Two creases (*untested*: exact positions); camera cut-outs not checked.

Device notes:

- The first device where **two or three panes** pay off: list | detail on reading features; map | panel | detail
  on Places.
- Align pane edges with the thirds (the hinges) instead of centring one 720 px column across both creases.

## 3. Wireframe

```text
+----+---------------------------+---------------------------+
| ⌂  | [ Add an item...                                 ] [+] |
| 🗺 | SAYUR                     | DAGING                    |
| +  | ☐ Bawang merah            | ☐ Daging 1 kg             |
| 🧾 | ☐ Serai                   | REMPAH                    |
+----+---------------------------+---------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail; list-detail panes where this doc says so, else the readable column; pointer hover on rows and cards.
- Opened from Home and from a recipe (Add to shopping). Products are a floating sheet of choices; adding a brand is a standard sheet.

## 5. Accessibility, text scaling and narrow screens

- Tick boxes labelled with the item text; done state is not colour only (strike-through plus a section).
- Category headings are headings for screen readers.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- A masonry or two-column section layout for expanded reading pages (shared with Settings, Credits).
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Is the shopping list used in the shop on the flip cover screen (a strong cover-screen use case)?
- Assumption: tri-fold dp sizes are estimates from the makers' pixel counts, not measured on a device; whether either phone reports its hinges to the app is untested.
