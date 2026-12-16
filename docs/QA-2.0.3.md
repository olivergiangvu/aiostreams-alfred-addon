# 2.0.3 Beta.1 — Series completion UI

Presentation-only fix. No additional API requests or watch-state mutations. Series status not explicitly terminal is treated conservatively as caught up when all aired episodes are watched; no invented total-series progress when denominator is unknown. Existing season count/progress logic is unchanged.

1. Reopen the reported continuing anime: 11/11 watched, 1 unaired, no series poster check, header says Caught up; season bar remains 11/12 (92% rounded).
2. Continuing show with all currently released episodes watched: Caught up, no series completion tick, no fake 100% bar.
3. Completed Ended show with all episodes watched: Watched and checkmark; a known unaired episode in detail overrides the terminal flag.
4. Continuing/ended series with released unwatched episodes: remaining count and partial progress unchanged; no check.
5. Search/catalog/favorites/list and progressive artwork: consistent caught-up label and no stale watched artwork for ongoing shows.
6. Movie and individual watched episodes keep their tick; unaired episode remains unavailable; no playback or server watch-state changes.

Automated tests added for known ongoing, unknown status, terminal, contradictory counts and known future detail override. Runtime QA pending.

## Beta.2 follow-up

Owner verified the tick and Caught up text in Beta.1 but reported missing bars in MAL Seasons. Beta.2 restores aired progress on all caught-up catalog/search/favorite posters, without a checkmark. Series detail header uses actual known planned episode progress (11/12 = 92%) from the existing complete episode count batch; if unavailable it uses the aired-only full bar. Verify cold and warm artwork, completed series still tick-only, no progress on all-unaired shows. No additional API calls.

## Beta.3 — owner requested exact planned progress and clock

- Reported 11/12 anime: Catalog poster and Series Details show 92% rounded, no check; catalog and Season badge show clock instead of number. Initial uncached render may have no bar/clock until metadata enrichment completes.
- All released watched and no known future episode: no clock; verified full progress may show a full bar without a completion tick for continuing shows.
- All-unaired: clock, no progress fill. Aired unwatched: numeric remaining badge takes priority. Ended complete: tick only. Movie/episode unaffected.
- Incomplete/duplicate/missing episode state: no fabricated planned percentage or clock. Check cached and uncached artwork, fast page changes, account isolation. At most four visible items per progressive batch; no lookahead count queries; cache TTL 120 seconds, maximum 256 summaries per account.

## Beta.4 — exclude Specials from series totals

Owner validated Beta.3 artwork/clock but identified Dexter counting 20 Specials at series level. Verify 17/20 regular watched = 85%, 3 unaired and clock in catalog, header progress 85%, Season 1 tick, Season 2 7/10 and clock, Specials 0/20 and badge 20. Ended regular-complete series retain tick even when Specials unwatched. Partially watched regular series excludes Specials from remaining counts. No watch mutations or special-season removal. Metadata unavailable/unclassified: neutral series poster without fabricated bar, count, or tick. Existing queue max four visible items per batch; more series may need verification than Beta.3. Cache namespaces bumped, no manual cleanup required.

## Stable acceptance

Owner confirmed all six submitted Beta.4 acceptance checks passed and explicitly authorized stable publication. Exact accepted commit `eade3c4349b02420b8d6bce92aea51b33359c906`; [candidate CI 49861298937](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49861298937) completed successfully (UI validation, universal installer and regression tests). Earlier beta sections are retained for historical context; Beta.4 behavior supersedes them. Stable versioned local macOS build, regression suites, universal architecture and archive checks passed on the owner's Mac. GitHub Latest v2.0.3, five uploaded assets and matching installer SHA256 were verified. Hosted stable CI build was cancelled and publish skipped; it is not recorded as a passing CI run.
