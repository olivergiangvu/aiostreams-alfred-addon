<p align="center"><img src="docs/assets/workflow-icon.svg" width="112" alt="AIOStreams Add-on icon"></p>

# AIOStreams Add-on for Alfred 6

A native keyboard-first media companion for AIOStreams Desktop. Browse your server, find a title, choose a source and hand off playback to Desktop.

**v0.1.0 — first stable release.** Independent project, not an official AIOStreams or Alfred release.

[![Release v0.1.0](https://img.shields.io/badge/Release-v0.1.0-7253c6)](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v0.1.0) [![Download Alfred workflow](https://img.shields.io/badge/Download-.alfredworkflow-7253c6)](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/download/v0.1.0/AIOStreams-Addon-0.1.0.alfredworkflow)

**[Download AIOStreams-Addon-0.1.0.alfredworkflow](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/download/v0.1.0/AIOStreams-Addon-0.1.0.alfredworkflow)** · [Release notes and checksums](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v0.1.0)

The repository is currently listed as public on GitHub. v0.1.0 was originally published privately. See the [release checklist](docs/RELEASE-CHECKLIST.md) for outstanding clean-machine, privacy and redistribution verification; public visibility alone does not certify those gates.

![Continue Watching — RC2](docs/screenshots/rc2-continue-watching.webp)

*Continue Watching · 0.1.0-rc.2*

## Features

- Movie and series search, scopes, pagination and previous search results.
- Continue Watching, Next Up, title and episode details, artwork and server-backed resume.
- Server Favorites and separate local Pinned Catalogs.
- Compact source selector, original filename, quality/audio/subtitle metadata, local filtering and native playback handoff.
- Custom home view, artwork/cache preferences, keyboard directory and local performance diagnostics.

## Install or update

1. [Download the verified v0.1.0 installer](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/download/v0.1.0/AIOStreams-Addon-0.1.0.alfredworkflow).
2. Double-click the file and import into Alfred.
3. Run `aiop-connect` and connect your server/profile. Then open `aiop`.

No compiler or Terminal required for the prebuilt installer.

### Optional source build

Requires Alfred 6 workflow support, AIOStreams Desktop and a compatible authenticated HTTPS Jellyfin endpoint. For a source build, use Python 3 and Xcode command line tools on macOS. Runtime targets macOS 13+ on arm64/x86_64; Alfred/Desktop may impose newer requirements. Clean-machine compatibility is not yet certified.

```sh
git switch main
git pull --ff-only
python3 build.py
open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Existing users import as an update. The old `python3 preview/build.py` command, package path and installed identity are retained. Local ad-hoc signed builds may prompt for Keychain access. The installer is attached to the published v0.1.0 release. The release was originally published privately; current repository visibility is public. See the release checklist for remaining verification gates. Maintainers: run `python3 scripts/build-release.py` for a versioned installer, SHA-256 manifest and notices. See [release checklist](docs/RELEASE-CHECKLIST.md).

## Connect your account

1. Open Alfred Preferences → Workflows → AIOStreams Add-on → Configure Workflow.
2. Optionally enter server URL and username/profile. Leave the URL blank if its path contains credentials.
3. Run `aiop-connect` in Alfred; enter credentials in the secure macOS dialog.
4. Open `aiop` or `aiop Toy Story`. Use the same server/profile as Desktop.

Password is not stored in workflow variables; the session stays in Keychain. No Terminal required for account setup of an installed package.

## Quick launch and shortcuts

Configure Double Option directly in Alfred's optional Hotkey Trigger (or choose any unused shortcut). No BetterTouchTool dependency or shipped global key.

| Shortcut | Action |
| --- | --- |
| Return in search field / magnifier | Submit new search |
| Cmd+1 | Previous search results |
| Cmd+L | Focus search |
| Cmd+2 | Continue Watching |
| Cmd+3 | Catalogs |
| Cmd+4 | Favorites |
| Cmd+5 | Pinned Catalogs |
| Cmd+Shift+B | Add/remove media Favorite |
| Cmd+Shift+P | Pin/unpin catalog |
| Cmd+F / Cmd+Shift+F | Focus filter / clear source filter |
| Cmd+Shift+C | Copy original source filename |
| Cmd+R | Refresh sources |
| Cmd+K | Keyboard directory |

## Screenshots

![Search results — RC1.2](docs/screenshots/rc1.2-search.webp)

*Search results · 0.1.0-rc.1.2*

![Series details — Preview 3.15.1](docs/screenshots/preview3.15.1-series-details.webp)

*Series details · 0.1.0-preview.3.15.1 — title artwork, ratings, season grid and watch progress (earlier navigation layout).*

![Episode list — RC2](docs/screenshots/rc2-episode-list.webp)

*Episode list · 0.1.0-rc.2 — episode navigation, watched state, preview artwork, synopsis and playback controls.*

See the [full screenshot gallery](docs/screenshots/README.md) for Sources, Favorites, Settings and development history. All images are actual workflow captures; older builds retain their original version labels.

## Documentation

- [User guide](preview/README.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Hotkeys](docs/HOTKEYS.md)
- [Changelog](CHANGELOG.md)
- [Troubleshooting](docs/TROUBLESHOOTING.md)
- [Release readiness](docs/RELEASE-CHECKLIST.md)
- [Third-party notices and privacy](docs/THIRD-PARTY-NOTICES.md)

## Development and credits

Run `python3 build.py --validate-only` for generated UI, metadata and asset checks. Full macOS builds run both Swift suites and verify universal binary and exact archive contents.

Native UI primitives derived from [Popped by Emilio Ayala](https://github.com/ayala/popped). Original materials preserved in [archive/pre-rc2-legacy](https://github.com/olivergiangvu/aiostreams-alfred-addon/tree/archive/pre-rc2-legacy) and Git history. 
