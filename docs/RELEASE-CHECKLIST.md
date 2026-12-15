# Release readiness — 2.0.1

Owner approved stable promotion following 10/10 submitted acceptance checks on Beta.1. Accepted source `0c10348c16b8306a1f1beac869432b374399ef83`; [candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49589152137) passed. No functional runtime changes during stable promotion.

- [x] Owner acceptance and explicit stable publication approval.
- [x] Exact Beta.1 macOS CI.
- [ ] Stable versioned macOS build, Swift tests, universal binary, archive and checksums (enforced by release workflow).
- [ ] Publish five verified assets and fast-forward main (enforced by release workflow).
- [x] Retain the six authentic 2.0.0 Beta.5 QA screenshots and historical gallery; no new 2.0.1 capture claimed.
- [ ] Clean-machine installation, Intel runtime, redistribution rights and full history/privacy audit remain independently unverified.

Build locally on macOS with `python3 build.py --validate-only` and `python3 scripts/build-release.py`; verify `dist/2.0.1/SHA256SUMS.txt` from its output directory. The builder does not publish. The owner-approved workflow publishes on push to release/2.0.1 only, after verifying the source and version. Previous stable v2.0.0 remains available for rollback; see [2.0.0 release record](history/RELEASE-CHECKLIST-2.0.0.md).
