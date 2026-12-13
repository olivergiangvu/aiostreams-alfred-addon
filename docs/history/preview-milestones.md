# Archived preview development notes

Historical snapshot at Beta 1. These notes are not current installation instructions.

# Native Alfred UI preview and beta

**Current candidate: 0.1.0-beta.1.** See [beta release notes](../BETA-0.1.0.md) for current behavior. The preview milestones below are historical; their limitations do not necessarily apply to the beta. Clear Source Filter now uses Cmd+Option+F, not Cmd+Shift+F. Existing installations retain the `aiop` keyword and bundle identifier.

This is a separate, installable integration slice in development, not the final rebrand.
It deliberately does not compile or use the inherited manifest/Nuvio runtime.
It reuses native Alfred UI layout helpers from Popped (attribution retained).

## Build and configure on macOS

```sh
python3 preview/build.py
bash preview/setup.sh
open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Invoke `aiop Fired Up` in Alfred. The preview uses a distinct bundle ID and keyword,
so Popped remains installed and unchanged. The Keychain stores one server/profile
session; the Desktop app must be signed into the same server/profile. macOS may
ask to allow the separately installed workflow executable to access the Keychain.
Do not share the token or password. Run setup again to change the account.
To remove the local session: `.build/aio-preview/aio-preview disconnect`.

Search uses the query or Search button. Catalogs filters the list using the search
field (clear it for all views). Continue Watching and Next Up are server queries.
Return on a series opens its episodes; Return on a movie/episode sends a native
play link. Open Details sends the item link. Catalogs open on demand.

Limitations: native list UI smoke test rather than the final poster grid;
first page only (60 titles, 100 episodes); synchronous explicit actions;
no artwork fetch/cache, source-specific picker, catalog favorites, watched writes,
multi-account management or production icon yet. No credentials in workflow config.
Native UI behavior and Keychain access need validation on macOS/Alfred 6.
Version-specific playback remains a separate live test.

## Preview 2

Poster grid (12 items per page for search/catalog), previous/next page, watched badges, resume text, native source picker with Desktop fallback. Catalog directory and episode list remain list views. Posters are fetched on demand and stored as downsampled JPEGs in the per-server/profile macOS cache, with seven-day expiry and 300-file cap. First image load can be slower; requests are bounded to four concurrent fetches. CDN redirects are HTTPS-only and stripped of auth headers. Known rate-limit diagnostic rows are excluded conservatively; other provider errors may still appear. Use the same keyword and Keychain session; if macOS prompts after rebuilding, allow the new signed executable or rerun setup. This version has not yet been built or rendered on macOS.

## Preview 2.1 — build fix

The first Preview 2 build on macOS failed because Swift reserves the member name Type. Escaped it in JellyfinMediaStream and added a JSON decoding assertion for the field. The build now generates UI and metadata first, compiles and runs FoundationTests without optimization before building the universal runtime, removes the old installer at the output path, and publishes the ZIP only after successful packaging and archive verification. The installed workflow is not removed. The footer displays the version. Build and import using chained commands:

```sh
git pull --ff-only && python3 preview/build.py && open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Full macOS build and poster/source UI still need validation.

## Preview 2.2 — watch-state captions

Mac screenshots confirm Preview 2.1 renders artwork, search, resume, Next Up and all 211 catalog entries. Watched overlay was not visible in the search screenshot, and resume overlays collided with provider ratings. Preview 2.2 removes overlay labels in favor of native text captions: watched titles show a tick and Watched, active resumes show time (seconds for short resumes), and episode captions include the server-reported production year. Footer shows a watched count when positive. Unknown state is not marked watched. New presentation unit tests run on every build. The new UI still needs a macOS build/render test; source picker, catalog child navigation and actual playback remain unverified.

## Preview 3 — local title details and season browsing

Preview 2.2 built on macOS and displayed two watched search results and all 12 watched episodes. Preview 3 adds a local details panel with cached poster, title, synopsis, metadata, watched/resume state and Desktop handoff. Return on a series opens its hero and seasons; Return on a season opens episodes with episode images (when available), watched captions and pages of 12. Movies/episodes retain direct Return playback from browse. Use Details for the local hero and Desktop for the former details handoff. Back reloads the originating top-level browse page, not the exact selection; All seasons returns to the series season list. Sources are available from the hero and selected episode. Providers lacking seasons use the all-episodes endpoint. No new watched writes. This is a compact poster-based hero, not the final backdrop/logo or horizontal episode rail. Build/render, source-picker actions, season paging and actual playback still require Mac testing.

Global Details/Desktop/Sources controls are disabled in the hero and source picker; dedicated hero actions avoid stale hidden-grid selections.

## Preview 3.1 — compiler fix

The first Preview 3 macOS build passed Foundation and Presentation tests but failed compiling the full runtime: both recursive calls to async throws handle() lacked try. Preview 3.1 corrects both calls and leaves the UI and authentication unchanged. Full macOS build and hero/source UI validation are still pending.

## Preview 3.2 — Desktop-aligned metadata and UI refinement

The item details request now follows AIOStreams Desktop's GET /Items?Ids=... query with DETAIL_FIELDS, avoiding eager version resolution. Header shows available certification, series years/status, provider scores and genres; More info lists server synopsis, credits, studios, country, release/air schedule and external URL text. Missing fields are omitted. Hero border containers have one region per edge, with fixed poster and button sizes. Watched artwork uses a separate derived cache image (purple tick at top right); captions remain a fallback. Arrow shortcuts use native DataView selection functions; Cmd-L focuses search, Cmd-Down focuses content, Cmd-Left reloads browse. No full multi-zone focus restoration yet. More info is a compact list; long text may be clipped. Backdrop/logo, clickable links, cast photos, similar items, trailers and write actions are not implemented in this version. Build/render and current server detail payload must be verified on macOS.

## Preview 3.3 — compact icon-based UI

Uses locally packaged rating SVGs from AIOStreams Desktop's brand-icons.tsx (IMDb, Trakt, TMDB, RT critic/audience, Metacritic, Letterboxd, MAL); header shows up to five scores, full text remains in Info. SF Symbols accompany action labels. Watched captions are removed only when a badged image is available. Episode rows omit redundant year/type/episode number, and grid selection uses a purple background. PlaybackInfo source extension is decoded; its own ID replaces the first item alias, and structured Type=Placeholder notices are never handed to playback. Notices are listed after playable versions with short status and count, and do not contribute to the version count. Older notice labels have conservative fallback detection. Source metadata is only displayed when supplied by server. No new server settings or external network icon requests. macOS compilation and UI validation are pending.

## Preview 3.4 — merged Continue, season art and compact Info

Preview 3.3 screenshots validate rating logos and purple poster selection, but button images overlap text. Use text-only primary/hero actions and icon-only contextual toolbar actions with tooltips. Continue Watching merges 24 resume and 24 Next Up results using Desktop mergeRows identity and watch/air date ordering; 12 per page, next markers only on next-only items. Season grid loads season Primary images with series poster fallback, watched overlay and counts. Info is a separate full-width panel, with up to five actors in server order, portraits from Jellyfin, placeholder when absent, and compact metadata rows without repeated ratings/genres. Additional ratings beyond five remain in Info. Back from Info returns to title/seasons, not exact episode selection. No new auth or playback changes. macOS build and visual tests pending.

Season and episode shortcut containers are hidden as a unit so only the visible DataView handles navigation. Continue footer shows the current page range.

## Preview 3.4.1 — build hotfix

Replace the chained generic merge expression with explicitly typed keys and ranked tuples, a loop, and a stable comparator. This addresses the Swift type-check timeout reported during Preview 3.4 presentation-test compilation. Merge semantics and UI are unchanged. Added empty-input, normalized-ID and stable-order regression cases. Full macOS build still requires validation.

## Preview 3.4.2 — responsiveness hotfix

Navigation uses Alfred's asynchronous script actions with a lightweight begin step and a latest-request UUID guard. This avoids holding the UI thread for API/artwork. The guard suppresses superseded responses and stale playback actions; it does not cancel old metadata requests already on the server. Focus changes bypass Keychain. Continue feeds are reduced to 12 each, with an 8-second request inactivity timeout and partial-feed fallback. Artwork has a shared two-second soft batch deadline, four connections per host, and uses existing cache entries immediately; missing images remain placeholders until a subsequent visit. Cache pruning only sorts when above 360 images. No UI features removed, no server changes. Full macOS build, async action ordering and measured latency still need local validation.

## Preview 3.5 — cinematic compact UI

Native DataView focus remains the selection authority. Grid focus is a 3pt neutral ring around the artwork rather than a wide purple cell; poster and season art are larger. Search and navigation share one header row. Hero uses the Desktop Jellyfin Logo and Backdrop/0 routes with own/parent tag fallback, transparent PNG logos and a dimmed landscape backdrop behind the header. All hero and season artwork shares the existing two-second soft deadline and four-connection session; missing logos fall back to title text and missing backdrops to a dark surface. Movie detail uses the otherwise empty lower area for available cast names, production and release metadata. No added image calls when moving focus. Info rows are denser and long synopsis chunks are longer. Full Popped episode split view and exact back-focus restoration remain future work; compile, visual and live performance verification on macOS pending.

Added regression cases for authenticated Logo and Backdrop endpoints, parent artwork DTOs and allowed artwork kinds; movie detail receives focus on Play instead of the search field. Tests are included in the normal build, not yet executed on macOS.

## Preview 3.6 — unified detail and catalog picker

Details from an episode resolve its SeriesId, with the selected episode ID and playback position kept separately for Play/Sources. Info and Desktop detail use series identity. Back from Info and Title/Seasons restore the original target by resolving it again. If parent metadata is unavailable, episode details remain usable. Return on a Continue Watching card still plays directly, unchanged. Catalogs is a dedicated two-column text/icon grid with explicit category counts, filters and a separate search field (Return to apply). No artwork requests for the picker. Enter a catalog to browse its named poster grid; Back returns to picker with category and search restored; Back from picker goes to Continue Watching. Nested folder history and exact grid selection restoration are not implemented. Filters query UserViews once per action, not per keystroke. macOS build/visual tests pending.

## Preview 3.7 — progress bars and catalog count spacing

Match Desktop progressOf: use positive UserData.PlayedPercentage first, then individual playback ticks/runtime for movies and episodes. Series and seasons use server aggregate only (aired-episode counts); never infer it from ChildCount. Completed items show a full bar and retain watched tick; unknown or zero progress shows no bar. Continue cards use the selected episode's progress even when its artwork comes from the series. Search/catalog posters, episode thumbnails and season cards use the same thin purple bar at the bottom of existing art. Local JPEG derivatives keyed by base cache filename and rounded percentage are stored separately with a 360/300 pruning threshold; original downloaded cache is preserved, no new HTTP requests. Catalog filter labels use spaced dot separators. Full macOS visual and latency validation pending.

## Preview 3.8 — readable playback UI

Progress derivatives use a v2 key in the existing bounded cache, with a thicker rounded purple bar and dark track in a reserved bottom strip to protect baked-in ratings. Only partial progress is drawn; completed artwork uses the existing tick alone, including an exact 100% supplied by the server or a playback position at runtime. 99.x% remains partial. This is presentation-only; the server's Played flag and watch counts are unchanged. Play/Resume has a fixed 150pt width, Seasons is shorter, and episode view uses one explicitly labeled Episode sources action (selected row). Episode thumbnails grow from 82 to 128pt wide, with 16:9 artwork, 80pt rows, and a stable placeholder if artwork is unavailable. This favors larger art over number of simultaneously visible rows; scroll and keyboard navigation stay native. No new API calls or playback changes. macOS compile and visual verification pending.

## Preview 3.9 — split episode browser

Episode browsing now uses an independent full-content-area panel: compact list on the left, selected episode artwork, title, premiere date, runtime, certificate, optional rating, watch state and synopsis on the right. Data is already present in the Jellyfin episode page (`Overview`, `PremiereDate`, `RunTimeTicks`, `CommunityRating`, `UserData`); no per-episode detail request. Native DataView changed JSON action snapshots the selected row and updates the right pane without a Swift process or request marker. Return, Play/Resume, Sources and Desktop target the selected episode. Initial selection prefers the original Continue Watching episode when present on the loaded page; otherwise first row. Back returns to seasons, and source Back restores the episode page and selected ID. Missing artwork gets a bundled placeholder. Longer synopses may exceed the fixed preview area; full Desktop details remain available. Full-window cinematic backdrop and progressive artwork delivery are separate future work, not included. macOS visual and keyboard validation pending.

## Preview 3.10 — safe click navigation and episode layout

All activating DataViews (search, continue, catalogs, seasons, episodes, and source rows) use doubleclicked instead of actioned, with explicit Return shortcuts retained. Buttons continue to activate on single click. The episode list is text-only (title, code, watched/resume), and the selected thumbnail is shown once in the right pane. Rating is shown on the preview when supplied; date, runtime, certification, watch state and synopsis live below. The detail header uses a vertical inline layout inside one top border region to prevent overlapping labels. The image fills its allocated 16:9-sized area using aspect fit; non-16:9 source art may still letterbox. Existing progress/tick artwork and cache are retained. No additional requests on selection. macOS click and layout validation pending.

## Preview 3.11 — focused click, clean episode artwork and cinematic background

DataView uses native actioned again, guarded by the mouse-down selected UID and invalidated on selection change. A selection-only click does not begin an API request. Explicit Return and Play still work independently. Mouse event ordering/support requires live Alfred verification; missing snapshot fails closed. Episode rows show check, available rating, and native partial progress; clean preview uses undecorated base artwork. Completed and unwatched rows hide the progress bar. A dimmed full-window backdrop reuses the existing hero asset on detail/episode/info/source navigation, and is hidden on search/continue/catalog views. No extra backdrop HTTP request. Existing artwork resolution is retained to avoid latency regression. Runtime macOS tests pending.

## Preview 3.12 — native click restoration, unwatched counts and cache reuse

Removes the unreliable mouse-down guard. DataViews use native actioned with hover selection enabled; keyboard selection remains local. Mouse activation of movie/series/episode posters opens unified details, not direct playback; Return retains the existing open route. Episode/source rows keep native activation, so very fast pointer clicks may still activate a newly selected row; live Alfred testing is required. Counts use only positive server UnplayedItemCount for series/seasons, capped visually at 99+, never inferred from number of seasons. Existing watched ticks and partial progress remain. Cache misses for watched primary art derive a watched variant from the undecorated base; existing variants remain compatible. Cache hits touch last-use time at most hourly, so pruning favors active artwork. No new API endpoints or per-highlight requests. Progressive loading and metadata caching not included in this patch.

## Preview 3.13 — selection without hover

Native actioned event uses a two-step click gate keyed by DataView and row UID. First activation arms the row, second on the same UID opens the original route; a different row or explicit arrow movement disarms. Return and explicit buttons are direct. No mouse-down or doubleclick event; hover disabled. Live Alfred event delivery needs testing (if actioned is not delivered on the first physical click, another click may be necessary). No forced movie detail route.

### Progressive browse artwork

Search, Continue Watching and catalog pages render with cached artwork only, showing a film placeholder for misses. A request-scoped Alfred Pulse downloads missing images in batches of four and patches rows by UID using basic provider modify/replace with autoselect false. No catalog refetch; no network on focus. Each batch retains the existing artwork timeout; failed images remain placeholders until next navigation. Request marker prevents stale responses; new navigation stops Pulse and removes abandoned manifests. Temporary manifests only contain artwork fields and browse row display fields, never login credentials or stream URLs. Hero/season/episode artwork remains on the existing path. macOS runtime validation pending.

## Preview 3.13.1 — preselected detail focus

Season Grid explicitly selects its first valid season and arms that UID on render (including single-season titles). Episode Browser arms the actual preselected UID, including a preferred resume episode or first item on a new page. Mouse navigation preserves the destination arm rather than clearing it. Clicking a different row still selects only; deliberate arrow navigation in these two detail controls arms the resulting selection. Home/search/continue/catalog click behaviour and progressive artwork remain unchanged. Empty lists never arm a row. macOS/Alfred event testing pending.

## Preview 3.14 — unified series playback and Back focus

Series Detail opened from a series row requests scoped `/Shows/NextUp?SeriesId=...&EnableResumable=true&Limit=1` alongside season lookup. A valid same-series episode supplies Play/Resume and Sources. Explicit episode context from Continue Watching is retained. No target is fabricated if Next Up is empty or unavailable; season browsing stays available. The original browse UID is separate from the playback episode UID. Back reselects that UID if still present on the refreshed browse page, and Episode → Seasons restores the prior season. This is focus restoration, not a cached navigation stack or exact scroll restoration. Existing click and progressive artwork semantics stay unchanged. macOS runtime and live server tests pending.

## Preview 3.15 — aired-aware season counts

AIOStreams ChildCount includes scheduled episodes, while UnplayedItemCount and PlayedPercentage count aired episodes. Infer the aired denominator only from a consistent integer ratio; otherwise show remaining/total separately, or All aired watched when the denominator is unknown. Episode list labels future/virtual entries Unaired, excludes them from page watch counts, and guards Play/Sources while retaining Desktop details. No per-season counting request. macOS/server verification pending.

### Back-only browse snapshot cache

Search and Catalog pages retain a private account-scoped UI snapshot for 45 seconds, up to 16 pages. Back restores rows, page and artwork jobs without another metadata request; missing/evicted artwork or expired data falls back to the usual fetch. Explicit Search/Catalog navigation and Continue Watching always use fresh metadata. Reconfiguration/disconnect clears snapshots. No raw responses or stream tokens are stored. Scroll restoration remains best-effort via selected UID; season/episode/info screens are not yet cached. Local build/runtime tests pending.

### Preview 3.15.1 — full-season artwork progress

Season progress uses watched / ChildCount (including unaired); captions and remaining badges retain aired-only semantics. A complete aired aggregate is ambiguous, so one show-wide episode batch (3-second timeout, up to 2000 records) is used only where necessary. Incomplete batches or unverifiable season counts suppress the bar/tick instead of guessing. Full-season 100% renders only a tick. No change to movie/episode or series browse progress. macOS/live validation pending.

## Preview 3.16 — detail navigation metadata cache

Cache decoded metadata for item details, seasons, scoped Next Up, count batches and episode pages, for up to 30 seconds and 24 entries per account (2 MiB per entry). Cache reads apply only to internal detail navigation, fresh entry from browse clears the previous detail cache. Desktop handoff, disconnect and reconfiguration invalidate both browse and detail caches. Continue Watching, new browse queries and PlaybackInfo remain live. Unsafe external URLs cause a cache bypass; no raw API payloads or stream URLs are stored. Artwork pipeline and full-season progress are unchanged. macOS runtime validation pending.

## Preview 3.17 — progressive detail artwork

Detail renders cached artwork and metadata first. Missing header art is fetched first via request-scoped Alfred Pulse, then season art in batches of four. Episode pages render immediately with cached clean thumbnails or placeholders; missing thumbnails load in batches with the initially selected episode prioritized. A separate refresh pulse resolves the current selected row on the event thread after each successful batch, avoiding a captured stale selection. Data replacements use UID and autoselect=false; no network request is triggered by arrow keys. No-season fallback keeps header synchronous and retains the episode pulse. Cast art remains unchanged. Full macOS/Alfred runtime validation pending.

## Preview 3.17.1 — Swift compiler hotfix

Split the nested episode artwork refresh JSON expression into explicitly typed UI dictionaries. Preserves the same payload, pulse continuation and selection behavior. The isolated replacement expression compiled with Swift -O on Linux and passed JSON shape checks for both queue-present and queue-empty cases. Full macOS universal build and Alfred runtime validation pending.

## Preview 3.18 — bounded metadata prefetch

Search/Catalog pages get one speculative item-details request after progressive poster jobs finish (or immediately if cached), sampling the selected movie/series and checking it again after 700 ms. Selection changes only set local UI variables; they do not spawn network requests. If selection changes between samples, prefetch is skipped. At most one request per rendered/restored page, no continuous polling, 2-second request timeout and 8-second reuse age. Matching fresh detail only may reuse it; season/Next Up, Continue Watching, Sources and playback remain live. Separate account-scoped cache, cleared on desktop handoff/reconfiguration/disconnect. Obsolete requests cannot intentionally write or update UI; already-started network transfers may finish. Dynamic backdrop deferred. Full macOS runtime validation pending.

## Preview 3.19 — contextual movie activation and cached browse backdrop

Search/Catalog movie activation (focused click or Return) opens add-on Detail. Continue Watching movies and episodes retain direct native playback. Explicit Play/Resume, Sources, Desktop and existing series routing are unchanged. Browse backdrop uses the exact cached hero image key from the current row, with neutral fallback when not cached. Selection events update the independent browse layer locally, with no scripts or network requests, and non-grid views hide it. No speculative backdrop downloads or transitions in this release. Browse snapshot schema bumped to v2; old snapshots expire by disuse. New tests cover activation routing and JSON wiring. Full macOS build/runtime validation pending.

Browse snapshots also re-resolve hashed backdrop keys on restore, including pending poster jobs, so artwork cached during a detail visit appears on Back without an extra metadata request. Evicted backdrops fall back to the neutral asset.
