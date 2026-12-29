# Local-first development on macOS

Owner QA should not wait for GitHub Actions. GitHub remains source control; build the exact development commit locally. A working Mac with Xcode Command Line Tools, Python 3 and Git is required (no full Xcode or new package dependencies). Install Command Line Tools once if missing: `xcode-select --install`. A native Apple Silicon shell builds arm64; an Intel shell builds x86_64. No SSH/server access, cache clearing, Keychain resets, or workflow uninstall.

## Build

From a clean checkout of the development branch:

```bash
bash scripts/build-local.sh
```

Use `--no-open` to skip opening the installer. The script runs the native-only mode of the canonical builder. Both Swift suites, UI/metadata/asset validation, code signing, architecture verification and archive inventory still run. No tests are skipped. A failure prevents opening an installer. The output is versioned under ~/Downloads/AIOStreams-Local-Builds/ with commit SHA, architecture and SHA256SUMS.txt / BUILD-INFO.txt. Alfred opens the installer for user-approved replacement; bundle ID, trigger identity and Keychain service remain unchanged. Always verify footer version. Do not install multiple copies.

`python3 build.py --local-native` writes .build/aio-local/AIOStreams-Addon-Preview-local.alfredworkflow. The default `python3 build.py` remains universal and writes the original .build/aio-preview path. Local artifacts are NOT stable release candidates. For local performance measurements both use -O; local mode skips only the other architecture build. No claimed benchmark until measured on owner Mac.

## Release boundaries

Local fast build -> owner live QA -> fix and repeat; GitHub CI can run independently. Once functionality is accepted, choose either the existing GitHub-hosted universal candidate workflow or an **owner-built local universal release**. For the latter, freeze release/<version>, run `python3 scripts/build-release.py` on a clean Mac, verify four payload checksums, record the separate manifest and installer SHA256, verify the universal binary, have the owner accept the exact installer, then publish those exact bytes without rebuilding via `scripts/finalize-local-release.sh`. A native arm64-only QA package is **never** a public universal Stable candidate. The hosted candidate build is optional and manually dispatched; pushing the release branch alone does not schedule it. Runner-acquisition failure does not invalidate separate successful local QA. The finalizer rechecks all five remote digests before and after publication and after main verification, using the original approved hashes. GitHub-enforced immutability is distinct from point-in-time digest verification. Main, existing stable release, server, metadata aggregator and watch state are unaffected. Local QA does not certify Intel or a clean machine.

### Post-release workspace cleanup

After confirming public Latest, exact tag, main SHA and release installer digest, archive old `~/Downloads/AIOStreams-Local-Builds/` candidates, retaining the accepted local package, a rollback package and `dist/<version>/`. Sync the Mac repository with `git fetch origin` and `git merge --ff-only`; never use `git clean` or delete Alfred preferences, cache, Keychain, history, server configuration or rollback archives.

## Troubleshooting

If an installer is not produced, preserve stdout/stderr and report the first failed check. Do not bypass tests or signing. If macOS asks for Keychain authorization on a re-signed helper, review the expected workflow and authorize if appropriate; never reset credentials to solve a UI bug. If reverting, use the original Stable release installer.

## Measured local QA baseline

Favorites hotfix `b0ff7609`: owner Mac arm64 build 1m37.239s, all automated checks passed, owner reported all acceptance checks passed. Use a local development branch for subsequent edits; no CI wait during iteration. Retain accepted installer and previous stable rollback until final release verification.
