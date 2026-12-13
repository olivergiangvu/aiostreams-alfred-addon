<p align="center"><img src="docs/assets/workflow-icon.svg" width="112" alt="AIOStreams Add-on companion icon"></p>

# AIOStreams Add-on for Alfred 6

A native, keyboard-first macOS companion for browsing AIOStreams and opening playback in AIOStreams Desktop. Independent project; not an official AIOStreams release. Based on the native UI foundation of [Popped by Emilio Ayala](https://github.com/ayala/popped); original attribution and history retained. The project owner confirmed permission to reuse and rebrand the original source.

**Current candidate: 0.1.0-rc.1.1** · Private release candidate · Local macOS build

## Features

- Search Movies and Shows with Desktop-compatible query windows, 12-poster local pagination and category switches.
- Continue Watching, Next Up, dynamic catalogs, artwork, title/episode details and server-backed resume.
- Pinned Catalogs (local navigation shortcuts), quick access with Cmd+5 and a selectable default home view.
- Server-backed Favorites (Jellyfin watchlist), with live listing and add/remove from movie and series views.
- Local session performance statistics, cache hit ratios and optional timing display.
- Compact source selector, original release filename, local multi-keyword source filter, metadata and copy filename.
- Native Desktop playback handoff; no direct media URL playback or direct Trakt client.
- Contextual keyboard navigation, shortcut directory, local cache controls, read-only diagnostics.

## Install or update

Requires Alfred 6 workflow support, AIOStreams Desktop, an authenticated compatible AIOStreams endpoint, Python 3 and Xcode command line tools. The runtime targets macOS 13+ (arm64/x86_64); actual compatibility also depends on Alfred and Desktop.

From this repository on macOS:

```sh
git switch feature/jellyfin-foundation
git pull --ff-only
python3 preview/build.py && open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Existing users import as an update. First-time users import the package, optionally enter server and username in Configure Workflow, then run `aiop-connect` in Alfred. Enter the password in the secure macOS dialog. No Terminal is required to connect an installed package. The display name is now AIOStreams Add-on; bundle ID, keyword `aiop`, Keychain service, local settings and installer filename stay compatible. Keep Desktop on the same server/profile. A newly signed local binary may prompt for Keychain access.

## Quick launch and shortcuts

Open Alfred and type `aiop` or `aiop Toy Story`. The package includes an **unassigned native Hotkey Trigger**: configure it in Alfred Preferences → Workflows → AIOStreams Add-on. Suggested shortcut: Double Option (confirmed working on the owner's Mac), or any unused shortcut. No additional keyboard listener or automatic global assignment.

| Shortcut | Action |
| --- | --- |
| Return in search field / magnifier | Submit a new search |
| Cmd+1 | Return to last search results |
| Cmd+L | Focus search |
| Cmd+2 / 3 | Continue Watching / Catalogs |
| Cmd+4 | Favorites (server movies/series) |
| Cmd+5 | Pinned Catalogs (local catalog pins) |
| Cmd+Shift+B | Add/remove selected movie or series from Favorites |
| Cmd+Shift+P | Pin/unpin selected catalog |
| Cmd+K | Keyboard directory |
| Cmd+F | Focus source/catalog filter |
| Cmd+Shift+F | Clear source filter |
| Cmd+Shift+C | Copy original filename in Sources |
| Cmd+R | Refresh sources |

## Screenshots

[Current screenshot capture guide and gallery](docs/screenshots/README.md). Beta 2 screenshots must be captured on the actual installed macOS build; earlier preview captures are not represented as Beta 2.

## Documentation

- [Install, configure and operate](preview/README.md)
- [Current architecture](docs/ARCHITECTURE.md)
- [Launch hotkeys and conflict avoidance](docs/HOTKEYS.md)
- [Release notes, acceptance and rollback](docs/BETA-0.1.0.md)
- [Historical preview milestones](docs/history/preview-milestones.md) and [original upstream documentation](docs/UPSTREAM-README.md)

Use only `preview/build.py` to build this companion. Run `python3 preview/build.py --validate-only` for portable generated UI and package-input checks. The active build uses a small attributed UI helper module; inherited upstream files remain for provenance. See [release readiness](docs/RELEASE-CHECKLIST.md). Generated artifacts are ignored. Local ad-hoc-signed builds are not notarized; this is not a public release.
