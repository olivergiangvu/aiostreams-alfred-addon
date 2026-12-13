# Preview 3.20: Source selector and keyboard navigation

- Search / Continue Watching / Catalogs: Cmd+1 / Cmd+2 / Cmd+3.
- Cmd+L Search focus; Cmd+Down content focus; arrows select; Return opens or plays.
- Cmd+Left / Right page; Cmd+[ or Cmd+Shift+Left Back.
- Cmd+I Details/Info; Cmd+D Desktop; Cmd+S Sources; Cmd+P Play (detail, episode, source); Cmd+Up Seasons (episode list).
- Source screen: Cmd+R Refresh, Cmd+Shift+D native selector.
- Catalog filters: Option+1–5 (All, Series, Movies, Collections, Other).
- Source loading is a synchronous begin update before the asynchronous PlaybackInfo call. A new navigation invalidates stale results; no new player or playback API path.
- Source fields are from PlaybackInfo only; missing tracks are Not reported, not evidence of absent subtitles. Provider notices are counted separately and not selectable.
- Source back restores episode selection or title details where appropriate.
- Native Alfred runtime and full macOS builds remain to be validated.

## 3.20.1 — local settings

Cmd+comma opens Settings; Cmd+Option+1/2/3 toggles browse backdrop, detail backdrop and metadata prefetch. Cmd+Option+4/5 clears local metadata/current-account artwork cache, respectively. Done/Back reconstructs the previous screen, including season/episode selection when available. Source return re-fetches versions rather than persisting expiring stream IDs. Login and watched state are unaffected. Progressive artwork remains enabled to avoid the previous synchronous loading regression. Subtitles remain best-effort: missing PlaybackInfo tracks do not mean there are no subtitles. No full macOS build/runtime validation has been performed here.
