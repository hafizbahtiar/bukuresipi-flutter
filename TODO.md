# Project TODO

Static review of the Flutter client, 2026-12-02. Priorities reflect likely user impact and security exposure.
Updated 2026-12-14 after the link-share review (design: `docs/design/shares/2026-12-14-universal-link-reader.md`).
Security issues are tracked in [VULNERABILITIES.md](VULNERABILITIES.md); the API's are in
`../bukuresipi-hono/VULNERABILITIES.md`.

## Memory optimization — Batch 1 (2026-12-15)

- [x] Bound avatar, recipe, place, share and Hero preview caches by bytes and entry count.
- [x] Trim memory when hidden, paused, under pressure or changing accounts. Preserve disk cache and visible images.
- [x] Dispose native map avatar resources and verify image loading and Hero regressions.
- [ ] Profile on Android and review Android vitals P90 before claiming compliance.

## Memory optimization — Batch 2 (2026-12-15)

- [x] Size receipt, catalogue, notification and owner preview decodes to layout and pixel density.
- [x] Preserve original photos for OCR, uploads, zoom and editing. Check phone and tablet layouts.

## Memory profiling — Batch 3 (2026-12-15)

- [x] Add the offline [Android memory probe](docs/design/memory/2026-12-15-android.md) and CSV validation tests.
- [ ] Run the probe twice from cold start and compare cache retention. Deferred by owner.
- [ ] Measure map, WebView, repeated navigation and background retention on Android including low RAM.
- [ ] Compare release memory and bitmap daily P90 in Android vitals over seven days.

## Memory optimization — independent audit (2026-12-15)

Static review of Batches 1–3 plus a retention sweep. Analyzer and every test pass. Nothing was run on Android.

- [x] Catalogue tiles decoded only the tile width. Under `BoxFit.cover` a wide brand logo was upscaled about 3× and
  blurred. `CoverResizeImage` (`photo_preview.dart`) now decodes just enough to cover the box, without upscaling.
- [x] Receipt, notification and owner-message previews blanked while they re-decoded at a new pane width (rotation,
  split-screen, unfolding). They now use `gaplessPlayback`.
- [x] `sample_memory.py` skipped malformed or truncated `BR_PROBE` lines. It now rejects them.
- [x] Background samples could not detect Android's cached-app freezer. The probe now logs `pausedMs` (monotonic) and
  the parser rejects late samples.
- [ ] Old-account fetch can finish after sign-out's disk wipe and write a private photo file back to the disk cache
  (`diskCached` writes unawaited). It is never shown by memory cache. Consider a generation check in `diskCached`.
- [ ] Long-receipt preview is capped at 2048 px tall (fit). A 1:5 receipt decodes about 410 px wide and is upscaled
  in a full-width box. Decide between sharpness and memory after device profiling.
- [ ] The fullscreen viewer and Hero decode the original photo at full size (needed for zoom). A 12 MP photo is about
  48 MB decoded. Measure on a low-RAM phone.
- [ ] Home's `IndexedStack` keeps the map and hidden tabs mounted once opened. Their live images survive a trim.

## High priority

- [x] **P1 — Fix shared-link extraction.** Not a bug (2026-12-07): `firstLink` is a raw string, so `\s` is whitespace; `share_intake_test.dart` covers it. In `lib/features/shares/presentation/share_intake.dart:72-75`, the raw regex uses `\\s` inside a character class, which makes lowercase `s` a stop character. For example, an Instagram URL is cut at `https://www.in`. The existing `share_intake_test.dart` Instagram case should catch this; confirm the CI failure and add coverage for lowercase `s` in both hosts and paths.
- [x] **API — Validate URLs received from the OS share sheet.** Verified 2026-12-14 in the API: `parseShareUrl` / `isPublicHttps` (`bukuresipi-hono/src/features/shares/url.ts`) accept only https on a public DNS name, with no credentials, and `get()` re-checks every redirect (`readers.ts`). The app forwards the first https link; only `phoneReadSite` hosts are opened on the phone. Remaining server-side fetch work is tracked in the API's VULNERABILITIES.md (V-API-05).

## Link sharing (2026-12-14 review)

- [ ] **P1 — Review Google Play Data safety and the privacy policy** for captions read on the phone, shared text and screenshots sent to the API and its AI provider (V-APP-02). Before manual captions ship.
- [ ] **P2 — Manual caption recovery.** A failed or unreadable link row offers "Add caption": `showBaseSheet(floating: false)`, the user sees and edits exactly what is sent, one `PUT /shares/:id/caption`, drafts cleared on dismissal, sign-out and account switch. Moved before new map and social providers in the roadmap.
- [ ] **P2 — Send `phoneRead: true` on link POST and retry** once the API accepts it (only when the bundled policy accepts the URL), so new phone-read hosts never make old apps wait.
- [ ] **P3 — Show the source by host name** for unknown links (no path, query or credentials), from the API's `source` field once it exists.
- [x] "Try again" re-reads the caption on the phone (2026-12-14, `recent_shares.dart`).
- [x] Instagram is read on the phone; sign-in, challenge and consent pages are skipped (2026-12-14).
- [x] Progress label counts tries per round and shows "waiting for caption" and "busy" states; "Try again" hidden when the API says no runs are left (`canRetry`) (2026-12-14).
- [x] A caption that fails to send is sent again after 5, 15 and 30 s; stopped on sign-out or dispose (2026-12-14).
- [ ] Verify Android WebView isolation across reads, sign-out and account switches on a phone.
- [ ] Check public TikTok, Instagram, Facebook and Threads captions in incognito with DOM storage disabled.
- [ ] Confirm real Maps destination and viewport link shapes with the deployed Worker.

## Fixed · 2026-12-14

Independently verified 2026-12-14: analyzer clean, 320 tests (shares, places, home), then 61 share tests after the
corrections. Device checks above are still open.


- [x] Harden the hidden WebView and clear state on sign-out or account switch (V-APP-01).
- [x] Pin the phone host and sign-in fixture SHA-256 in both repos.
- [x] Allow pending removal, hide it during processing and quietly refresh on a 404.
- [x] R4 (2026-12-14): a removed share stays hidden when an older poll lands after the removal
  (`recent_shares.dart` keeps the session's removed ids; cleared on sign-out or account switch; not on a failed
  removal or a 404 claim). Tests: stale and overlapping polls, failed removal, 404, `clear()`, old-account removal.
- [x] Remove tests (2026-12-14): Cancel sends nothing, a failed removal shows the error and stays retryable, a plain
  pending share (no quota wait) is removable; 320 and 1280 px at text scale 1.6. Backend follow-ups: see
  `bukuresipi-hono/TODO.md`.

## Security and reliability follow-up

- [ ] **P1 — Verify API authorization for private and owner operations.** `lib/core/router/app_router.dart:93-95` hides owner pages in the client, but this does not establish server-side authorization. 2026-12-14: the share routes were checked (every query is scoped to the caller; owner routes use `requireRole('owner')`). Still to audit: family membership, save visibility, receipts and the other owner routes.
- [x] **P2 — Constrain caption-reader redirects.** Done 2026-12-07: `WebViewCaptionReader.mayLoad`. `lib/features/shares/data/webview_caption_reader.dart:75-80` permits navigation to any HTTPS host. Restrict redirects to the expected provider host set (including only necessary short-link hosts); the polling code's same-provider check stops extraction but does not stop the WebView from loading another HTTPS page.
- [x] **P2 — Recover from corrupt cached profile data.** Done 2026-12-07: `cachedUser` drops an unreadable entry. `AuthRepositoryImpl.cachedUser` (`lib/features/auth/data/auth_repository_impl.dart:27-32`) decodes and casts preferences without a guard, and `AuthController.restore` reads it before its `try` block (`lib/features/auth/presentation/auth_controller.dart:28-33`). A malformed or incompatible cached profile can leave launch restoration failed. Catch decode/schema errors, remove the bad cache entry, and continue with the session/API path.
- [ ] **P2 — Add dependency advisory scanning.** Review `pubspec.lock` against current Dart/Flutter advisories and add a lockfile scan to CI. `flutter_inappwebview` is pinned to `6.2.0-beta.3` (platform interface `1.4.0-beta.3`); assess its release status and known advisories before relying on it for the hidden WebView flow. No live CVE/advisory scan was run.
- [ ] **P2 — Finish iOS share-sheet support.** `README.md` documents that the iOS Share Extension target is not configured. Add the extension, App Group, and URL handoff, then verify shared links and images on a physical iOS device.
- [x] **P3 — Redact incoming-share debug logs.** Checked 2026-12-14: `share_intake.dart` logs only the kind, counts and error codes, never the text or URL.
- [ ] **P3 — Share rows in debug logs.** `share_repository_impl.dart:77, 145` log the whole row (`logJson`) when it can't be parsed, and rows now carry the share's `url`. Debug builds only (`log.dart:7`); drop `url` from the logged row.

## Review notes

- No obvious private credential was found in the checked tracked configuration. `.env` is absent; `.env.example` contains the public API address and an empty Google client ID. Android disables backup, and no custom cleartext or iOS ATS exception was found in the reviewed app configuration.
- This was a static review. Tests, analyzer, builds, runtime flows, backend authorization, and third-party dependency advisories were not executed or independently verified, except where an item says otherwise.
