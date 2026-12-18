# 2.2.0 QA and release gate

## Alpha acceptance (2026-12-18)

Accepted source: `49b3892bc1fde6b732170aba5dcc3aa2ae50d704` (2.2.0-alpha.9). Owner's final report: all requirements PASS. Prior Alpha 5 report was 10/10, followed by reopened rail and Continue Watching issues addressed in Alpha 6–8 and rating spacing in Alpha 9. See linked research for precise evidence and limits. Latest screenshot confirms alpha.9 runtime, 34/37 assumed IMDb badges, 35/37 watched, API 226 ms, Local 301 ms, Handler 551 ms; duplicate image is not a second measurement. No Alpha 9 build log/checksum supplied. No claim that upstream timeout or transient missing scores are permanently resolved. IMDb attribution is an opt-in assumption, not verified provider provenance.

- [Episode rating research](RESEARCH-UI-STUDIO-EPISODE-RATING.md)
- [Season rail and recovery research](RESEARCH-SEASON-RAIL-BACKDROP.md)
- [Local build procedure](LOCAL-DEVELOPMENT.md)

## Beta 1 — regression gate (pending)

Feature freeze. Version-only runtime source diff from accepted Alpha 9. Local native build, existing automated validation and Swift suites required. Verify footer and preserve installer SHA.

| ID | Acceptance | Status |
|---|---|---|
| B01 | Cached launch, explicit Cmd+2, healthy Resume + Next Up and pagination | Pending |
| B02 | Partial/timeout recovery preserves usable list, bounded retry, healthy expansion | Pending |
| B03 | Series Details via Continue Watching and direct browse; record timings | Pending |
| B04 | Dr. Stone and 13-season Two and a Half Men rail; scroll both directions, Back, artwork fallback and backdrop Off | Pending |
| B05 | IMDb alignment, integer-looking and decimal scores, missing rating, toggle persistence | Pending |
| B06 | Resume/playback, watched/favorite actions and state freshness | Pending |
| B07 | Search, Catalogs, Favorites, Pinned, Sources, Settings and keyboard regression | Pending |
| B08 | Repeat warm navigation timings; record outliers and conditions; no cache purge | Pending |

Performance targets are aspirational: cached launch/CW <500 ms, healthy fresh CW <2s, warm details <1s, episodes <700ms. No controlled benchmark yet. Record failures rather than invent results; upstream timeouts may remain. Do not induce outages in production to test recovery.

## Release gate

Beta local build is not a release artifact. After accepted Beta, create canonical universal RC, verify both architectures and checksums, and test that exact artifact before immutable Stable promotion with owner approval. Do not modify main, stable tags, release visibility, credentials, server or cache as part of this Beta preparation.

## Beta 1 owner QA and reopened rating data gate — 2026-12-18

Owner reports B01–B08 all PASS. Subsequent report: Dr. Stone S4 again shows only 18/37 IMDb badges instead of the historical 34/37. Record original 8/8 acceptance; reopen rating-data consistency as a separate B09 gate and hold RC1. This recurrence was also observed in Alpha 8. Alpha 9 and Beta 1 have identical rating logic (version-only runtime difference). No conclusion yet about the responsible layer. The badge count is computed from prepared rows, not native image rendering. Valid CommunityRating, no explicit nonempty aiostreams.ratings, aired Episode, enabled preference and packaged logo are required. Navigation metadata cache TTL is 30 seconds. Capture decoded cached episode page while issue is present, compare live raw metadata and then fresh Jellyfin response if necessary. See scripts/diagnose-episode-ratings.py and rating research. Do not fill missing scores with guessed values or change rating formatting, eligibility, cache TTL, or server configuration before evidence. No runtime build, release or tag changes at this checkpoint.

## Beta 2 diagnostic checkpoint — 2026-12-18

Owner log confirms Alpha 9 arm64 build passed with SHA256 534ccb4cd245868901c356630171d1cb979b914e0563025d8f83bd4b1da91431. Latest failing screenshot actually labels alpha.9, not beta.1; prior Beta 1 8/8 owner report remains recorded but exact beta artifact not independently verified. First diagnostic found no cached page; direct raw aggregator took 3.752s and returned 37 unique episodes, 34 IMDb ratings (13/27/29 invalid); subsequent decoded API and verified season snapshots both age 10s and all 34 eligible. Not a captured failing response; direct raw probe may have warmed cache but causal effect unproven. Beta 2 is diagnostic-only: same queries, cache rules, eligibility, rendering and watch state; record exact client page origins and per-episode validity, explicit ratings, unaired and prepared-row badge when timing and IMDb preference are enabled. Local 12-event per-account ring, age-filtered on write to 24h, separate from navigation cache. No telemetry. HTTP-client origin means no decoded app cache hit, not proof of a fresh upstream response. Native build/test pending. B09 open; RC held. Reproduce with natural navigation/refresh, read --trace after failure; compare raw probe afterward. No server config changes or invented score fallback.

### Beta 2 compile correction — 2026-12-18

Owner local ARM64 build of 83ba19c: navigation/layout, launch metadata, Foundation and Presentation suites passed, but full Preview.swift compilation failed at line 2397 because the new rating observation referenced PreviewPresentation.version. The existing canonical version belongs to PreviewDiagnostics.version in Presentation.swift. Correct that single reference; keep beta.2 version and diagnostic behavior unchanged. No installer generated by the failed build. Rebuild corrected commit locally and verify full native compilation, archive integrity and runtime trace before B09 investigation. No upstream fix claimed; RC remains held.

### B09 reproduced on corrected Beta 2 — 2026-12-18 14:46:07 +07

Owner local build of 426689d passed all native ARM64 tests, signing and archive integrity; installer SHA256 e85656ae64d0625ffba1bd82bbbef516637de74c473a29bb73453a1467c8a4b9. Runtime trace confirmed beta.2, http-client, API 152ms, 37 rows, 18 valid ratings, 18 badges, logo=true, valid but no badge=[]. Previously rated episodes 3,7,9,10,11,12,15,17,20,22,23,28,32,33,36,37 all decoded CommunityRating=0, unaired=false, explicit=false. This excludes badge/layout/eligibility as the cause of this occurrence and excludes the app's decoded navigation cache as direct page origin. Foundation JellyfinItem uses synthesized Codable with optional Double CommunityRating and request uses standard JSONDecoder, no score defaulting. HTTP-client origin does not establish fresh upstream fetch, and wire response not separately captured. Prior raw aggregator probe returned 34 but preceded this incident; no paired raw probe after failure yet. Next collect raw aggregator and fresh episode observation before/after probe; compare same missing IDs and request shape (Alfred uses UserId, EnableUserData, Fields, StartIndex, Limit, SeasonId). Do not clear caches or restart server; no renderer/runtime changes at this checkpoint. B09 open, RC held. Last-known-good rating fallback remains a proposal, not a fix or proof of root cause.

### B09 paired raw/HTTP observations — 2026-12-18 14:50 +07

Owner raw aggregator request returned 37 unique episodes, 34 valid IMDb ratings in 2.915s, no missing baseline ratings. Subsequent Beta 2 http-client observations at 14:50:16, :18, :20 (300, 185, 162ms) each returned 37 rows, 18 valid and 18 badges, same exact 16 previously rated episodes with score 0 as at 14:46:07. No valid-but-no-badge cases. Thus direct raw probe did not restore the Jellyfin-client result in this sequence. Strong evidence of discrepancy on AIOStreams metadata selection/cache/mapping path; not proof of exact cache, selected provider or deployed source version. Public AIOStreams main source reviewed: server routes/jellyfin/library.ts Shows Episodes -> items.ts episodesForSeries -> resolve.ts engine.getMeta -> core main/resources.ts first successful matching-prefix addon (then general-support fallback), main/wrapper.ts per-addon meta cache -> core jellyfin/enrichment.ts upTo(10, video.rating) accepts zero -> dto.ts CommunityRating. Current main resources config META_CACHE_TTL defaults wildcard 300s, overrides supported; installed image/config not yet verified. The engine does not merge all successful meta candidates in reviewed path. Next compare configured AIOStreams Stremio meta endpoint under same account/config, identify actual provider and meta cache hit in logs, inspect deployed image and safe TTL settings. No blanket cache purge, restart, config or runtime changes. B09 open; no beta.3 or RC promotion. Consider targeted source/cache fix after comparison; LKG cache remains optional client resilience, not root fix.

### L1/L2 comparison and deployment checkpoint — 2026-12-18 after 15:05 +07

Owner Docker output: aiostreams healthy, ghcr.io/viren070/aiostreams:latest, image sha256:ca3d4118e54b2fc9d095fc8ee192f4039498c2ab1a3197ec5196481a9a6ff209, created 2026-12-15T13:59:54.777718119Z; OCI version/revision labels empty. No META_CACHE_TTL or META_CACHE_MAX_SIZE environment override, LOG_LEVEL=info and LOG_FORMAT=json. Actual effective TTL and deployed commit still unverified. Configured AIOStreams Stremio meta endpoint returned 37 episodes/34 valid ratings in 583ms; subsequent direct aggregator returned 37/34 in 11ms, no rating coverage differences. L3 18/37 was observed at 14:50, not simultaneously with these probes; do not claim current L2/L3 discrepancy until new L3 trace. Current public main source context.ts activates Jellyfin profile variants based on client/request context; Stremio configuration and Jellyfin profile may differ even under same account. System/Info/Public exposes aiostreams.version tag/channel/commit in reviewed main, suitable for version probe if supported by deployed build. Next refresh Alfred once and read latest trace; if persistent, compare actual Jellyfin raw response and selected profile/variants with L2. No client/runtime/server configuration changes, no restart/cache purge. B09 remains open.

### Persistent L3 rating discrepancy — 2026-12-18 15:13 +07

Owner reports no version/revision OCI labels, no output from selected version ENV variables. After earlier L1 and L2 34/37, Beta 2 http-client observations 15:13:32 (195ms) and 15:13:34 (167ms) still 18/37, same 16 zero scores and no valid-but-no-badge. Six observed failures span ~27m; weakens a single ordinary 300s cache entry explanation but does not establish actual effective TTL, cache renewal, provider selection or DTO fault. L1/L2 not simultaneous with latest trace. Add read-only macOS wire probe using existing Alfred Keychain session, same server/token/UserId/device/MediaBrowser header and exact query, optional same-config Stremio meta in between repeated L3 calls, numeric Season=4 comparison, public version endpoint. Python transport UA differs; no redirects, credential printing, file export, auth changes or cache deletion. This is a diagnostic, not runtime change; user must execute locally and may need Keychain approval. Compare wire values to existing Swift trace before deciding between profile/variants, engine cache/provider or DTO. B09 remains open, RC held.
