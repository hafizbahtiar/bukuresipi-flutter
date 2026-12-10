# Account (profile, settings, security, sign-in): Flip phone, cover screen (closed)

Date: 2026-12-10 · Device type: `flip-cover-screen` · Width class: extra-narrow (< 360 wide, often < 480 tall) · Index: [../README.md](../README.md)

## 1. Pages and current implementation reviewed

- `lib/features/auth/presentation/pages/account_page.dart` - the Account tab: `CoverAppBar` with the account cover faded into the page, avatar in its overlay, name + verified badge + email, then `TileGroup` sections (Profile, Usage and more, Settings)
- `lib/features/auth/presentation/pages/settings_page.dart` - Settings: `TileGroup`s for security (password, email, sessions, passkeys, Google), app (push, language and theme as `_PillRow` + `PillSwitch`), about, delete account, sign out
- `lib/features/auth/presentation/pages/usage_page.dart`, `sessions_page.dart`, `passkeys_page.dart` - lists on `NotebookPage`
- `lib/features/auth/presentation/pages/change_email_page.dart`, `change_password_page.dart` - forms with their own `LayoutBuilder` cap at `readableWidth`
- `lib/features/auth/presentation/pages/delete_account_page.dart` - the destructive form
- `lib/features/auth/presentation/pages/login_page.dart`, `register_page.dart`, `forgot_password_page.dart`, `reset_password_page.dart`, `verify_email_page.dart` on `widgets/auth_cover.dart` (`AuthCover`: green notebook cover, 30 px spine, 9 px page edge, content padding 48 left / 28 right, column max 430, book page turn)
- `lib/features/family/presentation/ask.dart` - the name sheet (standard sheet: a form)

**What the app does on this device today**

Height is the limit, not width: 349-530 dp tall leaves little under the 76 px handwritten title bar and the floating
nav (56 + gesture area). Width (316-450) is at the narrow end of compact; the narrowest estimate is under 320, below
anything the tests cover (see the README's test coverage).

**Findings for this device**

- `AuthCover`'s fixed 76 px of side padding (spine, page edge, insets) leaves about 240-374 px for the sign-in form at 316-450 dp.
- `CoverAppBar.heightFor` looks at width only: on a short screen the cover photo fills most of the height before the name shows.

Feature-wide findings (every device): [README](../README.md#account).

## 2. Recommended layout

| Device | Pixels (maker) | Width (dp, estimate) | Height (dp, estimate) | Can the app run there? |
|---|---|---|---|---|
| Galaxy Z Flip7 FlexWindow, 4.1" | 948 x 1048 | 316-395 | 349-437 | Only if the user turns it on: Settings > Advanced features > Labs > "Apps allowed on cover screen" lists a set of apps chosen by Samsung (the help page does not name them; this app is assumed not to be one), and "Get MultiStar" installs MultiStar, which per Samsung "allows you to run any app on the FlexWindow" through its Launcher widget, noting some apps "may not be optimized" |
| motorola razr ultra 2025 external, 4.0" | 1080 x 1272 | 360-450 | 424-530 | Motorola's help has a page on choosing apps for the external display; not checked in detail |

Widths and heights in dp are **estimates**: dp = pixels ÷ (density ÷ 160). Manufacturers publish pixels, not the density Android reports, and users change it (Screen zoom, Display size), so each range covers densities 2.4-3.0. Not measured on a device. Older Flip and razr cover screens (smaller panels) are not listed: no official page was checked for them.

Sources: [flip7](https://news.samsung.com/global/samsung-galaxy-z-flip7-a-pocket-sized-ai-powerhouse-with-a-new-edge-to-edge-flexwindow) · [flip7help](https://www.samsung.com/us/support/answer/ANS10006881/) · [razr](https://en-us.support.motorola.com/app/answers/detail/a_id/187404/~/specifications---motorola-razr-ultra-2025) · [razrext](https://en-ca.support.motorola.com/app/answers/detail/a_id/185329/~/customize-external-display---motorola-razr-ultra-2025)

Posture: Closed: one small screen, no hinge. *Assumption:* people open the phone for anything long, so the cover screen is for glances and one-tap actions.

No cover photo: the avatar (56 px) with name and email beside it in the bar area; sections as `TileGroup`s with single-line subtitles; Settings' Language and Appearance switches wrap under their labels (already done by `_PillRow`). Sign-in pages drop the spine and page-edge decoration to 12 px and use 16 px side padding.

**Short height (under 480 px tall):** Under 480 px tall: the cover becomes a 56 px bar (no photo), the avatar shrinks to 56 px beside the name, and sign-in pages scroll with the primary button kept above the keyboard (they already scroll).

Safe areas: Cameras sit inside the cover screen and cut into the content; Android reports them as `displayCutout` insets, so keep `SafeArea` on all four sides. *Untested:* where each model's cut-out falls.

Device notes:

- Design for **glance and continue**: show the one thing the user came for (a recipe step, a receipt total, today's
  market, a notification) and offer "Open on the main screen" for the rest; do not try to fit editors here.
- Needs a height breakpoint the app does not have yet: `shortBelow` 480 (see "Shared components").

## 3. Wireframe

```text
+-------------------------+
| (av) Siti         ✓     |
|      siti@mail.com      |
| PROFILE                 |
| ( Name            >  )  |
| ( Family          >  )  |
| ( Settings        >  )  |
+-------------------------+
```

## 4. Navigation, scrolling and interaction

- Bottom nav in its compact (icon-only) size; one task per screen, with 'Open on the main screen' where the task needs room.
- Account is a Home tab (rail or bottom nav). Settings, Usage, Sessions, Passkeys, Change email/password push standard pages (fade-forwards); sign-in pages turn like a book. Name opens the standard sheet; sign out asks with `showBaseDialog`.
- Unfolding keeps the current tab, scroll position, sheet step and typed text.

## 5. Accessibility, text scaling and narrow screens

- The verified badge is an icon with a tooltip and semantic label; keep the unverified chip as text plus icon (not colour only).
- At 200% text the name wraps to 2 lines then ends with an ellipsis; the email stays 1 line, so the full email must also be readable in Settings > Change email.
- The avatar's whole circle is the tap target (88 px), labelled 'Add a photo' or 'View photo'.
- Check at the narrowest estimate in the size table (316 dp) and the shortest (349 dp) with 200% text; no test covers either today.

## 6. Shared components and design-system changes

- `CoverAppBar.heightFor` should take the screen height too (e.g. at most 40% of it) so short windows keep content in view.
- Drop the custom width cap from `change_email_page.dart` / `change_password_page.dart` (routes are already in `WidePage`).
- A list-detail scaffold in `core/widgets/` for expanded windows (Account/Settings, Receipts, Saved, Owner lists).
- A height breakpoint (`shortBelow` 480) beside `wideFrom` in `app_theme_constant.dart`.

## 7. Open questions and assumptions

- Should sign-in pages keep the notebook-cover decoration on a flip cover screen, or is signing in there out of scope?
- Should Settings merge into Account as one page on phones too, now that Sign out moved to Settings?
- Assumption: few users will run the app on a cover screen (on a Galaxy Z Flip7 it needs MultiStar; the razr's external-display app setting was not checked), so the glance layouts are a nice-to-have, not a requirement.
