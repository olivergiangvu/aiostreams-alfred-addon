# AIOStreams Add-on — development contract

## Decisions

- Product: AIOStreams Add-on; repository: aiostreams-alfred-addon; target bundle: local.alfred.aiostreams-addon; keyword: aio; first target version: 0.1.0-alpha.1.
- Full Jellyfin only. Preserve native Swift/Alfred UI and keyboard-first workflow; replace media backend, identities, playback routing and branding. Do not retain manifest mode in the final product.
- Server UserData is the watch-state authority for this client. Trakt integration stays server-side and must be validated separately.
- Desktop app should be signed into the same server/profile. The initial probe deliberately does not embed server URLs or tokens into deep links.
- Keep secrets in macOS Keychain in the production workflow, partition caches by server and profile. Probe authentication is in memory only. Do not use plain HTTP outside a trusted LAN.

## Implemented in the foundation branch

- Swift DTOs and HTTP client for AuthenticateByName, Items search, Shows episodes, including optional UserData.
- Native item/play link builder, optional source ID and start milliseconds; no raw URL playback.
- CLI probe and offline tests for base path, query encoding, ID validation, deep links and watch/resume decoding.
- No changes yet to the inherited Alfred runtime or artwork assets; no macOS app bundle built.

## Acceptance gates

1. Probe against the actual server: movie/series search, episode IDs, Played state, resume conversion, unknown state on absent UserData.
2. Verify item and play links on the installed Desktop app, cold and warm launch, correct server/profile, actual playback and progress. Search deep link already worked on the user's Mac.
3. Verify PlaybackInfo returns selectable real MediaSource IDs (not placeholders), source ID survives handoff, and native playback updates watched/resume state. Test the Fired Up! duplicate search results and avoid title-based merging.
4. Integrate the Swift client into the inherited UI. Refactor IMDb-only assumptions to opaque Jellyfin IDs. Remove obsolete backend modules/configuration and local history authority. Add Keychain, cache partitions, server catalogs and artwork, resume and Next Up.
5. Rebrand workflow metadata, assets, binary, UI package, messages and bundle identifier, preserve attribution and asset notices. Use a distinct identifier to avoid overwriting the original workflow.
6. Test native Alfred UI across zoom and keyboard states, verify no credentials in package/logs, build on macOS for arm64 and x86_64, then release alpha.

## Source references

- https://github.com/ayala/popped
- https://github.com/Viren070/AIOStreams/blob/main/packages/web/src/lib/app-links.ts
- https://github.com/Viren070/AIOStreams/blob/main/packages/server/src/routes/jellyfin/library.ts
- https://github.com/Viren070/AIOStreams/blob/main/packages/server/src/routes/jellyfin/users.ts
- https://github.com/Viren070/AIOStreams/blob/main/packages/server/src/routes/jellyfin/playback.ts

Server API availability and source IDs may vary with installed release; validate rather than assuming main-branch behavior.
