# Beta 2 screenshots

Fresh captures are pending the installed Beta 2 macOS build. No mockup or earlier preview screenshot is labeled as Beta 2.

Run from the repository, after importing the update:

```sh
bash scripts/capture-screenshot.sh search
bash scripts/capture-screenshot.sh sources
bash scripts/capture-screenshot.sh details
bash scripts/capture-screenshot.sh shortcuts
bash scripts/capture-screenshot.sh settings
bash scripts/capture-screenshot.sh continue-watching
```

For each command, prepare the corresponding screen, then select the Alfred window with the macOS interactive capture. Use a neutral query or demo profile; avoid recording private watch history, account information, hostnames, tokens or unrelated applications. Skip Continue Watching if the list is personal. Capture source filter with a query and result count; ensure no credentials or signed URLs are visible. Inspect files before staging. The script saves only, never commits or uploads.

| View | Filename | Status |
| --- | --- | --- |
| Search (All / Movies / Shows) | beta2-search.png | Pending |
| Compact source selector and filter | beta2-sources.png | Pending |
| Movie or season details | beta2-details.png | Pending |
| Shortcut directory | beta2-shortcuts.png | Pending |
| Settings / diagnostics | beta2-settings.png | Pending |
| Continue Watching (demo only) | beta2-continue-watching.png | Optional |

After review, stage only approved files, update this gallery with relative Markdown image links and actual build/version captions, then commit. Do not publish personal screenshots by default.
