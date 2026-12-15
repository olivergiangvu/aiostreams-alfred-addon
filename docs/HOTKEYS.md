# Launch hotkeys and compatibility

The package includes a native Alfred Hotkey Trigger wired directly to the same Alfred UI object as the keyword. The trigger is deliberately unset: the user controls which global key is registered, rather than a hardcoded package shortcut.

## Recommended setup

1. Import the built workflow as an update.
2. Open Alfred Preferences → Workflows → AIOStreams Add-on.
3. Double-click the Hotkey Trigger connected to the UI.
4. Set a free shortcut. Suggested: Double Option, configured directly in Alfred (confirmed working on the owner's Mac). If occupied, select another free key. No BetterTouchTool action is needed.
5. Action: Pass through to workflow; Argument: None. Save, close Preferences and test from Finder and an ordinary application.
6. Verify it opens the same browser as `aiop`, not the Desktop application directly. Test after the next workflow update.

The keyword remains available even if the trigger is left unassigned. Do not use the same global combination for another BTT or Alfred action. Alfred can show conflicting triggers in its own editor and supports Related Apps restrictions, but cannot guarantee detection of other apps' global shortcuts.

## BetterTouchTool and macOS

- Clear source filter is Cmd+Shift+F, restored at the owner's request after removing the conflicting BTT binding. This is an in-window shortcut, not a global launcher.
- Check BTT's All Apps/global triggers and app-specific groups before assigning a new launcher; check System Settings → Keyboard → Keyboard Shortcuts. In particular, avoid consuming the standard Cmd+Space/Option+Space launchers, screenshot combinations, common window-management shortcuts and the add-on's own contextual keys.
- Keep BTT running for acceptance. If a global combination launches another action, change it in Alfred or resolve the conflicting binding in BTT. Do not disable all BTT triggers just to run this workflow.
- Do not add a separate event tap/daemon. Alfred already manages the global trigger. If BTT is later preferred as the only trigger owner, evaluate Alfred's External Trigger interface instead of registering the same combination twice.

## References

- [Alfred Hotkey Trigger](https://www.alfredapp.com/help/workflows/triggers/hotkey/)
- [Alfred hotkey troubleshooting](https://www.alfredapp.com/help/troubleshooting/workflows/)
- [BetterTouchTool global and app-specific triggers](https://docs.folivora.ai/docs/configuration/global-vs-app-specific/)

Customizable per-action in-window shortcuts remain a separate feature. The native Alfred global launcher remains optional; RC2 keeps the existing trigger identity and does not ship a preassigned global key.

## Current navigation

Return in Search or magnifier submits; Cmd+1 restores last search, Cmd+L focuses input. Cmd+2 Continue Watching, Cmd+3 Catalogs, Cmd+4 Favorites, Cmd+5 Pinned Catalogs. Cmd+Shift+B toggles media Favorite; Cmd+Shift+P toggles catalog pin. Cmd+K opens contextual shortcuts.

In Series Details and Episodes, Cmd+P uses the existing contextual Play / Resume action (resolved next/resumable episode or selected episode respectively). Up from the season grid reaches the first available title action; Down from title or episode actions returns to the grid/list without changing selection.

Alpha.4.2: Cmd+Shift+M opens More Like This from Movie/Series Details. Use arrows and Return to open a recommendation, Cmd+Left/Right for local pages, Cmd+[ to return. Search Down in title details focuses the first available action before the season grid.

Alpha.4.3: Return on focused More Like This opens the recommendation browser; Cmd+Shift+R or Refresh reloads recommendations and retains selection when possible. Cmd+R continues to refresh Sources only.

Alpha.4.4: More Like This includes the origin title in its heading. Search Down focuses Refresh on this screen only; Down again reaches the poster grid when populated. Empty and unavailable recommendations focus Refresh directly. Existing playback and Sources keys are unchanged.

Alpha.4.5: Refresh uses a single asynchronous request. Existing posters remain visible while it runs. Search Down focuses Refresh; Refresh Up goes to Search and Down returns to populated posters (stays on Refresh when empty). Return and Cmd+Shift+R share the same dispatch.

Alpha.4.6: Refresh uses a native action row with the Alpha.4.3 dispatch. Return and Cmd+Shift+R share its action; Search Down selects the row, Up goes to Search, Down returns to populated posters. Runtime verification pending.

Alpha.4.7 supersedes prior Refresh bindings: Cmd+R refreshes Sources or More Like This depending on the active screen. Cmd+Shift+R removed. Refresh is a native bordered button; local focusable wrapper handles Up/Down/Return without a dataview. Other screen shortcuts unchanged.

Alpha.4.8: Refresh button itself is the single focus target; Search Down and Refresh Up/Down use local scopes. Cmd+R remains contextual, unchanged from Alpha.4.7.

Alpha.4.9: Cmd+R unchanged. Restore earlier Search Down payload; native JSON focus for Refresh Up/Down. Temporary fixed native navigation markers in Alfred Workflow Debugger, prefixed AIO-NAV. No additional global shortcut.

Alpha.4.10: More Like This uses a native Search Down action on its local Search scope. Other screens restore the Alpha.4.3 Search shortcut. Refresh Up/Down native actions; Return and Cmd+R use the same refresh route. Temporary native log action chains removed.

Alpha.4.11: Similar has its own static Search scope with the same appearance as normal Search. Down targets Refresh; Refresh Up targets that Search field, Down targets posters, Return shares Cmd+R. Cmd+L and Cmd+F route to the visible Search field. No live shortcut-array changes.

Alpha.4.12: More Like This poster grid Up on first row returns to Refresh; Up on second row selects above. Normal poster grids keep selectup. Search/Refresh native arrows and Cmd+R unchanged. Poster selection is retained across header focus changes.

Alpha.4.13: More Like This retains 4.12 shortcuts, now renders one explicitly selected poster page with no background UI artwork replacement. Missing artwork may retain a placeholder until the next page render/refresh. Other screens unchanged in artwork policy.

Alpha.4.14: same navigation as 4.12/4.13. Restore progressive Similar artwork and preference-controlled next-page warming; explicit selected UID retained. No new hotkeys.

Beta.2 — first-row Up exits Search/Continue Watching/Favorites/Catalog contents/Filmography to Search; Similar to Refresh; list results to Search; Catalog/Pinned picker to filter; Source list to Refresh. Lower rows keep selectup and selection retained. Search Down reaches Catalog filter or Source Refresh; filter Up returns Search, Down goes to available rows; Source Refresh/Desktop selector have scoped arrows and Return. Existing hotkeys unchanged. Detail/info and secondary toolbar/settings controls not redesigned.

Beta.3 — Search Up focuses toolbar; toolbar horizontal arrows skip hidden/disabled controls. Cmd+Shift+Up focuses current screen header controls (categories, Similar/Source Refresh, Settings, episode Seasons); Cmd+Shift+Down focuses footer Back. Collection bottom-row Down reaches Back, footer Up returns content; other rows use native selectdown. Category, footer and Settings buttons use scoped arrows and Return, preserving their original actions. Settings moves vertically within columns, horizontally between columns, then Cache/Diagnostics/Done. Source selector Left reaches Clear Filter or Filter if enabled. Textfield left/right editing unchanged.

Beta.4 supersedes Beta.3 Search Up: Search → Continue Watching (toolbar to the right), first toolbar button ← returns Search. Plain Right in global Search is reserved for focus navigation; use native editing alternatives (e.g. Option+Right, Shift+Right where supported). Text filters retain native editing. Bottom of Season grid → Back via Down; Episode list bottom Down → enabled local pager → Back; Movie/Episode action Down → Back; final metadata field Down → Back. Footer Up restores valid entry origin. Read-only long-text reader retains scrolling; Left to metadata fields or Cmd+Shift+Down to footer.

Beta.5 — Catalog Filter Right -> Pin/Unpin (if enabled), Pin Left -> Filter, Pin Down -> rightmost category; rightmost categories Up -> Pin when enabled. Source Filter Right -> Clear Filter or Desktop selector, Clear Left -> Filter. Empty browse Search, Catalog/Source header and Similar Refresh Down -> footer Back; Up restores entry control when still available. Help restores valid toolbar/category/footer and content focus. Plain Right in global Search and local filters is reserved for navigation; use editing modifiers where supported. Native runtime verification required.
