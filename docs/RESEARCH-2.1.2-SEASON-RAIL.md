# 2.1.2 — continuous horizontal season rail research

Owner request: replace 6-season pages with a single horizontally scrollable strip, preserving poster size, counts, season identity, selection, click and keyboard handling. Example: Two and a Half Men 13 seasons; S06 → S07 must not trigger a new detail fetch. Stable 2.1.1 remains immutable.

## Feasibility gate
Alfred's documented DataView has cols (1–16), row-major grid and vertical scrolling, but no documented horizontal orientation or fixed-width scrolling cells. Do not set all seasons as columns (would shrink posters or exceed maximum); do not present a vertical grid as a horizontal rail. A true native solution requires evidence of a supported horizontal API. WebKitView supports local HTML and a URL-change event, so an isolated proof of concept may test horizontal CSS overflow and a validated local fragment bridge. This is not a confirmed native DataView feature. Do not replace production season UI before testing trackpad, arrows, Return, context menu and selection restoration. No network, credentials or arbitrary URLs in the PoC. If WebKit focus or bridge fails, retain the existing native rail pending a supported solution.

## Implementation after gate
Reuse allSeasonItems already returned by the seasons request, remove six-item slice only after horizontal renderer works, preserve per-season UID, progress badges, artwork cache and selected season. Scroll selected season into view on initial resume and Back. Preserve Specials ordering and movie detail. Hide page controls only on season screen; other grids keep pagination. Bound artwork loading with existing progressive batches; no additional server request on scroll. Test 1, 6, 13 and >16 seasons, left/right and trackpad across 6→7 and 12→13, click/Return and right-click target, Back, refresh, missing artwork and VOD regression. No Live TV changes.

References: https://www.alfredapp.com/help/alfredui/components/dataview/ and https://www.alfredapp.com/help/alfredui/components/webkitview/ .

## PoC acceptance and integration beta

Owner QA 5/5 passed: trackpad, left/right, auto-scroll, Return/click and independent context identity. Beta 1 replaces only the season rail with local HTML; bridge validates per-render UUID, current request and membership. First click selects, selected click or Return opens; context menu uses existing native popup anchor. No extra season API or playback on selection. Bounded season artwork batch is awaited on cold loads to avoid replacing active HTML; missing images use placeholders. Verify warm/cold timings and native focus/Back/Refresh. No full runtime claim until Mac QA.

## Integration acceptance

Owner QA 8/8 PASS and macOS CI #145 passed. The horizontal rail is accepted for 2.1.2; final numeric RC artifact still requires owner approval. Live TV 3.0 remains separate research.

Stable 2.1.2 published after RC1 4/4 acceptance. No further feature work on 2.1.x is planned; see the separate 3.0 research.
