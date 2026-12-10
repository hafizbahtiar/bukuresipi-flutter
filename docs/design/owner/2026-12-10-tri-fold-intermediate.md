# Owner tools: Tri-fold phone, intermediate (two panels)

Date: 2026-12-10 · Device type: `tri-fold-intermediate` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/owner/presentation/pages/owner_page.dart` - the dashboard: stats, meters (cap sheet), links to every tool
- `owner_users_page.dart` (search, a user's actions: message, ban, delete - standard sheets), `owner_places_page.dart` (grouped restaurants, search + filters) -> `owner_place_group_page.dart` (`CoverAppBar`, outlets) -> `owner_place_page.dart` (`DetailTabs`: Details, Saved by, Reports)
- `owner_reports_page.dart`, `owner_review_reports_page.dart`, `owner_hidden_page.dart`, `owner_rating_bursts_page.dart`, `owner_testers_page.dart`, `owner_shares_page.dart`, `owner_messages_page.dart`, `owner_ai_page.dart`
- `owner_ingredients_page.dart` (gaps), `owner_ingredient_list_page.dart`, `owner_ingredient_page.dart` (`DetailTabs`), `owner_ingredient_edit_page.dart` (`EditTabs`), `owner_catalogue_page.dart` (makers, brands, products, edit sheet)
- Owner edits of places happen in `places/.../branch_edit_page.dart` and `place_edit_page.dart` (see places)

**What the app does on this device today**

Wide mode: the rail, `WidePage` (it fills the space beside the rail under 720 and caps at 720 above). The one hinge
runs down the middle, through `WidePage`'s column.

**Findings for this device**

- None specific to this device: the layout below says why.

Feature-wide findings (every device): [README](../README.md#owner).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| HUAWEI Mate XT dual screen, 7.9" | 2048 x 2232 | 683-853 | 744-930 |
| Galaxy Z TriFold | n/a | n/a | n/a: Samsung's pages list only the 6.5" cover and the 10" main screen, no two-panel state |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device.

Sources: [matext](https://consumer.huawei.com/en/phones/mate-xt-ultimate-design/specs/) · [trifold](https://news.samsung.com/global/introducing-galaxy-z-trifold-the-shape-of-whats-next-in-mobile-innovation)

Posture: Flat in two panels with one visible hinge in the middle. *Untested assumption:* whether the Mate XT reports that hinge to Android apps at all.

Same in `WidePage`; detail pages keep `DetailTabs`.

**Hinge and postures:** List-detail split on the hinge; otherwise one column.

Safe areas: The hinge is the constraint: content across the middle sits on a crease (*untested*: its exact x and width).

Device notes:

- A medium window with a hinge in the middle: two equal panes, one each side, is the natural layout (list | detail,
  map | panel).
- Where the OS reports no hinge, choose layouts whose split point already sits mid-screen, so they still read well.

## 3. Wireframe

No sketch: the layout above is the phone column with the changes listed.

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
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
