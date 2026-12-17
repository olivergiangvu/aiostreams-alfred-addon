<p align="center"><img src="docs/assets/workflow-icon.svg" width="112" alt="AIOStreams Add-on"></p>

# AIOStreams Add-on for Alfred 6

Find your next movie or episode, browse catalogs and choose a stream from a keyboard-first macOS window. Playback opens in AIOStreams Desktop.

[![Stable](https://img.shields.io/badge/Stable-v2.1.0-7253c6)](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.1.0)

**[Download Alfred workflow](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/download/v2.1.0/AIOStreams-Addon-2.1.0.alfredworkflow)** · [User guide](docs/USER-GUIDE.md) · [Keyboard shortcuts](docs/HOTKEYS.md)

![Continue Watching — native context menu](docs/screenshots/2.1.0-continue-watching.webp)

*Actual 2.1.0 final release candidate acceptance capture, from the installer promoted unchanged to Stable. [Full screenshot gallery](docs/screenshots/README.md).*

## Features

- Search movies and series; browse Continue Watching, Next Up and catalogs.
- Expanded Continue Watching: up to 150 candidates before deduplication, 12 posters per page, two-page artwork preload and cached reopening.
- Server Favorites and local Pinned Catalogs.
- Title and episode details, artwork and resume.
- Source selection with quality, audio, subtitle and filename details.
- Native playback handoff and customizable keyboard shortcuts.

## New in 2.0

- Intelligent Continue Watching: resume a previously handed-off source when still offered; otherwise choose a source.
- Cinematic source loading, exact-source Copy Link, copyable metadata and long-text reader.
- More Like This recommendations, cast/crew profiles and filmography browsing.
- Keyboard-first physical navigation across search, toolbar, content, filters, settings and footer; focus restoration skips unavailable controls.
- Contextual refresh for Sources and More Like This, and improved empty-state navigation.

## New in 2.1.0

- Native right-click menus target the clicked item independently of keyboard selection; Cmd+Shift+A opens More Actions for the selected item.
- State-aware Favorites, watched/unwatched, catalog pin/unpin and a single Continue Watching removal action.
- Compact heart and watch-state icons on Movie/Series Details; confirmed full-series watch changes, and Mark Watched Until Here on aired episodes.
- Continuous scrolling through an entire season's Episode List; no episode-page buttons.
- Simplified header, retained keyboard shortcuts, cache-first Continue Watching refresh and bounded parent-series favorite lookups.

## New in 2.0.4

- Global Cmd+R refresh with visible feedback, preserving context where available.
- Prioritize visible poster images, then verified watch metadata; restore cached artwork directly on Back.
- Keep the last complete Continue Watching snapshot on failed refresh.

## Fixed in 2.0.3

Series watch indicators now distinguish completed shows from caught-up shows. Progress uses verified regular-season episode totals, including upcoming episodes but excluding Season 0 Specials. A clock replaces the remaining-count badge when only unaired episodes remain. Specials retain their own watch indicators. Metadata is enriched progressively; unavailable or incomplete totals are not fabricated.

## Fixed in 2.0.2

Cinematic source loading now uses one continuous window-level backdrop, with underlying artwork and content hidden until lookup completes or is cancelled. Playback routing and selection behavior are unchanged.

## Fixed in 2.0.1

Episode List Play/Resume, Return, confirmed mouse activation and Cmd+P now use the same live remembered-source validation and native picker fallback as Continue Watching. Sources always opens the picker; Desktop explicitly opens Desktop details. Resume position and the selected episode are preserved.

## Install in three steps

**Requirements:** Alfred 6 with workflow support, AIOStreams Desktop, and access to a compatible authenticated HTTPS Jellyfin endpoint. Runtime targets macOS 13+ on Apple Silicon and Intel; Alfred/Desktop may require a newer OS.

1. Download and double-click the `.alfredworkflow` file to import into Alfred.
2. Run `aiop-connect` in Alfred and connect your server/profile through the secure dialog.
3. Run `aiop` to browse, or `aiop Toy Story` to search.

No Terminal or compiler is needed for the prebuilt package. Use the same server and profile as Desktop. Existing users import as an update; keep the same workflow identity.

## Keyboard-first navigation

| Shortcut | Action |
| --- | --- |
| ⌘1 / ⌘L | Previous search / focus search |
| ⌘2 | Continue Watching |
| ⌘3 | Catalogs |
| ⌘4 / ⌘5 | Favorites / Pinned Catalogs |
| ⌘R | Refresh current screen |
| ⌘⇧A | More Actions for selected item |
| ⌘⇧B | Toggle Favorites |
| ⌘⇧W | Movie/Series Details watch state |
| ⌘⇧M | More Like This from title details |
| ⌘⇧↑ / ⌘⇧↓ | Focus header / footer |
| ⌘K | Keyboard directory |

![Source selection](docs/screenshots/2.0.0-beta.5-sources.webp)

*2.0.0-beta.5 — source selection with technical metadata and Copy Link.*

![Single-backdrop cinematic source loading](docs/screenshots/2.0.2-beta.1-loading-gilded-age.webp)

*Original 2.0.2-beta.1 QA capture; same UI promoted to Stable 2.0.2.*

Explore [cinematic loading](docs/screenshots/README.md#202-cinematic-loading), [cast and metadata](docs/screenshots/README.md#cast-crew-and-metadata), [person profiles](docs/screenshots/README.md#person-profile) and [filmography](docs/screenshots/README.md#filmography).

## Help and privacy

[User guide](docs/USER-GUIDE.md) · [Troubleshooting](docs/TROUBLESHOOTING.md) · [Screenshot gallery](docs/screenshots/README.md) · [Changelog](CHANGELOG.md) · [Third-party notices and privacy](docs/THIRD-PARTY-NOTICES.md).

Passwords and sessions are handled through the secure dialog and macOS Keychain; do not paste private URLs or credentials into issues. Playback is handed off to Desktop, not played by Alfred. Clean-machine compatibility and Developer ID notarization are not certified.

Independent community project. Native UI primitives derived from [Popped by Emilio Ayala](https://github.com/ayala/popped). [Developer architecture](docs/ARCHITECTURE.md).
