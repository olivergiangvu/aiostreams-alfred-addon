# User guide — AIOStreams Add-on

[Home](../README.md) · [Download](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.1.0) · [Full shortcuts](HOTKEYS.md)

## 1. Install and connect

Import the released .alfredworkflow by double-clicking it. In Alfred Preferences → Workflows → AIOStreams Add-on → Configure Workflow, optionally enter the HTTPS Jellyfin endpoint and username. Leave URL blank if it contains credentials. Run aiop-connect and enter credentials in the secure native dialog. Use the same server/profile as Desktop. The authenticated session is kept in Keychain.

Existing users import as an update; no source build is necessary. Run aiop-connect again when switching profiles or to disconnect. A changed ad-hoc-signed executable can request Keychain access; clean-machine compatibility is not certified.

## 2. Browse and play (2.0)

Use Right from global Search to enter the toolbar; Left from its first button returns to Search. Use Up/Down to move between headers, content and footer. Cmd+Shift+Up/Down jump to the current header/footer. Cmd+Shift+M opens More Like This from title details; Cmd+R refreshes the active recommendation or source screen. New illustrations are from the accepted 2.0.0-beta.5 QA build; older search and episode captures are historical. See the [full gallery](screenshots/README.md).

![Search results from earlier UI](screenshots/rc1.2-search.webp)

Run aiop for the home screen or aiop followed by a title. Enter at least two characters and Return to search. Use arrows and Return to open titles, episodes and source selection. Choose the stream to hand off to AIOStreams Desktop.

| Screen | Action |
| --- | --- |
| Search | ⌘1 previous search, ⌘L focus search |
| Continue Watching | ⌘2 |
| Catalogs | ⌘3 |
| Favorites | ⌘4, ⌘⇧B toggle movie/show favorite |
| Pinned Catalogs | ⌘5, ⌘⇧P pin/unpin selected catalog |
| Sources | ⌘F filter, ⌘⇧F clear, focused ⌘C or row copy icon: copy exact source link, ⌘R refresh |
| Keyboard directory | ⌘K |

![Episode list from RC2](screenshots/rc2-episode-list.webp)

Continue Watching reuses the last source handed off by Alfred only if that version is still offered, preserving the resume position. Otherwise choose a source. This is not Desktop source-history synchronization. Info supports copying the selected field (Cmd+C) or all metadata (Cmd+Shift+C); Cast/Crew opens a person profile, with Filmography available via Option+4. Source links may be private or expire; do not share them.

![Cinematic source loading — 2.0.2 Beta.1](screenshots/2.0.2-beta.1-loading-gilded-age.webp)

*Original acceptance-test capture from the UI promoted to Stable 2.0.2.*

![Source selection — 2.0 Beta.5](screenshots/2.0.0-beta.5-sources.webp)

![Cast and metadata — 2.0 Beta.5](screenshots/2.0.0-beta.5-info.webp)

Favorites are stored on the server; Pinned Catalogs are local. Favorite the parent movie/show rather than an episode or catalog.

## 2.1 Episode playback — 2.0.1

Since 2.0.2, cinematic loading uses one window-level backdrop, hiding underlying content until lookup completes or is cancelled.

On the episode list, Return, a confirmed click, Play/Resume and Cmd+P use the same remembered-source validation as Continue Watching. A remembered source is reused only when it still appears in the episode's current source list; otherwise the native source picker opens. Cinematic loading is cancellable. Sources (Cmd+S) always opens the picker; Desktop (Cmd+D) explicitly opens Desktop details. Back from Sources restores the selected episode. Unaired episodes cannot start playback.

## 3. Personalize

Set an optional Alfred hotkey in the workflow (Double Option or another free shortcut; no default global shortcut). Set Action to Pass through to workflow, Argument None. Settings contains display preferences, default home view, search scope, cache and timing options. Use ⌘⌥7 to cycle home view, ⌘⌥8 for footer timing and ⌘⌥9 for pinned-first ordering.

## 4. Help

If search is slow, distinguish server response from local handling using timing. If playback fails, verify Desktop and the same server/profile, then try the source in Desktop. For authentication issues reconnect using aiop-connect. See [Troubleshooting](TROUBLESHOOTING.md).

No direct stream player or Trakt writer; playback is handled by Desktop and server tracking. Do not share credentials or private manifest URLs. [Privacy and notices](THIRD-PARTY-NOTICES.md).

## Series watch indicators (2.0.3)

Regular-season episodes determine series progress, including known unaired episodes. Specials (Season 0) are excluded from the series totals but remain accessible with independent counts. A numeric badge denotes aired unwatched episodes; a clock denotes future episodes with none of the aired regular episodes remaining; completed terminal series use a checkmark. An ongoing series with all known aired episodes watched is Caught up, not completed. For example, 17/20 regular episodes watched and three unaired means 85% and a clock even if 20 Specials are unwatched. Series metadata may arrive after the initial grid render; unverified indicators are withheld rather than guessed.

## Refresh current screen (2.0.4)

Press Cmd+R to retrieve fresh server data for the active view, rather than navigating away and back. The current browse page, filter and available selection are retained where supported. Settings reloads local preferences. Poster images now load before episode watch-summary verification; accurate progress may arrive later. No change to watch history or saved accounts.

### Refresh feedback and cached posters (2.0.4)

An accepted Cmd+R displays a purple Refreshing indicator in the heading area until the request finishes, without blanking the existing browse/detail content. Sources retains the cancelable loading screen. Finish/error feedback appears in the footer. Back to cached search/catalog pages restores available poster images directly from disk.

## Native actions and continuous episodes (2.1.0)

Right-click the item you want to act on, even if another item is selected. Cmd+Shift+A opens More Actions for the keyboard selection. Menu labels reflect known watched, favorite and pinned states. If parent favorite state is unavailable, Favorites… reads the state before offering the explicit action. Movie/Series Details includes a heart and checkmark; Cmd+Shift+W opens or changes the title watch state. Whole-series watch changes require confirmation and use the server's native bulk semantics, which may include specials and unaired episodes. Episode actions affect only that episode except Mark Watched Until Here, which uses the server's native endpoint and may include earlier regular seasons. Remove from Continue Watching clears the relevant resume point and, for a series, uses native drop support; it is not Mark Unwatched. Unsupported server operations report an error. Scroll through the whole selected season without page buttons; other grids retain pagination. Warm Continue Watching refresh keeps the existing shelf visible while revalidating server state.
