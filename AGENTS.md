# AIOStreams Add-on development

- Build with python3 build.py; preview/build.py remains supported. Use --validate-only for portable UI/metadata/asset checks.
- Preserve bundle ID, keyword aiop, Hotkey Trigger UUID, Keychain service and package output path.
- Jellyfin UserData is the authority for watch state and Favorites. Pinned Catalogs are local account-scoped shortcuts. Desktop owns playback. Never add raw URL playback or direct Trakt mutation.
- Keep passwords, tokens, signed URLs and private endpoint paths out of source, logs and screenshots.
- Preserve RC1.3 layout and keyboard behavior. Inspect shared controls in Search, Continue Watching, Favorites, Catalogs, Pinned Catalogs, details, Sources and Settings. Verify focus, missing artwork and long labels.
- Keep both Swift suites and package inventory checks. Report actual tests run.
- Legacy source is preserved in archive/pre-rc2-legacy and Git history. No legacy build dependencies.
- Feature freeze: regressions, docs, packaging and compatibility only. No public release or visibility change without approval.

## Local-first iteration (development branches)

- For owner Mac QA, prefer `bash scripts/build-local.sh` (native architecture, same two Swift suites, validation, signing and archive checks). Use `--no-open` to build without opening the importer. `python3 build.py --local-native` writes only .build/aio-local; it is never a release input.
- Record exact source SHA and build mode with each candidate. Use one canonical universal release path (Mac-local preferred; manually dispatched CI optional) for exact-artifact acceptance and promotion, never the native QA artifact. CI is not a prerequisite for owner visual QA or the Mac-local universal release path. See docs/LOCAL-DEVELOPMENT.md.
