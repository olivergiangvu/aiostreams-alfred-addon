# Release readiness — 0.1.0-rc.1.3

Accepted baseline: Beta 5.1, commit 005029a. The owner confirmed Beta 5 and the eight navigation-refinement acceptance items.

## Active build dependencies

| Input | Purpose |
| --- | --- |
| preview/build.py | UI generation, validation, Swift compilation, packaging |
| preview/ui_components.py | Nine attributed, standalone Popped UI primitives |
| preview/icon.py | PNG icon generator |
| foundation/JellyfinClient.swift | Jellyfin client and DTOs |
| preview/{Credentials,Preview,Artwork,Presentation}.swift | macOS runtime |
| Tests/{FoundationTests,PreviewPresentationTests}.swift | regression checks |
| preview/assets/episode-placeholder.svg, browse-neutral.svg, ratings/*.svg | packaged artwork |

The active builder no longer imports the legacy Popped browser. Its only non-standard-library Python imports are the two local preview modules above. The old source and upstream attribution are retained. This is not a complete repository tree audit or a legal assessment of every asset.

## Verification

Run the portable checks (Python 3, no Apple SDK required):
```sh
python3 preview/build.py --validate-only
```

On macOS, run the full build:
```sh
python3 preview/build.py
```

The full build runs both Swift test suites, produces arm64/x86_64 slices, signs and verifies the binary, and verifies ZIP integrity, exact entry inventory, asset bytes, version, bundle ID and executable bits. Keep the current installer filename and installed identifier for migration.

## RC1 Mac acceptance

- Search field and magnifier form one group; navigation is visually separate. Return and magnifier submit identical queries and render the results without another keystroke. Cmd+1 returns to the last rendered search (including scope/page); with no previous search it focuses the field. Cmd+L focuses search. Test Return from each main screen, especially Continue Watching and Favorites while artwork is still loading, typing with IME if applicable, and rapid successive searches. The existing heading row should show a high-contrast Searching… indicator before API completion, without shifting the grid; it must disappear on completion, invalid input, failure or navigation. Footer should also show Searching… before API completion, followed by results or explicit failure. Test magnifier separately. With timing enabled, compare Search API time with Handler time. Record whether feedback is absent, pending or completed rather than treating all delays as server latency. Blank/one-character submissions show guidance without navigating or querying the API.
- Check keyboard focus, toolbar fit and Search scope controls in the actual native window.
- Re-run account, Favorites, Pinned Catalogs, home choices, Continue Watching, source selection/playback and diagnostics smoke tests.
- Verify full build and import on the existing Mac. Test fresh installation and an independent account on another Mac before public release.

## Release blockers

- Actual new screenshot gallery (capture from installed RC; review for private data).
- Clean-machine installation including Gatekeeper/Keychain and Alfred configuration.
- Verify rights and attribution for rating logos and all inherited/distributed assets.
- Review complete tree, remove/archive verified unused legacy source, and plan default branch migration without breaking existing checkout.
- Verify public artifact distribution and update method; decide signing/notarization strategy. Do not promise bypassing Gatekeeper.
- No public release, visibility change, branch deletion or automatic update networking in RC1.

Current build checks and acceptance are documented; full macOS execution and these release gates are not implied by source review.
