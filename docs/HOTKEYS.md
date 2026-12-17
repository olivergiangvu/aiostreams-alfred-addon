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

Customizable per-action in-window shortcuts remain a separate feature. The native Alfred global launcher remains optional; 2.0 keeps the existing trigger identity and does not ship a preassigned global key.

## Current navigation

Return in Search or magnifier submits; Cmd+1 restores last search, Cmd+L focuses input. Cmd+2 Continue Watching, Cmd+3 Catalogs, Cmd+4 Favorites, Cmd+5 Pinned Catalogs. Cmd+Shift+B toggles media Favorite; Cmd+Shift+P toggles catalog pin. Cmd+K opens contextual shortcuts.

In Series Details, Cmd+P retains the existing contextual Play / Resume action for the resolved next/resumable episode. In Episode List, Return, confirmed click, Play/Resume and Cmd+P use the selected episode's live remembered-source validation and native picker fallback (2.0.1). Cmd+S always opens Sources; Cmd+D explicitly opens Desktop details. Up from the season grid reaches the first available title action; Down follows the current physical navigation route.

## 2.0 contextual shortcuts

Focused Cmd+C or the row copy icon copies the exact source link in Sources; in Info, Cmd+C copies the field and Cmd+Shift+C copies all metadata. Option+4 opens Filmography from a person profile. Copy does not start playback.

## 2.0 physical navigation

- Cmd+Shift+M: More Like This from Movie/Series Details. Cmd+R refreshes the active screen. Cmd+Left/Right pages locally; Cmd+[ returns.
- Right from global Search enters toolbar; Left from first toolbar button returns to Search. Cmd+Shift+Up focuses current header; Cmd+Shift+Down focuses footer Back.
- First-row Up returns to the appropriate header; bottom-row Down reaches footer or enabled local pager. Footer Up restores valid entry focus.
- Catalog pin/unpin is available via More Actions or Cmd+Shift+P; Source Filter Right reaches Clear Filter or Desktop selector. Empty collections route to Back. Help restores valid prior focus.
- Plain Right in global Search and local filters is reserved for navigation; use editing modifiers where supported. Read-only long-text reader retains native scrolling.

Historical Alpha/Beta navigation notes remain available in Git history.

## Global refresh (2.0.4)

Cmd+R refreshes the current data-backed view: Search, Continue Watching, Catalogs and catalog contents, Favorites, Series/Movie Details, Episodes, Info, Person Profile, Filmography, More Like This and Sources. Settings reloads local preferences. Source loading and shortcut help remain protected; cancel/close first. Artwork cache and account credentials are retained.

## 2.1.0 contextual actions

Cmd+Shift+A opens More Actions for the selected item; right-click targets the clicked item independently. Cmd+Shift+B toggles title Favorites, Cmd+Shift+P toggles catalog pin, and Cmd+Shift+W is the Movie/Series Details watch-state action. The heart and checkmark participate in physical arrow navigation. Whole-series watch changes require confirmation. Episode List scrolls continuously; Cmd+Left/Right no longer pages episodes, while other collections retain paging. Cmd+Up returns to Seasons from Episode List. Existing playback, Sources, Desktop, Info and More Like This shortcuts remain available.
