# 2.0.4 Beta.1 — refresh and poster responsiveness

1. Cold catalog/search: all visible images load before episode-count network requests; verified regular-season progress and clock follow. Warm cache remains responsive. Compare cold/warm timings against 2.0.3 (no assumed speedup measurement).
2. Cmd+R Search (scope/page), Catalog picker (category/filter/selection), Catalog content, Favorites, Continue Watching (fresh Resume/Next Up; failed refresh retains last complete snapshot).
3. Cmd+R Series/Movie Details, Episodes (season/page/selected episode), Info (selected field/credit), Profile, Filmography, Similar and Sources (filter/selection).
4. Refresh after remote data changes: actual fresh data, no stale summary; no artwork cache purge or watch mutation. Settings reloads local preferences only.
5. Cancel/close modal loading/help before refresh. Rapid navigation invalidates old request; failed server calls retain existing view and show error where possible.
6. Recheck Dexter 17/20, Specials excluded, clock and watched tick, cold and warm caches. Movie/episode playback unchanged.

## Beta.2 — refresh feedback and poster hot path

- Cmd+R immediately shows purple Refreshing indicator; ordinary content stays visible. Sources uses existing loading overlay; Settings reloads local preferences. Completion/error hides indicator and preserves notices. Navigate away mid-refresh: no late update.
- Compare cold Catalog and Back to previously loaded catalog/search with Beta.1. Six visible posters per image pulse; metadata and lookahead remain bounded at four. Cache hits restored directly, only missing art/summary queued. Verify watched progress and selection.
- Continue Watching server failure retains previous complete snapshot. Cmd+[ unchanged. Check aggregate poster phase traces in similar-qa.log; no titles or URLs. No measured speedup claimed.

## Acceptance record

Owner explicitly confirmed all seven submitted Beta.2 acceptance checks passed. Local build of `834515bd155a1f7026eb6d04db718caa153c5199` passed validation, foundation/presentation tests, universal architecture and archive integrity; installer SHA256 `9ea05e13a8db07bff4f518361c9b06a314d5cce3b5f1c7526d00a9e559d632ae`. Hosted [CI 49982425805](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49982425805) completed successfully. Sample poster phase 0: 4/4 in 934 ms; phase 2: 4/4 in 0–7 ms, not end-to-end timings or a controlled speed benchmark. Final RC acceptance remains separate and must use the actual uploaded candidate installer.
