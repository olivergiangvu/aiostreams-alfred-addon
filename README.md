# AIOStreams Add-on for Alfred 6

Independent development project for a native Alfred companion to AIOStreams Desktop. Not an official AIOStreams release. The project owner has confirmed permission to reuse and rebrand the original source. Original source: [Popped by Emilio Ayala](https://github.com/ayala/popped); original commit history and attribution are retained.

**Status: 0.1.0-beta.1 — personal-use beta candidate.** Preview 3.24 was accepted by the project owner. This beta candidate is built locally on macOS; it is not a public release or a notarized installer. The inherited workflow remains the upstream baseline and is not the AIOStreams package.

## Install or update the beta

Requires Alfred 6 with workflow support, AIOStreams Desktop, a compatible AIOStreams Jellyfin endpoint, Python 3 and macOS with Swift command line tools. Build targets macOS 13 or later on arm64 and x86_64; actual OS compatibility also depends on Alfred and Desktop.

```sh
git pull --ff-only
python3 preview/build.py
open .build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow
```

Existing preview users keep the same bundle identifier, keyword `aiop`, local settings and Keychain service. First-time users run `bash preview/setup.sh` after building. Use the same server/profile in Desktop. The locally ad-hoc-signed executable may prompt for Keychain access again after rebuilding.

See [beta release notes and acceptance](docs/BETA-0.1.0.md) and [setup details / historical preview notes](preview/README.md).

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
