# Alpha.1 — native context popup PoC

1. Open Browse/Catalog/Continue Watching and select a title. Toolbar ellipsis and Cmd+Shift+A open a native menu with applicable actions; cancel does not navigate or start API requests.
2. Movie and episode: Play/Resume, Select Source and Open Desktop use selected item, retain source loading/cancel. Series: Open Series and Open Desktop. Episode list: Open Series opens the parent series; unaired episode cannot play.
3. Favorite/Pin menu routes use exact selected Movie/Series or Catalog. Existing buttons and hotkeys still work. More Like This stays visible.
4. Right-click a different unselected poster, choose Inspect selected item (QA), compare footer label to the clicked poster vs prior selected one. Repeat selected/unselected rows, episodes, seasons and catalogs. No mutation from right-click in Alpha.1. Season probe only confirms selection presence, not identity.
5. Escape closes popup; reopen after Back/Refresh; verify no stale request action. Loading/help/settings/source screens do not expose unrelated actions.
6. Check toolbar width at default and minimum window size, light/dark modes, keyboard behavior and no regressions in 2.0.4 Refresh, artwork and progress. No CI claim of native runtime success.

Drop/watch APIs and continuous list remain out of Alpha.1.

## Alpha.1.1 — right-click targeting probe

Owner reported 6/7 checks passed on Alpha.1; right-click target unconfirmed. Select A, right-click B on its poster/row, invoke Inspect cell context (QA) or Inspect DataView context (QA), whichever Alfred exposes. Footer compares the cell data UID and selected UID (titles shown locally); trace logs only target/scope/MATCH, DIFFERENT, NO CELL DATA or NO SELECTION. A DIFFERENT result with Cell B and Selected A proves cell context is independently available. MATCH with both B proves selection also changed. NO CELL DATA means that scope cannot safely identify the right-click target. Repeat with another item, Season, Catalog, Episode. No real right-click mutation. Toolbar and existing popup unchanged.

## Alpha.2 — real cell context actions (candidate)

Owner screenshots confirmed MATCH on Alien: Earth and DIFFERENT on Doctor X while Alien: Earth remained selected. Alpha.1.1 targeting gate accepted. Alpha.2 replaces diagnostics with cell-root actions. Native per-row menu property updates are experimental; More Actions fallback opens the filtered popup from cell data.

1. Select A, right-click B, verify menu and Escape retain A. Note direct menu or More Actions fallback.
2. Open Details on B; verify B, not A. Back/Refresh, test Play/Resume and Select Source on B.
3. Test Movie, Series, aired/unaired Episode, Season, Catalog; only relevant actions. Season opens clicked season; unaired cannot play.
4. Toggle a Movie/Series favorite and pin/unpin a catalog with A selected and B clicked. Verify B alone changes; A stays selected if still present. Undo test changes.
5. Repeat after paging, artwork pulses, Back/Refresh and cached reopening. Missing/stale cell data must not act on A.
6. Toolbar ellipsis and Cmd+Shift+A still target selection; existing buttons, shortcuts and More Like This unchanged. No new drop/watch state commands. Stable 2.0.4 untouched.

Native macOS QA required before acceptance.

## Alpha.2.1 — complete Continue Watching context actions (candidate)

Owner confirmed direct native popup on selected and non-selected posters with no fallback. Alpha.2 excluded Episode favorites because server favorites are Movie/Series only. Alpha.2.1 resolves clicked Episode to verified parent Series at execution time, reuses existing favorite mutation, and preserves the original selection. No speculative mutation when opening menus. Adds Mark Watched/Unwatched for Movie/Episode, clear resume for resumable CW items, and capability-gated series Drop from Next Up. These are separate server operations, not local hides or synthetic history. Bulk Series/Season watch edits and toolbar migration remain separate.

- With Alien selected, right-click Doctor X: Add / Remove Series Favorites targets Doctor X parent, never Alien or episode ID. Toggle back after confirming Favorites.
- Confirm Mark Watched/Unwatched on a disposable Movie/Episode; verify server/Desktop and undo as appropriate. Unaired episode cannot be marked from the episode list.
- Remove from Continue Watching clears only resume; it may reappear as Next Up. Drop Series from Next Up is distinct and may sync to trackers; test on a disposable series only. No unsupported-server mutation.
- Verify retained selection, refresh, paging, old cache invalidation and no regression in existing routes. Native macOS tests pending.

## Alpha.2.2 — one Continue Watching removal action

Owner requested one UX action for Resume and Next Up. Movie clears resume; Series/episode preflights native drop support and parent identity, clears the clicked episode's nonzero resume if present, then drops the series. No watched/unwatched or favorite writes. Drop failure after clearing is explicitly reported; no silent retry or rollback. Other resume points for the same series are not bulk cleared. Test Movie resume, Episode resume and Next Up with a disposable title, including unsupported server and stale selection. Confirm shelf after refresh; runtime QA pending.

## Alpha.3 — dynamic menu and continuous episodes

- Real state: one Mark Watched/Unwatched, one Add/Remove Favorites, one Pin/Unpin. Unknown state is not guessed; the corresponding action is omitted until refresh. Episode poster favorites are resolved with a bounded batch lookup of parent Series, not the episode flag. Explicit actions are idempotent, not blind toggles.
- Episode list has no UI pagination; fetch all server pages (100 per request, max 2000), render one native scrollable list and whole-list summary. Preserve selection and existing progressive artwork. Mark Watched Until Here uses the native capability-gated PlayedUpTo endpoint (includes preceding regular seasons per server semantics); no fallback bulk writes. Test with disposable content.
- Verify JoJo S02 all 48 rows, crossing E12/E13, scrolling, selection on Back, and unchanged other grids. Toolbar migration remains separate pending acceptance. Native QA pending.

## Alpha.3 acceptance

Owner reported 8/8 PASS: dynamic watched, favorites and pin labels; watched until here; JoJo S02 all 48 episodes with continuous keyboard/trackpad scrolling; source Back selection; unified Continue Watching removal and no regression. Exact accepted source b2f3e24c6e1d735444ed1e6dcfe90ef95112cf36; CI 50028089291 succeeded.

## Alpha.4 — toolbar migration

- Header retains Search, Continue Watching, Catalogs, Favorites navigation, Pinned navigation, More Actions, Settings. Secondary controls (Details on browse, Desktop, Sources, favorite toggle, catalog pin) are hidden with their scopes; primary Play/Resume, Info, More Like This and Seasons remain. Existing keyboard bindings stay.
- Test header at default/min width, complete CW label, keyboard arrows through ellipsis, no focus traps, no duplicate secondary controls on Movie/Series/Episode/Catalog. Test right-click and Cmd+Shift+A actions, Cmd+I/S/D/P, Cmd+Shift+B/P, Back, source cancel, refresh, info/similar and continuous list. Stable 2.0.4 untouched; native QA pending.

## Alpha.4 acceptance / Alpha.4.1 targeted refinement

Owner reported 7/8 PASS. All migrated controls, shortcuts, navigation, context actions, continuous episodes and previous functionality accepted; header layout not accepted. Additional feedback: UI refinement and refresh/loading performance. Alpha.4.1 removes legacy header action scopes from the active layout (retains hidden compatibility IDs), checks exact width budget of the six visible controls, overlaps parent favorite lookup with artwork cache processing, and restores warm Continue Watching immediately before revalidation through the existing request-guarded pulse. Cold refresh remains live. No change to watch mutation or source resolver. Measure actual warm/cold timings, check header and refresh error state; do not claim server-side speedup without measurements.

## Alpha.4.1.1 — static validation repair

Owner local build of 8188d09 stopped at the obsolete three-child root assertion (before Swift compilation or installer generation). Update the exact root inventory to include the hidden compatibility container and assert its four hidden scopes and children. Preserve the artwork planes, foreground order, header budget and all runtime code. Re-run full validation/build; native UI and speed QA still pending.

## Alpha.4.1.1 acceptance and Beta.1 entry

Owner reported 6/6 PASS; CI #139 successful. Screenshots verify untruncated header and unified navigation, but both CW menus omit Favorites for some episodes while Filmography shows it. Handler sample CW 3.15s, detail 275ms, episode list 54ms, filmography 235ms. The optional 3s parent lookup is a suspect, not proven. Beta.1 bounds that lookup to 1.2s, caches verified parent flags for 60s per account, invalidates them on mutation, revalidates on deep CW refresh and exposes a read-only Favorites… fallback if unknown (opens a second menu with the exact action; never toggles blindly). Test both menu entry points with known/unknown flags, independent target, refresh after mutation, account switching and warm/cold timings. Other UI and accepted actions unchanged; native Beta QA pending.

## Beta.1 acceptance / Beta.2 title-level controls

Owner accepted Beta.1 7/7; CW screenshot Handler 464 ms, series detail 659 ms, episode list 323 ms. Add compact heart and checkmark controls on Movie/Series Detail, independent of navigation Favorites. Explicit desired state when known; unknown reads first. Preserve existing Cmd+Shift+B and add Cmd+Shift+W for title watch state; arrows and Return include new controls. Series-level native PlayedItems bulk action requires explicit second confirmation and may include specials/unaired episodes under upstream server semantics; CW episode retains single-episode action and adds Series Watch State… resolving the parent on demand. No automatic bulk mutation. Test disposable titles, cancel/confirm, icon state, menu parity, selected season, tracker state and accepted Beta.1 regression. Native QA pending.

## Beta.2 acceptance / Beta.3 feature freeze

Owner reported Beta.2 8/8 PASS. CI #141 completed successfully. Owner rejected the additional Series Watch State… entry on Continue Watching episode menus as out of scope. Beta.3 removes that entry and its Episode-derived bulk route; full-series mutations require a verified actual Series target on a title screen, with confirmation retained. Keep the detail heart/checkmark, series poster actions, episode actions and watched-up-to. Invalidate serialized browse/detail menu cache schema; preserve watch-summary cache after successful favorite-only mutation, while retaining invalidation for actual watch changes and ambiguous failures. No other feature changes.

Regression: CW native right-click and More Actions have the same seven actions for a resumable unwatched nonfavorite Episode; check reverse states and Next Up; no Series Watch State… on Episode. Verify title heart/checkmark and confirmation, shortcuts, selection, source/episode Back, refresh error behavior, watch summary and repeat warm/cold timing. Native QA and repeated benchmarks pending. Stable 2.0.4 unchanged.

## Beta.3 acceptance / RC1

Owner explicitly reported Beta.3 8/8 PASS, including both CW menus, title controls, scope, refresh, performance regression, continuous episodes, playback and navigation. Exact accepted commit 389ee85a38f9c493890bf9252728b9dc3781c21c; CI #142 (50048345811) succeeded. Freeze on release/2.1.0 with final numeric version and release documentation; no functional source changes. Stable 2.0.4 remains public until explicit owner approval of the exact immutable RC artifact. Verify checksum, source commit, package identity, upgrade and launch, contextual actions and watch state, episode scrolling/playback, refresh/cache, shortcuts and selection. Owner also requested replacing README and gallery screenshots with two newly supplied captures at official publication; original image bytes must be verified before committing, preserve historical gallery and actual captured labels. Screenshot changes are documentation-only after promotion if not present in candidate. No new feature scope. Clean-machine and Intel runtime not certified.

## RC1 acceptance / Stable publication

Owner explicitly approved RC1 4/4 and immutable candidate run 50049659649, source 7f87e2da6232b1106f217f71a6dfe19892e5c4b5. Artifact 17114492916 passed archive and installer checksum verification. Promotion 50051962074 succeeded without rebuilding; public Latest v2.1.0 published 2026-12-17 12:23:32 UTC, five assets verified, tag and main initially matched candidate. Screenshot refresh is documentation-only; two original Beta.3 captures available locally, three additional screenshots requested but original bytes not exposed in current file listing. No clean-machine/Intel runtime certification.

## Documentation closeout

The owner-provided screenshot update was pushed on main after publication (725e31fd2ab529fb2a195256a44310bbaa0e0ad9). All three final 2.1.0 images and two Beta.3 historical images are present; release tag and installer unchanged. User-facing documentation is consolidated for Stable 2.1.0; earlier QA evidence remains historical.
