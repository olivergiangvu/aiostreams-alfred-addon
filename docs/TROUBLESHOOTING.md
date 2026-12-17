# Troubleshooting — 2.1.2

| Symptom | Check |
| --- | --- |
| Cannot connect | HTTPS endpoint and same profile as Desktop; run aiop-connect after changing configuration. |
| Keychain prompt after update | Verify the local signed executable and allow only a trusted build. Ad-hoc signing is not notarization. |
| Search slow | Compare Search API and Handler timing and same-profile Desktop. |
| Return does not search | Cmd+L, enter two characters or more, Return; compare magnifier. Cmd+1 restores previous results. |
| Right arrow leaves search or filter | This is an intentional navigation shortcut. Use native editing modifiers where supported. |
| Cannot reach header or Back | Cmd+Shift+Up focuses the current header; Cmd+Shift+Down focuses footer Back. Use contextual Help (Cmd+K). |
| Empty recommendations or sources | Cmd+R refreshes the active screen; empty collections can navigate directly to Back. Check availability in Desktop. |
| Episode Play opens Desktop selector unexpectedly | Verify the current Stable version and activate Play/Resume within Episode List; Sources explicitly opens the native picker and Desktop explicitly opens Desktop details. Movie/Series header Play retains the earlier behavior. |
| Favorites mismatch | Reopen Favorites for live read, confirm same profile; trackers may have server-side delay. |
| Favorite action reads Favorites… | Parent series state is temporarily unavailable; choose it to verify state before a mutation. |
| Continue Watching refresh is slow | Cached shelf may appear before live Resume/Next Up completes; compare handler timing and server status, and retry after an error. |
| Episode list has no page buttons | Intentional in 2.1.0; scroll or use Up/Down across the full season. |
| Episode synopsis extends beyond visible text | In 2.1.1, scroll over the description itself; keyboard Right from Play focuses the reader. |
| Season page buttons are absent | Intentional in 2.1.2: scroll horizontally or select with Left/Right. Return opens the selected season. |
| Missing poster | Allow progressive loading; metadata may lack artwork. |
| Double Option conflict | Edit native Alfred Hotkey Trigger; check system/BTT shortcuts. Keyword aiop remains available. |

Use Settings → Run checks → Copy report. Review before sharing; include workflow, macOS, Alfred and Desktop versions, reproduction steps and expected/actual behavior. Never include passwords, tokens, private URLs or signed source links.

Developers: python3 build.py --validate-only checks generated UI and inputs; full python3 build.py on macOS runs Swift and packaging checks. Include sanitized failure stage and output.
