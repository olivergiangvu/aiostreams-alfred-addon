# AIOStreams Add-on for Alfred 6 — 2.1.0

## Highlights

- Native context menus with independent right-click targeting and keyboard More Actions.
- Dynamic Favorites, watch state and catalog pin actions; unified Continue Watching removal.
- Movie/Series Details heart and checkmark controls; explicit confirmation for whole-series watch changes; native Mark Watched Until Here for aired episodes.
- Continuous season Episode List, compact navigation toolbar, preserved keyboard shortcuts and selection.
- Cache-first Continue Watching refresh, bounded parent favorite lookups and retained verified watch summaries after favorite-only changes.

## Upgrade

Import the workflow as an update using the same workflow identity. Existing Keychain configuration and Alfred launcher are retained where supported; macOS may prompt to authorize the updated ad-hoc-signed binary. Requires Alfred 6 with workflow support, AIOStreams Desktop and a compatible authenticated Jellyfin endpoint. macOS target 13+, universal arm64/x86_64; clean-machine and Intel runtime compatibility not certified. Not notarized. Native server support is required for some watch actions; series bulk watch changes can affect specials and unaired episodes under server semantics.

## Validation

Beta.3 owner acceptance 8/8 and exact macOS CI #142 succeeded. This candidate requires separate acceptance of its immutable release artifact before publishing. See SHA256SUMS.txt and BUILD-INFO.txt for package provenance.
