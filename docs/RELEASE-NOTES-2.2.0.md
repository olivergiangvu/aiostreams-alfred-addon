# AIOStreams Add-on for Alfred 6 — 2.2.0

## Continue Watching

- Choose 12, 24, 36 or 48 recent titles in Settings (default 48, Cmd+Option+W); 12 posters per page. No mandatory full-history expansion.
- Independent bounded Resume and Next Up workers and caches; refresh Resume on open/return and while visible (4 seconds after successful fetch), Next Up every 60 seconds or on detected transition. Resume commits do not wait for Next Up.
- Sort by recent watch activity, deduplicate series and cap the merged result. Retain last-known usable data on failure, suppress obsolete Next Up after a Resume disappearance pending a later server response, and reject obsolete worker commits after mutations or account changes. Re-render only when shelf data or relevant verification state changes.
- Verify the selected Continue Watching target and resume position against live server state before handoff, including source selection and active rewatches. If the episode changed, refresh rather than silently play another episode.

## Presentation and navigation

- Refined IMDb episode badges and opt-in assumed IMDb attribution; retain recent last-known eligible ratings when metadata is temporarily missing. Attribution is an assumption, not independently verified provenance.
- Episode thumbnails fall back to series backdrop or poster when unavailable.
- Refined continuous season rail, backdrop handling, detail loading and timing diagnostics. Retain existing keyboard navigation, search, catalog, Favorites, pins and Desktop handoff.

## Upgrade and compatibility

Import as an update using the existing workflow identity. Keep settings and authentication; a changed ad-hoc-signed helper may require Keychain authorization. Requires Alfred 6 with workflow support, AIOStreams Desktop and a compatible authenticated Jellyfin endpoint. Universal arm64/x86_64 helper targets macOS 13+, not notarized. Independent Intel runtime and clean-machine certification remain outstanding.

## Validation and known limitations

Owner accepted Beta 11 final functional QA 6/6, including cross-device next episode, resume and rewatch, ordering, pagination and source selection. Native ARM64 build and both Swift suites passed at db482ebb754683a2afb69f279fd001b43a70b362. Prior artwork and general regression gates are recorded in QA-2.2.0.md. Beta 12 owner native build and watch-state acceptance 12/12 passed on 3254a587072f2f11addacf3ea79d44637f109b37, including live progress, reordering, both playback transitions, autoplay, focus and polling lifecycle. Final numeric source changes version and documentation only relative to Beta 12. Exact universal artifact acceptance and publication are tracked in RELEASE-CHECKLIST.md.

Historical Beta 11 combined refresh latency varied (~47 seconds after retry versus ~2.9 seconds warm). Beta 12 removes the dependency of Resume commits on Next Up; end-to-end latency and failure-injection results have not been quantified. A true cache miss may wait on the API. Live API reads do not guarantee immediate upstream tracker convergence. Intermittent upstream rating gaps may recur; natural fallback/recovery evidence is incomplete. No server configuration changes or direct tracker mutation. Package provenance: BUILD-INFO.txt and SHA256SUMS.txt.
