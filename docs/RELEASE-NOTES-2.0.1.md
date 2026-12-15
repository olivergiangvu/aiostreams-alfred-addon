# AIOStreams Add-on v2.0.1

Maintenance release following owner acceptance of all 10 submitted Beta.1 checks.

## Fixed

- Episode List Play/Resume, Return, confirmed mouse activation and Cmd+P now use the same live remembered-source validation as Continue Watching.
- Cinematic loading identifies the selected episode and supports cancellation. If the remembered version is unavailable, open the native source picker rather than handing generic playback to Desktop.
- Preserve episode ID, resume position, season/page Back navigation and account isolation. Sources always opens the native picker; Desktop explicitly opens Desktop details.
- No new playback engine or change to Movie/Series header Play. Continue Watching behavior, workflow identity, Keychain and account settings are preserved.

## Verification

Owner: 10/10 submitted acceptance tests passed. Candidate macOS CI [49589152137](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49589152137) passed on `0c10348c16b8306a1f1beac869432b374399ef83`. Publication requires separate stable build, tests and checksum verification. No claim of clean-machine/Intel runtime certification or notarization.

## Upgrade

Download `AIOStreams-Addon-2.0.1.alfredworkflow` and import as an update in Alfred 6. Previous [v2.0.0](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.0) remains available for rollback. See the [user guide](https://github.com/olivergiangvu/aiostreams-alfred-addon/blob/main/docs/USER-GUIDE.md) and [screenshot gallery](https://github.com/olivergiangvu/aiostreams-alfred-addon/tree/main/docs/screenshots).
