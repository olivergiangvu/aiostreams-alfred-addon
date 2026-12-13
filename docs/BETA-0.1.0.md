# 0.1.0 beta — release notes

## Beta 2 — workflow identity, documentation and launch

Baseline: Beta 1 (efc905f), with 3.24 accepted by owner. Personal-use candidate, not a public release.

- Restore Cmd+Shift+F for Clear Source Filter after the owner removed the conflicting BTT shortcut. Remove Beta 1's Cmd+Option+F mapping. Tooltips, directory, footer and validation match.
- Add a native, unassigned Hotkey Trigger wired to the existing UI. Suggested Ctrl+Option+Cmd+M only if available. Configure the hotkey on the Mac; no new global listener.
- Add original companion mark (media cards and play triangle) in vector documentation and dependency-free 512×512 transparent PNG at package root. This is not the official AIOStreams logo.
- Rename workflow display name to AIOStreams Add-on, retaining bundle identifier, keyword `aiop`, Keychain service, existing UI IDs and package path. Add workflow web address and configuration notes.
- Ignore local build outputs; replace obsolete architecture/setup docs with current descriptions and preserve older notes under docs/history. Keep inherited code, attribution and shared assets pending an explicit dependency audit.
- Provide actual Mac screenshot capture guide and script. Beta 2 captures are pending; no fabricated screenshot.
- Extend build checks for launcher wiring, unset hotkey and packaged PNG. Retain prior tests, universal slices, code signature, ZIP integrity and checksum.

## Update and acceptance

```sh
git pull --ff-only && python3 preview/build.py && open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

1. Full build passes; footer and diagnostics show 0.1.0-beta.2. Icon appears in Alfred workflow list and keyword results; existing session/settings retained.
2. With BTT enabled, Cmd+Shift+F clears loaded source filters; Cmd+F focuses filter; Cmd+Option+F no longer clears the source list.
3. Assign a free hotkey in Alfred; direct launch opens the same browser as `aiop`. Check no global conflict and retest after workflow update.
4. Regression: Search scopes and paging, Continue Watching/resume, Catalogs, source filter and exact version handoff, diagnostics.
5. Capture actual Beta 2 screens with the [screenshot guide](screenshots/README.md); review for privacy before committing.

Static checks in repository source are not proof of successful macOS rendering or native trigger behavior. External shortcut availability is unknown until tested. Per-action customizable internal hotkeys and physical removal of legacy source are not part of Beta 2.

## Rollback

Build accepted 3.24 in a separate worktree without resetting the active checkout:

```sh
git worktree add --detach ../aiostreams-3.24-rollback 6e91b5197512940e6561ab553ae505d79a6ea11e
cd ../aiostreams-3.24-rollback
python3 preview/build.py && open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

## Previous release (historical)

### 0.1.0-beta.1 — personal-use beta candidate

Baseline: 3.24 with build hotfix 6e91b51; owner reported checklist complete. This candidate does not publish a GitHub Release or change the installed workflow identity.

## Changes

- Clear Source Filter moves from Cmd+Shift+F to Cmd+Option+F to avoid the user's BetterTouchTool binding. The old binding is removed from generated UI; the registry, button tooltip, help overlay and footer agree. Cmd+F still focuses the appropriate filter. The visible clear button is unchanged. The new binding has no duplicate in the add-on root registry, but external global bindings cannot be checked from this repository.
- Version is aligned across UI, package and diagnostic report. Keep the previous bundle identifier, keyword, Keychain service and settings schema. The existing package filename and build path are deliberately unchanged.
- Build retains all previous verification and additionally compares the archived runtime and UI to the verified build inputs, checks runtime executable bits and bundle identifier, and prints the SHA256 of the resulting workflow. This is a locally ad-hoc-signed build, not notarized or a trust guarantee.
- Current installation documentation replaces the obsolete prototype status. Playback, search, watch state, backend, cache behavior and native handoff have not changed.

## Update

Run the standard commands from your checkout of feature/jellyfin-foundation:

```sh
git pull --ff-only && python3 preview/build.py && open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Existing users do not need to run setup again unless Keychain access or the stored account requires it. Keep Alfred's existing workflow selected for replacement.

## Beta acceptance

1. Build completes, including both test suites, generated UI checks, universal architectures, signature verification, archive/runtime checks and checksum. Version shows 0.1.0-beta.1 in the footer and diagnostic report.
2. With BetterTouchTool enabled, open Sources and filter a large list. Cmd+F focuses the field; Cmd+Option+F and the clear button restore the list. The old shortcut no longer invokes add-on clearing. Check the new binding is not intercepted by a global shortcut.
3. Search Movies/Shows against Desktop on the same profile; verify scope and pagination, catalog navigation and Back.
4. Check source selection, copied filename, resume position, native playback handoff and server-backed watched state.
5. Restart Alfred and verify persisted settings and connection; run diagnostics and inspect the sanitized report.

Static source audit: 43 mapped buttons, 35 unique root shortcuts, old clear binding absent and new one present exactly once in the root. Full generated UI validation, macOS build and Beta UAT remain to be run. No new public distribution.

## Rollback if needed

Use the accepted 3.24 commit in a separate worktree; do not reset or overwrite the active branch:

```sh
git worktree add --detach ../aiostreams-3.24-rollback 6e91b5197512940e6561ab553ae505d79a6ea11e
cd ../aiostreams-3.24-rollback
python3 preview/build.py && open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Known limits: no full Desktop UI parity for People, Live TV, collections or stock Jellyfin episode search; one account session, provider-dependent metadata, native macOS focus behavior and external global shortcut conflicts. Public distribution requires a separate review of attribution, permissions, packaging and compatibility; not part of beta.1.
