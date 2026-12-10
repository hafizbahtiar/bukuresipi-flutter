# Home (shell, feed, Add, start-up screens): Tri-fold phone, fully unfolded

Date: 2026-12-10 · Device type: `tri-fold-unfolded` · Width class: expanded (>= 840 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/home/presentation/pages/home_page.dart` - the shell: `IndexedStack` of Home, Map, Receipts, Account; `FloatingNav` at the bottom under 600 px, the same widget vertical as a rail on a mist strip from 600; the nav shrinks while a list scrolls
- `lib/features/home/presentation/widgets/floating_nav.dart` - the frosted pill (`GlassBar`, 56 px slots) with the centre Add button
- `lib/features/home/presentation/pages/feed_page.dart` - the feed: cover header, search/filters, `InboxBell`, markets card, nearby places and recipes in a `SliverGrid` with `max(2, (width - 32) ~/ 220)` columns
- `lib/features/home/presentation/widgets/feed_card.dart` - the grid card (photo, kind tag, title, facts)
- `lib/features/home/presentation/add_sheet.dart` - Add: a floating sheet menu (receipt, meal, link, screenshot) whose link step is a text field inside the same sheet (`SheetSwitcher`)
- `lib/core/widgets/system_pages.dart` - `SplashPage` and `UpdateRequiredPage` (426 from the API)

**What the app does on this device today**

Wide mode at tablet width: the rail, and `WidePage` showing a 720 px paper column centred on mist; on the Mate XT
about 170-300 px of empty mist each side. Two hinges cross the screen (*assumed* near one third and two thirds).

**Findings for this device**

- Beside the rail the feed gets 2-3 columns (`(width - 32) ~/ 220`); fine, but the grid has no hinge-aware gap.
- The feed is not inside `WidePage` (right for a grid), so a 1200+ dp window reaches 5-6 columns with no maximum content width.
- Nothing reacts to a hinge: in book posture or on a tri-fold, a grid column can sit on the crease.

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

Rail on the left; the feed's grid in 3-5 columns with a maximum content width of about 1200 px (centred), so cards stay card-sized; on a tri-fold the grid's columns snap to the panels (3 columns per panel width is too many: use one column group per panel, gaps on the hinges). A selected place or recipe may open in a detail pane on the right from 1200 px instead of a new page (open question).

**Hinge and postures:** Book posture: pad the grid's middle gap to the hinge and keep the markets card on one side. Tabletop (flip): the feed is not a tabletop task; keep the plain layout and let the hinge fall between rows (rows are short, a few px of crease is tolerable).

Safe areas: Two creases (*untested*: exact positions); camera cut-outs not checked.

Device notes:

- The first device where **two or three panes** pay off: list | detail on reading features; map | panel | detail
  on Places.
- Align pane edges with the thirds (the hinges) instead of centring one 720 px column across both creases.

## 3. Wireframe

```text
+----+----------------------------------------------+
| ⌂  |  [ cover / title                          ]  |
| 🗺 |  🔍 Search          [chips]                  |
| +  |  +------+ +------+ +------+ +------+         |
| 🧾 |  | card | | card | | card | | card |         |
| 👤 |  +------+ +------+ +------+ +------+         |
+----+----------------------------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail; list-detail panes where this doc says so, else the readable column; pointer hover on rows and cards.
- Tabs keep their scroll position (`IndexedStack`); the nav hides its size on scroll and returns at rest. Add opens the floating sheet everywhere; the link step's field keeps the floating sheet (a menu with one step, by the sheet rule in `CLAUDE.md`).

## 5. Accessibility, text scaling and narrow screens

- At 200% text, feed card titles wrap to 2 lines and facts to 1 with an ellipsis; the single-column card under 360 px is what keeps them readable.
- The nav's Add button needs its label (`navAdd`) as a tooltip and semantics in the icon-only compact pill.
- Card photos are decorative when the title says what they show; the kind tag must be text, not colour only.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- `app_theme_constant.dart`: add `narrowBelow = 360`, `shortBelow = 480` and `expandedFrom = 840` beside `wideFrom` (no magic numbers in pages).
- `feed_page.dart` `_columns`: 1 column under `narrowBelow`, and a maximum content width for the grid on expanded windows.
- A hinge helper in `core/widgets/` (reads `MediaQuery.displayFeatures`, gives the hinge's rect or null) used by the feed, map and list-detail layouts.
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Should Home open a detail pane beside the grid on wide windows, or always push a page as today?
- Is the flip cover screen a target at all? On a Galaxy Z Flip7 the app runs there only after the user sets up MultiStar.
- Assumption: tri-fold dp sizes are estimates from the makers' pixel counts, not measured on a device; whether either phone reports its hinges to the app is untested.
