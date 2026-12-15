# Release readiness — 2.0.0

Owner approved stable promotion on 2026-12-15. Accepted Beta.5 commit `5a80f0f8bbea2d98d7a2caec7a3c5fc5fc1b44a3`; [candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49569722077) passed. No functional runtime changes during stable promotion.

- [x] Owner acceptance and explicit stable publication approval.
- [x] Exact Beta.5 macOS CI.
- [x] Stable versioned macOS build, Swift tests, universal binary, archive and checksums (enforced by release workflow).
- [x] Publish five verified assets and fast-forward main (enforced by release workflow).
- [x] Six authentic 2.0 Beta.5 QA illustrations included in the [feature gallery](screenshots/README.md); original version labels and historical captures retained. Final Stable-labelled captures are not claimed.
- [ ] Clean-machine installation, Intel runtime, public redistribution rights and full history/privacy audit remain independently unverified. See THIRD-PARTY-NOTICES.md. No new license or notarization claim.

Published at the time as Latest, non-draft, non-prerelease: [v2.0.0](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.0). Both build and publish jobs completed successfully in [run 49571817949](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49571817949). Release source: `cb883cf49e13cecc0ce1a3d39f33384898528fe3`. Installer SHA256: `ae497e3d050b93f53ce9d8e9285bc7c11ca3fe2191664019403c19d81dbf8430`.

Build locally on macOS with `python3 build.py --validate-only` and `python3 scripts/build-release.py`; verify `dist/2.0.0/SHA256SUMS.txt` from the output directory. The builder does not publish. The owner-approved one-time GitHub Actions workflow publishes only on a push to release/2.0.0 after validating exact source commit and version. Prior release checklist is retained in Git history.
