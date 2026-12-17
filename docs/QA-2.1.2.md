# 2.1.2 QA

PoC accepted 5/5. Beta integration: actual 13+ seasons, no pages, keyboard and trackpad across S06→S07/S12→S13; selected season and Back/Refresh; native Open Season menu on a different item, More Actions; watch badges/artwork and Specials; header/keyboard, movie/episode/playback regression; warm and cold timing. No network or API on selection; cold season art bounded, placeholders on timeout. Stable 2.1.1 unchanged.

## Beta 1 acceptance and RC1 freeze

Owner QA 8/8 PASS: all 13 seasons, continuous trackpad/keyboard across page boundaries, removed season pagination, accurate artwork/badges/progress/Specials, resume focus and Back restoration, independent right-click and More Actions identity, existing navigation/playback regression and acceptable warm/cold loading. GitHub macOS CI 50084616237 (run #145) succeeded on 9da8b973e489a2b2ae216e28a11256e3e8ae1052. Freeze this accepted runtime with only numeric version and documentation changes. Exact final candidate artifact requires separate owner acceptance before promotion; no rebuild after approval. No Live TV changes.

## RC1 acceptance and Stable publication

Owner accepted exact RC1 4/4, including the WebKit rail appearance. Candidate run 50087267631 attempt 2, artifact 17131794418, commit 530f28abda1550af9d3dbab98ff95e75e1e40a66. Promotion 50094066703 passed all archive and asset digest checks, publishing 2026-12-17 15:53:32 UTC without rebuilding. Tag and main initially matched frozen source. Feature freeze for 2.1.x; Live TV 3.0 remains separate R&D. Native independent clean-machine and Intel execution not certified.
