# AIOStreams Add-on for Alfred 6 — 2.2.0

## Continue Watching and live synchronization
- Independent bounded Resume and Next Up lanes, cached display and transition-aware reconciliation. Choose 12, 24, 36 or 48 recent titles; 12 posters per page.
- Native authenticated Jellyfin WebSocket events update the visible shelf without waiting for REST. Existing REST fallback and reconnect behavior remain available. No legacy Gateway dependency or new tracker writer.
- Pending event journal protects newer progress against slow or stale REST replies, with explicit acknowledgement checks and bounded retention (24 hours, 96 entries, 2 MB). Duplicate socket events avoid unnecessary disk writes; metadata hydration remains bounded. Legitimate backward seeks and rewatches remain supported.
- Rank by recent watch activity, deduplicate series, verify playback target and resume before handoff. Completion and autoplay transitions suppress obsolete Next Up entries.

## Playback and navigation
- Unified explicit Play / Select Source routing across Favorites, Search, Catalogs and details. Cmd+P smart resume and Cmd+S source picker resolve series to an eligible episode; preserve back navigation and remembered source fallback.
- Refined season rail, episode artwork fallback, detail loading and rating presentation. Optional assumed IMDb attribution and bounded last-known-good ratings; attribution is not verified provider provenance.

## Compatibility and validation
Update existing Alfred 6 workflow identity; keep preferences and authentication. Ad-hoc-signed native helper may require Keychain authorization. Universal arm64/x86_64, macOS 13+ target, not notarized. Requires compatible AIOStreams Desktop/Jellyfin endpoint. Independent Intel runtime certification is outstanding.

Owner accepted Beta 14 UX 12/12 and Beta 15 consolidated functional QA 6/6 on 2026-12-20 (Beta 15 source `bfd5d77185262af8d0abb66095464302e3783229`). Final numeric source differs from the accepted Beta only in version metadata and release documentation. Exact universal artifact build/checksums and smoke acceptance are separate release gates. Build provenance is in BUILD-INFO.txt and SHA256SUMS.txt.

Known limitations: upstream metadata gaps and REST timeouts can still occur; bounded journal entries may be evicted under capacity/age limits; no guarantee of immediate upstream Trakt convergence or exact live countdown. No new API polling or server-side changes in Beta 15. See QA-2.2.0.md for historical investigation and owner acceptance.
