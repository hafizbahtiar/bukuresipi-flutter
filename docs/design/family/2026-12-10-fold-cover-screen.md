# Family: Foldable phone, cover screen (folded)

Date: 2026-12-10 · Device type: `fold-cover-screen` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/family/presentation/pages/family_page.dart` - the family: name, members with avatars and roles, invite link, leave / remove / hand over (sheets and dialogs)
- `lib/features/family/presentation/pages/family_join_page.dart` - an invite link's landing page
- `lib/features/family/presentation/ask.dart` - the name sheet (standard sheet), asked before creating or joining

**What the app does on this device today**

Identical to an upright phone: bottom `FloatingNav`, single-column pages, `WidePage` inactive.

**Findings for this device**

- None specific to this device: the layout below says why.

Feature-wide findings (every device): [README](../README.md#family).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z Fold7 cover, 6.5" | 1080 x 2520 | 360-450 | 840-1050 |
| Pixel 10 Pro Fold outer, 6.4" | 1080 x 2364 | 360-450 | 790-985 |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older, narrower Fold covers (Fold 4-6) are not listed: no official spec page was checked for them.

Sources: [fold7](https://www.samsung.com/ca/smartphones/galaxy-z-fold7/specs/) · [pixel](https://store.google.com/product/pixel_10_pro_fold_specs?hl=en-US)

Posture: Folded flat: one screen, no hinge in view. The interesting moment is the **transition**: unfolding switches to the inner screen mid-task (*untested* on a device).

**Same layout as the [phone](./2026-12-10-phone.md)**: this screen is in the compact class (360-599 wide), which is what the phone layout is built for, so a separate design would only repeat it. Phone layout, for reference:

Today's layout on `NotebookPage`: family name, member rows, invite link card, leave at the bottom.

Safe areas: Same as a phone. Samsung's cover has a thin bezel and a centred punch-hole at the top.

Device notes:

- Folding and unfolding must keep the task: the current tab (`IndexedStack` in `HomePage`), a half-typed form, the
  map camera and a sheet's step. Flutter rebuilds in place when Android does not recreate the activity; check that
  `MainActivity` keeps `screenSize|smallestScreenSize|screenLayout|orientation` in `configChanges` (Flutter's
  template default), else the activity restarts and the user loses what they typed.

## 3. Wireframe

```text
+------------------------------+
| Keluarga Siti                |
| (av) Siti      Owner         |
| (av) Ali                     |
| [ Invite with a link ]       |
| Leave family                 |
+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Opened from Account; the join page from an App Link; the name sheet before create or join.
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- Member roles in text, not only a crown icon.
- Destructive actions (remove, leave) confirm with `showBaseDialog` danger tone.

## 6. Shared components and design-system changes

- None for this feature on this device.

## 7. Open questions and assumptions

- None beyond the shared ones in the README.
