# 2.0.2 Beta.1 — single-backdrop cinematic loading

Scope: visual loading scene only. No change to playback routing or source selection logic. The existing detail backdrop preference and inherited series artwork fallback remain unchanged. No new delay or animation is introduced.

1. Episode List Play/Return/confirmed click/Cmd+P: one continuous window-level artwork, no inset duplicate or old hero content.
2. Logo/title and selected episode context remain correct; Cancel is focused and visible.
3. Cancel (button or Cmd+[): original selected episode, page, artwork and focus return.
4. Successful lookup: picker appears normally, Back restores episode selection; remembered-source handoff unchanged.
5. Continue Watching and explicit Sources: same single backdrop, no regression.
6. Source refresh: no prior rows or artwork layered beneath loading; success restores the list.
7. No artwork / disabled detail backdrop: neutral background, correct title, no previous title artwork.
8. Request failure or cancellation while artwork is still loading: prior scene restored, no stale loading artwork appears.

Automated coverage: generated tree hierarchy and initial visibility, Swift inverse visibility state, existing routing regression suites. Owner confirmed all eight acceptance tests passed and explicitly approved Stable promotion. Two supplied Beta.1 screenshots (The Gilded Age S02E01 and Doctor X S01E03) show continuous window-level artwork without the duplicate inset background in Continue Watching. Episode List acceptance is owner-reported. Exact accepted source `2118722d54cdb4d2989d86eed97c2c1376a26103`; [candidate macOS CI](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49720017216) completed successfully.

Stable source `5ab5249634b4a804488c148a248b0c1397420a8a` passed the versioned build, checksum and publication pipeline [49721061133](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49721061133). Latest Release v2.0.2 and its five uploaded assets verified.

Original visual QA captures: [The Gilded Age](screenshots/2.0.2-beta.1-loading-gilded-age.webp) and [Doctor X](screenshots/2.0.2-beta.1-loading-doctor-x.webp). Original Beta.1 labels retained.
