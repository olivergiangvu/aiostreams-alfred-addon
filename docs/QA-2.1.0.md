# Alpha.1 — native context popup PoC

1. Open Browse/Catalog/Continue Watching and select a title. Toolbar ellipsis and Cmd+Shift+A open a native menu with applicable actions; cancel does not navigate or start API requests.
2. Movie and episode: Play/Resume, Select Source and Open Desktop use selected item, retain source loading/cancel. Series: Open Series and Open Desktop. Episode list: Open Series opens the parent series; unaired episode cannot play.
3. Favorite/Pin menu routes use exact selected Movie/Series or Catalog. Existing buttons and hotkeys still work. More Like This stays visible.
4. Right-click a different unselected poster, choose Inspect selected item (QA), compare footer label to the clicked poster vs prior selected one. Repeat selected/unselected rows, episodes, seasons and catalogs. No mutation from right-click in Alpha.1. Season probe only confirms selection presence, not identity.
5. Escape closes popup; reopen after Back/Refresh; verify no stale request action. Loading/help/settings/source screens do not expose unrelated actions.
6. Check toolbar width at default and minimum window size, light/dark modes, keyboard behavior and no regressions in 2.0.4 Refresh, artwork and progress. No CI claim of native runtime success.

Drop/watch APIs and continuous list remain out of Alpha.1.
