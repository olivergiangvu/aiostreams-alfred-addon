# 2.1.3 watch-state hotfix QA

Owner reports completed movies in Continue Watching missing dismissal and showing Play rather than Replay, plus a season marked watched despite incomplete episodes. Verify both CW menu paths, exact clicked movie, server removal after deep refresh, unchanged watched/favorite state, real rewatch position vs Replay at zero, Movie Detail label. Confirm Season 3 matches the actual episode list and returns correctly on Back, including future episodes and fully completed seasons. Existing episode/series dismissal and playback, rail, cache/refresh must not regress. No direct tracker mutations or local hidden-item list. Server removal cannot be guaranteed if upstream reimports the resume state; report failure instead of altering watch history. Native runtime QA pending.

## Beta.2 owner acceptance

- Movie with active position: detail label Resume · time, purple poster bar in CW and detail, correct offset at playback.
- Watched movie active rewatch: tick and bar coexist; watched/no position = Replay, unwatched/no position = Play. Missing runtime must not invent a percentage.
- CW dismissal: test actual removal after deep refresh, preserve history/favorite, exact clicked target. No local hiding or tracker writes.
- Midnight Diner: compare every aired/unaired episode in Season 3 against season rail; check all three labels, verified complete tick only, Back and refresh, correct next target. Test Specials separately; preserve horizontal navigation and keyboard shortcuts.
- Test ordinary completed season and JoJo continuous episode list; no additional per-season queries. Native UI and macOS Swift/package tests required before promotion.
