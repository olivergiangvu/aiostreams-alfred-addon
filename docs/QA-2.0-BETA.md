# 2.0 integration QA — beta entry and release gates

Status: Beta.1 smoke accepted and exact-commit CI green, 2026-12-15. Daily-use stability phase. Stable v0.1.2 unchanged. No public beta tag or release.

## Baseline and candidate

- Runtime navigation reference: Alpha.4.12, 86df90074955a9a775b01f50c8a91d57794aaf91, owner 11/11 PASS. CI 49557753598 cancelled; no CI claim.
- Rejected artwork experiment: Alpha.4.13, 11e05599b17423d0cf731302f96fe8d9b998cc61. Owner 5/7: both cold/warm latency failed; artwork, navigation, refresh selection, paging/Back and normal screens passed.
- Accepted integration baseline: Alpha.4.14, a6c29b7254078c0e166ca0fd384a596aba7e5368; owner 16/16 and [macOS CI 49559815603](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49559815603) success.
- Accepted smoke/daily-use baseline: 2.0.0-beta.1, d8451deecfc8ea759588c43f0a591a8af3082a8b, version-only executable change relative to Alpha.4.14. Owner 6/6; exact [macOS CI 49561868687](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49561868687) success.
- Prior functional owner acceptance: Alpha.1.4/2 source and playback; Alpha.3/3.7 people discovery; Alpha.4.3 recommendations and refresh. These are historical checks, not a fresh integration result.

## Gate A — Alpha.4.14 performance restoration

Use the same titles, account, server and connection for 4.12 and 4.13 where possible. Cold artwork means an uncached title/page, not a destructive clearing of unrelated data. Record end-to-end time from More Like This to interactive grid separately from artwork readiness. Compare at least two cold and two warm opens; note missing artwork and server variability. No fixed performance threshold was agreed.

- [ ] Cold page opens with responsive UI and acceptable time compared with 4.12.
- [ ] Warm page opens with acceptable time and correct artwork.
- [ ] Initial selected poster and default focus are correct without Cmd+L.
- [ ] Complete Search/Refresh/Grid directional cycle including top-row boundary.
- [ ] Return and Cmd+R refresh retain available selection; paging restores the correct boundary and item.
- [ ] Missing art, empty recommendations, failed refresh and Back behave correctly.
- [ ] Normal Search, Continue Watching and Series Details remain unchanged.

The 4.13 artwork policy has been rejected based on owner latency QA. 4.14 restores the 4.12 policy while retaining explicit selection; verify the combined change. If it fails, isolate the explicit-selection delta against 4.12 rather than adding new features. Gate B can be tested on the same candidate, but promotion requires both gates.

## Gate B — Integration runtime matrix (consolidated owner acceptance; residual edge cases open)

| Workstream | Checks |
| --- | --- |
| WS20-01 | Continue Watching remembered offered source, stale/missing source picker, correct resume offset, episode isolation, explicit Sources, cancellation |
| WS20-02 | Source loading backdrop/logo fallback, source refresh, native copy icon and Cmd+C exact source, no playback on copy, filter and cancellation |
| WS20-03 | Info field copy and Copy All, long synopsis, original text and normal search text copy |
| WS20-04 | Movie/Series details, current season/page, cast/crew Profile, filmography filters, nested Back and offset/selection |
| WS20-05 | Similar lazy entry, 12 per page, nested Back, refresh retain/empty/error/expired states, selection, all arrow boundaries |
| Cross-cutting | Search, catalogs, Favorites, Pinned Catalogs, toolbar/hotkeys, settings/cache, account scope, rapid navigation and no stuck loading |
| Performance | Cold/warm Search, Continue Watching, Sources, Details, Filmography and Similar; distinguish API handler time from interactive readiness |
| Packaging | Exact commit macOS CI, Swift suites, universal binary, signature/archive checks, installer SHA256, import preserves configuration and Keychain |

Record PASS/FAIL/not tested against the exact installed version. Do not infer runtime from CI or vice versa. Apple Silicon owner QA does not establish Intel runtime compatibility.

## Gate C — Beta candidate and release

Only after Gate A decision and Gate B integration acceptance: bump beta version on development branch, green exact-commit CI, owner import/runtime confirmation, checksums and release notes. Keep stable main/tags/releases untouched. Public distribution also requires separate privacy, third-party rights and clean-install review; see RELEASE-CHECKLIST.md. No automatic promotion.

Deferred, not part of integration acceptance: Desktop source-history interoperability and Resume/From Start UX unless explicitly approved.

## Owner acceptance record — Alpha.4.14 (2026-12-15)

All 16 submitted checks passed. No additional notes. This is the owner-reported result, not a measured timing benchmark or exhaustive certification of the larger matrix above.

| Group | Passed checks | Result |
| --- | --- | --- |
| A | Cold and warm Similar speed restored; artwork loading preserves focus; full Search/Refresh/Grid cycle | 4/4 |
| B | Remembered source/resume; missing or stale source picker; loading/refresh/filter/cancel; icon and Cmd+C copy without playback | 4/4 |
| C | Details/current season; Info/Cast/Crew/Profile/Filmography; Copy Field/All; Similar pagination/refresh/nested Back | 4/4 |
| D | Search/Catalogs/Favorites/Pinned; hotkeys/settings/cache; rapid navigation without stuck loading/focus loss; configuration/Keychain preserved | 4/4 |

Exact baseline CI: 49559815603 success. Gate A/B accepted for the consolidated tested scope. The earlier granular checklist remains a reference for edge cases, not a claim that every individual item was separately tested. Numerical benchmarks, missing artwork/empty/expired/failure edge cases, clean-install, Intel runtime and public distribution gates remain unverified unless independently recorded.

## Beta.1 smoke and extended stability QA

- [x] Exact Beta.1 commit CI passes, including artifact checksum generation/verification. Local download checksum and BUILD-INFO review not separately reported by owner.
- [x] Upgrade imports with same configuration/Keychain and correct Beta.1 version.
- [x] Search, Continue Watching and playback smoke.
- [x] More Like This speed, navigation and refresh smoke (detailed cold/warm/page/Back covered by Alpha.4.14 integration).
- [x] Sources/copy, Info/Profile/Filmography/Back smoke.
- [ ] Extended daily use: rapid navigation, repeated playback, cancellation and error recovery; no regression. Record duration and issues actually observed.
- [ ] Edge cases not individually verified in Alpha acceptance: empty/expired Similar, failed refresh retaining snapshot, missing artwork, account isolation, clean setup and Intel runtime where available.

No automatic RC or stable release. Public distribution requires privacy, licensing, and clean-install review separately.

## Beta.1 owner smoke acceptance — 2026-12-15

Owner 6/6 PASS: import and exact version, configuration/Keychain, Search/Continue Watching/playback, Similar speed/navigation/refresh, Sources/Copy Link/Info, Profile/Filmography/Back. Exact CI 49561868687 succeeded. Development artifact ID 16892945470 is available at verification time; expiry 2026-12-29 14:24:58 UTC. Preserve a local copy before expiry. Artifact-service digest is not the installer checksum; use the included SHA256SUMS.txt to verify the installer.

Hold Beta.1 for normal daily use (suggested 3–5 days, not a completed test). No rebuild or Beta.2 unless a specific issue is found. RC preparation may proceed in documentation only; see docs/QA-2.0-RC.md. Do not infer exceptional-state, clean-install or Intel runtime success from smoke/CI.

## Beta.2 reopened navigation scope
User requested cross-screen arrow consistency before RC. Test normal poster modes first/second row, list results, Catalog/Pinned filter after category/filter change, Source first/nonfirst row, empty filter, Refresh Return, overlays, paging, cache restoration, artwork hydration and playback/copy regression. Beta.1 remains known-good reference. Remaining secondary-control audit and release gates open.

## Beta.2 acceptance and Beta.3 scope
Owner Beta.2 navigation 19/19 PASS; exact CI 49563909761 success. Beta.3 tests secondary control accessibility, skip disabled/hidden, toolbar/category/footer layout, bottom boundary including partial pages and filtering, settings column transitions and Return, modal focus restoration, source filter and episode paging. Retest Beta.2 upper boundaries, Similar speed and selection. Empty Similar Refresh Down retains accepted native binding; empty state/runtime validation still required. No stable changes.

## Beta.4 physical navigation correction
Owner reports Beta.3 inconsistent Search-to-toolbar direction and missing footer routes. Verify all screens: Search Right -> toolbar, first toolbar Left -> correct Search, Search Up does not jump sideways; toolbar Down enters visible content/header; row movement remains native; Season/episode bottom, movie/episode buttons, last Info field, footer return origin and disabled pager; preserve text editing alternatives, Similar top boundary, performance, playback and copy. Do not claim Beta.3 acceptance. Stable untouched.

## Beta.4 acceptance / Beta.5 focus completeness
Owner Beta.4 24/24 PASS (twelve screens × two physical paths); CI exact result pending at verification. Beta.5: retest normal Similar Refresh Down and selection; Catalog Filter/Pin and category positions; Source Filter/Clear/Desktop/Refresh; empty Search, Catalog/Pinned, filtered Sources and Similar where available; Help open/close from toolbar, category, pager, footer and settings (skip hidden/disabled); caret editing and existing 24/24 paths. No cache/server changes or stable promotion.

## Beta.5 acceptance and stable approval — 2026-12-15
Owner confirmed all submitted checks passed and explicitly approved stable 2.0.0 publication. Exact Beta.5 commit 5a80f0f8bbea2d98d7a2caec7a3c5fc5fc1b44a3, macOS CI 49569722077 success. No new functional scope during promotion. This is owner-reported acceptance, not independent certification of untested platforms or all exceptional cases.
