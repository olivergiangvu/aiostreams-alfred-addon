# Preview 3.24 — search parity & release hardening

Baseline: 3.23.1 (06731c8), user accepted 12/12 source filter checks.

## Search parity

The upstream AIOStreams web UI used by Desktop calls /Items with Limit=48 per search kind. See Viren070/AIOStreams packages/web/src/lib/jellyfin/queries.ts and app/search/page.tsx at cebe ee53 (commit cebeee53a48dd914302b1ac1b4589aadaae239c6). Default separate search sends Movie and Series requests; Combine Search sends Movie,Series in one request. Server library.ts passes StartIndex+Limit into searchCatalogs, so the old Alfred Limit=12 could affect aggregation and prematurely disable pagination.

- Match the fixed 48-item window per kind, or 48 combined when enabled in Settings. Separate queries run concurrently; one failed group is labeled partial, not silently treated as complete.
- Preserve the returned ordering within each group and normalized IDs; present Movies then Shows for All. All / Movies / Shows controls (Option+1 / Option+3 / Option+2) show the selected group without changing backend ranking. Twelve posters per local page; actual returned count controls pagination.
- A new explicit search is live. A bounded, account-scoped decoded metadata window (existing 30-second cache policy) can be reused by scope changes, pagination and Back when safe to persist. Search query participates in a hashed cache key. No PlaybackInfo cache. Search mode is part of the key. Existing old browse render snapshots are not reused across the version change.
- Combine movie/show search preference is off by default (match Desktop default). Option+Command+6 toggles it in Settings. Old preference files decode with separate mode. New search resets the group to All.
- This is movie/show query parity, not full Desktop UI parity: people, channels, collections and stock Jellyfin episode search are outside this add-on's current scope. Live results can still differ due to configuration/profile, upstream version, cache timing, or provider failures. Validate on the same profile and term.

## Diagnostics and packaging
Settings: Run checks (Option+Command+D) makes a read-only authenticated UserViews request, reports connection status, catalog count, last navigation/PlaybackInfo timings in the current UI session, bounded metadata and artwork cache counts/sizes. Copy report (Option+Command+C) copies only typed values and fixed labels, not server URL, credentials, item IDs, filenames, query or raw errors. Checks are manual and no telemetry is sent.
Build validates the version constant, universal slices, ad-hoc code signature, archive entries, duplicate entries, executable launcher and package version before publishing.

## Validation and UAT
Static inventory audit: 43 mapped button IDs, 35 unique root shortcuts. Added repository regression tests for search windows, page slicing, duplicate removal, preference migration, report sanitization and cache bounds. Full Swift suites, generated UI checks and macOS build have not been executed in this session.
- Compare the exact same term and profile against Desktop with Combine Search off and on; compare Movies and Shows independently, count and ordering. Test page 2+, Back, empty result and provider errors.
- Verify search scope buttons and contextual keys, source filter, native handoff/resume, watch state, settings navigation.
- Run diagnostics with connected account, inspect report, check cache clearing and absence of secrets. Test connection error if practical without altering server configuration.
- Verify the normal macOS build/import and layout of Settings.
