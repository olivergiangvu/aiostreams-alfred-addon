# 2.0 integration QA — beta entry and release gates

Status: Alpha.4.14 integration accepted; 2.0.0-beta.1 development candidate, 2026-12-15. Stable v0.1.2 unchanged. No public beta tag or release.

## Baseline and candidate

- Runtime navigation reference: Alpha.4.12, 86df90074955a9a775b01f50c8a91d57794aaf91, owner 11/11 PASS. CI 49557753598 cancelled; no CI claim.
- Rejected artwork experiment: Alpha.4.13, 11e05599b17423d0cf731302f96fe8d9b998cc61. Owner 5/7: both cold/warm latency failed; artwork, navigation, refresh selection, paging/Back and normal screens passed.
- Accepted integration baseline: Alpha.4.14, a6c29b7254078c0e166ca0fd384a596aba7e5368; owner 16/16 and [macOS CI 49559815603](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49559815603) success.
- Current development candidate: 2.0.0-beta.1, version-only source change relative to Alpha.4.14. Exact-commit CI and owner smoke test pending.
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

## Gate B — Integration runtime matrix (pending)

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

- [ ] Exact Beta.1 commit CI passes; installer SHA256 and BUILD-INFO verified.
- [ ] Upgrade imports with same configuration/Keychain and correct Beta.1 version.
- [ ] Search, Continue Watching and playback smoke.
- [ ] More Like This cold/warm, complete arrows, refresh, page and Back smoke.
- [ ] Sources/copy, Info/Filmography smoke.
- [ ] Extended daily use: rapid navigation, repeated playback, cancellation and error recovery; no regression. Record duration and issues actually observed.
- [ ] Edge cases not individually verified in Alpha acceptance: empty/expired Similar, failed refresh retaining snapshot, missing artwork, account isolation, clean setup and Intel runtime where available.

No automatic RC or stable release. Public distribution requires privacy, licensing, and clean-install review separately.
