# Changelog

## 2.2.3 — Info activation hotfix

- Fix Series and Movie Details Info activation by click and focused Return; all three entry points use the existing Cmd-I action.
- Owner accepted 2.2.3-beta.1 on `b2b6d840` with 6/6 functional checks passing. Final numeric version and release documentation are frozen; exact universal installer verification and publication approval are pending.
- Harden Mac-first release tooling: independently approved installer and manifest SHA256, complete pre/post-publication asset checks, no rebuild over an existing release output, hosted build on manual dispatch only. Offline regression suite: 30/30 PASS. Verified prior 2.2.2 release's five real assets read-only.
- [Release notes](docs/RELEASE-NOTES-2.2.3.md) · [QA and release gates](docs/RELEASE-CHECKLIST.md)

## 2.2.3-beta.1 — Info activation hotfix

- Route the Series/Movie Details Info button, scoped Return and Cmd-I through the same existing contextual Info action.
- Add static regression coverage for action parity and a single scoped Return binding. Owner Mac acceptance 6/6 PASS; no changes to playback, watch state, caches or layout.

## 2.2.2

- Favorites: bounded page loading, short-page recovery, duplicate ID filtering, recently visited page cache and refill after removal.
- Native arm64 local build and owner acceptance passed on `b0ff7609`; universal Stable v2.2.2 published at `de4239dd`. The exact five assets were re-verified against GitHub metadata before preparing 2.2.3.
- [Release notes](docs/RELEASE-NOTES-2.2.2.md)

## 2.2.1

- Verify missing playback events against server watch state before clearing stale Continue Watching progress. Preserve active rewatches and newer events.
- [Release notes](docs/RELEASE-NOTES-2.2.1.md)

## 2.2.0

- [Continue Watching and live synchronization, episode ratings and usability improvements](docs/RELEASE-NOTES-2.2.0.md)

## 2.1.3 — Stable (2026-12-17 UTC)

- Beta.4 accepted by owner 18/18 (12 core + 6 final regression); development macOS CI 50123206040 succeeded on `047ab433bcd92f79f13fbed8edef05ecd15d5117`.
- Freeze the accepted watch-state hotfix with final numeric version and updated documentation only. Movie and episode rewatch positions remain independent of watch history; CW series poster completion is independently verified. No new runtime changes.
- RC1 owner acceptance 4/4 passed on exact candidate run 50126555831 attempt 1, artifact 17149053898. Owner explicitly approved promotion. Promotion 50128308843 succeeded; public Latest v2.1.3 published 2026-12-17T18:38:00Z, without rebuilding. Tag and main initially matched frozen candidate `0c5384d77afbe84225467fb7ce76a5662384ef87`; all five release asset digests verified. Installer SHA256 `842f75852d7f479f11483ce6a2aae78843f7e90d8b57e2229607f2b2bb30abd0`. See [release verification](docs/RELEASE-CHECKLIST.md).

## 2.1.3-beta.4 — CW poster identity and test fixture

- Fix beta.3 season context-menu fixture: declare parent kind Series; keep assertion and route validation.
- Continue Watching series artwork uses verified parent completion, not the represented episode's watched tick. Active episode offset and playback identity remain independent; completed show posters do not show a rewatch progress bar. Explicit Replay/offset text remains episode-scoped.
- Verify parent completion only for eligible visible rows in existing bounded metadata pulses, cache briefly, and share fresh detail evidence. Remove ambiguous watched count from CW footer. Native QA pending; stable unchanged.

## 2.1.3-beta.3 — independent episode rewatch progress

- Owner accepted Movie UI in beta.2. Extend the same independent watched/resume semantics to episodes, including CW artwork, episode row, playback label and scoped Next Up rewatch target.
- Episode playback uses its own ID and offset. Completed series/seasons retain completion state; exact verified season evidence also reconciles the series header on Back when IDs match.
- Native Series/Episode QA pending; Stable 2.1.2 unchanged.

## 2.1.3-beta.2 — movie resume and season evidence

- Movie Detail displays the resume offset and renders the progress bar, including watched movies with active rewatch positions. Keep watched history independent of progress and dismissal.
- Always consult the bounded series episode-count batch (navigation cached); an aggregate alone cannot decorate a season as completed. Reserve room for all three season card text lines.
- Owner/native QA pending. Stable 2.1.2 unchanged.

## 2.1.3-beta.1 — watch-state consistency

- Continue Watching movie dismissal is available independent of resume position. Completed movies without a resume point show Replay; active rewatch positions remain playable without changing watched history. Series/episode dismissal unchanged.
- Prefer verified episode counts over season aggregates, including the exact previously opened season on Back. Unknown/incomplete evidence cannot produce a watched tick. Invalidate obsolete browse/detail presentation cache versions, keep artwork and authentication.
- Native owner QA pending; Stable 2.1.2 unchanged.

## 2.1.2 — Stable (2026-12-17)

- Beta 1 accepted by owner 8/8, macOS CI #145 passed. Freeze the accepted runtime with final numeric version and updated user documentation. Owner RC1 4/4; published 2026-12-17 15:53:32 UTC from candidate run 50087267631 attempt 2, artifact 17131794418, promotion 50094066703. No rebuild. Installer SHA256 `f7c4787e5b7ea341007b2e52ef8697a4aad78b3ac43c70af5d773bb3825ffc20`.

## 2.1.2-beta.1 — continuous horizontal season rail

- Owner approved isolated horizontal WebKit PoC 5/5. Replace season pages with fixed-width horizontally scrollable cards, local selection and explicit open, validated native context bridge, and existing watch badges/artwork. Remove season paging only. Cold artwork uses a bounded batch before rail render to avoid scroll-resetting updates. Native integration QA passed 8/8.

## 2.1.1 — Stable (2026-12-17)

- Beta 1 accepted by owner 6/6; macOS CI 50078592188 passed. Freeze the accepted runtime with final numeric version; documentation updated. Owner approved exact RC1 artifact 4/4; published 2026-12-17 14:56:06 UTC. Candidate run 50080142655, promotion run 50081683461, source 052c9671868e0938719cc21f8643dd58470dfc4e. Installer SHA256 `4ce9acc7e8fa0b461c430bca14f2229c884e8353089df745ac97a941af6267b1`. No rebuild.

## 2.1.1-beta.1 — episode synopsis reader

- Replace the clipped episode description label with the existing native read-only, scrollable text reader pattern. Preserve full text, reset reader position when episode changes, keep artwork and playback controls fixed. Keyboard access through Play → Synopsis and Tab; no extra metadata fetch or separate episode detail screen. macOS native QA passed 6/6 on corrected test fixture commit 0c8bc81. Stable 2.1.0 and v3.0 Live TV research remain independent.

## 2.1.0 — Stable (2026-12-17)

- Beta.3 accepted by owner 8/8; CI #142 succeeded. Freeze the accepted runtime with final numeric version, updated user guide and shortcut documentation, and versioned release notes. No runtime feature changes beyond version metadata.

- Published at 2026-12-17 12:23:32 UTC (19:23:32 Vietnam). Owner approved exact RC artifact 17114492916, 4/4 PASS. Candidate CI 50049659649 and no-rebuild promotion 50051962074 succeeded. Latest v2.1.0 is public, non-draft and non-prerelease. Tag and main verified at candidate 7f87e2da6232b1106f217f71a6dfe19892e5c4b5 before documentation-only follow-up. All five asset digests verified; installer SHA256 `a7b4f73387ac03239ef324ad33d0507c467b835476ed1865dd10d1e05aea39e9`, archive SHA256 `65f541fdb16dfa9965138872b519e03cbad968a0d7de02c508685f340018f8fd`. No macOS rebuild after approval.

## 2.1.0-beta.3 — feature freeze and final menu cleanup

- Beta.2 accepted 8/8; CI #141 passed. Remove out-of-scope Series Watch State… from Continue Watching episodes and reject legacy Episode-derived bulk routes. Preserve title-level controls and confirmed series actions on Series titles.
- Invalidate serialized menu caches; retain verified watch summaries after successful favorite-only changes. Add exact CW action inventory/parity and bulk-target scope regression tests. No new features; native QA pending.

## 2.1.0-beta.2 — title-level Favorites and watch state

- Beta.1 accepted 7/7. Compact heart/checkmark controls in Movie/Series Detail; explicit state actions, keyboard navigation, existing Favorites shortcut and new Cmd+Shift+W. Keep secondary toolbar cleanup.
- Add series-level watch actions with explicit confirmation, native server bulk semantics and on-demand parent watch state from CW episodes; retain episode-level actions. Preserve selected season and invalidate cached menus. Native QA pending.

## 2.1.0-beta.1 — integration and favorite-state resilience

- Alpha.4.1.1 accepted 6/6; CI #139 passed. Keep accepted layout and navigation. Short-lived account-scoped verified parent favorite state, shorter optional batch timeout, explicit read-only Favorites… fallback when state is unknown. Deep Continue Watching refresh revalidates; mutation invalidates flags. No blind toggle or guessed favorite label. Native QA pending.

## 2.1.0-alpha.4.1.1 — validation hotfix

- Update the strict root layout assertion for the hidden compatibility container introduced in alpha.4.1, including checks of its scope inventory and hidden state. No runtime changes.

## 2.1.0-alpha.4.1 — header and refresh refinement

- Owner accepted 7/8 Alpha.4 QA; header remains open. Isolate hidden legacy controls from actual toolbar layout, explicitly budget button widths, preserve full Continue Watching text and search space. No action/shortcut changes.
- Warm Continue Watching refresh restores cached shelf before background revalidation; prioritize metadata over artwork on refresh. Parallelize parent favorite lookup with local artwork work. No claim of measured speedup yet.

## 2.1.0-alpha.4 — toolbar migration candidate

- Alpha.3 accepted by owner 8/8; macOS CI 50028089291 passed. Move browse Details/Desktop/Sources, favorite toggle, catalog pin, and detail/episode Sources/Desktop out of visible button rows. Preserve global shortcuts and primary structural controls, widen Continue Watching, reclaim Search space, and route focus through More Actions. Legacy controls stay hidden for schema compatibility. Native QA pending.

## 2.1.0-alpha.3 — dynamic state and continuous episodes

- Replace paired or combined context entries with exact current-state actions; explicit desired-state mutation, verified parent Series favorites, no guessed unknown state. Native watched-up-to for aired episodes.
- Fetch complete season into one continuous native list, hide episode-only page controls, keep progressive artwork and selection; other grid pagination unchanged. Toolbar migration pending. Native QA pending.

## 2.1.0-alpha.2.2 — unified Continue Watching removal

- One Remove from Continue Watching action: movie clears resume; episode/series uses native series drop and clears the clicked episode resume first when nonzero. Preflight capability and parent before mutation, preserve watch history, explicitly report partial failure. No bulk resume reset. Invalidate old browse menu cache. Native QA pending.

## 2.1.0-alpha.2.1 — expanded context actions candidate

- Owner confirmed direct native context menus. Episode Favorites now resolve to the verified parent Series on explicit invocation, reusing the server favorite handler. Episode list exposes parent Favorites too.
- Add explicit Movie/Episode Mark Watched/Unwatched, dismiss resumable item without marking unwatched, and capability-gated Drop Series from Next Up. Reuse AIOStreams native Jellyfin endpoints; no independent watch store. Refresh caches and preserve selection when available. Bulk season/series watch editing and toolbar migration deferred. Native QA pending.

## 2.1.0-alpha.2 — native cell actions candidate

- Owner screenshots confirmed independent clicked cell and keyboard selection. Replace QA probes with Movie/Series/Episode/Season/Catalog actions using shared route planner. Guard clicked UID, active view and request; no selection fallback.
- Experimental per-row native menus; cell-root More Actions fallback. Favorite/pin refresh preserves original selection where possible. Existing toolbar and shortcuts unchanged. Native QA pending; stable 2.0.4 untouched.

## 2.1.0-alpha.1.1 — right-click targeting QA

- Alpha.1 owner acceptance 6/7; remaining target check uses native DataView and cell-root menu probes comparing documented `{data:uid}` with selected UID. No mutation, title-free diagnostic trace. Existing working popup unchanged.

## 2.1.0-alpha.1 — native action menu proof of concept

- Add a shared native Alfred popup via toolbar ellipsis and Cmd+Shift+A. Freeze the selected item and request at menu opening, reuse existing navigation/playback/source/favorites/pinning routes, reject superseded requests. No additional browse API calls.
- Right-click on poster, result, episode, season and catalog views exposes a non-mutating selection inspection item. Verify Alfred's clicked/selected semantics before moving real actions to right-click. Keep all existing buttons and More Like This during the PoC.
- Drop/watch mutations, toolbar migration and continuous episode list are subsequent development milestones. Stable remains 2.0.4.

## 2.0.4 — Stable

- Consolidates accepted Global Refresh, refresh feedback and poster-loading/cache improvements. Regular-season watch accuracy and existing Back shortcuts remain unchanged.
- Owner accepted 7/7 Beta.2 checks on `834515bd155a1f7026eb6d04db718caa153c5199`; [candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49982425805) passed. Local beta installer SHA256 `9ea05e13a8db07bff4f518361c9b06a314d5cce3b5f1c7526d00a9e559d632ae`.
- Runtime changes from accepted Beta.2 are version strings only. Final numeric-version installer was built once, accepted and promoted without recompiling.

- Published 2026-12-17 05:43:29 UTC (12:43:29 Vietnam). Final source `88f2f179791b1486c70973a1ed737d877adfd09f`; [build 49983859388](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49983859388) and [Ubuntu promotion 49985925138](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49985925138) succeeded. Owner confirmed 4/4 Final RC checks and explicitly approved exact artifact 17083892997. Archive SHA256 `48be672dd2bef77a4f132e8473367cea5662d904edd92a523645f682fd30f37c`; installer SHA256 `b3394caba4bbd70922aedeae1dba47ad4bcaab5e27a8b7bb274e54622f3dc10f`. Public release is Latest, non-draft, non-prerelease; five uploaded assets verified by promotion and installer digest matched independently. Tag and main verified at candidate SHA before this documentation-only commit. No rebuild after acceptance.

## 2.0.4-beta.2 — visible refresh and artwork cache reuse

- Show the existing high-contrast header indicator for accepted refreshes; ordinary screen contents remain visible. Source refresh uses its existing loading overlay with a refresh caption. Finish/error feedback retains partial/failure notices.
- Restore cached browse posters directly from disk on Back; visible artwork uses six-image batches and six connections maximum. Metadata and lookahead remain bounded at four. Shorter poster pulse delay, fewer intermediate pruning scans and unchanged context writes. Aggregate poster timing traces contain no title or URL.
- Preserve the last complete Continue Watching snapshot for failed explicit refreshes. No keyboard changes. Candidate pending macOS CI and runtime QA.

## 2.0.4-beta.1 — refresh and artwork responsiveness

- Cmd+R reloads the active data-backed screen from AIOStreams, preserving browse page/filter and available selections; Sources and More Like This keep their existing live refresh paths. Settings reloads local preferences. Loading/help guards remain.
- Split poster work into visible image, verified watch-summary and speculative lookahead phases. No episode-count network request blocks a visible image batch. Keep regular-season-only watch calculations and artwork cache.
- Candidate pending local runtime QA and CI. No measured latency claim yet.

## 2.0.3 — Stable

- Consolidates the accepted Beta.4 series watch-state, planned-progress and Specials exclusion fixes. Catalog and Series Details use verified regular-season totals; Season 0 remains independently tracked. Caught-up titles with upcoming episodes display a clock, not a completion tick.
- Owner accepted all six submitted checks. Exact candidate `eade3c4349b02420b8d6bce92aea51b33359c906`; [macOS candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49861298937) passed. Stable v2.0.3 was published on 2026-12-17 (Vietnam local time) after successful local macOS build, tests and checksum verification. Hosted stable CI build was cancelled; GitHub release assets and matching installer digest verified.
- Runtime changes after acceptance are version strings only. Earlier beta entries below are historical, not current behavior.

## 2.0.3-beta.4 — exclude Specials from series progress

- Series progress, remaining count, completion and clock use verified regular-season episodes only (ParentIndexNumber > 0). Season 0 retains its own artwork, counts, watch state and playback.
- Extend existing bounded progressive enrichment to visible series with watch data, including partial aggregates that may contain Specials; hide unverified series badges/progress instead of showing contaminated totals. Invalidate older summary and browse snapshots.
- Dexter regression: 17/20 regular watched = 85%, 3 unaired, clock; 20 unwatched Specials remain in Season 0 only. Candidate pending owner QA and macOS CI.

## 2.0.3-beta.3 — verified planned progress and unaired clock

- Replace the caught-up 100% fallback with verified episode totals. Reuse existing count metadata and a short-lived account-scoped summary cache; enrich visible ambiguous posters in the existing four-row progressive queue, even when artwork is already cached.
- Show a clock in the numeric badge slot when verified unaired episodes remain and no aired episodes are unwatched. Keep remaining counts, completed ticks, and existing playback routes.
- No fabricated progress or clock on unavailable/incomplete count data. Candidate pending macOS CI and owner QA.

## 2.0.3-beta.2 — restore caught-up artwork progress

- Separate the artwork progress percentage from the completed-series tick. Catalogs show aired-only full progress with Caught up; detail header uses verified planned episode progress when the existing complete count response is available.
- Keep completed titles tick-only, zero progress hidden and season bars unchanged. No additional network requests.

## 2.0.3-beta.1 — series completion UI candidate

- Distinguish caught-up ongoing or unknown-status series from completed series. Do not show a full-series watched tick from aired-only aggregate progress.
- Keep season total progress, existing episode availability, movie/episode completion, playback routing and server watch history unchanged. Reuse existing episode-count batch to suppress detail completion if unaired episodes are known; preserve the result through progressive artwork.
- Candidate only; owner acceptance and macOS CI pending.

## 2.0.2 — Stable

- Fix duplicate backdrop during source loading by using a single window-level artwork plane and temporarily hiding the normal artwork and content groups.
- Preserve logo/title, episode context, Cancel, keyboard activation, remembered-source validation, and the existing source-picker route. Restore the prior screen after cancellation or failure without clearing its artwork or selection.
- Owner accepted all 8 checks and supplied two visual QA captures. Candidate macOS CI [49720017216](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49720017216) passed on `2118722`. Stable build and publication both passed in CI run 49721061133; v2.0.2 published as Latest on 2026-12-16.

## 2.0.1 — Stable

- Fix Episode List Play/Resume, Return, confirmed mouse activation and Cmd+P bypassing the native source picker. Share Continue Watching's live remembered-version validation, cinematic loading and source fallback.
- Preserve resume position, episode identity and existing source-picker Back route. Explicit Sources and Desktop remain separate.
- Owner accepted all 10 submitted checks on Beta.1; macOS CI run 49589152137 passed on 0c10348. Stable v2.0.1 was published after successful local macOS build, regression tests and checksum verification on the owner's Mac (2026-12-16 local time). Hosted stable CI was cancelled; GitHub release assets and installer digest verified.

## 2.0.0 — Stable (2026-12-15)

- Intelligent Continue Watching: reuse the previously handed-off version only if currently offered, preserving resume offset; otherwise open the source picker.
- Cinematic source loading, per-row exact-source Copy Link, metadata clipboard and long-text reader.
- Cast/crew discovery and person profiles.
- Add More Like This recommendations and refine filmography, artwork warming and selection retention.
- Complete physical keyboard navigation across toolbar, content, catalog/source filters, settings and footer; restore valid focus after Help and empty states.
- Preserve workflow identity, playback handoff and existing account preferences.
- Owner reports all acceptance checks passed on Beta.5; candidate CI run 49569722077 passed on 5a80f0f. Stable build and publication are gated by the versioned macOS CI workflow. Clean-machine/Intel runtime and notarization are not certified.

## 0.1.2 — Continue Watching expansion and performance

- Expand the Resume/Next Up index to up to 150 candidates before deduplication, retaining 12 posters per page.
- Preload artwork for the next two pages and reuse an account-scoped snapshot for 15 minutes.
- Restore cached lists on reopen, expand the index asynchronously after initial display and retain a complete snapshot on a failed deep refresh.
- Add safe request error reporting, deep-fetch timeout and pagination/expansion-policy regression coverage.
- Owner accepted all nine Beta.2 QA checks on the existing Mac; stable artifact validation is required before publication.

## 0.1.1 — source selection hotfix

- Fix mouse activation on the Source Selection screen: clicking a playable source now uses the same playback action as Return.
- Preserve keyboard navigation, filtering, refresh, provider notices and other browse interactions.
- Update generated UI regression checks. Owner reported all eight hotfix acceptance checks passed on the existing Mac; versioned release build validation is still required.

## 0.1.0 — first stable version (published privately)

- Preserve the owner-accepted RC2 runtime and installed identity; update package and diagnostics version to 0.1.0.
- Prepare versioned installer, checksums, source-commit build information and distribution notices using the release builder.
- macOS CI build, both Swift suites, universal slices, archive validation and checksums passed. Publish only after clean installation, history/privacy and redistribution gates are satisfied. The v0.1.0 release was originally published in the private repository. As of 2026-12-14 the repository is listed as public; outstanding release checklist items remain unverified.

## 0.1.0-rc.2 — repository cleanup

- Accepted RC1.3 baseline ee30753; preserve UI, playback, account, Favorites, Pinned Catalogs and shortcuts.
- Remove 78 inherited legacy files from active tree (old root build.py replaced by native entry). Full baseline retained on archive/pre-rc2-legacy and in Git history.
- Archive detailed Preview/Beta/RC1 notes; refresh documentation, screenshot capture and contributor instructions.
- Retain runtime identity and installer path; only version strings change in the active product.
- Add third-party notices, troubleshooting and public release gates.

## RC1–RC1.3

Standalone UI helpers, search submission and return to previous results, native Return feedback, high-contrast transient search indicator and API/handler timing.

## Beta 1–5.1

Secure onboarding, Double Option, local pinned catalogs, configurable home view, server Favorites, performance diagnostics and navigation refinement.

Full development record: [Beta and RC1 history](docs/history/BETA-0.1.0.md), [Preview milestones](docs/history/preview-milestones.md), [foundation decisions](docs/history/foundation-architecture.md). Historical commands and shortcuts may be obsolete.

