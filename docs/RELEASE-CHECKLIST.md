# Release readiness — 0.1.0-rc.2

Accepted baseline: RC1.3 (ee30753), owner reported PASS. RC2 is repository cleanup and version update, not a feature release.

## Repository audit

- Baseline: 124 tracked files; 78 inherited files under Assets, Previews, Sources and the old root builder, poster_ui.py, episode-rail.html, test_workflow.py.
- Native builder imports preview.ui_components and preview.icon; explicitly compiles foundation/JellyfinClient.swift and preview Swift files; packages only preview/assets SVG inputs. No active dependency found on removed legacy tree.
- Legacy archive preserves complete baseline and Git history. Historical docs move under docs/history; root build.py delegates to current native builder.
- RC2 functional acceptance reported 8/9; screenshot capture still needs retest. Promote the verified cleanup to main to correct the stale default repository view, independently of screenshot acceptance. No history rewrite, public visibility change or GitHub Release.

## Verify from fresh checkout

```sh
python3 build.py --validate-only
python3 build.py
open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

First command is portable; second requires macOS. Both Swift suites, universal slices, signature and exact ZIP inventory checks retained. Verify old preview/build.py entry still works. Check footer and diagnostic version, existing session, Double Option, search indicator, navigation, Favorites/pins, Sources and playback. Test a fresh install with a nonproduction account on another Mac.

## Remaining before public release

- Actual RC screenshots and clean-machine installation, including Gatekeeper/Keychain prompts.
- Confirm rights/license for code and distributed assets; include required notices. See THIRD-PARTY-NOTICES.md.
- Review reachable Git history and archives for private data and rights before making repo public.
- Retest timed screenshot capture and CleanShot import on macOS. Default branch promotion does not imply screenshot or public release acceptance.
- RC3: final versioned prebuilt artifact, checksum, signing/notarization decision, release/update mechanism and install instructions.

No claim of native tests, clean-machine or distribution gates passing without evidence.
