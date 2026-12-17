# 2.1.1 maintenance QA

Owner screenshot of Stable 2.1.0 (Two and a Half Men S02E09) shows episode synopsis clipped mid-sentence. Existing episode rows already include the complete description, so use the same native textarea pattern as Info Reader, without additional API access. Keep the existing pane geometry and playback controls. No new feature scope, no Live TV work, no stable promotion.

- Long synopsis scrolls to its actual final sentence with trackpad; short and missing descriptions still render.
- Switching episodes resets synopsis to top; scrolling never changes selected episode or starts playback.
- Right from list still reaches Play; Right from Play reaches Synopsis; Left from reader returns to list; Tab cycles without focus trap; native Up/Down in reader does not invoke playback.
- Back from Source Selection restores episode; native menus, watch state and playback unchanged. Compare warm timings, no new server request on reader focus/scroll.
- Validate actual native scrollbar, text contrast and layout on macOS. Static schema tests cannot prove native scroll behavior.

## Beta 1 acceptance / RC1 freeze

Owner reported 6/6 PASS: full long synopsis, short layout, reset on selection, keyboard and trackpad navigation, playback/source/back/context menu regression, and no noticeable additional episode-selection latency. macOS CI run 50078592188 succeeded on accepted commit 0c8bc815c59887719fbb23b48287543fd42e25ed. Initial duplicate test fixture declaration corrected in this commit. Freeze the accepted runtime with final numeric version only; update user docs and notes. Separate owner acceptance of the exact immutable RC artifact is required before promotion. No Live TV implementation, no changes to server or Keychain.

## Stable publication

Owner approved RC1 4/4 on exact run 50080142655, source 052c9671868e0938719cc21f8643dd58470dfc4e. Archive and installer independently verified. Promotion 50081683461 completed successfully without a rebuild; Latest v2.1.1 published 2026-12-17 14:56:06 UTC, five assets verified. Tag and main initially matched candidate. The subsequent request for horizontal season scrolling is separate maintenance research, not part of 2.1.1.
