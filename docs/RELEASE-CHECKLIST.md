# Release readiness — 0.1.0

Baseline: owner-accepted RC2, including existing workflow functionality and repository cleanup. The first stable version was originally published within the private repository. As of 2026-12-14 the repository is listed as public; the remaining unchecked privacy, redistribution and clean-machine gates are not certified by that visibility change. Main contains the verified stable source and updated release documentation; release/0.1.0 retains the exact build commit.

## Build and verify

```sh
python3 build.py --validate-only
python3 scripts/build-release.py
cd dist/0.1.0
shasum -a 256 -c SHA256SUMS.txt
```

The release builder requires macOS, clean checkout, both Swift suites and the existing universal binary/signature/archive validation. It stages a versioned installer, notices, release notes, source commit and checksums. It never uploads or publishes. No Apple Developer ID or notarization is configured.

## Required gates before publication

- [x] Full macOS build and checksum validation completed: b8b279d68a98de31d94140cb889cc516ddbdffca, [CI run 49111560522](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49111560522).
- [x] Existing Mac preference inventory (2026-12-14) confirms installed AIOStreams Add-on version 0.1.0 with unchanged bundle identifier `local.alfred.aiostreams-addon.preview` in the configured sync folder.
- [ ] Confirm preserved Keychain/configuration and shortcuts, search, Favorites, Pinned Catalogs and playback after import.
- [ ] Clean-machine import and account setup; verify platform security and any Keychain prompts. Intel execution is a separate test from verifying the binary slice.
- [ ] Confirm public redistribution rights for code and assets, choose a compatible license, and include required notices. See THIRD-PARTY-NOTICES.md.
- [ ] Review all reachable Git history, branches, tags and screenshots for private data and rights; current-tree cleanup alone is insufficient.
- [x] Add authentic RC2 Episode List screenshot to the README and gallery.
- [ ] Review gallery captions and personal viewing history before public visibility.
- [x] Preserve owner changes; promote verified stable source and release documentation to main and development branch.
- [x] Private draft v0.1.0 created and all five assets uploaded (release ID 480401511; [draft workflow](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49111875196)). Installer digest matches CI.
- [x] Publish v0.1.0 as the latest non-draft, non-prerelease GitHub Release within the private repository. All five assets retained; [release](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v0.1.0).
- [ ] Complete and record the remaining privacy, rights and clean-install gates; repository visibility is already public.

The one-time private draft creation and publication workflows were removed from the active tree after success. Its execution and source remain in Git history; the repeatable macOS build workflow is retained.

Do not publish with an unverified installer, claim notarization, or add an unapproved license. Manual update via GitHub Releases is the initial distribution mechanism; no background auto-update code.
