# Preview 3.23 — compact source intelligence & performance

Baseline: 3.22 (48f5449). Source and navigation checklist accepted; full regression remains to be checked.

## Source selector
- Popped-inspired three-line source rows: source title and right-aligned provider/size/cache; original filename; one compact row of video, audio, language and subtitle fields.
- Row height 64 pt (down from 78 pt), with a full-width middle-truncated filename. Missing track metadata is displayed as an em dash, not evidence of an absent track. Full field tooltips are provided, subject to native Alfred support.
- Read original names from the upstream `aiostreams.filename` field (AIOStreams core jellyfin/media.ts). No extra API, filename inference or signed URL parsing. Missing or unsafe filenames show Filename not reported.
- Cmd+Shift+C copies the selected source's validated basename to macOS clipboard. The shortcut is guarded to the source view, unavailable while source loading or help is visible. No clipboard or filename logging.

## Performance
- Short-lived (30-second), account-scoped UserViews catalog definition cache during filtering and Back. Explicit Catalogs navigation bypasses cache. Uses existing bounded decoded-metadata cache and request invalidation. Clear metadata cache removes it. No playback info, signed URL or raw API response is cached.
- Catalog status indicates Live or Cache hit. Footer displays handler elapsed time for normal, mouse activation and pagination paths when a screen status is produced. Source screen additionally shows PlaybackInfo API elapsed time; handler includes that time. These are monotonic timings, not actual Alfred paint time or full end-to-end UI latency. No persistent telemetry.
- Progressive artwork, prefetch policy, resume/watch state and native playback handoff remain unchanged. Full per-endpoint and artwork instrumentation, cache hit-rate aggregation and render latency benchmarking are not part of this iteration.

## Validation
- Static inventory: 36 button identifiers, 31 root shortcuts, no duplicate root keys; compact row and filename copy wiring checked.
- 19 isolated Swift assertions against extracted filename/timing helpers passed on Linux using minimal DTOs. New regression assertions added to the repository suite; full macOS build and Alfred rendering not yet run.
- Run the standard build/install. Check Crash S02E07 and Battlestar Galactica sources, long release names, copy, metadata truncation/contrast, empty provider filename, scrolling, Refresh, source-specific playback, and resume.
- Open Catalogs (Live), change category/filter immediately (Cache hit where the response is cacheable), reopen Catalogs (Live), and test after 30 seconds. Compare timings on the same server. Verify no stale source selections or unintended playback.
