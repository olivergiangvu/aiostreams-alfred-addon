<p align="center"><img src="docs/assets/workflow-icon.svg" width="100" alt="AIOStreams Add-on"></p>

# AIOStreams Add-on for Alfred 6

A keyboard-first macOS companion for AIOStreams. Search movies and shows, manage your library, choose sources and hand off playback to AIOStreams Desktop.

**[Download Stable 2.2.3](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/download/v2.2.3/AIOStreams-Addon-2.2.3.alfredworkflow)** · [Latest release](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/latest) · [User guide](docs/USER-GUIDE.md) · [Screenshots](docs/screenshots/README.md)

![Continue Watching with native context menu](docs/screenshots/2.1.0-continue-watching.webp)

*Historical 2.1.0 capture; original version label retained. Current season navigation is continuous rather than paginated.*

## Install

Requires Alfred 6 with workflow support, AIOStreams Desktop and a compatible authenticated HTTPS Jellyfin endpoint. The universal helper targets macOS 13+ (Alfred or Desktop may require a newer OS).

1. Download and double-click the workflow to import into Alfred. Existing users import as an update.
2. Run `aiop-connect` in Alfred and connect to the same server/profile as Desktop.
3. Run `aiop` to browse, or `aiop Toy Story` to search.

No Terminal, Python or Xcode needed for the released installer. Set your optional global launcher in Alfred Preferences.

## What you can do

- Browse Search, Continue Watching, Next Up, Catalogs, Favorites and Pinned Catalogs.
- Use native right-click menus or keyboard More Actions, with state-aware watch/favorite/pin actions.
- Open Movie/Series Details, manage favorites and watch state, and scroll through a whole season.
- Resume a remembered source when still available, or inspect video, audio and subtitle details in the source picker.
- Explore More Like This, cast/crew and filmographies.
- Refresh the current screen, retain selection where possible and reuse cached artwork.

## 2.2.3 — Info activation hotfix

Open Info from Movie or Series Details using the native button, focused Return, or ⌘I. All three activate the same existing Info action. No change to playback, watch history, Favorites, caches or server configuration. [Release notes](docs/RELEASE-NOTES-2.2.3.md).

## 2.2.2 — Favorites hotfix

Favorites loads 12 titles per page on demand, recovers short pages, reuses recently visited pages and refills after removal. No Continue Watching or server changes. [Release notes](docs/RELEASE-NOTES-2.2.2.md).

## 2.1.3 — Watch-state hotfix

Keep movie and episode watch history independent of active rewatch positions. Detail playback labels distinguish Play, Resume with position, and Replay. Continue Watching show posters use verified series completion instead of an individual episode's watched state. Completed movies remain dismissible from Continue Watching without resetting watch history. See [2.1.3 release notes](docs/RELEASE-NOTES-2.1.3.md).

### 2.1.2 — Continuous Seasons

Browse all seasons in a continuous horizontal poster rail, with trackpad scrolling, arrow-key selection and restored season focus. Open episodes or the contextual menu without switching pages. Watch badges and artwork remain visible. Episode lists and long synopses retain their independent scrolling.

### 2.1.1

Read the full episode synopsis in place with native scrolling and text selection. The synopsis resets when changing episodes; artwork and playback controls stay fixed. No extra metadata request or separate detail screen.

### 2.1.0

Native context menus, simplified toolbar, title-level heart/checkmark controls, Mark Watched Until Here, continuous Episode List and faster cache-first Continue Watching refresh. Series-wide watch changes require confirmation. Some actions require native server support.

| Series Details | Episode List |
| --- | --- |
| ![Series Details — continuous horizontal Seasons, 2.1.2](docs/screenshots/2.1.2-season-rail.webp) | ![Episode List — historical 2.1.0](docs/screenshots/2.1.0-episode-list.webp) |

## Essential shortcuts

| Key | Action |
| --- | --- |
| ⌘L / ⌘1 | Focus search / previous search |
| ⌘2 / ⌘3 | Continue Watching / Catalogs |
| ⌘4 / ⌘5 | Favorites / Pinned Catalogs |
| ⌘P / ⌘S / ⌘D | Play or resume / Sources / Desktop |
| ⌘⇧A | More Actions |
| ⌘R / ⌘K | Refresh / Shortcut directory |

See the [complete navigation guide](docs/HOTKEYS.md).

## Documentation

| For users | For developers |
| --- | --- |
| [User guide](docs/USER-GUIDE.md) | [Architecture](docs/ARCHITECTURE.md) |
| [Keyboard shortcuts](docs/HOTKEYS.md) | [Release process](docs/RELEASE-PROCESS.md) |
| [Troubleshooting](docs/TROUBLESHOOTING.md) | [Release verification](docs/RELEASE-CHECKLIST.md) |
| | [Local-first development / Mac QA](docs/LOCAL-DEVELOPMENT.md) |
| [Screenshot gallery](docs/screenshots/README.md) | [Development history](docs/history/README.md) |

[Changelog](CHANGELOG.md) · [Release notes](docs/RELEASE-NOTES-2.2.3.md) · [Third-party notices](docs/THIRD-PARTY-NOTICES.md)

## Privacy and compatibility

Passwords and sessions are handled through the secure dialog and macOS Keychain. Playback and tracker synchronization are handled by Desktop/server; this workflow is not a media player or direct tracker client. Do not share credentials or signed source URLs. The helper is ad-hoc signed, not notarized; clean-machine and Intel execution are not independently certified.

Independent community project. Native UI primitives derived from [Popped by Emilio Ayala](https://github.com/ayala/popped).
