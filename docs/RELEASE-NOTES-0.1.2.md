# AIOStreams Add-on for Alfred 6 — v0.1.2

Continue Watching performance and library expansion update.

## Improved

- Expand Continue Watching to up to 100 Resume and 50 Next Up candidates, merged and deduplicated by item or series. Actual counts depend on backend availability and watch state.
- Keep 12 posters per page and preload artwork for the next two pages, in batches of four after visible artwork.
- Use an account-scoped 15-minute snapshot to reuse metadata for pagination and reopening.
- On a cold start, request smaller 12+12 lists first and expand the index asynchronously after the initial UI. Explicit Continue Watching refresh (⌘2) revalidates an existing snapshot without blanking it.
- Preserve a complete cached list when a deep refresh fails; show safe request error categories and allow retry.
- Use a 30-second timeout for deep Continue Watching requests only. Other navigation and scoped Next Up retain existing behavior.
- Preserve the v0.1.1 source selection mouse playback fix.

## Validation

The owner accepted all nine Beta.2 runtime QA checks on the existing Mac on 2026-12-14. The versioned installer must pass the macOS CI build, Swift regression suites, universal binary and archive checks and SHA-256 verification before publication. The maximum of 150 is the combined candidate count per fetch, not an unlimited history or guaranteed total.

## Update

Import the new .alfredworkflow over the existing installation. Bundle ID, Keychain service, keywords, hotkeys and preferences remain unchanged. No uninstall or account reset is required. AIOStreams Desktop is required for playback.

Ad-hoc signed, not notarized. Clean-machine and Intel runtime compatibility are not certified. See THIRD-PARTY-NOTICES.md and the release checklist for outstanding distribution and privacy review items.
