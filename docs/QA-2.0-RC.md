# 2.0 release candidate preparation — historical Beta.1 hold

2026-12-15. No RC version or release yet. Beta.1 runtime smoke 6/6 and exact CI green; Alpha.4.14 integration 16/16. Stable 0.1.2 unchanged.

## Preserve the accepted baseline

- Beta.1 source: d8451deecfc8ea759588c43f0a591a8af3082a8b.
- CI: https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49561868687
- Artifact ID 16892945470, expiry 2026-12-29 14:24:58 UTC; save locally. Verify the installer against the included SHA256SUMS.txt and source/version in BUILD-INFO.txt. The GitHub artifact digest is for the artifact archive, not the installer.
- Do not alter accepted functional code or user account state during soak.

## RC entry gates

- [x] Alpha integration 16/16 and CI.
- [x] Beta.1 smoke 6/6 and exact CI.
- [ ] Normal daily usage: record actual dates, repeated playback/navigation, unexpected exits, stalled loading, performance regressions and recovery. Suggested 3–5 days; not a mandatory elapsed-time assertion.
- [ ] Residual exceptional-state checks: empty/expired Similar, failed refresh retaining prior results, missing art, cancellation/rapid navigation and account isolation where safely testable. Do not deliberately damage the main server or cache. Mark unavailable checks as not tested.
- [ ] Owner decision to proceed to RC; defects get a targeted Beta fix only if necessary.

## RC packaging preparation

Current scripts/build-release.py intentionally rejects versions other than 0.1.2 and copies 0.1.2 release notes. At RC creation, introduce an explicit version-aware release staging path (allowlisted RC/stable versions, matching release notes, clean checkout, exact commit, universal binary/signature/archive validation, notices, SHA256 and build-info). Do not weaken existing stable guard on main. The current development workflow already builds universal installers and verifies checksums; its artifact expires after 14 days. No publishing in the staging script.

## RC-to-stable gates (separate decision)

- Exact RC commit macOS CI and owner import/smoke.
- Verify installer, notices, release notes, documentation, checksums and configuration preservation.
- Clean-install and Intel execution remain distinct tests from universal binary validation. Record limitations rather than certifying untested hardware.
- Audit distribution rights, third-party notices, privacy/history/screenshots before public release; see RELEASE-CHECKLIST.md.
- Ad-hoc signing, no notarization claim.
- Explicit owner promotion approval; stable main/tag/release untouched until then.
- Deferred: Desktop source-history interoperability and Resume/From Start. No new feature scope.

## Final promotion decision — 2026-12-15
Supersedes the earlier hold: owner approved Beta.5 for 2.0.0 stable; exact candidate CI 49569722077 passed. Promote directly, version-only runtime changes, use the versioned macOS release builder and checksum gate. No separate RC runtime certification is claimed.

## Publication confirmed — 2026-12-15
[v2.0.0](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.0) is the latest non-draft, non-prerelease release with five assets. [Stable CI and publish](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49571817949) succeeded; main was fast-forwarded to `cb883cf49e13cecc0ce1a3d39f33384898528fe3`. Outstanding screenshot/privacy/rights/clean-machine gates remain independently unverified.
