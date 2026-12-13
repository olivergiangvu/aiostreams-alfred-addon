# Preview 3.22 — navigation & interaction polish

Baseline: 3.21 (7367479), accepted by user after macOS UAT.

- Source list rows reduced from 103 to 78 pt and redundant Available sources heading removed. Count, notices and resume are grouped in one header alongside Refresh and Desktop selector. Metadata contrast is increased; disabled global pagination is hidden outside browsing.
- Language aliases are deduplicated without changing provider order or inferring missing tracks. For example Russian · rus becomes Russian. Cantonese, Mandarin and unspecified Chinese remain distinct.
- Catalog Back and Settings return restore a matching live catalog UID. Source Refresh and Settings return restore a matching version UID only if it exists in the newly fetched response. No PlaybackInfo or signed stream caching.
- Tab / Shift+Tab use scoped focus-zone shortcuts, following the toolkit's existing tab key aliases. Search, catalog filter, browse grids, seasons, episode actions and source controls have explicit focus routes. Settings retain focus on a changed control.
- Cmd+K toggles shortcut help; Cmd+Shift+K closes it. Closing help restores the last tracked logical focus zone rather than blindly moving to the list. Actual native pointer-only focus and exact scroll position are not guaranteed.
- Empty browse, catalog, source and information lists direct focus to an available fallback. Cancelling source search preserves the available content focus.
- Episode pagination mouse and keyboard actions share the same guarded dispatch.
- Existing playback handoff, request invalidation, watch state, local cache policy and artwork flow are unchanged.

## Acceptance on macOS

1. Build and import, verify 3.22 footer and all existing 3.21 regression checks.
2. Check the five-source Battlestar Galactica example; verify compact rows, all metadata readable, and no duplicate language codes. Scroll for longer source lists.
3. Select a non-first source and refresh: restore only if its UID appears in the new response. Check empty and failed source responses and cancel.
4. Open a catalog, go Back, verify selected catalog is restored. Repeat after Settings.
5. Test Tab/Shift+Tab, Cmd+L/F/Down, arrows and Return in browse, catalogs, season, episode and source zones; check that mouse and keyboard paging agree.
6. Open help from search, list and source controls; close with Cmd+K, Cmd+Shift+K and Done. Check restoration and that no playback is triggered unintentionally. Native focus precedence and scroll restoration require live Alfred validation.
7. Validate settings focus, disabled pagination and no extra request just to navigate focus.

Validation before publication: static source inventory and 16 standalone Swift assertions for the extracted language/focus helpers passed. Full Python-generated UI validation, complete Foundation/Presentation suites and macOS universal build must run on the user's Mac. No claim of runtime UAT for 3.22.
