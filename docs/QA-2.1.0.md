# Alpha.1 — native context popup PoC

1. Open Browse/Catalog/Continue Watching and select a title. Toolbar ellipsis and Cmd+Shift+A open a native menu with applicable actions; cancel does not navigate or start API requests.
2. Movie and episode: Play/Resume, Select Source and Open Desktop use selected item, retain source loading/cancel. Series: Open Series and Open Desktop. Episode list: Open Series opens the parent series; unaired episode cannot play.
3. Favorite/Pin menu routes use exact selected Movie/Series or Catalog. Existing buttons and hotkeys still work. More Like This stays visible.
4. Right-click a different unselected poster, choose Inspect selected item (QA), compare footer label to the clicked poster vs prior selected one. Repeat selected/unselected rows, episodes, seasons and catalogs. No mutation from right-click in Alpha.1. Season probe only confirms selection presence, not identity.
5. Escape closes popup; reopen after Back/Refresh; verify no stale request action. Loading/help/settings/source screens do not expose unrelated actions.
6. Check toolbar width at default and minimum window size, light/dark modes, keyboard behavior and no regressions in 2.0.4 Refresh, artwork and progress. No CI claim of native runtime success.

Drop/watch APIs and continuous list remain out of Alpha.1.

## Alpha.1.1 — right-click targeting probe

Owner reported 6/7 checks passed on Alpha.1; right-click target unconfirmed. Select A, right-click B on its poster/row, invoke Inspect cell context (QA) or Inspect DataView context (QA), whichever Alfred exposes. Footer compares the cell data UID and selected UID (titles shown locally); trace logs only target/scope/MATCH, DIFFERENT, NO CELL DATA or NO SELECTION. A DIFFERENT result with Cell B and Selected A proves cell context is independently available. MATCH with both B proves selection also changed. NO CELL DATA means that scope cannot safely identify the right-click target. Repeat with another item, Season, Catalog, Episode. No real right-click mutation. Toolbar and existing popup unchanged.

## Alpha.2 — real cell context actions (candidate)

Owner screenshots confirmed MATCH on Alien: Earth and DIFFERENT on Doctor X while Alien: Earth remained selected. Alpha.1.1 targeting gate accepted. Alpha.2 replaces diagnostics with cell-root actions. Native per-row menu property updates are experimental; More Actions fallback opens the filtered popup from cell data.

1. Select A, right-click B, verify menu and Escape retain A. Note direct menu or More Actions fallback.
2. Open Details on B; verify B, not A. Back/Refresh, test Play/Resume and Select Source on B.
3. Test Movie, Series, aired/unaired Episode, Season, Catalog; only relevant actions. Season opens clicked season; unaired cannot play.
4. Toggle a Movie/Series favorite and pin/unpin a catalog with A selected and B clicked. Verify B alone changes; A stays selected if still present. Undo test changes.
5. Repeat after paging, artwork pulses, Back/Refresh and cached reopening. Missing/stale cell data must not act on A.
6. Toolbar ellipsis and Cmd+Shift+A still target selection; existing buttons, shortcuts and More Like This unchanged. No new drop/watch state commands. Stable 2.0.4 untouched.

Native macOS QA required before acceptance.
