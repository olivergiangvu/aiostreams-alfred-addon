# AIOStreams Add-on v2.0.4

Global Refresh & Poster Performance

## Changes

- Cmd+R refreshes Search, Continue Watching, Catalogs, Favorites, Movie/Series details, Episodes, Info, Profile, Filmography, Similar and Sources; Settings reloads local preferences.
- Refresh feedback in the header, preserving existing content for ordinary screens; Sources retains the existing loading scene. Preserve page/filter/selection where available, and retain the last complete Continue Watching snapshot on failed refresh.
- Prioritize visible artwork before watch metadata; six visible posters per batch, disk-cache restoration on Back, fewer redundant cache operations. No quantified end-to-end speed claim.
- Keep verified series progress, Specials exclusion, clock and watched indicators, existing playback routes, account settings and keyboard bindings.

## Verification

Owner confirmed all seven Beta.2 checks; local build and [hosted CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49982425805) passed on `834515bd155a1f7026eb6d04db718caa153c5199`. Final installer uses numeric version 2.0.4, and publication is gated on owner acceptance of the exact candidate artifact. Universal arm64/x86_64, ad-hoc signed; no claim of notarization, Intel runtime or clean-machine certification.

## Upgrade

Import `AIOStreams-Addon-2.0.4.alfredworkflow` as an update in Alfred 6. Previous [v2.0.3](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.0.3) remains available for rollback.
