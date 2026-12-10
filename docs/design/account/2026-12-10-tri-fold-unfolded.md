# Account (profile, settings, security, sign-in): Tri-fold phone, fully unfolded

Date: 2026-12-10 · Device type: `tri-fold-unfolded` · Width class: expanded (>= 840 wide) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/auth/presentation/pages/account_page.dart` - the Account tab: `CoverAppBar` with the account cover faded into the page, avatar in its overlay, name + verified badge + email, then `TileGroup` sections (Profile, Usage and more, Settings)
- `lib/features/auth/presentation/pages/settings_page.dart` - Settings: `TileGroup`s for security (password, email, sessions, passkeys, Google), app (push, language and theme as `_PillRow` + `PillSwitch`), about, delete account, sign out
- `lib/features/auth/presentation/pages/usage_page.dart`, `sessions_page.dart`, `passkeys_page.dart` - lists on `NotebookPage`
- `lib/features/auth/presentation/pages/change_email_page.dart`, `change_password_page.dart` - forms with their own `LayoutBuilder` cap at `readableWidth`
- `lib/features/auth/presentation/pages/delete_account_page.dart` - the destructive form
- `lib/features/auth/presentation/pages/login_page.dart`, `register_page.dart`, `forgot_password_page.dart`, `reset_password_page.dart`, `verify_email_page.dart` on `widgets/auth_cover.dart` (`AuthCover`: green notebook cover, 30 px spine, 9 px page edge, content padding 48 left / 28 right, column max 430, book page turn)
- `lib/features/family/presentation/ask.dart` - the name sheet (standard sheet: a form)

**What the app does on this device today**

Wide mode at tablet width: the rail, and `WidePage` showing a 720 px paper column centred on mist; on the Mate XT
about 170-300 px of empty mist each side. Two hinges cross the screen (*assumed* near one third and two thirds).

**Findings for this device**

- Account and Settings are two pages pushed one after the other; on a wide window that is a lot of travel for a settings list.

Feature-wide findings (every device): [README](../README.md#account).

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

List-detail: the Account column (profile header and sections, 360-400 px) on the left, the chosen row's page (Settings, Usage, Sessions, Change password...) on the right instead of a push; the cover spans only the left pane. On a tri-fold, put the list in the first panel and the detail across the other two.

**Hinge and postures:** Book posture on a fold or a tri-fold's middle hinge: in list-detail, the split sits on the hinge. Without list-detail (medium), keep one column and never place the avatar or the PillSwitch rows across the hinge: on a near-square inner screen the column is narrow enough (<= 720) that it sits on the hinge; prefer giving it the right half in book posture.

Safe areas: Two creases (*untested*: exact positions); camera cut-outs not checked.

Device notes:

- The first device where **two or three panes** pay off: list | detail on reading features; map | panel | detail
  on Places.
- Align pane edges with the thirds (the hinges) instead of centring one 720 px column across both creases.

## 3. Wireframe

```text
+----+-----------------+------------------------------+
| ⌂  | (avatar) Siti ✓ | SETTINGS                     |
| 🗺 | siti@mail.com   | Security                     |
| +  | ( Name       >) | ( Password               > ) |
| 🧾 | ( Family     >) | App                          |
| 👤 | (*Settings*  >) | Language          [BM | EN]  |
+----+-----------------+------------------------------+
```

## 4. Navigation, scrolling and interaction

- Navigation rail; list-detail panes where this doc says so, else the readable column; pointer hover on rows and cards.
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
