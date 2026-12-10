# Account (profile, settings, security, sign-in): Foldable phone, cover screen (folded)

Date: 2026-12-10 · Device type: `fold-cover-screen` · Width class: compact (360-599 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/auth/presentation/pages/account_page.dart` - the Account tab: `CoverAppBar` with the account cover faded into the page, avatar in its overlay, name + verified badge + email, then `TileGroup` sections (Profile, Usage and more, Settings)
- `lib/features/auth/presentation/pages/settings_page.dart` - Settings: `TileGroup`s for security (password, email, sessions, passkeys, Google), app (push, language and theme as `_PillRow` + `PillSwitch`), about, delete account, sign out
- `lib/features/auth/presentation/pages/usage_page.dart`, `sessions_page.dart`, `passkeys_page.dart` - lists on `NotebookPage`
- `lib/features/auth/presentation/pages/change_email_page.dart`, `change_password_page.dart` - forms with their own `LayoutBuilder` cap at `readableWidth`
- `lib/features/auth/presentation/pages/delete_account_page.dart` - the destructive form
- `lib/features/auth/presentation/pages/login_page.dart`, `register_page.dart`, `forgot_password_page.dart`, `reset_password_page.dart`, `verify_email_page.dart` on `widgets/auth_cover.dart` (`AuthCover`: green notebook cover, 30 px spine, 9 px page edge, content padding 48 left / 28 right, column max 430, book page turn)
- `lib/features/family/presentation/ask.dart` - the name sheet (standard sheet: a form)

**What the app does on this device today**

Identical to an upright phone: bottom `FloatingNav`, single-column pages, `WidePage` inactive.

**Findings for this device**

- None specific to this device: the layout below says why.

Feature-wide findings (every device): [README](../README.md#account).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| Galaxy Z Fold7 cover, 6.5" | 1080 x 2520 | 360-450 | 840-1050 |
| Pixel 10 Pro Fold outer, 6.4" | 1080 x 2364 | 360-450 | 790-985 |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older, narrower Fold covers (Fold 4-6) are not listed: no official spec page was checked for them.

Sources: [fold7](https://www.samsung.com/ca/smartphones/galaxy-z-fold7/specs/) · [pixel](https://store.google.com/product/pixel_10_pro_fold_specs?hl=en-US)

Posture: Folded flat: one screen, no hinge in view. The interesting moment is the **transition**: unfolding switches to the inner screen mid-task (*untested* on a device).

**Same layout as the [phone](./2026-12-10-phone.md)**: this screen is in the compact class (360-599 wide), which is what the phone layout is built for, so a separate design would only repeat it. Phone layout, for reference:

Today's layout: faded cover, avatar overlapping its bottom-left, name (2 lines max) with the verified badge, email (1 line), `TileGroup` sections; Settings below as its own page. Sign-in: the notebook cover with the 430 px column.

Safe areas: Same as a phone. Samsung's cover has a thin bezel and a centred punch-hole at the top.

Device notes:

- Folding and unfolding must keep the task: the current tab (`IndexedStack` in `HomePage`), a half-typed form, the
  map camera and a sheet's step. Flutter rebuilds in place when Android does not recreate the activity; check that
  `MainActivity` keeps `screenSize|smallestScreenSize|screenLayout|orientation` in `configChanges` (Flutter's
  template default), else the activity restarts and the user loses what they typed.

## 3. Wireframe

```text
+------------------------------+
| [ cover photo fading.....  ] |
| (avatar)                     |
| Siti Aminah ✓                |
| siti@mail.com                |
| PROFILE                      |
| ( Name                  > )  |
| ( Family                > )  |
+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Floating bottom nav (`FloatingNav`), shrinking while a list scrolls; floating sheets for menus, choices and info; standard sheets for forms.
- Account is a Home tab (rail or bottom nav). Settings, Usage, Sessions, Passkeys, Change email/password push standard pages (fade-forwards); sign-in pages turn like a book. Name opens the standard sheet; sign out asks with `showBaseDialog`.
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- The verified badge is an icon with a tooltip and semantic label; keep the unverified chip as text plus icon (not colour only).
- At 200% text the name wraps to 2 lines then ends with an ellipsis; the email stays 1 line, so the full email must also be readable in Settings > Change email.
- The avatar's whole circle is the tap target (88 px), labelled 'Add a photo' or 'View photo'.

## 6. Shared components and design-system changes

- `CoverAppBar.heightFor` should take the screen height too (e.g. at most 40% of it) so short windows keep content in view.
- Drop the custom width cap from `change_email_page.dart` / `change_password_page.dart` (routes are already in `WidePage`).
- A list-detail scaffold in `core/widgets/` for expanded windows (Account/Settings, Receipts, Saved, Owner lists).

## 7. Open questions and assumptions

- Should sign-in pages keep the notebook-cover decoration on a flip cover screen, or is signing in there out of scope?
- Should Settings merge into Account as one page on phones too, now that Sign out moved to Settings?
