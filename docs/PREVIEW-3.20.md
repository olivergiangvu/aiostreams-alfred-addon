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
