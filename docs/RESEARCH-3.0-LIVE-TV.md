# v3.0 research — native Live TV companion

Status: revised research / proposal, not implementation or release. Owner constraints: 40,000+ Xtream channels and 500,000+ programme records; lightweight display-only EPG, no embedded live video preview.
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

Add a conditional Live TV icon adjacent to Catalogs, optional Cmd+6 (verify registry and width). Default to last group or Favorites if available; otherwise show group/search entry and a bounded initial page. Compact channel list (logo, number, name), with selected-channel Now/Next text, time and progress, Watch Live and Programme Guide. No video preview, no automatic playback on selection, no full-screen player or multi-channel timeline. Programme Guide is a short chronological window for one selected channel, with explicit earlier/later navigation within available guide/catch-up limits. Do not offer a full-day or full-week bulk fetch by default.

Context menu: Watch Live, Select Source, Programme Guide, Add/Remove Favorite, Open in Desktop if verified. Programme menu: Watch Live for current show; From Start for current catch-up eligible programme; Play Catch-up for past eligible programme; future programme details only. No VOD watched/unwatched, resume or drop mutations on channel/programme objects. Recent channels are optional local handoff history, not synchronized Desktop history. Reminder parity, multi-channel timeline, Desktop channel lineup/zapping control, embedded preview, DVR/recording and timeshift control are out of scope for 3.0. Desktop itself handles tracks, live recovery, pause/Go Live and playback.

## Technical plan

- Extend optional DTO fields or separate LiveTV DTOs; keep opaque 32-hex IDs and account-scoped request guards. Add foundation Live TV read methods with bounded response and fixture tests. Verify native source resolution for live channel and catch-up programme, explicit source choice, cancellation, server/profile isolation, warm/cold Desktop and HLS/TS.
- Add isolated live navigation state and live cache schema, distinct from VOD and Continue Watching. Use server channel order/number, deduplicate IDs, stop on short/empty pages, verify total count inconsistencies. Initial page 50 channels, max 100 per explicit load; no automatic enumeration, arbitrary high-offset jumps or global local channel index. Channel lists explicitly use AddCurrentProgram=false where supported. EPG only for selected channel, after 250–400 ms dwell or explicit action. No visible-row EPG fanout, no bulk lineup fetch, no auto-pagination loop to TotalRecordCount.
- AIOStreams remains authoritative for lineup and EPG caching. Alfred retains only bounded short-lived presentation snapshots: at most three channel pages (150 rows at default 50) and three selected-channel EPG windows, in memory or ephemeral account-scoped UI state, no persistent EPG database. Default window now to +2h (include overlapping current programme), explicit +/-2h window navigation, max 3h per query, display up to 12 programmes and offer explicit continuation if truncated. Recompute progress and status from returned UTC dates; refresh the selected window only at explicit refresh or programme boundary while view is active, with cooldown/backoff; no periodic global sync. No prefetch by default. Avoid stale live/archived labels at programme boundary and preserve selection after refresh. Keep logo cache separate by image shape/type. No credentials, source URLs or programme titles in diagnostic logs.
- Performance targets (not measurements): warm list <500 ms, first cold channel list <2 s on user's server, selected channel navigation <100 ms, EPG first window <2 s; separate server/API, handler, Desktop handoff and first frame. Benchmark against actual 40,000+ channel / 500,000+ programme library, cold/warm upstream cache, missing EPG, slow provider and group/search navigation. Include upstream CPU/memory/requests and verify no unintended playback session on focus.
- Preserve current VOD routes, current installed identity, Keychain and tracker behavior. No changes to Docker/provider config required by default.

## Milestones / gates

1. Alpha 0: read-only API contract and native deep-link PoC (live channel, explicit HLS/TS source, catch-up programme). If handoff cannot preserve live/archive semantics, stop and investigate upstream before UI work.
2. Alpha 1: conditional Live TV entry, groups, channel list, search, favorite read/write and Watch Live/Select Source.
3. Alpha 2: now/next, programme detail, single-channel short EPG windows, bounded earlier/later navigation and catch-up.
4. Alpha 3: keyboard/context parity, channel-number quick jump (coverage verified), optional bounded local recents; no timeline.
5. Beta: cache and refresh benchmarks, expired archives, missing/invalid EPG, account changes, HLS/TS, audio/subtitles delegated to Desktop; full 2.1.0 VOD regression.
6. RC: Build Once — Test — Promote, exact accepted artifact and separate release approval.

## Sources (pinned upstream)

- [Jellyfin Live TV routes](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/server/src/routes/jellyfin/livetv.ts)
- [Live TV app guide](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/docs/content/docs/apps/live-tv.mdx)
- [Jellyfin extensions](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/docs/content/docs/reference/jellyfin-extensions.mdx)
- [Web Live TV queries](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/web/src/features/live-tv/live-tv.ts)
- [App link parser](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/web/src/lib/app-links.ts)

No runtime tests against owner's server or installed Desktop have been performed in this research phase.

## Scale audit and mandatory request budgets (owner revision)

Upstream source at the pinned commit confirms that the Xtream addon keeps a compact lineup and tiered guide tables, with shared guide keys by provider base and EPG ID; it returns channel pages of 100 and accepts ids/search. The Jellyfin facade has important hidden costs:

- listChannels expands a cached prefix to satisfy StartIndex+Limit, reading up to 40 addon pages per lineupOf invocation. A high offset can force sequential catalog work. TotalRecordCount can be a lower-bound/sentinel while incomplete. Do not treat it as the exact 40k total, or use it to exhaust the lineup.
- searchChannels reads a prefix of up to 5,000 channels plus provider-native search even for a small result limit. Cold prefix expansion may be bounded by the 40-page loop (Xtream pages are 100). A small Limit is not a server-work guarantee. Use explicit Return to search, min 2 characters for names, exact numeric search separately, no network request per keystroke, one request in flight, stale-result guard. Verify channels beyond the prefix via actual provider search; do not promise complete numeric lookup before PoC.
- GET /LiveTv/Channels defaults AddCurrentProgram=true and invokes programmesFor across returned channels. Set false on normal listings; favorite endpoint takes a separate path and must be profiled. Do not assume all endpoint paths honor the flag or that server aborts work when the client cancels.
- POST /LiveTv/Programs without ChannelIds may enumerate 100 channels. Require exactly one validated channel ID for all guide requests, never allow empty ID list. Use MinEndDate=windowStart and MaxStartDate=windowEnd, Limit=12 initially with explicit pagination if needed; validate overlap locally. Upstream fetches addon UTC day(s) then filters; a short output window limits client data, not necessarily server fetch cost. Xtream may load the full per-EPG-ID table on a cache miss. Never auto-fetch programme details for every result; selected detail uses returned fields first.
- Cache boundaries: server owns full lineage and EPG. Alfred can retain only active/nearby UI snapshots, account scoped, with explicit bounded eviction. No local EPG store, no XMLTV parser, no direct Xtream login, no hidden full-lineup warm-up or polling. For a process-per-action Alfred runtime, keep only serialized bounded UI snapshot if required; not a replicated EPG cache. Cap request duration, coalesce same-window lookups, one active EPG request, ignore stale responses, backoff after failure. Ensure Watch Live remains usable when EPG is absent or delayed.

### Alpha 0 revised gates

1. Read-only capability/groups, first 50 channels without EPG, group switch, search known channels including beyond 5,000; report response size/time and cold/warm server workload. Verify no full enumeration.
2. Selected channel 2-hour EPG only; compare repeated cached reads and cross-midnight behavior, no schedule/missing EPG, archive expiry. No visible-row programme calls. Confirm returned data limits; distinguish upstream cache miss from Alfred handler time.
3. Live and explicit source handoff, catch-up programme handoff; no preview or playback when browsing. Inspect server logs/resource use without exposing tokens or signed URLs.
4. Stress use: rapid focus changes, group changes, search bursts, repeated refresh, Back, profile switch. Confirm no stale data crossing account/selection and no more than bounded requests/snapshots. No artificial clearing of production server cache; use existing cache state or isolated test environment.

Sources: [Jellyfin lineup/guide implementation](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/core/src/jellyfin/livetv.ts), [Xtream addon](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/core/src/builtins/xtream/addon.ts), [Xtream guide cache](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/core/src/builtins/xtream/guide.ts), [Jellyfin channel list rendering](https://github.com/Viren070/AIOStreams/blob/da4347984501f7f32ce40e8e7ebaef008dcb1c54/packages/server/src/routes/jellyfin/items.ts).

All budgets are proposed defaults, subject to measured Alpha 0 results. No runtime code change, no development branch, no build in this revision.
