# Release readiness — 2.0.2

Owner approved Stable after 8/8 acceptance checks and supplied two visual QA captures. Exact accepted Beta.1 source `2118722d54cdb4d2989d86eed97c2c1376a26103`; [macOS candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49720017216) passed. Runtime changes during promotion are version strings only.

- [x] Owner acceptance and explicit stable publication approval.
- [x] Exact Beta.1 macOS CI and visual QA.
- [x] Stable versioned macOS build, regression suites, universal binary, archive and checksums passed.
- [x] Five verified public release assets and main fast-forward completed.
- [x] Original screenshot gallery preserved; two original 2.0.2-beta.1 owner captures added and verified.
- [ ] Clean-machine installation, Intel runtime, redistribution rights and full history/privacy audit remain independently unverified.

Published as Latest, non-draft and non-prerelease on 2026-12-16: [v2.0.2](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.2). Both build and publication jobs passed in [run 49721061133](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49721061133). Source: `5ab5249634b4a804488c148a248b0c1397420a8a`. Installer SHA256: `f0c6594b7fdd3fcc783e9be052449464f9e95935203d130fee4de2a3c3083d3b` (verified GitHub asset digest).

Build locally with `python3 build.py --validate-only` and `python3 scripts/build-release.py`; verify checksums from `dist/2.0.2`. The builder never publishes. The release workflow publishes only on push to release/2.0.2, with source, version, checksum and main-head guards. Previous [v2.0.1](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.1) remains available for rollback. [Previous release record](history/RELEASE-CHECKLIST-2.0.1.md).
