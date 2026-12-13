# 0.1.0-beta.1 — personal-use beta candidate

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
