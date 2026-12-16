# AIOStreams Add-on v2.0.3

Series Watch Progress & Specials hotfix.

## Fixed

- Distinguish Watched and Caught up using verified regular-season episode totals.
- Progress includes known unaired regular episodes. Show a clock when no aired episodes remain unwatched but future episodes exist; keep numeric remaining counts and completed-series checkmarks.
- Exclude Season 0 Specials from series totals without changing their independent watch state, artwork or playback. Example: 17/20 regular episodes watched = 85% and a clock when three are unaired, regardless of unwatched Specials.
- Enrich visible posters progressively with short-lived account-scoped metadata summaries. Do not fabricate unverified counts or progress.
- No changes to playback routing, server watch history, workflow identity or account settings.

## Verification

Owner confirmed 6/6 submitted acceptance tests passed on Beta.4. [Candidate macOS CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49861298937) passed on `eade3c4349b02420b8d6bce92aea51b33359c906`. Stable publication requires a separate versioned build and checksum verification. No claim of clean-machine/Intel runtime certification or notarization.

## Upgrade

Import `AIOStreams-Addon-2.0.3.alfredworkflow` as an update in Alfred 6. Previous [v2.0.2](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.2) remains available for rollback.
