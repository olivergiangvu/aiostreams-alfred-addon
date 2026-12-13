# Build, install and operate

Current version: **0.1.0** (verified build; published privately). See [changelog](../CHANGELOG.md).

## Requirements

- macOS with Alfred 6 workflow support, Python 3 and Xcode command line tools.
- AIOStreams Desktop and compatible authenticated Jellyfin endpoint.
- Same server and profile in the add-on and Desktop.

## Existing installation

```sh
git pull --ff-only
python3 build.py && open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Import as an update. The display name is AIOStreams Add-on; the bundle identifier, keyword `aiop`, account storage, settings and installer filename remain unchanged.

## First installation

Import the generated workflow, open Configure Workflow, optionally enter the HTTPS Jellyfin endpoint and username, then run `aiop-connect` in Alfred. Enter the password in the secure native dialog. The authenticated session is stored in macOS Keychain. Leave the endpoint field blank if its path contains a private credential and enter it in the dialog instead. A changed server/profile requires reconnecting. The Terminal setup script remains a developer fallback. Do not share a password, token or server URL containing credentials. To disconnect, run `aiop-connect` and choose Disconnect (confirmation required). A new ad-hoc-signed executable may prompt for Keychain access after an update.

## Daily use

- `aiop` opens the browser; `aiop Toy Story` searches.
- Configure the optional native Hotkey Trigger in Alfred Preferences → Workflows → AIOStreams Add-on. Use Double Option (confirmed working on the owner's Mac) or another free shortcut. Action: Pass through to workflow; Argument: None. It is unassigned in the shipped package.
- Type at least two characters in the search field and press Return or click the magnifier to submit and display results. A temporary purple Searching… indicator replaces the existing heading below the search field, with a matching footer message and then the result count and Search API/cache status. With timing enabled, API and handler durations help distinguish server latency from local processing. Cmd+1 returns to the last rendered search, including its scope and page; if there is no previous search it focuses the field. Cmd+L focuses the field without searching. Blank submissions keep the current screen rather than opening Continue Watching. Previous search navigation is session-local; expired metadata is refreshed from the active server. Browse with arrows and Return; Cmd+2/3 open Continue Watching / Catalogs. Cmd+K opens the current keyboard directory.
- In Sources, Cmd+F focuses filter, Return applies it, Cmd+Shift+F clears it, Cmd+Shift+C copies original filename. Cmd+R refreshes the backend.
- In Catalogs, select a catalog and use Pin / Unpin or Cmd+Shift+P. Pinned catalogs have a pin icon and appear first when Pinned first is enabled. Cmd+5 or the pin toolbar button opens Pinned Catalogs; Option+6 selects Pinned within Catalogs.
- Cmd+4 or the heart icon opens server Favorites. Select a movie or series in Search/Catalogs/Favorites or open its title detail, then Cmd+Shift+B or the plus/minus action button adds/removes it. Episode rows and provider catalogs are not themselves favorite targets; open the parent show to save it. A heart marker on the poster reflects the last reported favorite state. Reopen Favorites to refresh from the server.
- Settings provides display preferences, separate/combined search, default home view, cache clearing and read-only diagnostics. Click the Default home view control or press Cmd+Option+7 to cycle Continue Watching, Catalogs, Favorites and Pinned Catalogs. Existing pinned-catalog home choices remain pinned catalogs. A keyword with a query always searches.

No direct stream playback or direct Trakt writes; playback uses Desktop native links. Provider metadata can be incomplete. See [architecture](../docs/ARCHITECTURE.md).

In Settings, Cmd+Option+8 toggles footer timing; Cmd+Option+9 toggles pinned-first catalog ordering. Run checks and Copy report show aggregate performance for up to 64 completed samples in the current session. No telemetry is sent; the aggregate excludes query text, titles, account IDs and URLs. Favorite writes use the same Jellyfin user as Desktop; tracker propagation, if enabled, is handled by the server.

## Development history

[Archived preview milestones](../docs/history/preview-milestones.md) preserve early experiments and older limitations. Use the current release notes rather than the historical instructions.
