# Keyboard shortcuts — 2.2.0

[Home](../README.md) · [User guide](USER-GUIDE.md)

## Global launcher (optional)

In Alfred Preferences → Workflows → AIOStreams Add-on, open the native Hotkey Trigger and assign a free shortcut (e.g. Double Option). Action: Pass through to workflow; Argument: None. There is no hardcoded global key. Check macOS and BetterTouchTool conflicts without disabling unrelated shortcuts. The keyword `aiop` remains available. Import updates with the same workflow identity.

## In-window shortcuts

| Key | Action |
| --- | --- |
| ⌘L / ⌘1 | Focus Search / restore previous search |
| ⌘2 / ⌘3 | Continue Watching / Catalogs |
| ⌘4 / ⌘5 | Favorites / Pinned Catalogs |
| ⌘P | Contextual Play / Resume / Replay |
| ⌘S / ⌘D | Sources / Desktop details |
| ⌘⇧A | More Actions for selected item |
| ⌘⇧B | Toggle title Favorite |
| ⌘⇧P | Pin/unpin catalog |
| ⌘⇧W | Movie/Series Details watch state |
| ⌘⇧M | More Like This |
| ⌘R | Refresh current view |
| ⌘[ | Back |
| ⌘← / ⌘→ | Page supported collections (not Seasons or Episodes) |
| ⌘↑ | Return to Seasons from Episode List |
| ⌘⇧↑ / ⌘⇧↓ | Focus header / footer |
| ⌘K | Contextual shortcut directory |

## Contextual keys

- Sources: Cmd+F filter, Cmd+Shift+F clear, focused Cmd+C copy exact source link.
- Info: Cmd+C copy focused field, Cmd+Shift+C copy all metadata. Person profile: Option+4 opens Filmography.
- Settings: Cmd+Option+7 cycle home view, Cmd+Option+8 timing display, Cmd+Option+9 pinned-first ordering, Cmd+Option+0 assumed IMDb episode ratings, Cmd+Option+W Continue Watching limit (12/24/36/48).
- Right-click targets the clicked item; More Actions and keyboard commands target selection. Whole-series watch changes require confirmation.

## Physical navigation

Use arrows and Return across the toolbar, grids, lists and visible detail controls. Right from Search enters the toolbar; Left from the first toolbar control returns to Search. Up/Down moves between sections; empty collections fall back to Back. Season posters scroll horizontally; Left/Right selects, Return opens, and Up/Down moves between sections. Episode List scrolls continuously across the season. From the list, Right reaches Play, then Right reaches the synopsis reader. Left from the reader returns to the list; Tab advances, Shift+Tab returns to Play. Native reader scrolling is independent of episode selection. Source Filter Right reaches available filter/selector controls. Plain Right in input/filter fields may be reserved for navigation; use editing modifiers where supported. The long-text reader retains native scrolling.

Cancel source loading or close shortcut help before refreshing. The in-app Cmd+K directory is authoritative for the current screen.

[Alfred native hotkey help](https://www.alfredapp.com/help/workflows/triggers/hotkey/) · [Troubleshooting](TROUBLESHOOTING.md)
