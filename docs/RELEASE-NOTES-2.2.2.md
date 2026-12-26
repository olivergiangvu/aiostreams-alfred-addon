# AIOStreams Add-on 2.2.2 — Favorites hotfix

- Load Favorites in 12-title pages on demand, without a fixed total-list cap in the client.
- Recover short pages using bounded requests and deduplicate item IDs.
- Reuse recently visited pages for up to 45 seconds; invalidate on local mutations and explicit refresh.
- Preserve existing artwork loading, Continue Watching, playback, resume, history and server configuration.

Owner reported all Favorites acceptance checks passed on native arm64 candidate `b0ff76091b91796703db39d61d0049cd88d8a023`; local automated build passed in 1m37.239s. Final universal package requires separate verification. Large-list and external concurrent mutation behavior are not independently benchmarked.
