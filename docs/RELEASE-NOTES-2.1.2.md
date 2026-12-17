# AIOStreams Add-on for Alfred 6 — 2.1.2

## Continuous horizontal Seasons

- Browse all seasons in one horizontal poster rail instead of six-season pages.
- Trackpad scrolling and Left/Right selection work across former page boundaries; Return opens the selected season. Resume and Back restore the selected season into view.
- Preserve season artwork, watched badges, progress and Specials. Right-click targets the clicked season, while More Actions targets selection.
- Existing episode list, scrollable synopsis, playback, source picker and other grids retain their behavior. No extra API request on season selection. Cold season artwork uses a bounded batch; missing images can show placeholders.

## Upgrade

Import as an update using the same workflow identity. Existing settings, authentication and useful caches are retained where supported. A changed ad-hoc-signed helper may require Keychain authorization. Requires Alfred 6 with workflow support, AIOStreams Desktop and compatible authenticated Jellyfin endpoint. Universal arm64/x86_64 helper targets macOS 13+, not notarized. Independent clean-machine and Intel runtime certification remain outstanding.

## Validation

Owner PoC 5/5 and Beta 1 QA 8/8 passed. macOS CI #145 (50084616237) succeeded. Owner accepted exact RC1 4/4; published 2026-12-17. See RELEASE-CHECKLIST.md. Released assets are immutable. No rebuild after acceptance. Package provenance: BUILD-INFO.txt and SHA256SUMS.txt. Live TV 3.0 remains separate research.
