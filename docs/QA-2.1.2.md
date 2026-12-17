# 2.1.2 QA

PoC accepted 5/5. Beta integration: actual 13+ seasons, no pages, keyboard and trackpad across S06→S07/S12→S13; selected season and Back/Refresh; native Open Season menu on a different item, More Actions; watch badges/artwork and Specials; header/keyboard, movie/episode/playback regression; warm and cold timing. No network or API on selection; cold season art bounded, placeholders on timeout. Stable 2.1.1 unchanged.

## Beta 1 acceptance and RC1 freeze

Owner QA 8/8 PASS: all 13 seasons, continuous trackpad/keyboard across page boundaries, removed season pagination, accurate artwork/badges/progress/Specials, resume focus and Back restoration, independent right-click and More Actions identity, existing navigation/playback regression and acceptable warm/cold loading. GitHub macOS CI 50084616237 (run #145) succeeded on 9da8b973e489a2b2ae216e28a11256e3e8ae1052. Freeze this accepted runtime with only numeric version and documentation changes. Exact final candidate artifact requires separate owner acceptance before promotion; no rebuild after approval. No Live TV changes.
