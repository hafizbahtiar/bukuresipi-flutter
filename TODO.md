# Project TODO

Static review of the Flutter client, 2026-12-02. Priorities reflect likely user impact and security exposure.

## High priority

- [x] **P1 — Fix shared-link extraction.** Not a bug (2026-12-07): `firstLink` is a raw string, so `\s` is whitespace; `share_intake_test.dart` covers it. In `lib/features/shares/presentation/share_intake.dart:72-75`, the raw regex uses `\\s` inside a character class, which makes lowercase `s` a stop character. For example, an Instagram URL is cut at `https://www.in`. The existing `share_intake_test.dart` Instagram case should catch this; confirm the CI failure and add coverage for lowercase `s` in both hosts and paths.
- [ ] **API — Validate URLs received from the OS share sheet** (moved to `../bukuresipi-hono`: the app only forwards the link; only `phoneReadSite` hosts are opened on the phone). `IncomingKind.url` in `share_intake.dart:124-140` only excludes Bukuresipi's own hosts; it can enqueue any scheme or host and send it to the API. Require an HTTPS URL with a non-empty host and supported provider before submission. Independently confirm the API restricts URL fetching to prevent server-side request forgery; a client check is not a server security boundary.

## Security and reliability follow-up

- [ ] **P1 — Verify API authorization for private and owner operations.** `lib/core/router/app_router.dart:93-95` hides owner pages in the client, but this does not establish server-side authorization. Audit the API routes for role checks, object ownership, family membership, save visibility, and receipt/share access. The API repository is outside this workspace, so this review could not verify those controls.
- [x] **P2 — Constrain caption-reader redirects.** Done 2026-12-07: `WebViewCaptionReader.mayLoad`. `lib/features/shares/data/webview_caption_reader.dart:75-80` permits navigation to any HTTPS host. Restrict redirects to the expected provider host set (including only necessary short-link hosts); the polling code's same-provider check stops extraction but does not stop the WebView from loading another HTTPS page.
- [x] **P2 — Recover from corrupt cached profile data.** Done 2026-12-07: `cachedUser` drops an unreadable entry. `AuthRepositoryImpl.cachedUser` (`lib/features/auth/data/auth_repository_impl.dart:27-32`) decodes and casts preferences without a guard, and `AuthController.restore` reads it before its `try` block (`lib/features/auth/presentation/auth_controller.dart:28-33`). A malformed or incompatible cached profile can leave launch restoration failed. Catch decode/schema errors, remove the bad cache entry, and continue with the session/API path.
- [ ] **P2 — Add dependency advisory scanning.** Review `pubspec.lock` against current Dart/Flutter advisories and add a lockfile scan to CI. `flutter_inappwebview` is currently pinned to `6.2.0-beta.3`; assess its release status and known advisories before relying on it for the hidden WebView flow. No live CVE/advisory scan was run during this review.
- [ ] **P2 — Finish iOS share-sheet support.** `README.md` documents that the iOS Share Extension target is not configured. Add the extension, App Group, and URL handoff, then verify shared links and images on a physical iOS device.
- [ ] **P3 — Redact incoming-share debug logs.** `ShareIntake._accept` logs raw incoming text/URLs (`share_intake.dart:123, 134, 138`). Logs are debug-only, but shared text and URL query strings can contain private content or link tokens. Log only kind and a redacted host.

## Review notes

- No obvious private credential was found in the checked tracked configuration. `.env` is absent; `.env.example` contains the public API address and an empty Google client ID. Android disables backup, and no custom cleartext or iOS ATS exception was found in the reviewed app configuration.
- This was a static review. Tests, analyzer, builds, runtime flows, backend authorization, and third-party dependency advisories were not executed or independently verified.
