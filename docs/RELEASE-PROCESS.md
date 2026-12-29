# Build Once — Test — Promote

Two supported release paths share the same exact-artifact and owner-acceptance requirements. Keep the accepted bytes and independently recorded digests fixed. **Never rebuild an accepted package during promotion.**

## A. Local-first (preferred when GitHub macOS runners are unavailable)

1. Freeze `release/<version>` at an exact numeric VERSION. Record owner native QA on the development candidate; freeze the accepted source with numeric version and release documentation. Test the exact universal installer before publication.
2. On a clean checkout of that exact release commit, run `python3 scripts/build-release.py` once. This builds the **universal arm64 + x86_64** package in `dist/<version>`, alongside SHA256SUMS.txt, BUILD-INFO.txt, RELEASE-NOTES.md and THIRD-PARTY-NOTICES.md. Run `(cd "dist/<version>" && shasum -a 256 -c SHA256SUMS.txt)`; verify binary architecture and archive integrity. Do not substitute the native-only local QA installer.
3. Record exact source SHA, installer SHA256 **and SHA256SUMS.txt SHA256** independently at acceptance, local universal QA, owner acceptance, and permissions for third-party distribution. The manifest pins the four payload files; the separate manifest digest pins the fifth. Never recompute the approved pins when resuming publication. To check the accepted local package without GitHub writes: `python3 scripts/verify-local-release.py <version> <candidate-sha> <approved-installer-sha256> <approved-manifest-sha256>`. GitHub CLI creates one **draft** release at the frozen commit and uploads all five exact assets **once**, without `--clobber`.
4. Verify each server-side asset digest and byte size against the local bytes. Draft releases can return HTTP 404 from `GET /releases/tags/{tag}`; resolve the existing draft using its **numeric release ID** from `GET /releases`, then `GET /releases/{release_id}`. A draft may also lack an actual Git tag ref until publication. The finalizer accepts only an explicit HTTP 404 from the tag-ref lookup; authorization, rate-limit and network errors stop publication. Do not create another release or upload again on either 404.
5. With explicit owner publication approval, execute `AIO_OWNER_RELEASE_APPROVED=1 AIO_DISTRIBUTION_RIGHTS_CONFIRMED=1 bash scripts/finalize-local-release.sh <version> <release-id> <candidate-sha> <main-before-sha> <approved-installer-sha256> <approved-manifest-sha256>`. It checks both independently approved pins, all four manifest entries, identity, archive and both Mach-O slices; verifies all five local/remote assets before publish; re-fetches and checks all five **after publication and before advancing main**; checks tag, Latest and source branch; then fast-forwards main without force and re-verifies all five assets again. On interrupted publication, resume with the same numeric release ID and original pins. Any mismatch stops without subsequent writes; already completed writes are not rolled back automatically.
6. Check public Latest, tag, main and all asset digests again; preserve an accepted local QA installer, rollback Stable and exact universal package. Archive older artifacts without deleting caches or local credentials. GitHub macOS CI is manually dispatched only for the hosted path; no runner is required for local releases. No automatic rebuild on release-branch push. An existing dist/<version> blocks the local builder before compilation.

## B. Existing GitHub Actions candidate workflow (optional)

1. Freeze accepted source on `release/<version>`, push, and manually dispatch read-only macOS `build-stable.yml` (e.g. `gh workflow run build-stable.yml --ref release/<version>`) to create a five-file immutable Actions artifact. Record run ID, artifact ID, archive digest and installer digest. Owner tests **that exact artifact**.
2. Create an approval commit on top of the frozen candidate with `docs/release-approvals/<version>.json`, then push `promote/<version>`. `scripts/promote-release.sh` checks successful CI provenance and exact archive and publishes without rebuilding.
3. Verify tag, Latest, hashes and main. If Actions capacity prevents runner allocation, switch to **path A** with a new owner-accepted local universal package; do not misrepresent a failed workflow as successful.

## Offline finalizer regression tests

Run `python3 scripts/test-finalize-local-release.py` from the repository root before changing the release helper. All Git and GitHub calls are mocked; tests do not publish, advance real branches, or build an installer. This does not replace exact-artifact QA on Mac.

## Release safety rules

- An approval manifest or environment variable records a stated owner decision; it is not independent cryptographic proof of consent. Require explicit user approval.
- Confirm redistribution rights for assets and bundled code before public release; THIRD-PARTY-NOTICES.md calls out unresolved permissions.
- Never overwrite or silently recreate a public tag/release, force-push main, publish incomplete assets, edit an accepted package or delete rollback files. The helper reports GitHub's immutable flag honestly. If false, digest checks are point-in-time; enable repository-enforced immutable releases separately if desired. Stop on a mismatch, inspect existing release and main, and do not delete, recreate or silently repair a published release.
- This workflow does not modify HomeDocker/AIOStreams server, credentials, watch history, resume state or installed Alfred settings.
