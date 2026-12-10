# Account (profile, settings, security, sign-in): Tri-fold phone, intermediate (two panels)

Date: 2026-12-10 · Device type: `tri-fold-intermediate` · Width class: medium (600-839 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/auth/presentation/pages/account_page.dart` - the Account tab: `CoverAppBar` with the account cover faded into the page, avatar in its overlay, name + verified badge + email, then `TileGroup` sections (Profile, Usage and more, Settings)
- `lib/features/auth/presentation/pages/settings_page.dart` - Settings: `TileGroup`s for security (password, email, sessions, passkeys, Google), app (push, language and theme as `_PillRow` + `PillSwitch`), about, delete account, sign out
- `lib/features/auth/presentation/pages/usage_page.dart`, `sessions_page.dart`, `passkeys_page.dart` - lists on `NotebookPage`
- `lib/features/auth/presentation/pages/change_email_page.dart`, `change_password_page.dart` - forms with their own `LayoutBuilder` cap at `readableWidth`
- `lib/features/auth/presentation/pages/delete_account_page.dart` - the destructive form
- `lib/features/auth/presentation/pages/login_page.dart`, `register_page.dart`, `forgot_password_page.dart`, `reset_password_page.dart`, `verify_email_page.dart` on `widgets/auth_cover.dart` (`AuthCover`: green notebook cover, 30 px spine, 9 px page edge, content padding 48 left / 28 right, column max 430, book page turn)
- `lib/features/family/presentation/ask.dart` - the name sheet (standard sheet: a form)

**What the app does on this device today**

Wide mode: the rail, `WidePage` (it fills the space beside the rail under 720 and caps at 720 above). The one hinge
runs down the middle, through `WidePage`'s column.

**Findings for this device**

- None specific to this device: the layout below says why.

Feature-wide findings (every device): [README](../README.md#account).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) |
|---|---|---|---|
| HUAWEI Mate XT dual screen, 7.9" | 2048 x 2232 | 683-853 | 744-930 |
| Galaxy Z TriFold | n/a | n/a | n/a: Samsung's pages list only the 6.5" cover and the 10" main screen, no two-panel state |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device.

Sources: [matext](https://consumer.huawei.com/en/phones/mate-xt-ultimate-design/specs/) · [trifold](https://news.samsung.com/global/introducing-galaxy-z-trifold-the-shape-of-whats-next-in-mobile-innovation)

Posture: Flat in two panels with one visible hinge in the middle. *Untested assumption:* whether the Mate XT reports that hinge to Android apps at all.

Inside the rail's space, keep the single column (`WidePage` fills under 720). Settings stays a pushed page. Sign-in: the notebook cover keeps its 430 px column centred (it already does).

**Hinge and postures:** Book posture on a fold or a tri-fold's middle hinge: in list-detail, the split sits on the hinge. Without list-detail (medium), keep one column and never place the avatar or the PillSwitch rows across the hinge: on a near-square inner screen the column is narrow enough (<= 720) that it sits on the hinge; prefer giving it the right half in book posture.

Safe areas: The hinge is the constraint: content across the middle sits on a crease (*untested*: its exact x and width).

Device notes:

- A medium window with a hinge in the middle: two equal panes, one each side, is the natural layout (list | detail,
  map | panel).
- Where the OS reports no hinge, choose layouts whose split point already sits mid-screen, so they still read well.

## 3. Wireframe

```text
+----+------------------------------+
| ⌂  | [ cover fading.............] |
| 🗺 | (avatar) Siti Aminah ✓       |
| +  | ( Name                  > )  |
| 🧾 | ( Settings              > )  |
| 👤 |                              |
+----+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail on the left (`FloatingNav(vertical: true)`); pages in `WidePage`; sheets as on a phone (floating sheets cap at 640 px).
- Account is a Home tab (rail or bottom nav). Settings, Usage, Sessions, Passkeys, Change email/password push standard pages (fade-forwards); sign-in pages turn like a book. Name opens the standard sheet; sign out asks with `showBaseDialog`.

## 5. Accessibility, text scaling and narrow screens

- The verified badge is an icon with a tooltip and semantic label; keep the unverified chip as text plus icon (not colour only).
- At 200% text the name wraps to 2 lines then ends with an ellipsis; the email stays 1 line, so the full email must also be readable in Settings > Change email.
- The avatar's whole circle is the tap target (88 px), labelled 'Add a photo' or 'View photo'.
- Line length: keep body text within the 720 px column (or a pane of 360-720 px); do not let text run the full width of an expanded window.

## 6. Shared components and design-system changes

- `CoverAppBar.heightFor` should take the screen height too (e.g. at most 40% of it) so short windows keep content in view.
- Drop the custom width cap from `change_email_page.dart` / `change_password_page.dart` (routes are already in `WidePage`).
- A list-detail scaffold in `core/widgets/` for expanded windows (Account/Settings, Receipts, Saved, Owner lists).
- Hinge awareness (`MediaQuery.displayFeatures`): no widget reads it today.

## 7. Open questions and assumptions

- Should sign-in pages keep the notebook-cover decoration on a flip cover screen, or is signing in there out of scope?
- Should Settings merge into Account as one page on phones too, now that Sign out moved to Settings?
- Assumption: tri-fold dp sizes are estimates from the makers' pixel counts, not measured on a device; whether either phone reports its hinges to the app is untested.
