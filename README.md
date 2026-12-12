# AIOStreams Add-on for Alfred 6

Independent development project for a native Alfred companion to AIOStreams Desktop. Not an official AIOStreams release. The project owner has confirmed permission to reuse and rebrand the original source. Original source: [Popped by Emilio Ayala](https://github.com/ayala/popped); original commit history and attribution are retained.

**Status: foundation prototype; not an installable alpha.** The inherited workflow is still the original baseline. Do not distribute a package from this branch until the backend and branding migration is complete.

## Target

- Alfred 6 native poster browser, dynamic AIOStreams Jellyfin catalogs, search, episode selection and server-backed watched/resume state.
- AIOStreams Desktop native item/source handoff, not raw stream URLs.
- No Stremio manifest, Nuvio, direct TMDB/Cinemeta, local watched authority or direct Trakt client in the finished product.

## First technical validation

Run `bash foundation/probe.sh` on macOS with Swift command line tools. Use the same server and profile as Desktop. The password is read from stdin, not stored. The probe prints item IDs and native links, but never tokens. It does not launch playback automatically or write watch state. Treat the configured server address as sensitive if it embeds a mount credential.

Run foundation tests:

```sh
swiftc foundation/JellyfinClient.swift Tests/FoundationTests.swift -o /tmp/aio-foundation-tests
/tmp/aio-foundation-tests
```

See [architecture and acceptance gates](docs/ARCHITECTURE.md). Original documentation is retained in `docs/UPSTREAM-README.md`.
