# 2.1.1 maintenance QA

Owner screenshot of Stable 2.1.0 (Two and a Half Men S02E09) shows episode synopsis clipped mid-sentence. Existing episode rows already include the complete description, so use the same native textarea pattern as Info Reader, without additional API access. Keep the existing pane geometry and playback controls. No new feature scope, no Live TV work, no stable promotion.

- Long synopsis scrolls to its actual final sentence with trackpad; short and missing descriptions still render.
- Switching episodes resets synopsis to top; scrolling never changes selected episode or starts playback.
- Right from list still reaches Play; Right from Play reaches Synopsis; Left from reader returns to list; Tab cycles without focus trap; native Up/Down in reader does not invoke playback.
- Back from Source Selection restores episode; native menus, watch state and playback unchanged. Compare warm timings, no new server request on reader focus/scroll.
- Validate actual native scrollbar, text contrast and layout on macOS. Static schema tests cannot prove native scroll behavior.
