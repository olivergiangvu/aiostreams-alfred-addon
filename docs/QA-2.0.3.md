# 2.0.3 Beta.1 — Series completion UI

Presentation-only fix. No additional API requests or watch-state mutations. Series status not explicitly terminal is treated conservatively as caught up when all aired episodes are watched; no invented total-series progress when denominator is unknown. Existing season count/progress logic is unchanged.

1. Reopen the reported continuing anime: 11/11 watched, 1 unaired, no series poster check, header says Caught up; season bar remains 11/12 (92% rounded).
2. Continuing show with all currently released episodes watched: Caught up, no series completion tick, no fake 100% bar.
3. Completed Ended show with all episodes watched: Watched and checkmark; a known unaired episode in detail overrides the terminal flag.
4. Continuing/ended series with released unwatched episodes: remaining count and partial progress unchanged; no check.
5. Search/catalog/favorites/list and progressive artwork: consistent caught-up label and no stale watched artwork for ongoing shows.
6. Movie and individual watched episodes keep their tick; unaired episode remains unavailable; no playback or server watch-state changes.

Automated tests added for known ongoing, unknown status, terminal, contradictory counts and known future detail override. Runtime QA pending.
