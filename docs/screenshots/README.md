# Screenshot gallery — RC2

Actual installed RC2 screenshots are pending. Old Popped screenshots are archived; mockups are not product screenshots.

From the local Mac checkout:
```sh
bash scripts/capture-screenshot.sh search
bash scripts/capture-screenshot.sh sources
bash scripts/capture-screenshot.sh details
bash scripts/capture-screenshot.sh favorites
bash scripts/capture-screenshot.sh pinned
bash scripts/capture-screenshot.sh shortcuts
bash scripts/capture-screenshot.sh settings
```

Return to Alfred immediately after running the command. The default captures the main display after seven seconds without interactive window selection; this avoids the extra selection click that can dismiss Alfred. Crop/review the full-display screenshot before staging. Grant Screen Recording permission to Terminal if needed (System Settings → Privacy & Security → Screen & System Audio Recording; names vary by macOS), then relaunch Terminal.

For the preferred CleanShot workflow, capture the Alfred window in CleanShot and import the reviewed image (PNG, JPEG or supported WebP):

```sh
bash scripts/capture-screenshot.sh settings --import "/path/to/your/CleanShot.webp"
```

The optional `--window` flag retains the interactive capture if desired. The script derives the filename from source version; verify the installed version matches. It refuses overwrites and never commits/uploads. The screenshots supplied during RC2 UAT confirm the version but have not been published to the repository.

| Screen | Status |
| --- | --- |
| Search and scopes | Pending |
| Searching indicator | Optional (timed capture) |
| Movie/series details | Pending |
| Sources and filter | Pending |
| Favorites | Pending — demo profile |
| Pinned Catalogs | Pending |
| Keyboard directory | Pending |
| Settings | Pending |
| Continue Watching | Optional — demo profile |

Review captures before staging. Do not include account details, private endpoints, signed source URLs, personal watch history or unrelated desktop contents. Caption each with the actual installed version.
