# 2.0.1 Beta.1 — Episode playback consistency

Candidate only; no stable publication or changes to main.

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

Automated assertions cover shared routing, loading identity, keyboard route and generated action bindings. Owner runtime testing required. Existing Movie/Series header Play and unrelated browse routes are outside this targeted fix.
