# Archived foundation development contract

Historical technical record; see [current architecture](../ARCHITECTURE.md).

# AIOStreams Add-on — development contract

## Decisions

- Product: AIOStreams Add-on; repository: aiostreams-alfred-addon; target bundle: local.alfred.aiostreams-addon; keyword: aio; first target version: 0.1.0-alpha.1.
- Full Jellyfin only. Preserve native Swift/Alfred UI and keyboard-first workflow; replace media backend, identities, playback routing and branding. Do not retain manifest mode in the final product.
- Server UserData is the watch-state authority for this client. Trakt integration stays server-side and must be validated separately.
- Desktop app should be signed into the same server/profile. The initial probe deliberately does not embed server URLs or tokens into deep links.
- Keep secrets in macOS Keychain in the production workflow, partition caches by server and profile. Probe authentication is in memory only. Do not use plain HTTP outside a trusted LAN.

## Implemented in the foundation branch

- Swift DTOs and HTTP client for AuthenticateByName, Items search, Shows episodes, including optional UserData.
- Native item/play link builder, optional source ID and start milliseconds; no raw URL playback.
- CLI probe and offline tests for base path, query encoding, ID validation, deep links and watch/resume decoding.
- No changes yet to the inherited Alfred runtime or artwork assets; no macOS app bundle built.

## Acceptance gates

1. Probe against the actual server: movie/series search, episode IDs, Played state, resume conversion, unknown state on absent UserData.
2. Verify item and play links on the installed Desktop app, cold and warm launch, correct server/profile, actual playback and progress. Search deep link already worked on the user's Mac.
3. Verify PlaybackInfo returns selectable real MediaSource IDs (not placeholders), source ID survives handoff, and native playback updates watched/resume state. Test the Fired Up! duplicate search results and avoid title-based merging.
4. Integrate the Swift client into the inherited UI. Refactor IMDb-only assumptions to opaque Jellyfin IDs. Remove obsolete backend modules/configuration and local history authority. Add Keychain, cache partitions, server catalogs and artwork, resume and Next Up.
5. Rebrand workflow metadata, assets, binary, UI package, messages and bundle identifier, preserve attribution and asset notices. Use a distinct identifier to avoid overwriting the original workflow.
6. Test native Alfred UI across zoom and keyboard states, verify no credentials in package/logs, build on macOS for arm64 and x86_64, then release alpha.

## Source references

- https://github.com/ayala/popped
- https://github.com/Viren070/AIOStreams/blob/main/packages/web/src/lib/app-links.ts
- https://github.com/Viren070/AIOStreams/blob/main/packages/server/src/routes/jellyfin/library.ts
- https://github.com/Viren070/AIOStreams/blob/main/packages/server/src/routes/jellyfin/users.ts
- https://github.com/Viren070/AIOStreams/blob/main/packages/server/src/routes/jellyfin/playback.ts

Server API availability and source IDs may vary with installed release; validate rather than assuming main-branch behavior.

## Live validation — 2026-12-12

- PASS: real HTTPS authentication, search and server-returned IDs/UserData. 17 search results; Fired Up (1997) is unplayed, Fired Up! (2026) is played. No external tracker origin inferred from UserData alone.
- Search also returned an upstream rate-limit diagnostic as a Series item and multiple provider identities for one title. Preserve server identity; do not merge by name or assume all result rows are playable. Diagnostic detection needs a structured server signal or a conservative presentation rule.
- Added opt-in PlaybackInfo listing probe (IsPlayback=false), no direct media URLs or tokens in output. First source may use item ID as an alias, not a pinned version. Only other valid 32-hex IDs generate version-specific links. ErrorCode suppresses links; a clean response alone does not establish source playability or stability.
- Remaining gates: episode marks, cold/warm item/play handoff, source-specific playback, resume and watched write-back, tracker pull/push verification. New probe changes require macOS compile and live test. No server credentials or addresses stored here.

## Live validation — episode and item handoff

- PASS on installed macOS Desktop App: native item deep link opened the intended 2026 series. Search and episode probe compiled and ran on the Mac after the f7402e7 update.
- PASS: server returned 12 episodes, all marked played; all resume positions zero. Both localized title variants returned played in the later search; this suggests shared state but does not prove tracker origin or general deduplication correctness.
- Added read-only UserViews, catalog, seasons, Resume and NextUp methods, optional artwork/description fields and an opt-in --home diagnostic. These endpoints are implemented upstream; the new commit has not yet been compiled/tested on macOS. No authenticated artwork fetcher, UI refactor or branding changes in this commit.
- Direct playback, source-specific playback and progress write-back remain unverified. Preserve server-side identity and avoid deriving a next episode from an already completed season.

## Live validation — play link and probe input

- PASS: play/ID opened the native Desktop version picker for the intended S01E12. Actual stream playback, source-specific handoff and write-back have not yet been verified.
- The source probe failed local ID validation because the pasted input contained a leading tab and trailing escape character. No PlaybackInfo request was made for that ID. The 65bb411 probe compiled on macOS.
- Added direct --sources ITEM_ID and --episodes SERIES_ID shell arguments, strict hex checks before prompting, and whitespace trimming in the Swift ID normalizer. Control characters remain invalid. New changes require local compilation and testing.

## Live validation — source listing and home API

- PASS on macOS: updated probe compiled; PlaybackInfo returned 19 sources, including 18 explicit version IDs and one first-item alias. All advertised DirectPlay true; this does not prove actual playback.
- PASS: UserViews returned 211 views; Resume returned 11 items; NextUp returned 12 items at requested limit; episode CLI returned 12 watched episodes.
- UI must filter catalogs by label/type without merging IDs, lazy-load selected catalog, and avoid watched marks for folders. Use series names for episode rows. Source IDs are ephemeral until tested across client sessions.
- Added isolated native Alfred preview, with Keychain-backed session and Jellyfin-only runtime, native list navigation and item/play links. It does not replace the legacy build yet. macOS build and native toolkit behavior are unverified. No personal server details or source URLs in source.

## Preview 1 live verification

- macOS universal build, import, Keychain setup, Alfred native search and Continue Watching with resume positions confirmed. A version-specific link reached the Desktop playback loading screen; actual video, selected source identity and playback write-back still unverified.
- Preview 2 adds authenticated artwork, credential-stripped CDN redirects, a paged poster grid, watched indicators, source rows and native selector fallback. Catalog directory and episodes remain lists. This is not yet the full inherited poster/hero implementation. No live server/user data stored in source.

## Preview 2 build failure and fix

- Live macOS build at 529acdb failed at JellyfinMediaStream.Type (reserved Swift identifier). Screenshot showed the earlier text-list workflow, not a rendered Preview 2 grid.
- Preview 2.1 escapes the identifier, adds an assertion for decoding Type, runs foundation tests during build, removes stale installer before compilation, verifies the ZIP before atomic publication and displays the version in the footer. No backend or credential changes beyond the model syntax fix. New build has not yet been validated on macOS.

## Preview 2.1 visual validation

- PASS: 6-column poster search, provider artwork, filtered rate-limit notice, 11 resume items with visible positions, 12 Next Up items, 211 catalog directory entries with collection types. No actual playback or source picker result was supplied in this round.
- Visual issues: watched overlay not visible for previously watched titles; resume overlay overlaps artwork rating; episodes with identical series names are hard to distinguish. Preview 2.2 moves these into native text captions, adds production year, handles short resumes and adds a watched count. Cause of missing overlay not confirmed; count will help distinguish UI from server state. New presentation tests are built with the package; no macOS validation yet.

## Preview 2.2 validation and Preview 3

- PASS on macOS: foundation and presentation tests, universal build, search watched captions (two matching title variants), series-to-episode navigation (12/12 watched).
- Preview 3 adds read-only item details and season-specific episode requests, a compact local title hero, season/episode list with optional thumbnails, episode pagination and navigation back to top-level browse. Native movie/episode playback and existing version-specific deep links are retained. No playback write-back or source picker test is established by the screenshots. New code has not yet been compiled/rendered on macOS.

## Preview 3 compile correction

- Mac build of 2972238: Foundation and Presentation tests passed; runtime compile failed at Preview.swift lines 198 and 257 due to missing try on recursive handle() calls. Installer was not published.
- Preview 3.1 adds try at both sites. No other behavioral changes. Full macOS build has not yet been verified.

## Preview 3.2 detail alignment

- Preview 3.1 screenshots establish live series hero, season 12/12 and episode thumbnails, but overlapping top border regions, stretched actions and confusing focus. Use one top region per border; scoped native selection, fixed image dimensions, derived watched artwork.
- Desktop reference: packages/web/src/lib/jellyfin/queries.ts (DETAIL_FIELDS/requestItem), item header/details and components/media/scores.tsx. Adopt same metadata-only query and multi-provider ratings. Detail rows are read-only; no new provider APIs, no new credentials, no stream resolving for detail fetch.
- New code has not been compiled or visually tested on macOS. Remaining visual and keyboard acceptance gates, richer artwork and interactive metadata actions are tracked in preview README.

## Preview 3.3

Preview 3.2 screenshots confirm poster/episode watched badges, corrected hero layout and rich ratings (IMDb, Trakt, TMDB); source picker incorrectly treated provider scrape diagnostics as versions. Align with Desktop's sources.ts (Type=Placeholder) and playback-info.ts (aiostreams.id), preserve native selector fallback, group nonplayable notices after versions, and decode rich source extension. Compact labels, use packaged brand logos and SF Symbols, retain accessibility fallbacks. No actual playback or complete keyboard-focus acceptance established yet. New build and tests require macOS validation.

## Preview 3.4 UI architecture

Desktop Home uses mergeRows(resume, nextUp) with item and series identity dedupe and upNextAt ordering. Preview mirrors this with 24 items from each feed, 12 per page. Season art uses season Primary then series fallback; cast uses People Id/PrimaryImageTag via the existing authenticated artwork cache. Dedicated Info panel and season DataView keep distinct selection scopes; native button image/text overlap is avoided. Runtime build/render still pending.

## Preview 3.4.2 responsiveness

Network-bound navigation previously used async:false, including launch, and blocked on complete sequential artwork batches. Use short begin + async load with latest-request UUID validation; focus is local. Limit Continue feeds, tolerate a failed feed, use a shared artwork deadline and avoid repeated cache sorting. This is a bounded-latency hotfix, not full progressive artwork delivery. Runtime testing pending.

## Preview 3.5 cinematic artwork

Use ImageTags.Logo, BackdropImageTags[0] and parent image tags from existing detail DTO. Authenticated artwork request permits Primary, Logo and Backdrop only, preserves redirect stripping; cache keys separate image kinds, PNG preserves logo alpha, landscape limited to 960px. One bounded batch covers poster, logo, backdrop and seasons, rather than a separate fetch after each group. No artwork requests on keyboard navigation. Keep native selection with tightly sized frame and neutral focus ring. Header background is deliberately limited to hero (not browse or Info) for readability and memory. Layout/runtime acceptance pending.

## Preview 3.6 navigation

Separate detail identity from playable identity: resolve episode SeriesId through metadata-only item query, retain target ID and position for Play/Sources. Catalog picker uses UserViews with category filtering, two-column native DataView and no artwork; no new dependencies. Existing async request guard and artwork budget retained. Runtime validation pending.

## Preview 3.7 progress

AIOStreams server aggregate percentage and playback percentage are distinct by item type. The existing bounded artwork task builds a local progress derivative after base cache lookup, with separate cache keys and pruning. No API fan-out or per-keypress work. Completed state uses 100%; unknown hides progress. Hero main poster stays clean. Runtime validation pending.

## Preview 3.8 UI refinements

Artwork-only completion can display a tick for exact 100% even if Played has not yet propagated; watch state is not written. Never round incomplete progress to 100. Partial progress derivative reserves a dark footer, with v2 cache key, existing pruning and no extra request. Larger 16:9 episode rows and fixed primary action width. Existing episode paging and selection remain unchanged.

## Preview 3.9 split episode browser

The episode list page is the source of truth for selection metadata; a native changed JSON action updates the right pane from row fields, including its cached artwork path. Separate panel avoids competing with the series hero. Explicit selected ID and resume position continue to drive playback, with no new API work on highlight. Source Back retains episode page/selection. No modification to server watch state.

## Preview 3.10 safe selection

Only double-click and Return activate data rows; explicit buttons remain single-click. Episode selected-row JSON action updates the single artwork, rating and detail header without playback or API work. Border header has a single top child with sequential labels. Existing cache and playback paths unchanged.

## Preview 3.11 interaction and artwork

Mouse-down captures selected row UID; changed invalidates it; actioned passes the snapshot to guarded async click dispatch. Return remains direct. Episode preview requests undecorated artwork; row native progress and rating/tick are independent. Root stack uses the already cached hero backdrop with a dark wash, disabled on browse/catalog. No extra metadata requests on highlight.

## Preview 3.12

Native DataView hover + actioned replaces mouse-down click snapshot. Poster mouse action uses browse-click and opens unified detail for playable media. Unwatched count badges use server UserData; watched derivatives reuse original cached images. Last-use timestamps are approximate (one touch per hour). No new server requests on highlight.

## Preview 3.13 click state

Click arm is UI-local and scoped to view and UID. Native actioned snapshots and remembers selection; async Swift gate rejects first activation before authentication. Navigation requests reset the arm. Return retains direct activation.

### Progressive browse artwork

Metadata and cached artwork first; one request-scoped pulse processes missing artwork in four-item batches and patches current DataView UID rows without relayout or autoselect. Existing request marker invalidates stale work. No catalog refresh or cache schema change. Temporary manifest is removed on completion or next navigation.

### Detail initial focus (3.13.1)

The selection and initial click arm are generated from the same UID in the render response for Season Grid and Episode Browser. Focused-click response merges preserve the destination arm. Keyboard moves arm only detail controls; ordinary changed events do not arm a newly clicked row. Browse controls retain the prior policy.

### Series playback target and Back restoration (3.14)

Scoped Next Up including resumable episodes resolves series playback without scanning season episodes. The hero origin remains the selected browse item, distinct from the resolved episode. Season activation passes the playback target as preferred episode; Back restores season or browse UID if still present. No new calls on focus and no direct Trakt writes. Back still reloads data.

### Aired episode semantics

Season totals use AIOStreams aggregate watch percentage and remaining count, never total minus remaining unless the inferred aired count equals total. Future/virtual episodes are read-only in the episode browser. No changes to server watch state.

### Back-only browse snapshots

Cache rendered Search/Catalog pages with existing artwork jobs, keyed by hashed account identity, mode, key and offset. TTL 45 seconds; max 16; explicit browsing bypasses the cache. Back recreates request-scoped artwork jobs and restores original UID through existing selection logic. No raw API payloads, credentials or playback URLs. Continue Watching stays live.

### Detail metadata cache (3.16)

JellyfinNavigationCache persists typed DTO pages, with bounded TTL/entries and private permissions. PreviewDetailCache scopes by hashed server/device/user and permits reads only within detail navigation. New detail entry and successful Desktop handoff invalidate old navigation state. Stale request IDs cannot normally write cache entries. No caching of unscoped Next Up, Resume or PlaybackInfo. No progressive detail artwork yet.

### Progressive detail artwork (3.17)

Cache-only initial hero/episode artwork pass; one request-scoped queue for header, seasons or episodes. Pulse consumes bounded batches and modifies row data by UID without selecting replacement rows. A separate episode refresh pulse reads the current selected previewImage after row replacement. Request ID checks reject obsolete output. Full-season progress is carried into season jobs explicitly. No playback or sync changes.

### Bounded metadata prefetch (3.18)

One-shot Pulse follows browse poster completion, samples the selected movie/series twice 700 ms apart, then optionally fetches only /Items?Ids metadata. Pulse arguments contain variables only. A separate hashed account cache reuses matching item data for up to 8 seconds, without promoting its timestamp. No prefetch of episode lists, source resolution or Continue Watching. Selection events are local, no hover activation or per-keystroke scripts.

### Contextual activation and cached browse backdrop (3.19)

`browse-open` maps Movie outside resume/next to `hero`; explicit `open` continues to mean play/normal open. Browse grid has an independent backdrop layer. Cached backdrop paths use the existing account-scoped artwork cache and a packaged neutral fallback. DataView changed runs only a local JSON update; no additional network or process on selection. The layer is hidden on non-grid renders. Back restores the selected backdrop and the snapshot cache rejects missing image paths.
