# Release readiness — 2.0.3

Owner approved Stable after 6/6 submitted Beta.4 checks. Exact accepted source `eade3c4349b02420b8d6bce92aea51b33359c906`; [macOS candidate CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49861298937) passed. Runtime changes during promotion are version strings only.

- [x] Owner acceptance and explicit stable publication approval.
- [x] Exact Beta.4 macOS CI and regression tests.
- [x] Stable versioned local macOS build, regression suites, universal binary, archive and checksums passed on the owner's Mac.
- [x] Five public release assets and main fast-forward verified through GitHub.
- [x] Original screenshot gallery retained; no new Beta.4 screenshot claimed.
- [ ] Clean-machine installation, Intel runtime, redistribution rights and full history/privacy audit remain independently unverified.

Published as Latest, non-draft and non-prerelease on 2026-12-17 (Vietnam local time; 2026-12-16 18:02:21 UTC): [v2.0.3](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.3). Source `27745e0347e901eebd2c70d405157d25432ced6a`. Installer SHA256 `3b1ccfa16e85750331b22c9832d74e7d2539b1ed47749400b2129cc20d521824` matches GitHub asset digest and owner's successful local build. [Hosted stable run 49863297162](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49863297162) ended with build cancelled and publish skipped; publication used the verified local macOS build instead. Do not rerun the one-time publisher.

Build locally with `python3 build.py --validate-only` and `python3 scripts/build-release.py`; verify checksums from `dist/2.0.3`. The builder never publishes. The release workflow publishes only on push to release/2.0.3, with source, version, checksum and main-head guards. Previous [v2.0.2](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.2) remains available for rollback. [Previous release record](history/RELEASE-CHECKLIST-2.0.2.md).
