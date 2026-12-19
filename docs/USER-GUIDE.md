# User guide — 2.2.0

[Home](../README.md) · [Download](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/latest) · [Shortcuts](HOTKEYS.md)

## 1. Install and connect

Import the released .alfredworkflow as an update. Run `aiop-connect` and enter credentials in the secure dialog. Use the same HTTPS endpoint and profile as Desktop. Optional non-secret server/username fields are in Alfred Workflow Configuration; leave URL blank if it contains credentials. The authenticated session is kept in Keychain. Reconnect when switching profiles or disconnecting. A changed ad-hoc-signed helper may request Keychain access; authorize only a trusted build.

## 2. Browse and navigate

Run `aiop` to open the home view or `aiop Title` to search. Enter at least two characters and Return. Use arrows and Return, mouse or trackpad. Cmd+2/3/4/5 opens Continue Watching, Catalogs, Favorites and Pinned Catalogs. Cmd+1 restores previous search, Cmd+L focuses Search. Cmd+K opens the contextual shortcut directory.

![Continue Watching](screenshots/2.1.0-continue-watching.webp)

Right-click targets the clicked item even if another is selected. Cmd+Shift+A opens More Actions for the current keyboard selection. Known states show one applicable action. If parent Favorite state is unknown, Favorites… checks the actual state before offering Add or Remove.

## 3. Play and choose sources

Play, Resume, Replay or Cmd+P uses the contextual playback action. Movie and episode details show the active resume offset when available; Replay starts a completed item without an active position from the beginning. A watched movie or episode can retain its checkmark while an active rewatch has its own progress bar. Continue Watching and Episode List validate the last source handed off by Alfred against current PlaybackInfo; if unavailable, open the native picker. This is not Desktop source-history synchronization. Cmd+S always opens Sources; Cmd+D opens Desktop details. Source lookup is cancellable and unaired episodes cannot start playback. In Sources, Cmd+F filters, Cmd+Shift+F clears, and focused Cmd+C copies the exact source link.

[Source picker and cinematic loading examples](screenshots/README.md#20-feature-gallery)

## 4. Manage your library

![Series Details — continuous horizontal Seasons in 2.1.2](screenshots/2.1.2-season-rail.webp)

On Series Details, scroll horizontally across all seasons or use Left/Right to select. Return opens the selected season; clicking a different season selects it, and clicking the selected season opens it. Right-click opens the contextual action for the clicked season. The selected season is brought into view when opening the rail or returning from Episode List. Season paging is no longer required.

The heart on Movie/Series Details changes the title's server Favorite (Cmd+Shift+B). The header heart opens Favorites instead. The checkmark changes the title's watched state (Cmd+Shift+W). Whole-series watch changes require confirmation and may affect specials and unaired episodes under server semantics. Use a test title if unsure. Catalog pins are local (Cmd+Shift+P).

![Episode List](screenshots/2.1.0-episode-list.webp)

Episode List scrolls continuously inside the selected season. The episode synopsis has its own scrollable reader. Scroll over the description to read long text; changing episodes resets the reader to the top. From the episode list, Right reaches Play and Right again reaches the synopsis. Left returns to the list. Text can be selected without opening a new screen. Mark Watched/Unwatched affects the chosen episode; Mark Watched Until Here uses the native server endpoint and may include preceding regular seasons. Back from Sources restores the selected episode. Cmd+Up returns to Seasons. Other grids retain pagination.

Remove from Continue Watching is one action, not Mark Unwatched: for an episode it clears the relevant resume point if present and drops the parent series; for movies it clears resume. It does not bulk-clear other episode resume points. Some operations require native server capabilities; unsupported or partially failed actions report status.

Continue Watching represents a show visually while playback and context actions target its selected episode. The show poster's checkmark requires verified completed series state; a completed show does not show an episode rewatch progress bar on that poster. In Episode List the selected episode keeps its own watched checkmark, resume offset and playback progress. Series and season completion are independent of rewatch position.

Regular-season watch progress excludes Specials, which retain their own counts. A number denotes aired unwatched episodes, a clock indicates only future episodes remain, and completed terminal series use a checkmark. Unverified progress is withheld.

## 5. Discover and refresh

Info opens metadata, Cast/Crew opens person profiles and Option+4 opens Filmography. Cmd+C copies focused metadata, Cmd+Shift+C copies all metadata. Cmd+Shift+M opens More Like This.

Cmd+R refreshes the active screen. Continue Watching uses 12, 24, 36 or 48 recent titles (default 48), 12 posters per page. Resume and Next Up are merged by recent server watch activity, deduplicated by title/series and capped. On reopening or returning, a background worker checks live state while the last known shelf remains provisional; failure retains the prior usable snapshot. Playback from Continue Watching verifies live state and may request refresh if the selected episode is no longer current. Artwork loads progressively; episodes without thumbnails can use series backdrop/poster. Server latency, tracker convergence and metadata availability vary.

## 6. Personalize and troubleshoot

Configure the optional Alfred global hotkey (e.g. Double Option), home view, backdrop, search scope, cache and timing settings. Cmd+Option+7 cycles home view, Cmd+Option+8 toggles timing, Cmd+Option+9 toggles pinned-first ordering. Cmd+Option+W cycles the Continue Watching limit. Optional IMDb episode badges (Cmd+Option+0) assume eligible CommunityRating is IMDb when explicit rating provenance is missing; recent last-known eligible values may be reused, not invented. Use [Troubleshooting](TROUBLESHOOTING.md) for connection or playback issues. No direct stream player or tracker writer; keep credentials and signed URLs private.

[Full screenshot gallery](screenshots/README.md) · [Keyboard shortcuts](HOTKEYS.md) · [Privacy and notices](THIRD-PARTY-NOTICES.md)
