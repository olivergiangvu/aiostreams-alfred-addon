# Release verification — 2.2.0 RC1

- [x] Beta 11 native ARM64 build and both Swift suites passed at `db482ebb754683a2afb69f279fd001b43a70b362`.
- [x] Owner final functional QA 6/6 passed, including cross-device watch-state and rewatch.
- [x] Freeze runtime; final numeric version and documentation only.
- [ ] Canonical macOS candidate CI, both architectures, package identity and all five files verified.
- [ ] Record run ID, exact candidate SHA, artifact ID, archive digest and installer SHA256.
- [ ] Owner imports exact immutable artifact and accepts RC1; explicit Stable approval.
- [ ] No-rebuild promotion and public tag/Latest/main/asset verification.
- [ ] Independent Intel runtime and clean-machine certification.

Stable 2.1.3 remains published until explicit approval. Candidate uses the build-once process; no local artifact is eligible for promotion. See [QA](QA-2.2.0.md), [release notes](RELEASE-NOTES-2.2.0.md), [release process](RELEASE-PROCESS.md), [2.1.3 record](history/RELEASE-CHECKLIST-2.1.3.md).
