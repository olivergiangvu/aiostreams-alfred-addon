# AIOStreams Add-on v2.0.2

Cinematic Loading UI hotfix.

## Fixed

- A single continuous window-level artwork plane replaces the duplicate background in source loading.
- Hide the previous screen's artwork and content during lookup; restore the previous scene, selection and focus on Cancel or failure.
- Preserve title logo, episode context, existing artwork preferences, keyboard shortcuts, remembered-source validation and playback routing. No new delay or animation.
- Applies to Episode List, Continue Watching, explicit Sources and Source Refresh.

## Verification

Owner confirmed 8/8 acceptance tests and supplied two Beta.1 visual QA captures. [Candidate macOS CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49720017216) passed on `2118722d54cdb4d2989d86eed97c2c1376a26103`. Public release requires a separate verified stable build. No claim of clean-machine/Intel runtime certification or notarization.

## Upgrade

Import `AIOStreams-Addon-2.0.2.alfredworkflow` as an update in Alfred 6. Workflow identity, configuration and Keychain are unchanged. Previous [v2.0.1](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.1) remains available for rollback.
