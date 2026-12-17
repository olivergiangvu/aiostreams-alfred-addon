# v3.0 research — native Live TV companion

Status: research / proposal, not an approved implementation or released feature.
Baseline: Stable 2.1.0, tag v2.1.0, commit 7f87e2da6232b1106f217f71a6dfe19892e5c4b5.
Upstream reviewed: Viren070/AIOStreams da4347984501f7f32ce40e8e7ebaef008dcb1c54 (2026-12-17).

## Product boundary

Use the existing authenticated Jellyfin-compatible connection and Desktop player. No second IPTV client, M3U/XMLTV parser, Xtream credentials, media engine or proxy. AIOStreams owns provider catalogs, programme metadata and native playback. Alfred owns keyboard-first discovery, selection and handoff. Do not introduce direct tracker writes. Use authorized streams only.

## Verified API contracts

| Capability | Contract |
| --- | --- |
| Detect feature | Existing UserViews: CollectionType=livetv; optional aiostreams.guide/groups; GET /LiveTv/Info |
| Channel listing | GET /LiveTv/Channels, StartIndex, Limit, AddCurrentProgram, IsFavorite, GenreIds |
| Groups | GET /Genres?ParentId={liveViewId}, only if groups=true |
| Search | GET /Items?SearchTerm=...&IncludeItemTypes=TvChannel |
| Channel detail | GET /LiveTv/Channels/{channelId} |
| EPG range | GET /LiveTv/GuideInfo |
| EPG window | POST /LiveTv/Programs with UserId, ChannelIds, MinEndDate, MaxStartDate, SortBy, Fields |
| Programme detail | GET /LiveTv/Programs/{programId} |
| Catch-up | programme aiostreams.catchup=true; use its own opaque programme ID for PlaybackInfo and playback |
| Favorites | GET /LiveTv/Channels?IsFavorite=true; verify existing UserFavoriteItems writes for TvChannel |
| Handoff | existing aiostreams://play/{id}?version={sourceId}; upstream also accepts optional server; verify Live TV and Program routing in installed Desktop |

Upstream channel type TvChannel has ChannelNumber, CurrentProgram and logo. Programme type Program has ChannelId, StartDate, EndDate, Overview and optional catchup. Parse dates as UTC, render local timezone; programme in progress is start <= now < end. GuideInfo is an overall range, not a per-channel entitlement. Missing EPG is not a playback failure. Do not create fake programme IDs, infer catch-up by time alone, or pass raw IPTV URLs into deep links.

## Proposed UI

Add a Live TV icon adjacent to Catalogs, optional Cmd+6 (verify against registry). Hide when no Live TV view; no regression to header width. Dedicated screen, default channel list: group picker, channel name/number filter, compact logo and current/next programme; selected channel details and progress, Watch Live, Guide. Channel list with native scroll, bounded page retrieval. EPG starts with a single-channel chronological list, day selector and current programme focus. Later optional multi-channel grid only if native Alfred supports usable variable-width timeline/scroll without sacrificing keyboard navigation.

Context menu: Watch Live, Select Source, Programme Guide, Add/Remove Favorite, Open in Desktop if verified. Programme menu: Watch Live for current show; From Start for current catch-up eligible programme; Play Catch-up for past eligible programme; future programme details only. No VOD watched/unwatched, resume or drop mutations on channel/programme objects. Recent channels are optional local handoff history, not synchronized Desktop history. Reminder parity, Desktop channel lineup/zapping control, embedded preview, DVR/recording and timeshift control deferred pending evidence. Desktop itself handles tracks, live recovery, pause/Go Live and playback.

## Technical plan

- Extend optional DTO fields or separate LiveTV DTOs; keep opaque 32-hex IDs and account-scoped request guards. Add foundation Live TV read methods with bounded response and fixture tests. Verify native source resolution for live channel and catch-up programme, explicit source choice, cancellation, server/profile isolation, warm/cold Desktop and HLS/TS.
- Add isolated live navigation state and live cache schema, distinct from VOD and Continue Watching. Use server channel order/number, deduplicate IDs, stop on short/empty pages, verify total count inconsistencies. Start with 50-100 channels per request and EPG only for selected/visible channels. No full-lineup EPG fanout on opening.
- Cache channel metadata 5 minutes; EPG initially 2-5 minutes, recompute current programme from cached dates; bounded lookahead and stale-while-revalidate. Avoid stale live/archived labels at programme boundary and preserve selection after refresh. Keep logo cache separate by image shape/type. No credentials, source URLs or programme titles in diagnostic logs.
- Performance targets (not measurements): warm list <500 ms, first cold channel list <2 s on user's server, selected channel navigation <100 ms, EPG first window <2 s; separate server/API, handler, Desktop handoff and first frame. Benchmark on realistic IPTV lineup, missing EPG, 100/500/1000+ channels, provider failures and slow API.
- Preserve current VOD routes, current installed identity, Keychain and tracker behavior. No changes to Docker/provider config required by default.

## Milestones / gates

1. Alpha 0: read-only API contract and native deep-link PoC (live channel, explicit HLS/TS source, catch-up programme). If handoff cannot preserve live/archive semantics, stop and investigate upstream before UI work.
2. Alpha 1: conditional Live TV entry, groups, channel list, search, favorite read/write and Watch Live/Select Source.
3. Alpha 2: now/next, programme detail, single-channel EPG, day navigation and catch-up.
4. Alpha 3: keyboard/context parity, channel-number quick jump, optional recents; optional timeline feasibility separately.
5. Beta: cache and refresh benchmarks, expired archives, missing/invalid EPG, account changes, HLS/TS, audio/subtitles delegated to Desktop; full 2.1.0 VOD regression.
6. RC: Build Once — Test — Promote, exact accepted artifact and separate release approval.

## Sources (pinned upstream)

- [Jellyfin Live TV routes](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/server/src/routes/jellyfin/livetv.ts)
- [Live TV app guide](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/docs/content/docs/apps/live-tv.mdx)
- [Jellyfin extensions](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/docs/content/docs/reference/jellyfin-extensions.mdx)
- [Web Live TV queries](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/web/src/features/live-tv/live-tv.ts)
- [App link parser](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/web/src/lib/app-links.ts)

No runtime tests against owner's server or installed Desktop have been performed in this research phase.
