# Preview 3.21 — source and keyboard UX

Baseline: c7186d9 (3.20.1), confirmed by macOS build and user smoke test.

- Contextual Select Source heading shows the selected movie or series and episode. Source rows use fixed two-column metadata layout with native SF Symbols, including provider. Metadata is still supplied by Jellyfin PlaybackInfo only; absent fields are not evidence of absent tracks.
- Animated local loading indicator (no remote HTML/assets) with Cancel. Loading state renders before the asynchronous request. Cancellation invalidates the old request and preserves the underlying content; it does not guarantee cancellation of the upstream HTTP transfer. Failed/empty requests offer Refresh and Desktop selector.
- Keyboard help (Cmd+K or footer icon), close with Cmd+Shift+K or Done. The help overlay does not reload the current page; close focuses the current content zone, not necessarily the exact previously focused control.
- Cmd+F focuses catalog filter in Catalogs and search elsewhere. Cmd+3 already existed and is retained. Cmd+P now supports selected movies/episodes in browse.
- All 36 declared buttons have a tooltip and a contextual keyboard route in the shared inventory; automated build validation checks this inventory against the generated UI. Paging mouse and keyboard use the same guarded action.
- Footer separates status, page controls, version and contextual shortcuts. No shortcut characters in button labels.
- No backend, server settings, direct Trakt writes, or playback URL changes. No PlaybackInfo cache.

## macOS acceptance

1. Run the build (includes navigation/layout, foundation, and presentation tests). Import into Alfred and confirm footer version 3.21.
2. Open sources via toolbar, Cmd+S, movie detail, season detail, episode list. Check correct title, loading, row icons, resolution, audio, languages, subtitles, provider.
3. Cancel slow requests using the visible Cancel button and Cmd+[. Verify original item stays selected and a late response cannot overwrite the new view.
4. Check successful, empty and failed requests. Refresh and Desktop selector must remain available.
5. Verify Cmd+1/2/3, Cmd+F, Cmd+K and Cmd+Shift+K, catalog groups, settings, arrows, Return and paging.
6. Verify browse and episode native playback, source-specific playback and resume position.
7. Check source row text and footer for clipping on both light/dark Alfred appearance, and no unintended keyboard dispatch while loading/help is visible.

Remaining: actual Alfred focus precedence, Tab/Shift+Tab, exact focus restoration and latency measurements need live macOS validation. Do not mark all acceptance gates passed based on static binding count alone.
