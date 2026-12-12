# Native Alfred UI preview

This is a separate, installable integration slice in development, not the final rebrand.
It deliberately does not compile or use the inherited manifest/Nuvio runtime.
It reuses native Alfred UI layout helpers from Popped (attribution retained).

## Build and configure on macOS

```sh
python3 preview/build.py
bash preview/setup.sh
open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Invoke `aiop Fired Up` in Alfred. The preview uses a distinct bundle ID and keyword,
so Popped remains installed and unchanged. The Keychain stores one server/profile
session; the Desktop app must be signed into the same server/profile. macOS may
ask to allow the separately installed workflow executable to access the Keychain.
Do not share the token or password. Run setup again to change the account.
To remove the local session: `.build/aio-preview/aio-preview disconnect`.

Search uses the query or Search button. Catalogs filters the list using the search
field (clear it for all views). Continue Watching and Next Up are server queries.
Return on a series opens its episodes; Return on a movie/episode sends a native
play link. Open Details sends the item link. Catalogs open on demand.

Limitations: native list UI smoke test rather than the final poster grid;
first page only (60 titles, 100 episodes); synchronous explicit actions;
no artwork fetch/cache, source-specific picker, catalog favorites, watched writes,
multi-account management or production icon yet. No credentials in workflow config.
Native UI behavior and Keychain access need validation on macOS/Alfred 6.
Version-specific playback remains a separate live test.
