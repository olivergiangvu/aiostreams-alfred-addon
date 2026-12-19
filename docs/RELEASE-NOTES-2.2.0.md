# AIOStreams Add-on for Alfred 6 — 2.2.0

## Continue Watching

- Choose 12, 24, 36 or 48 recent titles in Settings (default 48, Cmd+Option+W); 12 posters per page. No mandatory full-history expansion.
- Fetch one bounded parallel Resume/Next Up pair, sort by recent watch activity rather than release date, deduplicate series and cap the merged result.
- Display a provisional last-known shelf while an independent worker verifies live state on reopening or returning. Retain usable data on failure; reject obsolete worker commits following mutations or account changes.
- Verify the selected Continue Watching target and resume position against live server state before handoff, including source selection and active rewatches. If the episode changed, refresh rather than silently play another episode.

## Presentation and navigation

- Refined IMDb episode badges and opt-in assumed IMDb attribution; retain recent last-known eligible ratings when metadata is temporarily missing. Attribution is an assumption, not independently verified provenance.
- Episode thumbnails fall back to series backdrop or poster when unavailable.
- Refined continuous season rail, backdrop handling, detail loading and timing diagnostics. Retain existing keyboard navigation, search, catalog, Favorites, pins and Desktop handoff.

## Upgrade and compatibility

Import as an update using the existing workflow identity. Keep settings and authentication; a changed ad-hoc-signed helper may require Keychain authorization. Requires Alfred 6 with workflow support, AIOStreams Desktop and a compatible authenticated Jellyfin endpoint. Universal arm64/x86_64 helper targets macOS 13+, not notarized. Independent Intel runtime and clean-machine certification remain outstanding.

## Validation and known limitations

Owner accepted Beta 11 final functional QA 6/6, including cross-device next episode, resume and rewatch, ordering, pagination and source selection. Native ARM64 build and both Swift suites passed at db482ebb754683a2afb69f279fd001b43a70b362. Prior artwork and general regression gates are recorded in QA-2.2.0.md. Final numeric source changes version and documentation only. Exact universal artifact acceptance and publication are tracked in RELEASE-CHECKLIST.md.

Backend Next Up latency varies: a bounded refresh took about 47 seconds after retry, while a subsequent refresh committed in about 2.9 seconds. A true cache miss may wait on the API. Live API reads do not guarantee immediate upstream tracker convergence. Intermittent upstream rating gaps may recur; natural fallback/recovery evidence is incomplete. No server configuration changes or direct tracker mutation. Package provenance: BUILD-INFO.txt and SHA256SUMS.txt.
