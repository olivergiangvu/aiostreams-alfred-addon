# AIOStreams Add-on 2.0.0

Stable release — owner approval 2026-12-15.

## What's new since v0.1.2

- Intelligent Continue Watching: reuse a previously handed-off source only if currently offered; otherwise show the source picker. Preserve resume offset and episode isolation.
- Cinematic source loading and selection with logo/backdrop fallbacks and exact-source Copy Link (row icon or focused Cmd+C).
- Copyable metadata fields and Copy All, long-form read-only metadata reader.
- Cast and crew discovery, person profiles, filtered filmography, paging and Back restoration.
- Current-season navigation, arrow-first detail navigation, and More Like This with contextual heading, lazy Similar API, account-scoped snapshot, 12-title pages, refresh preserving available selection, and nested Back.
- More Like This grid boundary navigation, native Refresh control, contextual Cmd+R and cache-first progressive artwork with preference-controlled next-page warming.

- Complete physical keyboard navigation across toolbar, content, filters, settings and footer, including empty states and valid focus restoration.

## Feature screenshots

[View the six original Beta.5 QA screenshots](screenshots/README.md#20-feature-gallery), covering discovery, source selection and loading, cast/metadata, person profiles and filmography. Original version labels are retained.

## Baseline and verification

Owner accepted Alpha.4.14 integration (16/16), Beta.1 smoke (6/6), Beta.2 navigation (19/19), Beta.4 navigation (24/24), and final Beta.5 submitted QA (all passed). Exact Beta.5 CI 49569722077 passed; stable package is separately validated by macOS release CI. No numerical latency benchmark claim.

## Installation and scope

Download the versioned Alfred workflow from GitHub Releases and import as an update. Bundle identity and account configuration remain unchanged. The previous stable v0.1.2 is retained for rollback. No claim of notarization, Intel runtime testing or clean-machine acceptance.

## Deferred

Desktop source-history interoperability, Resume / From Start UX, remaining exceptional-state QA and public distribution/privacy/licensing gates. No new feature scope during Beta stability verification.
