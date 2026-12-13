# 0.1.0 beta — release notes

## RC1.3 — minimal search feedback refinement

- Keep the RC1.2 layout, toolbar, 6×2 poster grid, scopes and footer timings. Replace the existing 24-point heading slot temporarily with a compact high-contrast purple Searching… / Opening search results… indicator (16-point semibold), immediately below the search input. No new persistent banner, window size change, web view or animation.
- Show it using the immediate native JSON action before the async helper. Restore the original heading on completion, invalid input, error or superseding navigation. Existing request UUID guards remain; no API, timeout, query scope or playback changes.
- User screenshot in RC1.2 reported 11.77 s Search API-stage and 11.82 s Handler, so this iteration addresses visibility rather than promising server acceleration.
- Acceptance: test Return, magnifier and Cmd+1 from Continue Watching/Favorites/Catalogs, successful/empty/error results, and superseding navigation. Confirm no grid shift and normal heading restored. Static source audit only; native Mac rendering and full build remain pending.

## RC1.2 — native Search event and visible progress

The owner reports slow or absent Search response from Continue Watching and Favorites in RC1.1. Exact native event failure is not reproduced here.

- Replace scoped Return binding with the documented TextField actioned event, passing self.text. The magnifier passes search.text; both share the same asynchronous search-action handler. No competing Return shortcut is installed in the search input zone.
- Apply lightweight JSON status feedback (Searching… or Opening search results…) and stop the old artwork/prefetch pulse before the asynchronous script. The handler retains the existing request UUID guard and returns either the result grid or an explicit message. Previously running transfers may still complete, but stale responses are rejected.
- Separate Search API-stage timing from total handler duration in the footer when timing is enabled. Cached search windows show Search cache hit. If both separate search requests fail, show an explicit failure; if one fails, retain existing partial-result behavior. Preserve current API timeout policy, search limits, account configuration and server data.
- Cmd+1 still returns to the last search result scope/page; Cmd+L focuses input. Blank/short input still produces guidance. Stopping the pulse on submission can pause unfinished artwork even for invalid input; reopening the browse view resumes normal artwork loading.

Acceptance: from Continue Watching and Favorites, try Return and magnifier separately, during and after initial artwork loading. Observe immediate status, API/handler timing, result transition and repeated queries. Validate blank input, Cmd+1, source playback and global hotkey. Static audit only; full Mac build and runtime verification pending. No claim of confirmed native fix until owner tests.

Earlier RC1.1 event binding notes below are historical.

## RC1.1 — search submission and return to results

- Reported regression: pressing Return after typing did not display results reliably on the owner's Mac, while Cmd+1 did. Exact native event failure has not been reproduced in this environment.
- Return is scoped to the search input zone (not the global window); the magnifier uses the same single asynchronous script. One search request owner validates the query, creates the request UUID and renders the result. No duplicate textfield actioned event. Other controls keep their contextual Return behavior.
- Cmd+1 is now Return to search results: restore the last rendered search key, scope and page via the existing account-scoped Back cache or live refresh. With no earlier search, focus the search field. The search field is restored to the rendered query. Cmd+L only focuses search.
- Empty/short submissions do not begin a request. Last-search state is session-local. No persistent query history added. Existing account, global hotkey, Favorites, Pinned Catalogs and playback paths unchanged.
- Added 12 route/validation assertions and generated UI binding checks. Static source audit only; full macOS test/build and actual Return dispatch need UAT.

Earlier RC1 shortcut semantics below are historical.

## RC1 — search submission and build isolation

Beta 5 and Beta 5.1 accepted by the owner.

- Search magnifier lives in the search group, not navigation. Return in the field, magnifier and Cmd+1 submit the same action; Cmd+L focuses search. Blank or one-character submissions show guidance without switching to Continue Watching. Keyword launch and default home routing are unchanged.
- Extract nine unchanged UI helper primitives into preview/ui_components.py with original attribution; active build no longer imports legacy poster_ui.py. Preserve inherited source/history pending full dependency and rights review.
- Add portable --validate-only mode for generated UI, metadata and asset inputs. Build verifies exact archive entry inventory and packaged asset bytes in addition to existing tests and integrity checks.
- Retain Favorites Cmd+4, Pinned Catalogs Cmd+5, session, preferences and package filename. No public distribution or default branch change.

See [release readiness](RELEASE-CHECKLIST.md) for dependency inventory, actual Mac acceptance and remaining publication gates. Full build and visual UAT are pending.

## Beta 5.1 — Favorites and Pinned Catalogs

- Restore the native AIOStreams meaning of Favorites: server-backed movies and series, heart icon, Cmd+4.
- Rename local catalog shortcuts to Pinned Catalogs: pin icon, Cmd+5, Option+6 within Catalogs; pinned rows use a filled pin rather than a star.
- Place the two navigation buttons after Catalogs, in keyboard order. Move the title mutation control to the action group and use plus/minus symbols rather than a second heart. Cmd+Shift+B remains the title favorite toggle; Cmd+Shift+P remains the catalog pin toggle.
- Rename the catalog-order preference to Pinned first. Default home can now select server Favorites separately from Pinned Catalogs. Existing saved homeView=favorites continues opening the pinned catalog group; no migration of stored IDs or server state.
- Preserve the installed bundle ID, account/session, server API, Double Option and existing playback behavior.

Acceptance: confirm toolbar order and glyphs, Cmd+4 and Cmd+5 destinations, pin/unpin and add/remove independently, four default home choices and migration of previous pinned home. Check Settings and keyboard directory fit the native window. Static audit only; full Mac build and visual/runtime UAT remain pending.

Earlier release sections below are historical; their shortcut mappings are superseded by Beta 5.1.

## Beta 5 — server Watchlist, customization and performance profiling

Baseline: Beta 4 (63a1cb9), owner confirmed acceptance. The server Watchlist was added at the owner's request during Beta 5, separate from Beta 4 local catalog pins.

- Watchlist: Cmd+5 or the heart toolbar button opens live server favorites (movies and series), 12 posters per page. Back and pagination fetch current server data. Cmd+Shift+B or the heart-circle button adds/removes a selected title. Detail screens use the parent series or movie ID, not the selected playback source. A filled heart on detail and heart marker on a poster reflect the last reported server state. Episode rows and catalog folders are not direct watchlist targets.
- Match upstream Desktop's Jellyfin favorite protocol: GET Items with IsFavorite=true and current authenticated user; GET UserItems/{id}/UserData to obtain current flag; POST/DELETE UserFavoriteItems/{id} for explicit mutation. Require returned IsFavorite confirmation. Do not automatically retry ambiguous writes. Invalidate browse/detail/prefetch caches after a write; refresh browse results and retain selection if still present. If the response is unconfirmed, reopen the Watchlist to verify. No direct watched/progress/Trakt mutation, no duplicate local media watchlist. The server may propagate changes to its configured watchlist-capable trackers.
- Settings reorganized in two columns. Cmd+Option+8 toggles footer latency display (default on); Cmd+Option+9 toggles favorites-first catalog order (default on). Both are backward-compatible persisted preferences; disabling favorites-first does not remove pins.
- Run checks and Copy report include the last 64 completed samples from the current launch session: average and nearest-rank p95 handler timings, PlaybackInfo, local filter, search-window and catalog-definition cache outcomes, and initial poster readiness. Cache ratios include explicit fresh requests as misses; partial search responses and unknown outcomes are not counted in cache ratios. Timings are helper-side, not native paint or end-to-end latency, and can include completed error responses. No direct measurement of upstream provider latency or artwork download completion is claimed.
- Profiling uses a bounded private temporary file of only numeric durations, coarse categories and counts, reset at launch and account change; no account IDs, query strings, URLs, filenames or titles, no telemetry. Hiding footer timing does not disable profiling.
- Keep Double Option, aiop, Cmd+Shift+F, secure onboarding, server-backed playback and local favorite catalogs unchanged.

### Acceptance

1. Build/import and check Beta 5 footer, existing connection, Double Option and all previous settings.
2. Compare Watchlist with Desktop using the same server/profile. Add a movie and a series via Alfred, refresh Desktop, then remove via Alfred. Add/remove via Desktop and reopen Alfred Watchlist. Verify both directions; allow any server-side refresh delay.
3. Test paging and removing the final title on a page, empty list, Back and source-specific playback/resume. Attempt the toggle in an unsupported view; no write should occur. Test on a second profile if available.
4. Toggle timing off/on and provider/favorites-first ordering, reopen Alfred and verify persistence.
5. In one launch, do several searches, switch search scopes within the cache window, browse catalogs and change category, load sources and apply a local filter. Run checks and copy report; confirm counts, timing and cache ratios, no personal information. Relaunch to confirm profile resets.
6. Regression: account management, favorites, catalog navigation, search, Continue Watching, Source Filter, diagnostics and all established shortcuts.

Static source audit: 50 mapped buttons, 43 unique root shortcuts. 22 isolated profiling assertions and 19 isolated watchlist target/badge assertions passed on Linux using extracted helpers and minimal dependencies. Full repository test suite now includes mocked authenticated HTTP requests for listing, state read, add and remove; those integration tests and generated UI checks have not been run here. macOS build, actual Alfred layout, live server writes and tracker propagation require owner UAT. No public release or branch restructuring yet.

Upstream evidence (pinned reference used during development): [library routes](https://github.com/Viren070/AIOStreams/blob/cebeee53a48dd914302b1ac1b4589aadaae239c6/packages/server/src/routes/jellyfin/library.ts), [favorite routes](https://github.com/Viren070/AIOStreams/blob/cebeee53a48dd914302b1ac1b4589aadaae239c6/packages/server/src/routes/jellyfin/playstate.ts).

## Beta 4 — favorite catalogs and quick access

Baseline: Beta 3 (5564e29), owner accepted all 16 UAT items.

- Catalogs has Pin / Unpin (Cmd+Shift+P), star icons for favorites, favorites-first ordering within each group, and a Favorites category (Option+6). Cmd+4 opens the favorites group from anywhere. Favorite changes are local only; they do not modify server settings, server favorites, watch state or Trakt.
- Pin/unpin validates the selected ID against the account's available catalog list (live or existing short-lived UserViews cache). Selection is restored if still present. Favorites filtering intersects stored IDs with the available catalog list. Unavailable IDs remain saved but are not displayed.
- Favorite IDs are normalized, deduplicated, capped at 256 and stored atomically in the local Application Support directory. Storage is partitioned by a hash of normalized server and authenticated user ID rather than per-login device ID. Cache clearing and disconnect preserve preferences and favorites for a future reconnect. Different accounts do not share favorite lists. This is local personalization, not cross-device synchronization.
- Settings gains Default home view (Cmd+Option+7), cycling Continue Watching, Catalogs and Favorites. Existing preferences default to Continue Watching. Explicit keyword queries override the home preference; other navigation keys retain existing behavior.
- Double Option launcher, native onboarding, source filter and all established playback/session behavior are unchanged.

### Acceptance

1. Build/import, verify footer and diagnostic version 0.1.0-beta.4. Existing account, settings and Double Option remain working.
2. Open Catalogs; pin two entries and check star, ordering and counter. Open a pinned catalog, Back, confirm selection. Filter catalog names; pin/unpin using mouse and shortcut.
3. Cmd+4 and Option+6 show only current account favorites. Unpin the last one and verify the empty state. Cache clear, close and reopen Alfred; favorites persist.
4. Cycle the home setting, reopen workflow with no query, and verify each view. Explicit aiop query still searches. Restore Continue Watching if desired.
5. When a second test profile is available, verify no favorites leak between profiles and reconnecting the original profile restores its favorites.
6. Verify source selector, native playback, resume, search grouping, diagnostics and existing hotkeys.

Static inventory: 46 mapped buttons, 39 unique root shortcuts. Sixteen isolated Swift assertions passed on Linux using the extracted favorite/filter/home helpers and a minimal item DTO. New tests are in the repository suite; full macOS build, live persistence, keyboard and layout remain to be validated.

## Beta 3 — native account configuration and onboarding

- Alfred Configure Workflow now has optional HTTPS Jellyfin server and username/profile fields, blank by default. Non-secret values only: if the server path contains a configuration credential, leave the field empty and enter it in the connection dialog. No password or access-token field in Alfred preferences.
- New `aiop-connect` keyword opens a native macOS dialog with a secure password field; login and UserViews validation complete before replacing the existing Keychain session. Cancel and unsuccessful connection leave the old session intact. Disconnect requires explicit confirmation and clears local display/metadata state without changing server watch history.
- The current workflow settings are checked against the stored account before network-backed browsing, artwork, prefetch or diagnostics. When server/profile changes, sign in again. Empty settings preserve older sessions; legacy Keychain entries remain compatible. A single active account is supported.
- Double Option in Alfred is the preferred optional global launcher, confirmed by the owner; no BTT dependency, no shipped global assignment. Clear Source Filter remains Cmd+Shift+F.
- Existing installer path, bundle identifier, keyword and preferences are unchanged. Local developer setup script remains available.

### First use

Import the workflow; in Configure Workflow fill the optional server/profile fields (or leave both blank to enter them privately at sign-in), save, run `aiop-connect`, enter the password, and open `aiop`. Desktop must use the same profile. The password is not passed as a script argument or workflow variable and is not persisted; the authenticated session is stored in Keychain.

### Acceptance

- Existing session with blank configuration still browses; configure a matching server/profile and repeat.
- A clean installation displays fields and the connect keyword. Valid login enables browsing. Cancel, wrong password, invalid URL and unavailable server do not overwrite a good session. Changed configuration requires reconnect; no silent use of old account.
- Disconnect and reconnect, verify no stale source rows and correct server watch state. Keep artwork cache partitioned by account.
- Verify no credentials in workflow defaults, command arguments, diagnostics or published screenshots; no Terminal needed for account setup of the installed package.
- Build/package, Alfred native dialog and environment propagation, Keychain permission prompts and Double Option after import require Mac UAT.

14 isolated Swift configuration assertions passed on Linux; full repository Swift tests and macOS build not executed here. Public distribution still requires clean-machine tests, asset/permission review and release packaging. Private beta remains the scope.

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
