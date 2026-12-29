# Build Once — Test — Promote

Two supported release paths share the same immutable artifact and owner-acceptance requirements. **Never rebuild an accepted package during promotion.**

## A. Local-first (preferred when GitHub macOS runners are unavailable)

1. Freeze `release/<version>` at an exact numeric VERSION. Test native QA locally using `bash scripts/build-local.sh` and record the owner acceptance results.
2. On a clean checkout of that exact release commit, run `python3 scripts/build-release.py` once. This builds the **universal arm64 + x86_64** package in `dist/<version>`, alongside SHA256SUMS.txt, BUILD-INFO.txt, RELEASE-NOTES.md and THIRD-PARTY-NOTICES.md. Run `(cd "dist/<version>" && shasum -a 256 -c SHA256SUMS.txt)`; verify binary architecture and archive integrity. Do not substitute the native-only local QA installer.
3. Record exact source SHA, installer SHA256, local universal QA, owner acceptance, and permissions for third-party distribution. GitHub CLI creates one **draft** release at the frozen commit and uploads all five exact assets **once**, without `--clobber`.
4. Verify each server-side asset digest and byte size against the local bytes. Draft releases can return HTTP 404 from `GET /releases/tags/{tag}`; resolve the existing draft using its **numeric release ID** from `GET /releases`, then `GET /releases/{release_id}`. A draft may also lack an actual Git tag ref until publication. The finalizer accepts only an explicit HTTP 404 from the tag-ref lookup; authorization, rate-limit and network errors stop publication. Do not create another release or upload again on either 404.
5. With explicit owner publication approval, execute `AIO_OWNER_RELEASE_APPROVED=1 AIO_DISTRIBUTION_RIGHTS_CONFIRMED=1 bash scripts/finalize-local-release.sh <version> <release-id> <candidate-sha> <main-before-sha>`. It re-verifies the five exact local/remote assets, publishes the existing verified draft, checks the newly created tag, then fast-forwards main without force. On an interrupted operation it verifies the existing public release instead of overwriting assets.
6. Check public Latest, tag, main and all asset digests again; preserve an accepted local QA installer, rollback Stable and exact universal package. Archive older artifacts without deleting caches or local credentials. GitHub CI is a supplementary check, not a mandatory build runner.

## B. Existing GitHub Actions candidate workflow (optional)

1. Freeze accepted source on `release/<version>`, push, and run read-only macOS `build-stable.yml` to create a five-file immutable Actions artifact. Record run ID, artifact ID, archive digest and installer digest. Owner tests **that exact artifact**.
2. Create an approval commit on top of the frozen candidate with `docs/release-approvals/<version>.json`, then push `promote/<version>`. `scripts/promote-release.sh` checks successful CI provenance and exact archive and publishes without rebuilding.
3. Verify tag, Latest, hashes and main. If Actions capacity prevents runner allocation, switch to **path A** with a new owner-accepted local universal package; do not misrepresent a failed workflow as successful.

## Offline finalizer regression tests

Run `python3 scripts/test-finalize-local-release.py` from the repository root before changing the release helper. All Git and GitHub calls are mocked; tests do not publish, advance real branches, or build an installer. This does not replace exact-artifact QA on Mac.

## Release safety rules

- An approval manifest or environment variable records a stated owner decision; it is not independent cryptographic proof of consent. Require explicit user approval.
- Confirm redistribution rights for assets and bundled code before public release; THIRD-PARTY-NOTICES.md calls out unresolved permissions.
- Never overwrite or silently recreate a public tag/release, force-push main, publish incomplete assets, edit an accepted package or delete rollback files.
- This workflow does not modify HomeDocker/AIOStreams server, credentials, watch history, resume state or installed Alfred settings.
