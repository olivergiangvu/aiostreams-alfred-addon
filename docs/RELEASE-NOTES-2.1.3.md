# AIOStreams Add-on for Alfred 6 — 2.1.3

## Watch-state consistency

- Movie and episode details distinguish Play, Resume with the active position, and Replay. A watched item can retain its history checkmark while a rewatch has a separate progress bar.
- Continue Watching show posters use verified parent-series completion, not the represented episode's watched flag. Completed show posters omit episode rewatch progress; episode playback, source selection and contextual actions remain scoped to the episode.
- Season and series progress reflect episode completion, with regular episodes, Specials and unaired states handled separately. Reuse verified season evidence on Back where applicable.
- Remove from Continue Watching remains available for movies without a resume point and does not intentionally reset watch history or Favorites. Native server capabilities and upstream resynchronization may affect dismissal.
- Retain continuous horizontal seasons, continuous episode lists, keyboard navigation and existing playback handoff. Parent completion verification runs in bounded progressive loading rather than the initial CW render.

## Upgrade

Import as an update with the existing workflow identity. Keep authentication and settings; a changed ad-hoc-signed helper may require Keychain authorization. Requires Alfred 6 with workflow support, AIOStreams Desktop and a compatible authenticated Jellyfin endpoint. Universal arm64/x86_64 helper targets macOS 13+, not notarized. Independent clean-machine and Intel runtime certification remain outstanding.

## Validation

Beta.4 owner QA 18/18 passed, including movie and series dismissal, Specials/unaired, multi-season navigation, continuous episodes and general regression. Development CI 50123206040 succeeded on `047ab433bcd92f79f13fbed8edef05ecd15d5117`. Final numeric candidate uses the accepted runtime with version and documentation changes only. See RELEASE-CHECKLIST.md for exact-artifact acceptance and publication status. Package provenance: BUILD-INFO.txt and SHA256SUMS.txt. Live TV 3.0 remains separate research.
