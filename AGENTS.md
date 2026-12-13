# AIOStreams Add-on development

- Build with python3 build.py; preview/build.py remains supported. Use --validate-only for portable UI/metadata/asset checks.
- Preserve bundle ID, keyword aiop, Hotkey Trigger UUID, Keychain service and package output path.
- Jellyfin UserData is the authority for watch state and Favorites. Pinned Catalogs are local account-scoped shortcuts. Desktop owns playback. Never add raw URL playback or direct Trakt mutation.
- Keep passwords, tokens, signed URLs and private endpoint paths out of source, logs and screenshots.
- Preserve RC1.3 layout and keyboard behavior. Inspect shared controls in Search, Continue Watching, Favorites, Catalogs, Pinned Catalogs, details, Sources and Settings. Verify focus, missing artwork and long labels.
- Keep both Swift suites and package inventory checks. Report actual tests run.
- Legacy source is preserved in archive/pre-rc2-legacy and Git history. No legacy build dependencies.
- Feature freeze: regressions, docs, packaging and compatibility only. No public release or visibility change without approval.
