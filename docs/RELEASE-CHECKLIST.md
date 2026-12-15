# Release readiness — 2.0.0

Owner approved stable promotion on 2026-12-15. Accepted Beta.5 commit `5a80f0f8bbea2d98d7a2caec7a3c5fc5fc1b44a3`; [candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49569722077) passed. No functional runtime changes during stable promotion.

- [x] Owner acceptance and explicit stable publication approval.
- [x] Exact Beta.5 macOS CI.
- [ ] Stable versioned macOS build, Swift tests, universal binary, archive and checksums (enforced by release workflow).
- [ ] Publish five verified assets and fast-forward main (enforced by release workflow).
- [ ] Authentic 2.0 screenshot capture and review; older gallery captures are labeled historical.
- [ ] Clean-machine installation, Intel runtime, public redistribution rights and full history/privacy audit remain independently unverified. See THIRD-PARTY-NOTICES.md. No new license or notarization claim.

Build locally on macOS with `python3 build.py --validate-only` and `python3 scripts/build-release.py`; verify `dist/2.0.0/SHA256SUMS.txt` from the output directory. The builder does not publish. The owner-approved one-time GitHub Actions workflow publishes only on a push to release/2.0.0 after validating exact source commit and version. Prior release checklist is retained in Git history.
