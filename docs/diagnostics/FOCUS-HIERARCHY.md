# Alpha.4.11 native focus hierarchy isolation

Owner: 6/10 PASS, four Refresh focus tests still FAIL. The earlier isolated probe passed 7/7. Freeze product code at 4.11 while testing real component hierarchy.

Run from repository root:

    python3 docs/diagnostics/build-focus-hierarchy-probe.py
    open .build/aio-focus-probe/AIO-Focus-Hierarchy-Probe.alfredworkflow

This builds a separately named workflow with a unique bundle identifier and keywords. It generates the actual build.ui() hierarchy with synthetic poster data, removes all original actions/events and installs only native JSON focus/status actions. It contains no executable or account configuration.

Test each keyword independently:
- aiop-probe-static: Cmd+L, Down, Up, Cmd+R, Return, Down; observe footer text AND actual focus.
- aiop-probe-transition: Cmd+2, Cmd+L, Down, Up, Cmd+R, Return, Down; same checks.

Cmd+R in these probes only assigns Refresh focus; it does not reload data. Cmd+2 toggles parent visibility using a JSON update as in production.

If standalone test fails, optionally load the same static.json / transition.json files from .build/aio-focus-probe into Try Alfred UI to compare host contexts. The Try Alfred UI host does not reproduce the original window lifecycle, so a pass there is not proof of app correctness.

No product version bump or stable change. The probe is not a runtime fix; it is a controlled isolation experiment.

## Round 2: differential bindings, lifecycle and pulse
Owner confirmed static and transition 7/7 each. The first probes strip all original bindings and events. Preserve the full registered shortcut inventory from build.ui(), replace unrelated action bodies with harmless no-ops, and retain literal production native focus actions. This does not reproduce the real backend or every event body.

Rebuild and reinstall the same diagnostic workflow, now version 1.1.0. Production is still frozen at 4.11.

- aiop-probe-bindings: Cmd+L then Down, Up, Cmd+R, Return, Cmd+R, Down. Native-only; retains shortcut registrations and real focus action shape.
- aiop-probe-lifecycle: Cmd+2 first, then the same sequence. Mock synchronous begin and asynchronous load return synthetic production-shaped full updates; no Swift or network. Return performs a mock refresh.
- aiop-probe-pulse: same as lifecycle, with recurring 0.2-second mock poster cell replacement. If it fails, Cmd+Shift+P stops the pulse; retry Cmd+L/Down without refreshing (refresh restarts pulse).

Compare actual focus and footer. If bindings fails, isolate local/hidden/root shortcut registration. If lifecycle alone fails, isolate script action execution or full render payload. If only pulse fails, isolate pulse/row replacement. If all pass, capture a sanitized production render/action trace or use controlled live A/B; do not claim root cause yet.

## Round 3: real application runtime
Owner confirmed Round 2 A/B/C 15/15 PASS. Mock binding inventory, render and pulse did not reproduce the failure. Build an instrumented copy of the actual Alpha.4.11 archive using build-live-focus-trace.py. It preserves info.plist, bundle identifier and Swift binary; installing it replaces the preview workflow temporarily. Original archive remains unchanged. No raw UI payload, media title, ID, URLs or credentials are retained in the trace. Wrapper does add Python subprocess overhead; UI output is passed through unchanged. Native focus actions receive fixed visible status markers. On More Like This only, test Cmd+L then Down, Cmd+Option+R (direct Refresh focus), Up/Down/Return, Cmd+Option+L (direct Search focus), and Cmd+Option+P to stop pulse then retry. Use only on that screen because the two direct diagnostic focus commands bypass contextual routing. Collect live-focus-trace.jsonl from the temporary directory, noting status changes. Reinstall original preview archive after test. No production fix or version bump yet.

### Additional owner findings after Round 2
After Cmd+2 the mock render loses active focus until Cmd+L. After entering the grid, arrows do not move. Round 2 had replaced the production poster movement actions with no-ops; restore them in diagnostic 1.1.1 (does not explain production focus failure). Production grid Up only selects up, with no top-row route to Refresh; this is a separate UX gap. The live trace now marks the original four grid arrows and includes Cmd+Option+G direct Grid focus. First test immediate navigation after opening More Like This, then direct focus controls, then stop pulse without refreshing. Observe whether footer marker changes and selected poster moves. Runtime result remains unverified.

Live trace packaging correction: owner build failed at source.read(RUN) with BadZipFile after writing borrowed ZipInfo entries. Python writestr mutates ZipInfo.header_offset. Copy every entry, reopen archives independently, verify untouched bytes and launcher modes, publish atomically only after verification. No product version change.
