# Current architecture — 2.1.2

The active product is the native Alfred 6 companion, not the inherited Popped runtime.

```text
Alfred Keyword / optional native Hotkey Trigger
    -> AIOStreams.alfredui native UI
    -> Swift helper (begin/load, local navigation actions)
    -> authenticated AIOStreams Jellyfin-compatible API
    -> server metadata / UserData / PlaybackInfo
    -> AIOStreams Desktop native item or play link
    -> Desktop handles media playback and server-side progress
```

| Component | Source | Responsibility |
| --- | --- | --- |
| API and DTOs | foundation/JellyfinClient.swift | authenticated metadata and source requests; opaque IDs |
| UI generation | preview/build.py, preview/ui_components.py | Alfred UI, shortcut registry, workflow metadata, packaging |
| Runtime | preview/Preview.swift | request identity, navigation, local display filtering, native handoff |
| Presentation | preview/Presentation.swift | metadata formatting, search slicing, preferences, diagnostics |
| Credentials | preview/Credentials.swift | one account session in macOS Keychain; optional server/profile configuration matching |
| Artwork | preview/Artwork.swift | bounded local artwork cache |
| Branding | preview/icon.py, docs/assets/workflow-icon.svg | independent media-card icon |
| Tests | Tests/ | foundation and presentation regressions |

Search uses Desktop-compatible 48-result windows per kind, local 12-poster paging, separate/combined mode. The search textfield uses its native actioned event with self.text; the magnifier uses the current search.text. Both apply a lightweight JSON action for immediate feedback in the fixed-height heading slot and footer, and stop the previous pulse, then dispatch the same asynchronous search owner. There is no scoped or global Return binding competing with the textfield. The owner validates input, creates and returns its request UUID, guards stale responses and renders the result grid. Search API-stage timing is separate from handler timing; request and artwork guards do not cancel already-running upstream transfers. Cmd+1 restores the last rendered query/scope/page through the account-scoped Back cache (or live refresh on expiration). Last-search navigation state is held in Alfred window variables, not a new persistent history. Source filter works on short-lived display snapshots without another API call. Explicit Refresh always fetches live PlaybackInfo; no raw signed stream URLs or credentials are persisted by the source filter. Request UUID guards prevent stale results from overwriting the current view, not necessarily cancel upstream transfer.

The installed identifier remains `local.alfred.aiostreams-addon.preview`; keyword `aiop`. They are compatibility identifiers, not a product status. Do not change them without a migration plan. Hotkey is configured locally by Alfred; no additional global keyboard listener.

Alfred Workflow Configuration provides optional non-secret server and username fields. `aiop-connect` invokes a native secure password dialog via a separate keyword action; the password is not an argument, workflow variable or persisted setting. A verified session replaces the previous one only after authentication and UserViews succeed. Runtime account reads check configured values when present. Blank fields support legacy sessions and private endpoint paths. Pinned catalog IDs are stored separately from caches in an Application Support favorites-v1 directory, partitioned by a hash of the normalized endpoint and authenticated user ID (not a device ID). Only catalogs returned for the active account are displayed. Preferences store the selected startup view (Continue Watching, Catalogs, Favorites or Pinned Catalogs), with Continue Watching as the backward-compatible default. Existing homeView=favorites retains the pinned-catalog route; the server Favorites route uses watchlist internally. Server favorites are separate from local catalog pins: `GET Items?IsFavorite=true` lists movies/series for the active authenticated user, `GET UserItems/{id}/UserData` reads the current favorite flag, and `POST`/`DELETE UserFavoriteItems/{id}` sets the desired state. The server response must confirm the flag; metadata and prefetch caches are invalidated after a mutation, and Favorites is always read live. No second local media watchlist or direct tracker integration is introduced. AIOStreams may propagate favorite changes to configured trackers itself.

A temporary session performance file contains only bounded numeric timings, coarse action categories and optional cache/poster counts. It resets on launch and account change, and is not transmitted. The timing preference controls footer presentation only, not profiling. Server UserData is the watch-state authority; there is no direct local Trakt client. The Desktop session must use the same server and profile. Provider-specific metadata availability and tracker synchronization are separate server-side concerns.

## 2.0 navigation

Presentation owns secondary focus routing and restoration for the active view/mode, respecting blocked controls and enabled paging. Empty collections route to the footer rather than a nonexistent row. More Like This uses its own search scope and contextual refresh; artwork warming and selected UID retention remain local presentation concerns. No new direct tracker or playback engine is introduced.

## Episode playback consistency (2.0.1)

Episode List activation now maps `hero-row` to the shared `smart-resume` route through `episodePlaybackRoute`. The route carries the selected episode ID, resume offset, title context and episode return route. Mouse confirmation uses the guarded focused-prepare/load pattern; Return, Play/Resume and Cmd+P share source loading and request identity. Live PlaybackInfo validates the account/item-scoped remembered version; if absent, stale or failed, render the native picker. Explicit Sources and Desktop remain separate. Existing title-level Movie/Series Play routes are unchanged.

## Cinematic loading (2.0.2)

The root contains mutually exclusive normalBackdropLayer and loadingBackdropLayer groups. normalContentLayer is hidden during source lookup; sourceLoading presents the existing logo/title, episode context, spinner and Cancel. PreviewPresentation.sourceLoadingVisibility controls the inverse scene states at begin/completion. Cancel and failure restore the normal content without clearing its selection or artwork. Missing or disabled artwork uses a neutral background. Playback routing and request identity are unchanged.

## Verified series progress (2.0.3)

A complete, unique episode response with known season indices is filtered to ParentIndexNumber > 0 for series-level watch summaries. Season-specific summaries remain independent, including Season 0. EpisodeWatchSummary provides total, watched, unaired, remaining and percentage; completion additionally requires terminal series status. The existing progressive artwork queue enriches at most four visible rows per batch, not lookahead items. Account-scoped aggregate cache expires after 120 seconds and is bounded to 256 entries; the Beta.4 cache namespace prevents reuse of contaminated Specials counts. Unknown or incomplete series totals suppress unverified indicators. No server watch-state writes are added.

## Scope and cleanup

The active build explicitly compiles the listed foundation/preview files and packages only its generated UI, runtime, launcher, icon and selected preview artwork assets. Nine UI construction primitives and the selection color were extracted unchanged from the original Popped helper, with attribution retained. The active builder no longer imports the old browser. The ZIP is checked against the exact generated inventory and packaged asset bytes; --validate-only checks generated UI, metadata and required asset inputs without macOS compilation. Legacy Popped source, assets, previews and build/test scripts are removed from the active tree, preserved in [legacy archive commit](https://github.com/olivergiangvu/aiostreams-alfred-addon/tree/ee30753aba8b6178c6df8f9c176f2ec4f31aebf6) and Git history. Root build.py delegates to preview/build.py; compatibility entry and package paths remain unchanged. Do not remove shared helpers or artwork without a dependency audit. Local build output is ignored by Git.

Historical foundation decisions and acceptance evidence: [archive](history/foundation-architecture.md). Upstream attribution: [original README](UPSTREAM-README.md). Current acceptance: [changelog](../CHANGELOG.md).

## Global refresh and image-first pipeline (2.0.4)

An explicit refresh starts a new request and revalidates server metadata; it preserves artwork, navigation context and the last complete Continue Watching snapshot. Header feedback (or the existing Sources loading scene) covers the live request. Artwork pulses prioritize six visible images, then up to four verified regular-episode summaries, then bounded lookahead. Restored browse snapshots resolve disk hits before rendering. No speculative episode-count calls for lookahead.

## Release lifecycle

See [Build Once — Test — Promote](RELEASE-PROCESS.md). Only the candidate stage uses macOS; publication uses verified artifacts on Ubuntu.


## Native actions and continuous episodes (2.1.0)

Native cell menus encode the clicked UID independently of keyboard selection. More Actions uses the selected UID. Shared presentation routes encode explicit desired states; runtime validates media identity and scope before server mutation. Whole-series watch changes require confirmation and actual Series targets. Episode-level watched-up-to uses the capability-gated native endpoint. Unified Continue Watching removal clears the clicked resume where applicable and drops the series without bulk clearing unrelated resume points. No direct tracker writes.

Episode metadata is fetched in server batches of up to 100, bounded to 2,000, and presented as one continuous native list. Artwork is progressive, not fully viewport-lazy. Other grids retain pagination. Toolbar compatibility controls stay hidden and nonfocusable; visible title heart/checkmark controls retain existing navigation.

Warm CW refresh restores the existing snapshot before guarded live revalidation. Parent favorite states are account-scoped, cached for 60 seconds, with a bounded optional 1.2-second batch timeout; unknown state is not guessed. Successful favorite-only changes preserve verified watch-summary cache. Actual watch mutations invalidate affected caches. Active temporary browse/detail cache schemas are v11/v3. Persistent preferences, pins, remembered source choices and artwork remain separate from temporary request data.


Episode synopsis (2.1.1): native read-only textarea uses already loaded episode Overview, resets on selection and adds no metadata request. Season cards use a continuous horizontal WebKitView rail. All season metadata is reused from the existing request. Local HTML embeds bounded cached JPEG data, with no remote web content. Per-render token, current request and season membership validate fragment events. Existing native actions handle opening and context menus. Cold season artwork uses a bounded batch before rendering, while header artwork remains progressive. Other grids keep pagination.
