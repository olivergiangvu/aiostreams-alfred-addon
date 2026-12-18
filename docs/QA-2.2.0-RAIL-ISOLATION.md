# 2.2.0-alpha.3 — Season Rail regression isolation

Owner observed an opaque Season Rail in Alpha 1, absent in the released Stable 2.1.3 on the same Mac. Treat as regression until isolated; Alpha 2's gradient/rounded opaque panel is a mitigation, NOT acceptance. Do not merge or promote any diagnostic build.

Exact baseline tag v2.1.3: 0c5384d77afbe84225467fb7ce76a5662384ef87. Original failed Alpha 1: d79adc1a279f503d595df95df779a046bc4c8603. All diagnostic branches descend from the release tag, not current Alpha 2. No changes to Season Rail HTML, WebKitView declaration, backdrop logic, assets, foundation, package identity or server. Build runner and commands remain those of the tag. Each version has a unique footer and artifact name. No production deployment.

| Build | Increment relative to previous | Expected episode rendering |
|---|---|---|
| Released Stable 2.1.3 | Original accepted installer | Star |
| A: 2.2.0-alpha.3.a | Recompile exact Stable source with only two version constants changed; this documentation added | Star |
| B: 2.2.0-alpha.3.b | Exact Alpha 1 workflow configuration metadata and validation; no episode renderer changes | Star even when workflow variable is 1 |
| C: 2.2.0-alpha.3.c | Exact Alpha 1 IMDb helper, native ImageView/row binding, nested row layout and tests; retain original 48pt right column | Star off, IMDb if runtime receives 1; potential width clipping is diagnostic only |
| D: 2.2.0-alpha.3.d | Widen right column 48→64pt; runtime equals original Alpha 1 except version constants | Star off, IMDb if runtime receives 1 |

Run one installer at a time using same workflow identity; retain Stable installer for rollback. No cache deletion, Keychain reset, server restart, preference reset or player changes. Keep macOS/Alfred version, window size, dark mode, title, artwork/backdrop preferences and profile constant. If Keychain requests authorization for rebuilt helper, record it; do not change account. Record workflow variable value in B–D: blank/0 and 1 in separate reopen tests. Do not alter in-app settings to simulate a variable that does not exist in this series.

1. Reinstall exact release v2.1.3 and verify transparent rail on Dr. Stone. Close/reopen workflow, inspect Series Details before entering episodes; then enter S4, back to seasons; repeat. Capture screenshot both states and footer version. If baseline cannot reproduce, stop and investigate environment.
2. A: identical sequence. If opaque, stop: rebuild/version/import/runtime environment is implicated; do not blame IMDb code. Compare original artifact and A's UI JSON after normalizing version only; compare runtime/build host.
3. B: repeat, blank/0 then 1. If first failure here, isolate workflow configuration/import and environment. Rating should remain star.
4. C: repeat, blank/0 then 1. If first failure here, isolate ImageView/nested layout and row binding in smaller increments. A narrow rating column may clip; do not use as release.
5. D: repeat. If first failure here, isolate 64pt layout change. If no failure, investigate state-dependent/reproducibility factors in original Alpha 1.
6. At each stage record fresh launch vs Back, rail transparent/opaque, badge/star, focus/scroll, elapsed handler. Stop at first new failure, recheck preceding build and preserve screenshots. CI success is not evidence of compositing success.

Alpha 2 persistent preference is separate work and is excluded from these diagnostics. After root cause is reproducible, carry only required preference/rating fixes into a new candidate, preserve Stable rail, then rerun live QA before promotion. If source deltas do not reproduce, no causal claim. No dynamic upstream provider support until #2196.

Build artifacts: each branch development-regression-rail-{a,b,c,d} uses existing development CI. SHA256SUMS.txt and BUILD-INFO.txt must match the downloaded artifact. Never install all candidates at once; same workflow identity means updates replace one another.
