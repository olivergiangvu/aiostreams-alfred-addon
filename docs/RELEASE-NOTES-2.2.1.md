# AIOStreams Add-on for Alfred 6 — 2.2.1

## Continue Watching

- Fixes a stale playback event that could put a completed film or episode back at the top of Continue Watching after refresh.
- After a 90-second grace period, the add-on checks the exact item when a successful Resume refresh omits pending progress. It clears the local event only when the server reports the item played with an explicit zero position and no newer event has arrived.
- Preserves genuine rewatch progress and defers cleanup when the item lookup fails. Checks run in the background, at most two per Resume refresh with a two-minute retry interval per event.

## Update

Open the universal .alfredworkflow and update the existing workflow. Keep your account, settings and cache. No server changes are required. The installer supports Apple Silicon and Intel and is ad-hoc signed, not notarized.
