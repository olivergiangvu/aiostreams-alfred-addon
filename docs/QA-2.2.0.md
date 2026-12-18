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
