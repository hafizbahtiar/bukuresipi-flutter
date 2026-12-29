# Vulnerabilities

Known security and privacy issues in the Flutter app, with status. The API's list is
`../bukuresipi-hono/VULNERABILITIES.md`; work items are in [TODO.md](TODO.md).

Severity: P0 blocks a release, P1 fix before the affected feature ships, P2 fix during that work, P3 improvement.
"Open" means not fixed in the code as of the date given. Never put secrets, personal data or exploit steps here.

## Open

- [ ] On Android hardware verify WebView isolation across reads and users, and public TikTok, Instagram,
  Facebook and Threads captions in incognito without DOM storage. Check real Maps links with the Worker.

### V-APP-02 · P1 · Disclosures for user text sent to AI

- **Found:** 2026-12-14.
- **What:** captions read on the phone, screenshots and (planned) manual captions go to the API and on to an outside
  AI provider. Google Play Data safety and the privacy policy may not describe this.
- **Fix:** review Data safety ("App activity: other user-generated content", "Photos") and the privacy policy before
  manual captions ship. Not a legal conclusion.

### V-APP-03 · P2 · Beta WebView plugin

- **Found:** 2026-12-02, restated 2026-12-14.
- **What:** `flutter_inappwebview 6.2.0-beta.3` runs untrusted pages. No advisory scan has been run.
- **Fix:** add a lockfile advisory scan to CI; move to a stable release when one supports the app's SDK.

### V-APP-04 · P3 · Share rows in debug logs

- **Found:** 2026-12-14.
- **Where:** `lib/features/shares/data/share_repository_impl.dart:77, 145`.
- **What:** a share row that fails to parse is logged whole, and rows now include the shared `url`. Debug builds
  only (`lib/core/utils/log.dart:7`).
- **Fix:** leave `url` out of the logged row.

## Accepted residual risks (2026-12-14 verification)

- **Cookies between reads.** The plugin's incognito clears Android's app-wide cookie store when a read starts, not
  when it ends. Cookies a TikTok or Meta page sets stay on disk until the next read or sign-out cleanup. The WebView
  never signs in, so these are anonymous site cookies. Re-check before adding any other WebView to the app.
- **Reads may get worse with isolation.** No DOM storage and incognito could stop some caption pages from rendering.
  The captions come from server-rendered meta and JSON, so this is expected to hold, but only a device check proves
  it (open item above).
- **A caption request in flight during an account switch** was sent with the old account's token and share id, so
  the API answers for the old account or 404; it is never stored on the new account's share.

## Fixed

- **2026-12-29 · Waiting shares sent as the next account.** A link or photo still waiting at sign-out went out as
  whoever signed in next. Shares added while signed in are now dropped when that sign-in ends, with the app's own photo
  copies (`share_intake.dart` `_dropMine`, `deleteSharedCopy`). Shares made before sign-in stay on purpose. The waiting
  list is saved in the app's private preferences (links and photo paths; no backup) and removed at sign-out.
- **2026-12-14 · V-APP-01 · Hidden WebView.** Incognito clears app-wide Android WebView cookies at startup.
  New cookies remain until the next read or session cleanup. Cache, DOM storage, third-party cookies, file
  and content access disabled. Sign-out and account changes queue cleanup after the active read.

- **2026-12-14 · Caption read on retry.** The book's "Try again" re-reads the caption, so a retry can no longer only
  wait and fail (`recent_shares.dart`).
- **2026-12-14 · Sign-in pages read as captions.** The WebView skips sign-in, challenge and consent pages, including
  by `og:url` (`webview_caption_reader.dart:46, 56`).
- **2026-12-14 · Caption work after sign-out.** Caption reads and re-sends stop on sign-out, account change or
  dispose (`share_intake.dart` `sendPhoneCaption`, `active`).
- **2026-12-14 · Incoming-share logs.** Only the kind, counts and error codes are logged, never shared text or URLs
  (`share_intake.dart`).
- **2026-12-07 · WebView redirects.** The hidden page loads only https pages of the phone-read sites
  (`WebViewCaptionReader.mayLoad`).
