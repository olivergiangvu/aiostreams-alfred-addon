# AIOStreams Add-on for Alfred 6 — v0.1.1

Maintenance update to v0.1.0.

## Fixed

- Source Selection: clicking a playable source now invokes the same playback action as Return and hands off the selected version to AIOStreams Desktop.
- Keyboard navigation, filtering, refresh, non-playable provider notices and other browse interactions remain unchanged.

## Validation

The owner confirmed all eight hotfix acceptance checks on the existing Mac. The versioned release artifact must pass macOS build, Swift regression suites and checksum validation before publication.

## Update

Import the versioned .alfredworkflow over the existing installation. Bundle ID, Keychain service, keywords and local preferences remain unchanged. No uninstall or account reset is required. AIOStreams Desktop is required for playback.

The build is ad-hoc signed, not notarized. See THIRD-PARTY-NOTICES.md and the release checklist for distribution and compatibility limitations.
