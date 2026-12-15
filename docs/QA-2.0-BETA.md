# 2.0 integration QA — beta entry and release gates

Status: integration entry candidate Alpha.4.14, 2026-12-15. Stable v0.1.2 unchanged. No beta tag, release or promotion.

## Baseline and candidate

- Runtime navigation reference: Alpha.4.12, 86df90074955a9a775b01f50c8a91d57794aaf91, owner 11/11 PASS. CI 49557753598 cancelled; no CI claim.
- Rejected artwork experiment: Alpha.4.13, 11e05599b17423d0cf731302f96fe8d9b998cc61. Owner 5/7: both cold/warm latency failed; artwork, navigation, refresh selection, paging/Back and normal screens passed.
- Current candidate: Alpha.4.14 restores 4.12 progressive artwork policy and retains explicit initial selection. Combined behavior requires fresh runtime QA.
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
