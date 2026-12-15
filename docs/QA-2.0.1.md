# 2.0.1 Beta.1 — Episode playback consistency

Owner confirmed **all 10 submitted acceptance tests passed** and explicitly approved stable promotion. Exact accepted candidate: `0c10348c16b8306a1f1beac869432b374399ef83`; [macOS CI run 49589152137](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/49589152137) succeeded. The table below is the broader expected-behavior inventory, not a claim of separately observed results for each row.

| Check | Expected |
| --- | --- |
| First-time Play / Return / confirmed click / Cmd+P | Cinematic loading, then native Sources if no valid remembered version |
| Previously selected version still offered | Same version handed off with selected episode resume position |
| Missing or failed remembered source | Native picker, no silent substitute or generic Desktop play |
| Different episode / account | No reuse of another item's remembered version |
| Cmd+S / Sources | Always native picker |
| Cmd+D / Desktop | Explicit Desktop item navigation |
| Cancel while loading | Episode list remains; stale request cannot open or render |
| Back from Sources / page 2 | Same season, page and episode restored |
| Unaired / empty | No playback handoff |
| First click on another episode | Selection and preview only |
| Existing Continue Watching | Unchanged behavior |

Automated assertions cover shared routing, loading identity, keyboard route and generated action bindings. Owner runtime acceptance recorded. Stable versioned local macOS build and regression suites passed; the hosted stable CI was cancelled due to runner queue delays. GitHub Latest Release v2.0.1 and installer checksum were independently verified. Existing Movie/Series header Play and unrelated browse routes are outside this targeted fix.
