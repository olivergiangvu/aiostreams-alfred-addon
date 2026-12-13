# Build, install and operate

Current candidate: **0.1.0-beta.2**. See [release notes](../docs/BETA-0.1.0.md).

## Requirements

- macOS with Alfred 6 workflow support, Python 3 and Xcode command line tools.
- AIOStreams Desktop and compatible authenticated Jellyfin endpoint.
- Same server and profile in the add-on and Desktop.

## Existing installation

```sh
git pull --ff-only
python3 preview/build.py && open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Import as an update. The display name changes to AIOStreams Add-on, but the bundle identifier, keyword `aiop`, account storage, settings and installer filename remain unchanged.

## First installation

Build first, run `bash preview/setup.sh`, then import the generated workflow. The password is read locally; session is stored in macOS Keychain. Do not share a password, token or server URL containing credentials. To remove the local session run `.build/aio-preview/aio-preview disconnect`. A new ad-hoc-signed executable may prompt for Keychain access after an update.

## Daily use

- `aiop` opens the browser; `aiop Toy Story` searches.
- Configure the optional native Hotkey Trigger in Alfred Preferences → Workflows → AIOStreams Add-on. Use a free shortcut, e.g. Ctrl+Option+Cmd+M. Action: Pass through to workflow; Argument: None. It is unassigned in the shipped package.
- Browse with arrows and Return; Cmd+1/2/3 for Search / Continue Watching / Catalogs. Cmd+K opens the current keyboard directory.
- In Sources, Cmd+F focuses filter, Return applies it, Cmd+Shift+F clears it, Cmd+Shift+C copies original filename. Cmd+R refreshes the backend.
- Settings provides display preferences, separate/combined search, cache clearing and read-only diagnostics.

No direct stream playback or direct Trakt writes; playback uses Desktop native links. Provider metadata can be incomplete. See [architecture](../docs/ARCHITECTURE.md).

## Development history

[Archived preview milestones](../docs/history/preview-milestones.md) preserve early experiments and older limitations. Use the current release notes rather than the historical instructions.
