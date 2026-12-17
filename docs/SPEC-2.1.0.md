# 2.1.0 — Native Context Menu & Media Management

Baseline: stable 2.0.4 (main 2b59400e2237b69fed32939577abccfbe73b9dc6). No stable changes until Build Once — Test — Promote approval.

## Accepted design
- Native popup via right-click, one More Actions button and keyboard shortcut. Context is the selected/clicked exact item; no destructive operation until right-click targeting is confirmed.
- Migrate Open in Desktop, Add/Remove Favorites, Pin/Unpin Catalog, Select Source into contextual menu. Open Series and appropriate playback actions. Keep primary Play/Resume, More Like This, Info, Seasons and Episodes visible; retain existing hotkeys. Do not move More Like This into the popup.
- Remove from Continue Watching: delegate the native AIOStreams dismissal/drop behavior, preserve watch history, let server restore on playback. No Undrop UI, local dropped list or direct tracker API. Verify exact server endpoint, episode vs series identity and merged Resume/Next Up semantics before mutation.
- Mark Watched/Unwatched: native AIOStreams API delegation only; verify response and refresh affected metadata, artwork progress and Continue Watching. Confirm bulk season/series mutations and validate specials/unaired behavior. Played Up To deferred, not a required feature.
- Episode list: continuous native scroll inside a season, no artificial 12-row pages for ordinary seasons. Metadata first; selected episode artwork and bounded nearby prefetch only. For large seasons use incremental metadata and stable UID selection, benchmark thresholds (12/24/100/300+). Keep catalog and season grid pagination. Preserve refresh, Back, keyboard and source-return context.
- No new network calls in normal catalog browsing, no direct tracker client, preserve 2.0.4 optimizations.

## Milestones
Alpha.1: native popup proof, frozen selected routes, right-click inspection only, no removal of existing buttons.
Alpha.2: target-safe context actions and toolbar/detail migration; dynamic favorite/pin labels, keyboard and focus inventory.
Alpha.3: native server drop and watched/unwatched actions with confirmation for bulk changes and verified refresh.
Alpha.4: continuous episode list and adaptive lazy artwork.
Beta.1: runtime regressions, performance and tracker sync. Final RC: numeric version, immutable CI artifact, owner acceptance, Ubuntu-only promotion.

## Acceptance
See QA-2.1.0.md. All milestones remain candidates until owner accepts. No new screenshots claimed.
