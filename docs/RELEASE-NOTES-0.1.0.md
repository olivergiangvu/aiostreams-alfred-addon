# AIOStreams Add-on for Alfred 6 — v0.1.0

First stable version, prepared from the owner-accepted RC2 baseline. This is release-note copy for the first public release, not evidence of publication.

## Highlights

- Keyboard-first movie and series search, Continue Watching and Next Up.
- Rich title, season and episode views, artwork, ratings and watch progress.
- Server Favorites and local Pinned Catalogs, configurable startup screen.
- Source details and local filter, native AIOStreams Desktop playback handoff.
- Secure account setup, optional Double Option launcher, contextual keyboard help and local diagnostics.

## Install

Download the versioned .alfredworkflow from the published GitHub Release once available. Verify its SHA-256 using SHA256SUMS.txt if desired. Open in Alfred 6 with workflow support, then run aiop-connect. Use the same compatible HTTPS Jellyfin endpoint/profile as Desktop. No Python or Xcode is needed for a prebuilt installer.

Existing users import as an update. Bundle ID, Keychain service, keyword and local preferences are unchanged. AIOStreams Desktop is required for playback. The intended runtime is universal arm64/x86_64 targeting macOS 13+; platform and Alfred/Desktop requirements may be higher. The local build is ad-hoc signed, not notarized; do not disable system security to install it.

## Updates

Use the GitHub Releases page to check for a newer version; download and import the new workflow. No automatic download, install or background update service is included in 0.1.0.

## Credits

Independent companion. Native UI primitives derived from Popped by Emilio Ayala. See THIRD-PARTY-NOTICES.md for provenance and distribution conditions.
