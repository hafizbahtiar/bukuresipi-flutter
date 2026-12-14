# Universal link reader · Flutter experience

14 December 2026 · Batch 0 items 1–9 done locally · Live checks pending · Later batches proposed · All devices · [Existing share layouts](2026-12-13-all-devices.md)

The authoritative proposed contract and rollout live in bukuresipi-hono at `docs/superpowers/specs/2026-12-14-universal-link-reader-design.md`. Keep the existing share page, book rows and screenshot flow. No new navigation destination.

## Batch 0 and release order

| Batch | Scope |
| --- | --- |
| 0 | Done locally. Current readers only. Isolation, cleanup, policy parity and the backend security and budget gates. |
| 1 | Provider registry and URL identity. |
| 2 | Generic public web content and verified source labels. |
| 3 | Manual caption and shared-text recovery after privacy-policy and Google Play Data safety review. |
| 4 | Optional phoneRead flag and persisted server decision. |
| 5 | Map provider additions after destination and food checks. |
| 6 | Additional social providers, enabled independently. |

**Remove pending shares.** Include quota waits. Use the same confirmation as failed shares. Processing rows hide Remove. If a claim wins the race and DELETE returns 404, refresh quietly.

**Mandatory isolation.** Each headless reader uses incognito with cache, DOM storage, third-party cookies, file access and content access disabled. Keep the media gesture requirement, blocked network images, navigation checks and default permission and location denials. No native JavaScript handlers. Android plugin 1.2.0-beta.3 clears app-wide WebView cookies at the start of each incognito read. Cookies set during the read remain in the Android store until the next read or sign-out/account-switch cleanup. The current app has one WebView use. Review shared-store effects before adding another.

On logout or direct account change invalidate old work immediately. Queue cookie and WebStorage deletion after the active view disposes and before a new read. Match the backend phone and login paths against the identical JSON fixture and pin the same SHA-256 in both tests. Verify session separation, storage cleanup and public caption availability on a physical Android phone. A settings test cannot prove native isolation.

## What the user sees

**A recipe from an unfamiliar website.** A person shares an article from the browser. Acknowledge it immediately, display the verified hostname and let them return to the book. When the server finds a recipe, show the existing recipe result with a source link. Missing steps stay missing. A site title alone cannot become a recipe.

**A Lemon8 post with text.** Submit the first eligible HTTPS link. Keep the remaining prose locally for this action. If the page offers enough evidence, discard the draft. If the read fails, offer an editable caption only when the share is eligible. The user sees exactly what will be sent. A new social app follows the same flow even when Bukuresipi has no provider-specific support.

**A place on a map.** A confidently matched food outlet opens its existing place or branch result. When the link names a brand with several outlets, offer a food-only search with a preview of the name or area. Never assume the closest branch. A police station cannot be saved as a food place. A pin without food evidence needs a selection. Reuse the existing map search and save flow.

## Screen states

| State | Bahasa Melayu | English | Action |
| --- | --- | --- | --- |
| Accepted | Pautan diterima | Link received | Leave the share page immediately |
| Public page | Membaca laman {host}… | Reading {host}… | Continue in background |
| Phone pending | Menunggu kapsyen daripada telefon anda | Waiting for the caption from your phone | Offer Buang / Remove only while pending |
| Quota | Sistem sedang sibuk. Kami akan cuba lagi secara automatik. | Busy right now. We’ll retry automatically. | No retry count |
| Ambiguous food outlet | Pilih cawangan yang betul | Choose the right branch | Open food search after confirmation |
| Non-food | Tempat ini bukan tempat makan. | This isn’t a food venue. | Dismiss or search manually |
| Insufficient public text | Kami tidak dapat membaca kandungan pautan ini. | We couldn’t read the content of this link. | Add caption, retry or send screenshot as eligible |
| Exhausted | Kami masih tidak dapat membaca perkongsian ini selepas beberapa percubaan. | We couldn’t read this share after several attempts. | Screenshot or remove |
| Successfully read, unrelated | Tiada resipi atau tempat makan ditemui. | No recipe or food venue found. | Dismiss |

Use existing localisation keys where possible. Add any new copy in both ARB files, with typed placeholders, then run `flutter gen-l10n`. Confirmed platform names come from the registry. For unknown sources use the normalised hostname without credentials, path, query or fragment. Never display a page-supplied brand as trusted identity. Fall back to the generic link label if the host is unavailable. Use a generic link or location icon for unknown providers.

### Book and share page

- Use the same source label and state mapping in both surfaces. Keep existing grouping, highlighter, success navigation and refresh behaviour. Polls cannot open a WebView, sheet or page. Returning to the book must not submit the link again.
- Show a numeric retry label only for an active, unambiguous attempt. Zero, quota, queued work and phone waits have no numeric label. Preserve per-round counters for screenshots and ordinary links. If multiple phone waits make the actual count unknowable, use the reading label. Never infer a paid AI run from a poll.
- Respect server `canRetry` including legacy recipe gaps. Absent means the existing compatibility default. Disable repeated actions until completion. On a stale refusal, refresh the row once. A completed item, unrelated content, exhausted share or non-food result never invites another automatic read.
- Keep one primary recovery action. Put lower-priority choices in `showActionSheet`. A replacement screenshot is a new share with its own daily allowance. Keep the old row until the replacement is accepted. Never offer manual link captions for screenshot rows.

### Add caption

Before release, review the privacy policy and Google Play Data safety disclosures for shared text, recipients including external AI processing, retention, deletion and consent. Publish required changes before enabling uploads. Manual editing remains proposed.

Only offer this on a failed or unreadable URL row with runs left. Use `showBaseSheet(floating: false)` with the existing form styling. No text field in a dialog.

~~~text
Tambah kapsyen                              ×
lemon8-app.com

┌──────────────────────────────────────────┐
│ Ayam gepuk di Seksyen 7, Shah Alam…     │
└──────────────────────────────────────────┘
                                  35 / 4000
Semak teks ini sebelum menghantarnya.

[Batal]                       [Hantar kapsyen]
~~~

Show a live character count using the same length semantics as the API. Require 1–4,000 trimmed characters. Clear link fragments, tracking boilerplate and detected secrets before suggesting text. If unsure, start empty. Never paste clipboard contents automatically. Cancel performs no write. Confirm sends one verified PUT to the existing caption endpoint, then refreshes the row. Never also POST retry. Preserve edits on a recoverable submission error while the sheet is open. Clear private drafts on success, dismissal of the source, logout, account switch or process death. A cold start can still offer an empty editor.

## Client integration

| File under lib/features/shares | Responsibility |
| --- | --- |
| [presentation/share_intake.dart](../../../lib/features/shares/presentation/share_intake.dart) | Extract one HTTPS URL, ignore Bukuresipi account links, keep an optional local draft associated with this action, submit immediately and schedule a permitted phone read. |
| [domain/share.dart](../../../lib/features/shares/domain/share.dart) | Optional provider, label and recovery reason. Keep status and legacy platform decoding. |
| [data/share_repository_impl.dart](../../../lib/features/shares/data/share_repository_impl.dart) | In Batch 4 send optional `phoneRead: true` for eligible links on POST and retry. Decode responses consistently. Extend the domain repository result types and test fakes alongside the implementation. |
| [domain/caption_reader.dart](../../../lib/features/shares/domain/caption_reader.dart) | Keep an immutable host/path policy and local script selection. Retain the legacy four-site fallback. |
| [data/webview_caption_reader.dart](../../../lib/features/shares/data/webview_caption_reader.dart) | Execute bundled strategies only. Validate navigation, redirects and final host. Reject sign-in walls. Never accept scripts from a response. |
| [presentation/recent_shares.dart](../../../lib/features/shares/presentation/recent_shares.dart) | Coalesce duplicate taps, retry the stored URL once and stop delayed work on clear or dispose. |
| [presentation/widgets/share_reading.dart](../../../lib/features/shares/presentation/widgets/share_reading.dart) | Shared labels, eligibility, progress and recovery actions. |
| [presentation/share_page.dart](../../../lib/features/shares/presentation/share_page.dart) | Immediate acknowledgement, result and recovery. Keep dependencies composed in main.dart. |

### Compatibility and lifecycle

| Client and API | Decision |
| --- | --- |
| Old client, new API | Preserve existing fields. No new phone dependency. Old Instagram shares may wait about two minutes when no caption arrives. Keep MIN_APP_VERSION unchanged. |
| New client, old API | Use the current four-site policy. An old retry response can use the recent row URL. No URL means skip the read. |
| New client, new API | Send the phoneRead boolean only for a known decision. False skips phone work. Omission keeps the legacy rule. Defer strategy IDs until a second negotiated strategy exists. A server label cannot grant navigation rights. |
| Already done or screenshot | Skip the phone reader regardless of metadata. |

Use one WebView at a time across new shares and book retries. Keep the existing 12 s read timeout and separate delivery backoff of 5, 15 and 30 s for network failures, rate limiting and 5xx. Other client errors stop delivery. A slow upload never holds the next browser read. Check session generation before a queued read, after awaits and before each network retry. Ignore late completions. A process killed during a read falls back to the server and eventual recovery. Do not promise a background browser will finish.

## Layout and release checks

- At 320 px and on folded covers, wrap long hostnames, move secondary actions to the menu and keep the editor and submit button above the keyboard. Preserve notebook margins. Check large text and both languages.
- At tablet, unfolded and tri-fold widths, follow the existing readable column and panel rules. Keep the active editor on one side of a hinge. Rotation, folding or resizing preserves edits, progress and a single submission.
- Use descriptive semantics for source, status and actions. Announce state changes once. Exclude decorative loading marks. Test screen-reader focus when the sheet opens, fails and closes.
- Unit tests cover old/new response combinations, missing URL, hostile display name, rejected redirects, mixed shared text, multiple links, unknown host, stopped sessions and retry coalescing. Widget tests cover every state above, manual caption cancellation and refusal, re-entry and screenshot replacement.
- Run `flutter analyze lib/features/shares test/features/shares` and `flutter test test/features/shares test/features/places test/features/home`. Repeat affected widget tests with `--dart-define=TEST_SIZE=320x840` and `--dart-define=TEST_SIZE=1280x800`. Review temporary goldens and remove them.
- Test real Android shares from browser, social and map apps before advertising support. Confirm link-only, text-plus-link, public, unavailable and signed-out cases. Redact all personal data. Native iOS share-extension delivery and non-HTTPS scheme handling are separate work.
