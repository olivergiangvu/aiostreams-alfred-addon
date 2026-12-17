# 2.0.4 Beta.1 — refresh and poster responsiveness

1. Cold catalog/search: all visible images load before episode-count network requests; verified regular-season progress and clock follow. Warm cache remains responsive. Compare cold/warm timings against 2.0.3 (no assumed speedup measurement).
2. Cmd+R Search (scope/page), Catalog picker (category/filter/selection), Catalog content, Favorites, Continue Watching (fresh Resume/Next Up; failed refresh retains last complete snapshot).
3. Cmd+R Series/Movie Details, Episodes (season/page/selected episode), Info (selected field/credit), Profile, Filmography, Similar and Sources (filter/selection).
4. Refresh after remote data changes: actual fresh data, no stale summary; no artwork cache purge or watch mutation. Settings reloads local preferences only.
5. Cancel/close modal loading/help before refresh. Rapid navigation invalidates old request; failed server calls retain existing view and show error where possible.
6. Recheck Dexter 17/20, Specials excluded, clock and watched tick, cold and warm caches. Movie/episode playback unchanged.

## Beta.2 keyboard compatibility

Verify Cmd+B, Cmd+Shift+Left and Cmd+[ on MacBook and Bluetooth keyboards where supported. All use the existing Back/Done/Cancel action; Help overlay closes, source search cancels, Settings returns to origin, and page navigation and Cmd+Shift+B favorites remain unchanged. Bluetooth keyboard layout/key events have not been measured; Cmd+B is a layout-independent alternative to the bracket key, not a claim that the hardware mapping is repaired. Re-run Beta.1 refresh/artwork checks.
