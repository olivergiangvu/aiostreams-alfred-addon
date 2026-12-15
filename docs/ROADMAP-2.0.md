# 2.0 roadmap — Native Media Discovery & Playback Companion

Production baseline: v0.1.2; development branch created from main at ec6039ce71985751835a3e06452ee9a3cb038c15. No automatic promotion from this branch.

| Workstream | Milestone | Scope | Acceptance |
| --- | --- | --- | --- |
| WS20-02 | alpha.1 | Source loading and selection poster/logo, cache-first and text fallback; dedicated Copy Link (alpha.1.1) | No extra blocking API calls; cancel and source selection unchanged |
| WS20-03 | alpha.1 | Copy selected Info field and full metadata; preserve original synopsis across display chunks | Keyboard shortcuts, exact text, clipboard feedback, no window close |
| WS20-01 | alpha.2 | Intelligent Continue Watching routing | Remembered valid version resumes; missing/invalid version opens picker; preserve offset; investigate Desktop history before cross-client claims |
| WS20-04 | alpha.3 | Clickable cast, person details, movie/series filmography | Person ID, keyboard/mouse, offset-based pagination, exact Back restoration |
| WS20-05 | alpha.4 | More Like This in title details | Lazy-load Similar API, 12 per page, empty/error state, no regressions |
| Integration | beta/RC | Navigation stack, full performance and compatibility QA | Owner sign-off and verified release artifact before promotion |

## API research
- [Upstream source memory](https://github.com/Viren070/AIOStreams/blob/70fe060fa8fd84dda3947879b26f5303fef05244/packages/web/src/lib/playback/sources.ts): client-side lastVersions; Desktop interoperability not established.
- [Filmography](https://github.com/Viren070/AIOStreams/blob/70fe060fa8fd84dda3947879b26f5303fef05244/packages/server/src/routes/jellyfin/library.ts#L644-L675): Items with PersonIds, StartIndex and Limit. Unresolved credits can make returned pages shorter than the requested limit.
- [Similar](https://github.com/Viren070/AIOStreams/blob/70fe060fa8fd84dda3947879b26f5303fef05244/packages/server/src/routes/jellyfin/library.ts#L1457-L1510): movie/series, max 50 per request, catalog/TMDB/genre fallback.

## Non-regression contract
Preserve bundle ID, Keychain, hotkeys, source selection single click, resume time, snapshot TTL, 12-item pages and two-page Continue Watching artwork lookahead. No prefetch of PlaybackInfo for the entire library. Source/API errors must be distinguishable from empty results. No private endpoints, session tokens or viewing-history screenshots in repository commits. All development installers are CI artifacts, not public stable releases.

## Workflow
Incremental commits on development-2.0; macOS CI validates each push. Owner tests alpha installer, then the next milestone can proceed. Stable main and tags remain unchanged until explicit release approval.

### Alpha.1.1 — Copy stream link
- Copy Link button and ⌘⇧C in Source Selection copy the highlighted version's HTTP(S) stream address (not a Desktop deep link or filename). Info retains copy-all.
- Resolve the exact selected version on demand via PlaybackInfo; use its direct Path where available, else the authenticated Videos stream route. Never silently substitute another version. Copy runs asynchronously and does not start playback.
- Raw paths, headers and tokens never enter the UI payload, display snapshot or logs. Clipboard is marked concealed on a best-effort basis. Links may be private, expire, or require HTTP headers; do not share them publicly.
- QA: test IPTV/HLS and VOD in an external player, copy after filtering, no-result state, stale version, navigation during copy, and Info shortcuts. The toolbar button operates on the highlighted row; arrow keys select without playback.

### Alpha.1.2 — Row-local copy UX
- Supersedes the alpha.1.1 toolbar button with a borderless copy icon at the trailing edge of each source row. Click resolves the cell's own version (`{data:version}`), not the currently selected row.
- Command-C in the source list copies its focused source; the shortcut is scoped to that list so search/filter fields retain normal text copying. Info keeps Command-C for a field and Command-Shift-C for all metadata.
- Preserve row single-click and Return playback. Native Alfred nested-button event isolation requires runtime QA: click an icon in a non-selected row and confirm it copies that row without playback, then test arrow selection, filtering and native text copy. If Alfred also dispatches the parent actioned event, this is a release blocker.

### Alpha.1.3 — Cinematic source visual refinement
- Supersedes the portrait poster layouts of alpha.1 with a logo-first loading overlay and compact source header. The loading overlay uses a landscape backdrop with a dark wash; the source list reuses the existing full-window detail backdrop. Episode/year context remains under the logo; the full text title is the fallback when no logo exists.
- Reuse account-scoped artwork keys, respect the existing Detail Backdrop setting, and fetch only missing logo/backdrop after source list rendering. No new blocking network requests are added to the loading entry path. On a cold artwork cache the loading overlay may remain plain until the source list appears; inherited episode artwork can be hydrated via parent series metadata.
- Keep row-local copy icon, focus-scoped Command-C, Info clipboard, single-click/Return playback and cancellation unchanged. Resume/from-start toggle is deferred to intelligent playback routing rather than changing playback semantics in this visual revision.
- QA: movie/episode logo, no-logo fallback, missing backdrop, cold/warm cache, backdrop preference off, refresh/cancel and rapid navigation, source row copy isolation, Info copy, Continue Watching and source latency. Runtime and Mac layout acceptance required before moving to alpha.2.

### Alpha.1.4 — Source runtime QA fixes
- Owner reported Copy Link not working in alpha.1.3, despite per-row icons rendering and no unintended playback. Copy remains a QA blocker; Info clipboard and ordinary playback passed.
- Simplify the row/keyboard copy action arguments; add safe error categories. Resolve the exact selected stream using a HEAD request to the AIOStreams stream endpoint, without following redirects or forwarding credentials to the provider. Use a fresh PlaybackInfo lookup only if HEAD is unsupported. Copy only to the pasteboard, never to UI payloads or logs. URLs may expire or need extra provider headers.
- On cold artwork cache, schedule a one-shot loading-artwork pulse alongside PlaybackInfo. Late loading artwork updates only the hidden loading overlay, never source list/focus. The existing post-list hydration remains a fallback. Replace the white WebKit spinner with a static native hourglass and waiting text.
- Retest icon and Command-C separately, exact row, clipboard contents, external-player compatibility, cold/warm artwork, cancel, rapid navigation, backdrop setting and previous Info acceptance. Stable main remains unchanged.

### Alpha.2 — Intelligent Continue Watching (first increment)
- Alpha.1.4 targeted QA marked 10/10 in the owner checklist; visual follow-up requested rotating hourglass and a two-overlapping-squares copy glyph matching the native app. CSS hourglass uses a small dark clipped tile (no transparent WebKit assumption) and respects reduced-motion. Runtime confirmation still required.
- Continue Watching Movie/Episode activation (confirmed mouse click, Return and context Play shortcut) resolves sources once. If the exact last explicitly handed-off version is currently offered, send that version and current resume offset to Desktop. Otherwise display the same resolved source list in Alfred, with no arbitrary auto-selection or second PlaybackInfo query. Search/Catalog activation and explicit Sources remain unchanged.
- Remember only version IDs after successful macOS deep-link handoff from Alfred, not proof of successful playback. Local account-scoped history is bounded to 500 entries, 30 days; no signed stream URLs or credentials are stored. No Desktop history import, no filename matching or cross-device/episode inference. A version outside the backend's offered list is treated as unverified and requires manual selection.
- Confirmed poster mouse activation uses guarded prepare/load so the cinematic loading overlay appears before network resolution; first selection retains existing two-click browse policy.
- QA: first-time/Trakt-only progress opens picker, no source opens empty/retry UI, remembered offered version resumes with offset, missing version opens picker, explicit Sources always opens picker, new episode does not inherit previous episode source, cancel and Back restore navigation, icon/keyboard copying and Info remain unchanged. Source list validation may take backend latency even on remembered items. Resume/from-start toggle and Desktop source-history integration remain follow-up research, not included in this increment.

### Alpha.2 acceptance — 2026-12-15
Owner confirmed 12/12 runtime checks: animated hourglass, no white indicator, copy glyph and both copy actions, missing/remembered/stale source routing, resume offset, episode isolation, explicit Sources and cancellation/Back. CI run 49514137328 completed successfully after the context-key validation fix (02ac284). Desktop source-history interoperability and Resume/From Start remain follow-ups.

### Alpha.3 — People discovery
- Native five-credit cast dataview on Info: mouse activation or focused Return opens Filmography. Arrow keys and Tab connect cast and metadata zones; Info copy behavior is retained.
- Authenticated PersonIds API with All/Movies/Shows filters, newest-first ordering and 12-credit page windows. Use TotalRecordCount and requested offset, not number of resolved items, to enable the next page. Person profile is on demand via Profile / Option-4, with copyable biography, dates, birthplace and allowlisted external reference URLs when available.
- Reuse the existing poster grid, progressive visible artwork and existing detail screen. Back restores origin title/cast and previous browse mode/key/offset; nested person discovery is bounded at six levels. No new blocking request in regular browsing. Filmography does not yet proactively fetch future metadata pages (the two-page Continue Watching lookahead is unchanged).
- Added mock API and presentation tests, and updated shortcut/layout validation. Runtime QA remains required, especially cast action events, nested Back, partial/empty credit pages, profile availability and focus. Keep stable main unchanged.

### Alpha.3.1 — Detail rating rail refinement
Owner noted the five-rating limit produced a +1 despite ample horizontal space. Movie/Series Details now fit up to twelve native rating slots using measured label widths and a conservative 690pt budget. All usual provider badges are displayed when they fit, in original order, with full-name tooltips. Exceptional overflow uses “More in Info” rather than a numeric +N; Info exposes the complete copyable provider list. Keep the header height, synopsis, action row and compact poster artwork unchanged. No additional API request. QA: six/nine ratings, text-only providers, title with fewer/no ratings, large provider list and Info copy.

### Alpha.3 acceptance and Alpha.3.2 Info/Profile refinement — 2026-12-15
Owner confirmed all 15 Alpha.3 functional checks, including cast, filters, pagination, profile clipboard, nested Back and playback regression. Visual/focus refinements remain open. Replace fixed-height character chunks with one logical row per field and a native read-only scrollable text reader; preserve exact original field clipboard contents and Copy All. Synopsis is selected first, Biography opens first in profile. Use compact circular portraits with up to eight Cast and eight Crew cards per rail; show available/total count when truncated, and include all returned credits in Copy All. Crew credits with valid IDs use the same filmography API. Person profile uses a horizontal compact header instead of a cast-grid tile. Keyboard graph: Search ↔ Cast ↔ Crew ↔ Fields ↔ Reader, skipping absent rails, with Up at the first field returning to the previous rail, Right opening reader, Left returning to fields, Tab/Shift-Tab cycling. Explicit transitions deselect inactive lists and set one focus target. Back restores cast or crew selection. Runtime QA required for native responder/selection behavior, dynamic header resizing, reader scrolling and long text copy; no claim of full cast/crew browsing yet. Stable main remains unchanged. Next milestone: More Like This after refinement acceptance.

### Alpha.3.3 — Single-key Tab cycle
Owner requested simpler focus switching without requiring Shift-Tab. Info cycles Search → Cast → Crew → Metadata Fields → Reader → Search; Profile cycles Search → Fields → Reader → Search. Absent rails are skipped. Tab is explicit and wraps from every visible zone; arrow navigation remains directional and independent of cycling. Shift-Tab remains an optional reverse shortcut where already supported, not part of the required workflow or footer hints. Other screens keep their existing shortcuts. Added static binding and complete-cycle tests. Runtime verification still required.

### Alpha.3.4 — Credit clipping and profile-first navigation
Owner screenshot showed clipped names/roles in both credit rails and requested Bio/Profile before Filmography. Separate the profile and credit header into overlapping alternatives, not a shared vertical inline layout; credit header reserves 110pt per visible rail, 88pt per card, with fixed portrait/name/role regions. Absent rails allocate zero height. Cast/Crew activation opens Person Profile; toolbar Filmography / Option-4 opens credits, and Back from Filmography returns to profile, then Back to the original title Info with cast/crew selection restored. Profile remains available even if the person endpoint has no usable metadata. Explicit Profile action on a filmography grid preserves offset and selected title on re-entry; Back from grid preserves offset (not selected title). Keep Tab cycle and all previously accepted copy/playback behavior. QA pending for layout, toolbar action, nested Back and no-person-metadata fallback. No change to stable main.

### Alpha.3.5 — Season discovery and profile focus
Owner Alpha.3.4 QA: 7/9 passed; spacing and Tab cycle not verified. Correct season artwork lookup by trying each season ID even if its image tag equals the series tag. Cache-only lookup does not mask an uncached season with the series poster; progressive hydration may fall back to the series image after a failed own-image request. Season grid now pages six at a time with range/total, footer arrows and Command-Left/Right; Back from episodes uses the selected season to locate its page. Preserve the original episode playback context on page changes. Person Profile portrait is a single selectable actionable cell, default focused; Return/click opens Filmography, with Option-4 and existing button retained. Search focus context is packed to preserve empty optional values, and focus updates request exactly one active responder. QA remains necessary for actual season art availability, page boundaries, native Tab from Search, portrait activation, and spacing. Stable main unchanged.
