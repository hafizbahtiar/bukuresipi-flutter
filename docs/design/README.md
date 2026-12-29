# Responsive design documents

See the [13 December 2026 design review in Malay](./2026-12-13-all-devices.md) for page-by-page recommendations and the [interactive preview](./2026-12-13-preview.html) for selected flows. The device notes below describe the 10 December snapshot.

Written 2026-12-10 from the app's code and the makers' published specifications; nothing here was checked on a device. One folder per feature; one document per device type. Read the [phone](./home/2026-12-10-phone.md) document of a feature first: every other device document says how it differs.

## Breakpoints

| Class | Width (logical px) | Today in code | Proposed |
|---|---|---|---|
| Extra-narrow | < 360 | none | `narrowBelow = 360`: single-column cards, compact nav |
| Compact | 360-599 | under `wideFrom` 600: bottom `FloatingNav`, one column | unchanged |
| Medium | 600-839 | `wideFrom` 600: rail, `WidePage` (fills under 720), map side panel | rail and `WidePage`; the map keeps its bottom sheet until 840 |
| Expanded | >= 840 | the same as medium | `expandedFrom = 840`: map side panel, list-detail panes |
| Large | >= 1200 | the same | three panes on Places (tri-fold, large tablets) |
| Short | < 480 tall | none | `shortBelow = 480`: collapsed covers, pinned actions |

Width classes follow Android's window size classes (compact < 600, medium 600-839, expanded 840+): [Android Developers](https://developer.android.com/develop/ui/views/layout/use-window-size-classes). Hinges: nothing in the app reads `MediaQuery.displayFeatures` today; the fold, flip and tri-fold documents say where a hinge should split a layout ([fold-aware guide](https://developer.android.com/guide/topics/large-screens/make-apps-fold-aware)).

## Test coverage (widget tests, not devices)

- Flutter's default test screen is 800 x 600 dp, so most widget tests run at a medium width, not a phone's.
- Tests that set a phone width: 360 dp (`feed_page_test` scroll test, `register_page_test`, `book_page_transitions_test`, `nearby_card_test`, `nearby_sheet_test`), 390 x 844 (`base_test` sheets), 400 (`meal_page_test`, `floating_nav_test`, `map_sheet_test`, `badges_page_test`, one `owner_pages_test`), about 415 (`owner_pages_test`, `owner_place_page_test`, `owner_ingredient_page_test`, `market_widgets_test`), 540 (`account_page_test`, `passkeys_test`, `google_sign_in_test`, `about_page_test`, `place_report_sheet_test`).
- Narrower than 360: one `account_page_test` case at 240 dp (a long email is cut and the badge stays on screen). No test runs a page at 320 dp; `CLAUDE.md`'s 320 px check is a manual rule.
- Wide or short: `home_page_test` at 1280 x 800 and 800 x 360 (the rail), `floating_nav_test` and `map_sheet_test` at 800 x 400, `nearby_sheet_test` at 800 wide, `place_pages_test` and `receipts_page_test` at 800 x 2400.
- `flutter test --dart-define=TEST_SIZE=WxH` (and `TEXT_SCALE`) runs every test at one size (`test/flutter_test_config.dart`); at 320 x 640 many tests still fail to find rows below the screen, so that run is not yet a pass/fail check.
- No test reads a hinge, a posture or a cut-out, and nothing was run on a foldable, flip, tri-fold or tablet.

## Hardware assumptions still to check on a device

- The dp sizes: every one is an estimate from pixels at densities 2.4-3.0.
- Galaxy Z TriFold opened: medium (< 840) or expanded? Its estimate is 720-900.
- Book and tabletop postures reported as Android's guide describes, on each fold and flip; hinge positions and widths on the tri-folds; whether the Mate XT reports hinges, or runs this app at all.
- Cover screens: which apps Samsung's Labs list holds, how MultiStar presents this app, the razr's external-display app setting, and where each cut-out falls.
- That unfolding and folding keep the task (the activity is not recreated).

## Device types

| Document | Width class | Sizes (dp, estimates; sources in each document) |
|---|---|---|
| `2026-12-10-phone.md` - Standard phone | compact (360-599 wide) | ~360-450 upright, ~640-1000 on its side |
| `2026-12-10-fold-cover-screen.md` - Foldable phone, cover screen (folded) | compact (360-599 wide) | ~360-450 x 790-1050 |
| `2026-12-10-fold-inner-screen.md` - Foldable phone, inner screen (unfolded) | medium (600-839 wide) | ~656-865 x 717-910, near square |
| `2026-12-10-flip-cover-screen.md` - Flip phone, cover screen (closed) | extra-narrow (< 360 wide, often < 480 tall) | ~316-450 x 349-530 |
| `2026-12-10-flip-unfolded.md` - Flip phone, unfolded | compact (360-599 wide) | ~360-510 x 840-1247; tabletop halves |
| `2026-12-10-tri-fold-folded.md` - Tri-fold phone, folded (one panel) | compact (360-599 wide) | ~336-450 x 744-1050 |
| `2026-12-10-tri-fold-intermediate.md` - Tri-fold phone, intermediate (two panels) | medium (600-839 wide) | ~683-853 x 744-930, one hinge (Mate XT only) |
| `2026-12-10-tri-fold-unfolded.md` - Tri-fold phone, fully unfolded | expanded (>= 840 wide) | ~720-1327 x 528-930, two hinges |
| `2026-12-10-tablet.md` - Tablet and wide windows | expanded (>= 840 wide) | 600-1200+ (size classes) |

## Features and pages covered

<a id="home"></a>

### [home/](./home/) - Home (shell, feed, Add, start-up screens)

- `lib/features/home/presentation/pages/home_page.dart` - the shell: `IndexedStack` of Home, Map, Receipts, Account; `FloatingNav` at the bottom under 600 px, the same widget vertical as a rail on a mist strip from 600; the nav shrinks while a list scrolls
- `lib/features/home/presentation/widgets/floating_nav.dart` - the frosted pill (`GlassBar`, 56 px slots) with the centre Add button
- `lib/features/home/presentation/pages/feed_page.dart` - the feed: cover header, search/filters, `InboxBell`, markets card, nearby places and recipes in a `SliverGrid` with `max(2, (width - 32) ~/ 220)` columns
- `lib/features/home/presentation/widgets/feed_card.dart` - the grid card (photo, kind tag, title, facts)
- `lib/features/home/presentation/add_sheet.dart` - Add: a floating sheet menu (receipt, meal, link, screenshot) whose link step is a text field inside the same sheet (`SheetSwitcher`)
- `lib/core/widgets/system_pages.dart` - `SplashPage` and `UpdateRequiredPage` (426 from the API)

Documents: [phone](./home/2026-12-10-phone.md) · [fold-cover-screen](./home/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./home/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./home/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./home/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./home/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./home/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./home/2026-12-10-tri-fold-unfolded.md) · [tablet](./home/2026-12-10-tablet.md)

<a id="account"></a>

### [account/](./account/) - Account (profile, settings, security, sign-in)

- `lib/features/auth/presentation/pages/account_page.dart` - the Account tab: `CoverAppBar` with the account cover faded into the page, avatar in its overlay, name + verified badge + email, then `TileGroup` sections (Profile, Usage and more, Settings)
- `lib/features/auth/presentation/pages/settings_page.dart` - Settings: `TileGroup`s for security (password, email, sessions, passkeys, Google), app (push, language and theme as `_PillRow` + `PillSwitch`), about, delete account, sign out
- `lib/features/auth/presentation/pages/usage_page.dart`, `sessions_page.dart`, `passkeys_page.dart` - lists on `NotebookPage`
- `lib/features/auth/presentation/pages/change_email_page.dart`, `change_password_page.dart` - forms with their own `LayoutBuilder` cap at `readableWidth`
- `lib/features/auth/presentation/pages/delete_account_page.dart` - the destructive form
- `lib/features/auth/presentation/pages/login_page.dart`, `register_page.dart`, `forgot_password_page.dart`, `reset_password_page.dart`, `verify_email_page.dart` on `widgets/auth_cover.dart` (`AuthCover`: green notebook cover, 30 px spine, 9 px page edge, content padding 48 left / 28 right, column max 430, book page turn)
- `lib/features/family/presentation/ask.dart` - the name sheet (standard sheet: a form)

Feature-wide findings (every device):

- `change_email_page.dart` and `change_password_page.dart` repeat `WidePage`'s 720 px cap with their own `LayoutBuilder`: two ways to do one rule.

Documents: [phone](./account/2026-12-10-phone.md) · [fold-cover-screen](./account/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./account/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./account/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./account/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./account/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./account/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./account/2026-12-10-tri-fold-unfolded.md) · [tablet](./account/2026-12-10-tablet.md)

<a id="places"></a>

### [places/](./places/) - Places (map, saved list, place and branch pages, edits, reviews)

- `lib/features/places/presentation/pages/places_map_page.dart` - the Map tab: MapLibre map, search bar, pins (yours large, others small), markets layer; `MapSheet` (`widgets/map_sheet.dart`) as a bottom sheet with `peek`/half/full under 600 px and as a 400 px left panel (`sidePanelWidth`) from 600
- `lib/features/places/presentation/widgets/map_place_sheets.dart`, `market_sheet.dart`, `nearby_sheet.dart`, `map_search.dart`, `map_legend.dart` - what the sheet or panel shows
- `lib/features/places/presentation/pages/places_list_page.dart` - Saved: search, All/Mine/Family and Been there / Want to try filters, rows with taped photos
- `lib/features/places/presentation/pages/place_detail_page.dart` - a saved place: `CoverAppBar`, `DetailTabs`, `DetailSection`s (branches, halal, prices, reviews), actions
- `lib/features/places/presentation/pages/branch_page.dart` - one outlet with its photo or the place's
- `lib/features/places/presentation/pages/branch_edit_page.dart` (1363 lines, `EditTabs`: details, pin, hours/days, owner tools) and `place_edit_page.dart`
- `lib/features/places/presentation/pages/reviews_page.dart` - reviews list with votes and reports
- `lib/features/places/presentation/pages/pin_picker_page.dart` - full-screen map to drop a pin
- Sheets: `review_sheet.dart`, `place_report_sheet.dart`, `report_review_sheet.dart`, `merge_sheet.dart` (forms: standard sheet), `visibility_choice.dart`, `saved_by.dart`, `cover_picker_sheet.dart` (3-column grid), `market_sheet.dart` (floating)

Feature-wide findings (every device):

- `cover_picker_sheet.dart` uses a fixed `crossAxisCount: 3` instead of following the width.

Documents: [phone](./places/2026-12-10-phone.md) · [fold-cover-screen](./places/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./places/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./places/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./places/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./places/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./places/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./places/2026-12-10-tri-fold-unfolded.md) · [tablet](./places/2026-12-10-tablet.md)

<a id="recipes"></a>

### [recipes/](./recipes/) - Recipes (detail, editor, What can I cook?)

- `lib/features/recipes/presentation/pages/recipe_detail_page.dart` - `CoverAppBar` photo, `DetailTabs` (ingredients with Serves N -/+, steps, variants), allergens, add to shopping, visibility
- `lib/features/recipes/presentation/pages/recipe_edit_page.dart` (1468 lines) - `PillSwitch` sections over a `PageView`: name, ingredient lines (Optional chip, picks), steps
- `lib/features/recipes/presentation/pages/pantry_page.dart` - What can I cook?: ingredient chips input, results with cook now / missing
- `lib/features/recipes/presentation/widgets/ingredient_picker.dart`, `line_pick_sheet.dart` (pickers: floating sheet), `recipe_variants.dart` (variant sheet)

Documents: [phone](./recipes/2026-12-10-phone.md) · [fold-cover-screen](./recipes/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./recipes/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./recipes/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./recipes/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./recipes/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./recipes/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./recipes/2026-12-10-tri-fold-unfolded.md) · [tablet](./recipes/2026-12-10-tablet.md)

<a id="receipts"></a>

### [receipts/](./receipts/) - Receipts and calories

- `lib/features/home/presentation/receipts_tab.dart` - the Receipts tab: `PillSwitch` Receipts | Calories over a `PageView`
- `lib/features/receipts/presentation/pages/receipts_page.dart` - spending: `SpendChart` (12 months, budget line), the receipts list, `PlaceVisitsSheet`
- `lib/features/receipts/presentation/pages/receipt_page.dart` (1798 lines) - one receipt: photo, `PillSwitch` Receipt | Split bill over a `PageView`, lines, charges, e-invoice card, confirm
- `lib/features/receipts/presentation/pages/calories_page.dart` - the day's eaten lines and meals, target, days chart
- `lib/features/receipts/presentation/pages/meal_page.dart` - snap a meal: dishes, servings, time
- `lib/features/receipts/presentation/pages/einvoice_details_page.dart` - the user's e-invoice details kept on the phone (copy buttons)
- `lib/features/receipts/presentation/widgets/split_bill.dart` - people, portions (`_PortionSheet`), shares

Feature-wide findings (every device):

- Two nested `PillSwitch` + `PageView` levels (tab, then receipt): a horizontal swipe can mean 'next tab' or 'Split bill'.

Documents: [phone](./receipts/2026-12-10-phone.md) · [fold-cover-screen](./receipts/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./receipts/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./receipts/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./receipts/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./receipts/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./receipts/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./receipts/2026-12-10-tri-fold-unfolded.md) · [tablet](./receipts/2026-12-10-tablet.md)

<a id="shopping"></a>

### [shopping/](./shopping/) - Shopping list and brands

- `lib/features/shopping/presentation/pages/shopping_page.dart` - the list on `NotebookPage`: add field, to-buy lines grouped by catalogue category, done lines, mine / family
- `lib/features/shopping/presentation/pages/brands_page.dart` - brand preferences and avoided brands
- `lib/features/shopping/presentation/widgets/products_sheet.dart` (floating: choices), `brand_add_sheet.dart` (standard: a form)

Documents: [phone](./shopping/2026-12-10-phone.md) · [fold-cover-screen](./shopping/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./shopping/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./shopping/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./shopping/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./shopping/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./shopping/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./shopping/2026-12-10-tri-fold-unfolded.md) · [tablet](./shopping/2026-12-10-tablet.md)

<a id="shares"></a>

### [shares/](./shares/) - Shares (share intake and progress)

- `lib/features/shares/presentation/share_page.dart` - the page a shared link or screenshot lands on: what was received, reading progress, the result (recipe or place) or why it failed
- `lib/features/shares/presentation/share_intake.dart`, `recent_shares.dart` - intake from Android's share sheet; recent shares

Documents: [phone](./shares/2026-12-10-phone.md) · [fold-cover-screen](./shares/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./shares/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./shares/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./shares/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./shares/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./shares/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./shares/2026-12-10-tri-fold-unfolded.md) · [tablet](./shares/2026-12-10-tablet.md)

<a id="family"></a>

### [family/](./family/) - Family

- `lib/features/family/presentation/pages/family_page.dart` - the family: name, members with avatars and roles, invite link, leave / remove / hand over (sheets and dialogs)
- `lib/features/family/presentation/pages/family_join_page.dart` - an invite link's landing page
- `lib/features/family/presentation/ask.dart` - the name sheet (standard sheet), asked before creating or joining

Feature-wide findings (every device):

- A short page (3 members max): one column is right everywhere; the invite button sits mid-page.

Documents: [phone](./family/2026-12-10-phone.md) · [fold-cover-screen](./family/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./family/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./family/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./family/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./family/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./family/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./family/2026-12-10-tri-fold-unfolded.md) · [tablet](./family/2026-12-10-tablet.md)

<a id="notifications"></a>

### [notifications/](./notifications/) - Notifications inbox

- `lib/features/notifications/presentation/pages/notifications_page.dart` - the inbox: rows (title, body, time, optional photo), ⋮ removes one, a tap opens what the push opens (`pushPath`)

Documents: [phone](./notifications/2026-12-10-phone.md) · [fold-cover-screen](./notifications/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./notifications/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./notifications/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./notifications/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./notifications/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./notifications/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./notifications/2026-12-10-tri-fold-unfolded.md) · [tablet](./notifications/2026-12-10-tablet.md)

<a id="achievements"></a>

### [achievements/](./achievements/) - Achievements (badges)

- `lib/features/achievements/presentation/pages/badges_page.dart` - Next up on top, then the earned medals and those still to earn (as many a row as fit); a tap opens `_MedalSheet` (floating: info, the medal spins); a new badge opens `new_badges.dart` full screen

Documents: [phone](./achievements/2026-12-10-phone.md) · [fold-cover-screen](./achievements/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./achievements/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./achievements/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./achievements/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./achievements/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./achievements/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./achievements/2026-12-10-tri-fold-unfolded.md) · [tablet](./achievements/2026-12-10-tablet.md)

<a id="owner"></a>

### [owner/](./owner/) - Owner tools

- `lib/features/owner/presentation/pages/owner_page.dart` - the dashboard: stats, meters (cap sheet), links to every tool
- `owner_users_page.dart` (search, a user's actions: message, ban, delete - standard sheets), `owner_places_page.dart` (grouped restaurants, search + filters) -> `owner_place_group_page.dart` (`CoverAppBar`, outlets) -> `owner_place_page.dart` (`DetailTabs`: Details, Saved by, Reports)
- `owner_reports_page.dart`, `owner_review_reports_page.dart`, `owner_hidden_page.dart`, `owner_rating_bursts_page.dart`, `owner_testers_page.dart`, `owner_shares_page.dart`, `owner_messages_page.dart`, `owner_ai_page.dart`
- `owner_ingredients_page.dart` (gaps), `owner_ingredient_list_page.dart`, `owner_ingredient_page.dart` (`DetailTabs`), `owner_ingredient_edit_page.dart` (`EditTabs`), `owner_catalogue_page.dart` (makers, brands, products, edit sheet)
- Owner edits of places happen in `places/.../branch_edit_page.dart` and `place_edit_page.dart` (see places)

Feature-wide findings (every device):

- Owner panels follow `OwnerPanel` / `PanelActions` (negative left, positive right); keep that on every size.

Documents: [phone](./owner/2026-12-10-phone.md) · [fold-cover-screen](./owner/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./owner/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./owner/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./owner/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./owner/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./owner/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./owner/2026-12-10-tri-fold-unfolded.md) · [tablet](./owner/2026-12-10-tablet.md)

<a id="about"></a>

### [about/](./about/) - About

- `lib/features/about/presentation/pages/about_page.dart` - version, links, legal, on `NotebookPage`

Feature-wide findings (every device):

- A short text page: one readable column is right on every size.

Documents: [phone](./about/2026-12-10-phone.md) · [fold-cover-screen](./about/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./about/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./about/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./about/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./about/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./about/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./about/2026-12-10-tri-fold-unfolded.md) · [tablet](./about/2026-12-10-tablet.md)

<a id="credits"></a>

### [credits/](./credits/) - Credits

- `lib/features/credits/presentation/pages/credits_page.dart` - photo, data and library credits grouped on `NotebookPage` (Open Food Facts, Overture, OSM, Unsplash cover)

Feature-wide findings (every device):

- A long text page: one readable column is right on every size; two columns of groups on a wide window would shorten it but are not needed.

Documents: [phone](./credits/2026-12-10-phone.md) · [fold-cover-screen](./credits/2026-12-10-fold-cover-screen.md) · [fold-inner-screen](./credits/2026-12-10-fold-inner-screen.md) · [flip-cover-screen](./credits/2026-12-10-flip-cover-screen.md) · [flip-unfolded](./credits/2026-12-10-flip-unfolded.md) · [tri-fold-folded](./credits/2026-12-10-tri-fold-folded.md) · [tri-fold-intermediate](./credits/2026-12-10-tri-fold-intermediate.md) · [tri-fold-unfolded](./credits/2026-12-10-tri-fold-unfolded.md) · [tablet](./credits/2026-12-10-tablet.md)

## Not covered

- `lib/features/push/` and `lib/features/shares/presentation/share_intake.dart` have no screens of their own (the push banner is a SnackBar; intake lands on the share page).
- `lib/features/catalogue/` has no user page: its data shows in shopping and recipe sheets, and the owner's editor is under `owner/`.
- iOS layouts (the app ships on Android first), desktop window resizing, and real-device checks: every size here comes from the code and published device specifications.
- The older `2026-12-09-home-navigation-map-simpanan.md` in this folder is a separate navigation decision and is left as it was.
