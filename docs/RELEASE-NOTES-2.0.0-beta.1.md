# AIOStreams Add-on 2.0.0-beta.1

Development candidate — 2026-12-15. Not a published stable release.

## What's new since v0.1.2

- Intelligent Continue Watching: reuse a previously handed-off source only if currently offered; otherwise show the source picker. Preserve resume offset and episode isolation.
- Cinematic source loading and selection with logo/backdrop fallbacks and exact-source Copy Link (row icon or focused Cmd+C).
- Copyable metadata fields and Copy All, long-form read-only metadata reader.
- Cast and crew discovery, person profiles, filtered filmography, paging and Back restoration.
- Current-season navigation, arrow-first detail navigation, and More Like This with contextual heading, lazy Similar API, account-scoped snapshot, 12-title pages, refresh preserving available selection, and nested Back.
- More Like This grid boundary navigation, native Refresh control, contextual Cmd+R and cache-first progressive artwork with preference-controlled next-page warming.

## Baseline and verification

Alpha.4.14 (a6c29b7254078c0e166ca0fd384a596aba7e5368) accepted by owner 16/16 integration runtime; macOS CI 49559815603 passed. Beta.1 changes only version identifiers in executable source. Exact Beta.1 CI 49561868687 succeeded; owner smoke 6/6 PASS on d8451de. Daily-use stability and residual edge-case verification remain pending. Qualitative performance restored; no numerical benchmark claim.

## Installation and scope

Use the development CI artifact or the existing local preview builder. Bundle identifier and account configuration remain unchanged; importing replaces the installed preview workflow. Keep a known-good Alpha.4.14 installer or obtain its CI artifact for rollback. No stable main merge, new release tag or public release. No claim of notarization, Intel runtime testing or clean-machine acceptance.

## Deferred

Desktop source-history interoperability, Resume / From Start UX, remaining exceptional-state QA and public distribution/privacy/licensing gates. No new feature scope during Beta stability verification.
