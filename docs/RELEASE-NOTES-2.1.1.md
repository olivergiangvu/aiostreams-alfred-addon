# AIOStreams Add-on for Alfred 6 — 2.1.1

## Episode synopsis reader

- Read long episode descriptions in the existing Episode List with native scrolling and text selection.
- Changing episodes resets the synopsis to the beginning. Short descriptions, artwork, playback controls and continuous episode navigation retain their existing layout.
- Keyboard access through Play → Synopsis and Tab; Left returns to the list. No extra metadata fetch, player or separate episode detail screen.

## Upgrade

Import as an update using the same workflow identity. Existing preferences, launcher, authentication and useful caches are retained where supported. macOS may ask to authorize the updated ad-hoc-signed helper. Requires Alfred 6 with workflow support, AIOStreams Desktop and a compatible authenticated Jellyfin endpoint. Universal arm64/x86_64, helper target macOS 13+, not notarized. Clean-machine and Intel runtime compatibility remain independently unverified.

## Validation

Owner Beta 1 QA 6/6 passed and macOS CI 50078592188 succeeded. Owner approved final numeric-version RC 4/4; published from the exact candidate on 2026-12-17. See RELEASE-CHECKLIST.md. The released notes asset remains immutable. No rebuild after acceptance. Package provenance: BUILD-INFO.txt and SHA256SUMS.txt. Live TV remains separate v3.0 research.
