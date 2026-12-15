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
