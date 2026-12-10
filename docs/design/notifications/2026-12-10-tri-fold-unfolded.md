# Notifications inbox: Tri-fold phone, fully unfolded

Date: 2026-12-10 · Device type: `tri-fold-unfolded` · Width class: expanded (>= 840 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/notifications/presentation/pages/notifications_page.dart` - the inbox: rows (title, body, time, optional photo), ⋮ removes one, a tap opens what the push opens (`pushPath`)

**What the app does on this device today**

Wide mode at tablet width: the rail, and `WidePage` showing a 720 px paper column centred on mist; on the Mate XT
about 170-300 px of empty mist each side. Two hinges cross the screen (*assumed* near one third and two thirds).

**Findings for this device**

- Rows open other pages: on a wide window that is a push for each row, where a list beside the opened item would fit.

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

List-detail: the inbox on the left, the opened target (a place, a receipt, a message with its photo) on the right.

**Hinge and postures:** List-detail split on the hinge in book posture; otherwise no change.

Safe areas: Two creases (*untested*: exact positions); camera cut-outs not checked.

Device notes:

- The first device where **two or three panes** pay off: list | detail on reading features; map | panel | detail
  on Places.
- Align pane edges with the thirds (the hinges) instead of centring one 720 px column across both creases.

## 3. Wireframe

No sketch: the layout above is the phone column with the changes listed.

## 4. Navigation, scrolling and interaction

- Navigation rail; list-detail panes where this doc says so, else the readable column; pointer hover on rows and cards.
- Opened from Home's bell (`InboxBell`); opening marks all read.

## 5. Accessibility, text scaling and narrow screens

- Unread is a word or semantics flag, not only the dot.
- Row ⋮ labelled 'More options for <title>'.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- List-detail scaffold (shared).
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Assumption: tri-fold dp sizes are estimates from the makers' pixel counts, not measured on a device; whether either phone reports its hinges to the app is untested.
