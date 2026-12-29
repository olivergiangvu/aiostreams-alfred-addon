# AIOStreams Add-on 2.2.3 — Info activation hotfix

## Fix

- Open Info reliably from Movie Details and Series Details via mouse click or focused Return, using the same contextual action as Cmd-I.
- Preserve arrow-key navigation, Back restoration, details layout and existing playback, resume, watch history, Favorites and More Like This behavior.

## Validation

Owner reported 6/6 functional acceptance checks passing on 2.2.3-beta.1 (`b2b6d840`). Portable navigation/layout, keyboard inventory, workflow metadata and asset validation passed on the numeric candidate. The exact universal installer still requires local Mac build and acceptance before publication; Intel execution and clean-machine compatibility are not independently certified.

## Release tooling

Mac-first exact-artifact promotion now verifies approved installer and manifest SHA256, all five assets before and after publication, and refuses to rebuild when an output already exists. Hosted candidate builds are available by manual dispatch.
