# Troubleshooting — 2.0

| Symptom | Check |
| --- | --- |
| Cannot connect | HTTPS endpoint and same profile as Desktop; run aiop-connect after changing configuration. |
| Keychain prompt after update | Verify the local signed executable and allow only a trusted build. Ad-hoc signing is not notarization. |
| Search slow | Compare Search API and Handler timing and same-profile Desktop. |
| Return does not search | Cmd+L, enter two characters or more, Return; compare magnifier. Cmd+1 restores previous results. |
| Right arrow leaves search or filter | This is an intentional navigation shortcut in 2.0. Use native editing modifiers where supported. |
| Cannot reach header or Back | Cmd+Shift+Up focuses the current header; Cmd+Shift+Down focuses footer Back. Use contextual Help (Cmd+K). |
| Empty recommendations or sources | Cmd+R refreshes the active screen; empty collections can navigate directly to Back. Check availability in Desktop. |
| Episode Play opens Desktop selector unexpectedly | Verify version 2.0.1 or later and activate Play/Resume within Episode List; Sources explicitly opens the native picker and Desktop explicitly opens Desktop details. Movie/Series header Play retains the earlier behavior. |
| Favorites mismatch | Reopen Favorites for live read, confirm same profile; trackers may have server-side delay. |
| Missing poster | Allow progressive loading; metadata may lack artwork. |
| Double Option conflict | Edit native Alfred Hotkey Trigger; check system/BTT shortcuts. Keyword aiop remains available. |

Use Settings → Run checks → Copy report. Review before sharing; include workflow, macOS, Alfred and Desktop versions, reproduction steps and expected/actual behavior. Never include passwords, tokens, private URLs or signed source links.

Developers: python3 build.py --validate-only checks generated UI and inputs; full python3 build.py on macOS runs Swift and packaging checks. Include sanitized failure stage and output.
