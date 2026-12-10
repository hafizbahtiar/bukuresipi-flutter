# Shares (share intake and progress): Tri-fold phone, folded (one panel)

Date: 2026-12-10 · Device type: `tri-fold-folded` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/shares/presentation/share_page.dart` - the page a shared link or screenshot lands on: what was received, reading progress, the result (recipe or place) or why it failed
- `lib/features/shares/presentation/share_intake.dart`, `recent_shares.dart` - intake from Android's share sheet; recent shares

**What the app does on this device today**

Identical to a standard phone: bottom `FloatingNav`, single column, `WidePage` inactive. The Mate XT's narrowest estimate (336) is under 360.

**Findings for this device**

- None specific to this device: the layout below says why.

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z TriFold cover, 6.5" | 1080 x 2520 | 360-450 | 840-1050 |
| HUAWEI Mate XT single screen, 6.4" | 1008 x 2232 | 336-420 | 744-930 |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. *Assumption:* the Mate XT runs this Android app at all (its software and app store were not checked).

Sources: [trifold](https://news.samsung.com/global/introducing-galaxy-z-trifold-the-shape-of-whats-next-in-mobile-innovation) · [trifoldhelp](https://www.samsung.com/us/support/answer/ANS10010265/) · [matext](https://consumer.huawei.com/en/phones/mate-xt-ultimate-design/specs/)

Posture: Folded flat: one screen, no hinge in view. As with book folds, the important case is opening it mid-task.

**Same layout as the [phone](./2026-12-10-phone.md)**: this screen is in the compact class (360-599 wide), which is what the phone layout is built for, so a separate design would only repeat it. Phone layout, for reference:

Today's layout: what was shared (thumbnail, link), progress, the result card, actions.

Safe areas: Same as a phone (punch-hole top centre or top-left).

Device notes:

- No layout of its own: the panel is a phone-sized screen. The doc exists to record that, and the continuity rule
  (fold, unfold, keep the task) shared with the book-fold cover screen.

## 3. Wireframe

No sketch: the phone layout applies unchanged.

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Arrives from Android's share sheet or a push; Back returns to where the user was (or Home).
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- Progress announced to screen readers when it changes state (reading, done, failed).
- Failure reasons in words, with what to do next.

## 6. Shared components and design-system changes

- None for this feature on this device.

## 7. Open questions and assumptions

- Should a share received on the cover screen continue on the main screen automatically when unfolded?
