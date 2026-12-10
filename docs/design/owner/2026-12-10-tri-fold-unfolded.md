# Owner tools: Tri-fold phone, fully unfolded

Date: 2026-12-10 · Device type: `tri-fold-unfolded` · Width class: expanded (>= 840 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/owner/presentation/pages/owner_page.dart` - the dashboard: stats, meters (cap sheet), links to every tool
- `owner_users_page.dart` (search, a user's actions: message, ban, delete - standard sheets), `owner_places_page.dart` (grouped restaurants, search + filters) -> `owner_place_group_page.dart` (`CoverAppBar`, outlets) -> `owner_place_page.dart` (`DetailTabs`: Details, Saved by, Reports)
- `owner_reports_page.dart`, `owner_review_reports_page.dart`, `owner_hidden_page.dart`, `owner_rating_bursts_page.dart`, `owner_testers_page.dart`, `owner_shares_page.dart`, `owner_messages_page.dart`, `owner_ai_page.dart`
- `owner_ingredients_page.dart` (gaps), `owner_ingredient_list_page.dart`, `owner_ingredient_page.dart` (`DetailTabs`), `owner_ingredient_edit_page.dart` (`EditTabs`), `owner_catalogue_page.dart` (makers, brands, products, edit sheet)
- Owner edits of places happen in `places/.../branch_edit_page.dart` and `place_edit_page.dart` (see places)

**What the app does on this device today**

Wide mode at tablet width: the rail, and `WidePage` showing a 720 px paper column centred on mist; on the Mate XT
about 170-300 px of empty mist each side. Two hinges cross the screen (*assumed* near one third and two thirds).

**Findings for this device**

- Every tool is list -> push detail -> back: on a wide window these are the strongest list-and-detail candidates in the app.

Feature-wide findings (every device): [README](../README.md#owner).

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

List-detail for every tool: the list (users, places, reports, ingredients, catalogue rows) on the left 360-420 px, the selected item's page on the right; forms open as side sheets or in the detail pane. The places group page shows its outlets and the selected outlet's tabs side by side.

**Hinge and postures:** List-detail split on the hinge; otherwise one column.

Safe areas: Two creases (*untested*: exact positions); camera cut-outs not checked.

Device notes:

- The first device where **two or three panes** pay off: list | detail on reading features; map | panel | detail
  on Places.
- Align pane edges with the thirds (the hinges) instead of centring one 720 px column across both creases.

## 3. Wireframe

```text
+----+-----------------+------------------------------+
| ⌂  | 🔍 Places [all] | Nasi Kandar Pelita           |
| 🗺 | > Pelita  3 ⚑   | [Details|Saved by|Reports]   |
| +  |   Rendang       | Branch: Bangi  ...           |
| 🧾 |   Pasar SS2     |                [Edit] [⋮]    |
+----+-----------------+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail; list-detail panes where this doc says so, else the readable column; pointer hover on rows and cards.
- Owner pages are routes under `/owner` (standard transition; photo cards fly into the group page's cover). Forms are standard sheets; choices floating sheets; ⋮ opens `showActionSheet`.

## 5. Accessibility, text scaling and narrow screens

- Tables of numbers (meters, stats) read with their labels.
- Reported counts and states are words plus icons.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- List-detail scaffold (shared); its first users could be Owner > Places and Users.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Does the owner use a tablet or a fold for owner work? That decides whether list-detail is worth building here first.
- Assumption: tri-fold dp sizes are estimates from the makers' pixel counts, not measured on a device; whether either phone reports its hinges to the app is untested.
