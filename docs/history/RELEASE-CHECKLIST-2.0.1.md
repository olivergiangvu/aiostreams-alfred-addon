# Release readiness — 2.0.1

Owner approved stable promotion following 10/10 submitted acceptance checks on Beta.1. Accepted source `0c10348c16b8306a1f1beac869432b374399ef83`; [candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49589152137) passed. No functional runtime changes during stable promotion.

- [x] Owner acceptance and explicit stable publication approval.
- [x] Exact Beta.1 macOS CI.
- [x] Stable versioned local macOS build, Swift tests, universal binary, archive and checksums passed on the owner's Mac.
- [x] Published five verified assets and fast-forwarded main; Latest Release verified through GitHub API.
- [x] Retain the six authentic 2.0.0 Beta.5 QA screenshots and historical gallery; no new 2.0.1 capture claimed.
- [ ] Clean-machine installation, Intel runtime, redistribution rights and full history/privacy audit remain independently unverified.

Published 2026-12-16 (owner local time): [v2.0.1](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.1), non-draft and non-prerelease. Source commit `a5c299fa89f43439a452e76dbbd6f493ac077af0`. Installer SHA256 `2520a250deb9e71d4f60050a761b085be0d684fe433bcb4a5682d12cb2a5c956` matches GitHub asset digest. [Stable CI run 49591432032](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49591432032) was cancelled after runner queue delays; the owner supplied successful local stable build, test, checksum and publication output instead. No claim that the cancelled stable CI passed.

Build locally on macOS with `python3 build.py --validate-only` and `python3 scripts/build-release.py`; verify `dist/2.0.1/SHA256SUMS.txt` from its output directory. The builder does not publish. The owner-approved workflow was configured for publication on push to release/2.0.1; local publication was used for this release instead. Do not rerun the one-time publisher. Previous stable v2.0.0 remains available for rollback; see [2.0.0 release record](history/RELEASE-CHECKLIST-2.0.0.md).
