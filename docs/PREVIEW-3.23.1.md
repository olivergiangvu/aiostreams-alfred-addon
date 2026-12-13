# Preview 3.23.1 — local source search

Baseline: 3.23 (febd665); user confirmed all 16 UAT items.

- Compact Filter sources field in the existing header. Enter a query and press Return to apply; Cmd+F focuses the source filter in this view (catalog filter in Catalogs, main search elsewhere). The clear icon or Cmd+Shift+F restores all rows.
- Match every token, case- and accent-insensitively, across filename, source name, provider, video, audio, language and subtitle metadata. Punctuation separates tokens. 4K/2160p aliases are recognized; cached matches only the backend's affirmative cache flag. Original provider order and source IDs are preserved.
- Counts show matches of total; no match leaves focus on the search field. A surviving selected UID is retained, otherwise select the first match. Refresh fetches live sources and reapplies the last applied query. A new title starts unfiltered.
- Filtering makes no Jellyfin or AIOStreams request. The separate-process helper uses a private temporary display snapshot (up to 8 MB, three snapshots retained on save, two-hour read lifetime). Only already-rendered metadata and selection IDs are saved, never raw PlaybackInfo, signed URLs, headers, credentials or streams. Snapshots are not a playback cache; explicit refresh remains live. Connect/disconnect and clear metadata cache delete snapshots. Expired/unavailable state prompts Refresh.
- Source filter is disabled if the source request fails or local display state cannot be written. Focus and clear are guarded while loading/help is open. No new playback integration.

## Validation
Static source audit: 37 buttons, 32 root shortcuts, no duplicate root keys, compact 64 pt row preserved, synchronous filter and clear wiring verified. 13 isolated Swift assertions on Linux passed (including 50-row synthetic example and row identity); new assertions added to full repository tests. Full generated UI, macOS build, actual Alfred keyboard focus, clipping and playback after filtering require macOS UAT.

## UAT
1. Open Battlestar Galactica (1978) sources. Cmd+F, type 1978 DTS, Return. Verify count, matching rows and no new backend request.
2. Try 1080p Comet, 4K HDR, cached, a release group and an impossible query. Clear with icon or Cmd+Shift+F.
3. Select a filtered row and play/copy filename; check exact version and resume. Test Refresh preserves applied query and selection only when still present, Cancel preserves the previous list, and opening another title resets filter.
4. Verify main title search, catalog filter, Back, shortcuts, empty/error states and existing 3.23 UAT.
