# Release readiness — 2.0.3

Owner approved Stable after 6/6 submitted Beta.4 checks. Exact accepted source `eade3c4349b02420b8d6bce92aea51b33359c906`; [macOS candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49861298937) passed. Runtime changes during promotion are version strings only.

- [x] Owner acceptance and explicit stable publication approval.
- [x] Exact Beta.4 macOS CI and regression tests.
- [ ] Stable versioned macOS build, regression suites, universal binary, archive and checksums (publication gate).
- [ ] Five verified public release assets and main fast-forward (publication gate).
- [x] Original screenshot gallery retained; no new Beta.4 screenshot claimed.
- [ ] Clean-machine installation, Intel runtime, redistribution rights and full history/privacy audit remain independently unverified.

Build locally with `python3 build.py --validate-only` and `python3 scripts/build-release.py`; verify checksums from `dist/2.0.3`. The builder never publishes. The release workflow publishes only on push to release/2.0.3, with source, version, checksum and main-head guards. Previous [v2.0.2](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.2) remains available for rollback. [Previous release record](history/RELEASE-CHECKLIST-2.0.2.md).
