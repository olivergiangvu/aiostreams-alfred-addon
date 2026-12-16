# Release readiness — 2.0.2

Owner approved Stable after 8/8 acceptance checks and supplied two visual QA captures. Exact accepted Beta.1 source `2118722d54cdb4d2989d86eed97c2c1376a26103`; [macOS candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49720017216) passed. Runtime changes during promotion are version strings only.

- [x] Owner acceptance and explicit stable publication approval.
- [x] Exact Beta.1 macOS CI and visual QA.
- [ ] Stable versioned macOS build, regression suites, universal binary, archive and checksums (publication gate).
- [ ] Five verified public release assets and main fast-forward (publication gate).
- [x] Original screenshot gallery preserved; new owner captures reviewed, not uploaded.
- [ ] Clean-machine installation, Intel runtime, redistribution rights and full history/privacy audit remain independently unverified.

Build locally with `python3 build.py --validate-only` and `python3 scripts/build-release.py`; verify checksums from `dist/2.0.2`. The builder never publishes. The release workflow publishes only on push to release/2.0.2, with source, version, checksum and main-head guards. Previous [v2.0.1](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.1) remains available for rollback. [Previous release record](history/RELEASE-CHECKLIST-2.0.1.md).
