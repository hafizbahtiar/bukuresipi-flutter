# bukuresipi-flutter

The Bukuresipi app (Android + iOS). API: `bukuresipi-hono`; website and email-link pages: `bukuresipi-astro`.

## Setup

```sh
cp .env.example .env        # API_BASE_URL=https://api.bukuresipi.com (every build, debug included)
flutter pub get
dart run build_runner build # envied -> lib/core/env/env.g.dart; re-run after editing .env*
flutter run
flutter test
```

## Release (Android)

`./setup.sh` asks apk/aab and dev/prod, then cleans, builds and copies the file to `apk/` or `aab/` as
`bukuresipi-v<version>(<code>).aab` (`-dev` for a debug build). Prod needs `android/key.properties` (upload key in
`~/.keystore`; its backup is `~/Documents/Keystore` in iCloud, which the build never reads: macOS guards Documents). Raise `version:` in `pubspec.yaml` before every upload: the `+code` must go up each time.

Updates: Home shows an **Update** chip when Google Play has a newer version (`in_app_update`; only on a build installed
from Play: production or a test track, not a sideloaded APK). The backend's `MIN_APP_VERSION` forces an update (426 screen);
raise it only after this version is live on Play, or that screen has nothing to install.

### Release notes (Play Console)

Paste the whole block into "Release notes". Play keeps each language to 500 characters.
From 1.0.60 on, each release has its own file: `docs/release-notes/<version>(<code>).md`.

#### 1.0.57 (60): first production release

Closed test passed (12 testers, 14 days, 2026-12): this build goes to the Production track.

```
<ms-MY>
Bukuresipi kini dibuka untuk semua! Terima kasih kepada semua penguji kami.
• Kongsi pautan atau tangkapan skrin: kami jadikan resipi atau simpan kedai makan.
• Peta tempat makan dan pasar berdekatan, dikongsi semua orang. Pilih siapa nampak simpanan anda.
• Resit: simpan lawatan, imbas e-invois dan lihat perbelanjaan anda.
• Buku keluarga dan senarai beli-belah.
• Peti notifikasi baharu.
• Pembaikan dan prestasi.
</ms-MY>
<en-US>
Bukuresipi is now open to everyone! Thank you to all our testers.
• Share a link or a screenshot: we turn it into a recipe or save the restaurant.
• A map of places to eat and markets nearby, shared by everyone. Choose who sees your saves.
• Receipts: save the visit, scan the e-invoice and see your spending.
• Family book and shopping list.
• A new notifications inbox.
• Fixes and speed.
</en-US>
```

Play Console, Data safety: "shared with other users" now includes name and photo (Everyone saves) and name (named reviews).

#### 1.0.4 (6)

```
<ms-MY>
• Butang + baharu: tampal pautan, tangkapan skrin, resit atau taip resipi.
• Resit: ambil gambar resit kedai makan, simpan lawatan dan lihat perbelanjaan anda.
• Pautan Google Maps: tampal di laporan lokasi untuk pin yang tepat.
• Negeri dan bandar dipilih dari senarai rasmi.
• Butang peta di Buku dan halaman kedai.
• Akaun dan Tetapan kini halaman berasingan.
• Kedai bernama hampir sama tidak lagi bercampur.
• Pembaikan dan prestasi.
</ms-MY>
<en-US>
• New + button: paste a link, a screenshot, a receipt or type a recipe.
• Receipts: snap a restaurant receipt, save the visit and see your spending.
• Google Maps links: paste one in a location report for an exact pin.
• State and town are picked from the official list.
• A map button on Book and on a place's page.
• Account and Settings are now separate pages.
• Shops with similar names are no longer mixed up.
• Fixes and speed.
</en-US>
```

#### 1.0.0 (1): first closed test

```
<ms-MY>
Versi pertama Bukuresipi (ujian tertutup).
• Kongsi pautan TikTok, Facebook, Instagram, YouTube, laman web atau tangkapan skrin: kami jadikan resipi atau simpan kedai makan.
• Peta kedai simpanan anda dan kedai berdekatan.
• Penilaian dan ulasan cawangan.
• Buku keluarga: kongsi resipi dan senarai beli-belah (hingga 3 orang).
• Notifikasi bila kongsian siap.
• Log masuk dengan Google.
Jumpa masalah? Beritahu kami. Terima kasih kerana menguji!
</ms-MY>
<en-US>
The first Bukuresipi release (closed test).
• Share a TikTok, Facebook, Instagram, YouTube or web link, or a screenshot: we turn it into a recipe or save the restaurant.
• A map of your saved restaurants, and places nearby.
• Branch ratings and reviews.
• Family book: share recipes and a shopping list (up to 3 people).
• A notification when your share is ready.
• Sign in with Google.
Found a problem? Tell us. Thanks for testing!
</en-US>
```

## Layout (feature-first, clean layers)

- `lib/main.dart` - composition root: the only place concrete classes are built and wired (Provider).
- `lib/core/` - shared: `env/` (envied), `network/` (Dio `ApiClient`: app-version header, bearer token, single-flight
  refresh, `ApiException`, 426 `UpdateGate`), `storage/` (tokens in secure storage), `settings/` (language, shared
  preferences), `router/` (go_router + redirect rules), `theme/` (colours, fonts; `app_theme_constant.dart` = spacing
  and screen sizes), `utils/` (log, open a link, time of day), `widgets/` (the house components, below).
  `core/` never imports a feature.
- `lib/features/<feature>/`
  - `domain/` - entities + repository interface. No Flutter, no Dio.
  - `data/` - API calls + the repository implementation (JSON -> entity).
  - `presentation/` - ChangeNotifier controller + pages/widgets. Depends on `domain/` only.
- `lib/l10n/` - `app_ms.arb` / `app_en.arb` (Malay default). Generated on build (`flutter gen-l10n`).
- `test/` mirrors `lib/`; `test/fakes.dart` has a fake Dio adapter and a fake repository.

No use-case classes and no DI container: a repository method is the use case, Provider is the container. Local
database (drift) is not added yet; add it with the first offline feature.

## Shared widgets (use these, don't copy them)

The house components are in `core/widgets/`; import them all with `core/widgets/base.dart`, which re-exports
`base/`: `dialog.dart` (`showBaseDialog`, `DialogTone`), `sheets.dart` (`showBaseSheet`, `showPhotoSourceSheet`),
`picker.dart` (`showBasePicker`, `PickerField`), `menus.dart` (`MenuAction`, `MoreMenu`, `showActionSheet`),
`tiles.dart` (`SectionHeader`, `BaseTile`, `TagChip`, `InfoCard`), `tabs.dart` (`DetailTabs`, `EditTabs`,
`PinnedBar`), `owner.dart` (`OwnerStrip`, `DeleteScopeCard`). A feature builds its screens from these and keeps only
what reads its own data (a widget another feature uses stays in its feature when it reads that feature's state, as
`ShareImage` or `Avatar`). Every sheet is `showBaseSheet` and every dialog `showBaseDialog`.

- Photos: `features/shares/presentation/widgets/share_image.dart`. `loadPhoto` (cover, else the share's photo),
  `ShareFill` (a photo filling a box, with a shimmer while it loads; `ShareFill.warm` decodes ahead of a hero),
  `SharePhoto` (the taped snapshot; `.cover` / `.place`), `placePhoto(place)`, `recipeSnapshot(recipe)`.
- Sheets: `showBaseSheet` (`core/widgets/base/sheets.dart`): floating by default (anchored mask reveal), `floating: false` =
  full width. `showActionSheet`, `showPhotoSourceSheet` (camera or photos) build on it.
- Photo viewer: `showPhotoDialog(bytes, heroTag:, actions:)` (`core/widgets/photo_sheet.dart`) with `PhotoHero` around
  the thumbnail; `actions` = buttons along the bottom (the profile picture's Change / Remove).
- Hero flights: `heroFlight()` / `heroPace()` (`core/widgets/hero_motion.dart`): every photo flight goes straight and
  eased; pass the same one to both Heroes.

## Motion

How the app moves and why (the floating sheet's anchored mask reveal, hero flights and the first-open decode, the
nav bar's spring): [`docs/motion.md`](docs/motion.md).

## Icon and splash

Source: `assets/brand/` (from the website logo, `bukuresipi-astro/public/favicon.svg`): `icon.png` (iOS + legacy
Android), `adaptive.png` (Android adaptive foreground on pandan), `mark.png` (splash). After changing them:
`dart run flutter_launcher_icons && dart run flutter_native_splash:create`. Config is in `pubspec.yaml`.
No flavors yet: every build uses `.env` (production API).

## Share to Bukuresipi

`features/shares`: the OS share sheet (receive_sharing_intent) -> `ShareIntake` (takes the first https link out of
shared text, or the image; ignores our own bukuresipi.com links) -> `POST /api/v1/shares` once signed in (a share made
while signed out waits for sign-in) -> `/share` screen polls `GET /api/v1/shares/:id` until the post is read.
Waiting shares are saved on the phone (`waiting_shares`) and sent when the app opens again. When a sign-in ends, the ones
added during it are dropped with the app's copies of their photos; ones made before sign-in stay for the next sign-in.

- **Android**: done (`SEND` text/plain + image/* filters in AndroidManifest.xml, `singleTask`).
- **iOS**: needs a Share Extension target, which only Xcode + your Apple team can set up. In Xcode (`ios/Runner.xcworkspace`):
  1. File > New > Target > Share Extension, name `Share Extension`, bundle id `com.bukuresipi.ShareExtension`,
     deployment target = Runner's. Do not activate the scheme.
  2. Runner and Share Extension targets > Signing & Capabilities > + App Groups > `group.com.bukuresipi`.
  3. Replace `ios/Share Extension/ShareViewController.swift` with:
     `import receive_sharing_intent` / `class ShareViewController: RSIShareViewController {}`
  4. `ios/Share Extension/Info.plist`: add `AppGroupId` = `$(CUSTOM_GROUP_ID)` and the `NSExtensionActivationRule`
     (links + 1 image) from the receive_sharing_intent README; Runner `Info.plist`: `AppGroupId` and the
     `CFBundleURLTypes` entry `ShareMedia-$(PRODUCT_BUNDLE_IDENTIFIER)`.
  5. Podfile: add the `Share Extension` target (`inherit! :search_paths`), set `CUSTOM_GROUP_ID = group.com.bukuresipi`
     in both targets' build settings, then `cd ios && pod install`.
  Full steps: https://pub.dev/packages/receive_sharing_intent (iOS section).

## Email links

Verify/reset emails link to `https://bukuresipi.com/auth/...` (and `/en/auth/...`). With the app installed these open
the app (Android App Links, iOS Universal Links); otherwise the website page. For this to work the website must serve
`/.well-known/assetlinks.json` (release SHA-256 cert fingerprint, package `com.bukuresipi`) and
`/.well-known/apple-app-site-association` (`<TeamID>.com.bukuresipi`, paths `/auth/*`, `/en/auth/*`).
