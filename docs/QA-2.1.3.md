# 2.1.3 watch-state hotfix QA

Owner reports completed movies in Continue Watching missing dismissal and showing Play rather than Replay, plus a season marked watched despite incomplete episodes. Verify both CW menu paths, exact clicked movie, server removal after deep refresh, unchanged watched/favorite state, real rewatch position vs Replay at zero, Movie Detail label. Confirm Season 3 matches the actual episode list and returns correctly on Back, including future episodes and fully completed seasons. Existing episode/series dismissal and playback, rail, cache/refresh must not regress. No direct tracker mutations or local hidden-item list. Server removal cannot be guaranteed if upstream reimports the resume state; report failure instead of altering watch history. Native runtime QA pending.

## Beta.2 owner acceptance

- Movie with active position: detail label Resume · time, purple poster bar in CW and detail, correct offset at playback.
- Watched movie active rewatch: tick and bar coexist; watched/no position = Replay, unwatched/no position = Play. Missing runtime must not invent a percentage.
- CW dismissal: test actual removal after deep refresh, preserve history/favorite, exact clicked target. No local hiding or tracker writes.
- Midnight Diner: compare every aired/unaired episode in Season 3 against season rail; check all three labels, verified complete tick only, Back and refresh, correct next target. Test Specials separately; preserve horizontal navigation and keyboard shortcuts.
- Test ordinary completed season and JoJo continuous episode list; no additional per-season queries. Native UI and macOS Swift/package tests required before promotion.

## Beta.3 owner acceptance

- Movie presentation accepted by owner on beta.2; preserve it.
- Episode four-state matrix: Play, Resume with offset, Replay, watched tick plus active rewatch bar/offset. Verify CW and episode list, source selection and actual Desktop handoff.
- Completed series/season retains tick, no bar during episode rewatch; incomplete series/season keeps completion-based bar, independent of playback position. Specials and unaired excluded according to existing policy.
- Midnight Diner exact selected episode, correct label (never call a completed episode Next), compare series/season totals against actual aired episode list, Back and refresh. Check unknown runtime, completed position and unaired.
- Native UI and macOS CI required; no tracker mutation or Stable promotion.

## Beta.4 owner acceptance

- Beta.3 local build failed at line 1115 due to missing Series parent kind in test fixture; require all tests, no skipped assertions.
- Midnight Diner CW: no series tick while S3 incomplete; Details and Season rail remain correct. Episode menu and Replay/Resume remain episode-scoped.
- Ended and fully watched show: verified parent tick and no CW bar, even during episode rewatch; episode list still shows tick + playback bar and offset.
- Check CW cold/warm artwork, back from Details, explicit refresh, and Movie regression. Unknown parent completion must never show a false tick. No network parent verification in initial CW render.

## Beta.4 acceptance and RC1 freeze

Owner explicitly accepted all 18 checks: B01 Build, CW01 Midnight Diner, CW02 Series Details, CW03 Back/Refresh, CW04 completed series, EP01 unwatched, EP02 watched, EP03 partial, EP04 rewatch, EP05 playback handoff, EP06 context menu, R01 Movie regression; F01 movie dismissal, F02 series dismissal, F03 Specials/unaired, F04 multi-season rail, F05 continuous episodes, F06 general regression. All PASS. Development macOS CI [50123206040](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/50123206040) completed successfully on 047ab433bcd92f79f13fbed8edef05ecd15d5117. Freeze only version metadata and documentation; no runtime logic changes. RC1 exact candidate artifact requires separate owner acceptance. No publication authorized by beta acceptance.

## RC1 acceptance and Stable publication

Owner accepted exact RC1 4/4 (RC01 Package & Installation, RC02 Watch State & Playback, RC03 Continue Watching & Navigation, RC04 General Regression) and explicitly approved Stable. Combined acceptance 22/22. Candidate run 50126555831 attempt 1, artifact 17149053898, source `0c5384d77afbe84225467fb7ce76a5662384ef87`. Promotion run 50128308843 completed successfully; archive bytes, all five assets, tag, Latest and main were verified by the no-rebuild promotion workflow and release API checks. Published 2026-12-17T18:38:00Z. No runtime changes or rebuilt assets after RC1 acceptance. Independent clean-machine and Intel execution remain uncertified.
