#!/usr/bin/env python3
"""Instrument the real 4.11 workflow archive without recompiling or changing its binary."""
import copy
import json
import plistlib
import sys
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / ".build/aio-preview/AIOStreams-Addon-Preview.alfredworkflow"
OUT = ROOT / ".build/aio-focus-probe/AIO-Live-Focus-Trace.alfredworkflow"
UI = "AIOStreams.alfredui/ui.json"
RUN = "AIOStreams.alfredui/run"
REAL = "AIOStreams.alfredui/run-real"

def walk(value):
    if isinstance(value, dict):
        yield value
        for child in value.values():
            yield from walk(child)
    elif isinstance(value, list):
        for child in value:
            yield from walk(child)

def native(message, target=None, stop=False):
    ids = {"status": {"text": message}}
    if target:
        ids[target] = {"focus": True}
    src = {"update": {"relayout": False, "ids": ids}}
    if stop:
        src["pulse"] = {"interval": 0}
    return {"type": "json", "src": src}

def annotate(action, message):
    result = copy.deepcopy(action)
    assert result["type"] == "json"
    result["src"]["update"]["ids"]["status"] = {"text": message}
    return result

WRAPPER = r'''#!/usr/bin/python3
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

directory = Path(tempfile.gettempdir()) / "local.alfred.aiostreams-addon.preview"
trace = directory / "live-focus-trace.jsonl"
controls = {"search", "similarSearch", "searchGroup", "similarSearchGroup", "searchInputZone",
            "similarSearchInputZone", "similarRefresh", "similarRefreshZone", "posters", "postersZone",
            "results", "resultsZone", "hero", "episodePanel", "sourcePanel", "sourceLoading",
            "shortcutOverlay", "settingsPanel", "infoPanel", "catalogPanel", "browseBackdropLayer",
            "windowBackdrop", "windowBackdropWash", "heading", "status", "searchScopes"}
routes = {"init", "launch", "similar-open", "similar-refresh", "refresh-context", "search-focus",
          "search-down", "focus-zone", "browse-open", "navigate-back", "context-key", "similar",
          "similar-focus", "source-refresh"}
stages = {"ui", "begin", "load", "focused-prepare", "focused-load", "poster-artwork", "page-key",
          "search-action", "search-action-similar", "prefetch-run", "prefetch-sample"}
safe_states = controls | {"grid", "list", "movie", "season", "source", "settings", "info",
                         "hero", "person-profile", "catalogPicker", "similar", "search",
                         "resume", "watchlist", "catalog", "filmography", "0", "1", ""}
def log(record):
    try:
        directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        # A capped append-only local file; never store raw arguments or payloads.
        if trace.exists() and trace.stat().st_size >= 512_000:
            return
        fd = os.open(trace, os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o600)
        try:
            os.write(fd, (json.dumps(record, separators=(",", ":")) + "\n").encode())
        finally:
            os.close(fd)
    except OSError:
        pass
def summarize(output):
    if not isinstance(output, dict):
        return {"json_object": False}
    result = {}
    variables = output.get("variables")
    if isinstance(variables, dict):
        result["state"] = {k: v if isinstance(v, str) and v in safe_states else "<other>"
                           for k, v in variables.items() if k in
                           {"activeView", "browseMode", "focusZone", "contentFocus", "helpOpen",
                            "sourceLoadingActive", "similarHasRows"}}
    update = output.get("update")
    if isinstance(update, dict):
        result["relayout"] = update.get("relayout")
        ids = update.get("ids", {})
        if isinstance(ids, dict):
            result["focus_requests"] = {k if k in controls else "<other>": v.get("focus")
                                        for k, v in ids.items() if isinstance(v, dict) and
                                        isinstance(v.get("focus"), bool)}
            result["controls"] = {}
            for k, v in ids.items():
                if k not in controls or not isinstance(v, dict):
                    continue
                item = {p: v[p] for p in ("hidden", "enabled", "focus") if isinstance(v.get(p), bool)}
                for p in ("text", "select", "shortcuts", "events", "components"):
                    if p in v:
                        item[p] = True  # field presence only; never retain values
                data = v.get("data")
                if isinstance(data, dict):
                    if isinstance(data.get("src"), list):
                        item["row_count"] = len(data["src"])
                    if "modify" in data:
                        item["modify"] = True
                result["controls"][k] = item
    pulse = output.get("pulse")
    if isinstance(pulse, dict):
        result["pulse"] = {k: pulse[k] for k in ("interval", "now")
                           if isinstance(pulse.get(k), (int, float, bool))}
        result["pulse"]["route"] = "poster-artwork" if isinstance(pulse.get("args"), list) and
            pulse["args"] and pulse["args"][0] == "poster-artwork" else "<other>"
    return result
args = sys.argv[1:]
stage = args[0] if args and args[0] in stages else "<other>"
index = {"ui": 1, "begin": 1, "load": 2, "focused-prepare": 5, "focused-load": 3}.get(stage)
route = args[index] if index is not None and len(args) > index and args[index] in routes else "<other>"
started = time.monotonic()
proc = subprocess.run([str(Path(__file__).with_name("run-real")), *args], stdout=subprocess.PIPE)
# Preserve the actual application response byte-for-byte.
sys.stdout.buffer.write(proc.stdout)
sys.stdout.buffer.flush()
record = {"t": round(time.time(), 3), "stage": stage, "route": route,
          "ms": round((time.monotonic() - started) * 1000), "exit": proc.returncode}
try:
    record.update(summarize(json.loads(proc.stdout)))
except (ValueError, TypeError):
    record["json_valid"] = False
log(record)
sys.exit(proc.returncode)
'''
# Keep the multiline conditional expression syntactically valid.
WRAPPER = WRAPPER.replace('= "poster-artwork" if isinstance(pulse.get("args"), list) and\n            pulse["args"] and pulse["args"][0] == "poster-artwork" else "<other>"',
                          '= ("poster-artwork" if isinstance(pulse.get("args"), list) and\n            pulse["args"] and pulse["args"][0] == "poster-artwork" else "<other>")')

def main():
    compile(WRAPPER, "run", "exec")
    with ZipFile(SOURCE) as source:
        meta = plistlib.loads(source.read("info.plist"))
        assert meta["version"] == "2.0.0-alpha.4.11", "Build the original Alpha.4.11 package first"
        doc = json.loads(source.read(UI))
        root = doc["window"]["root"]
        by_id = {node["id"]: node for node in walk(root) if "id" in node}
        by_id["buildVersion"]["text"] = "4.11 LIVE TRACE"
        for identifier, shortcut, label in (
                ("similarSearchInputZone", "↓", "LIVE: Search Down received"),
                ("similarRefreshZone", "↑", "LIVE: Refresh Up received"),
                ("similarRefreshZone", "↓", "LIVE: Refresh Down received")):
            entry = next(k for k in by_id[identifier]["shortcuts"] if k["shortcut"] == shortcut)
            entry["action"] = annotate(entry["action"], label)
        return_entry = next(k for k in by_id["similarRefreshZone"]["shortcuts"] if k["shortcut"] == "↩")
        return_entry["action"] = [native("LIVE: Refresh Return received"), *return_entry["action"]]
        # Observe real grid movement without altering its existing function actions.
        for k, direction in (("↑", "Up"), ("↓", "Down"), ("←", "Left"), ("→", "Right")):
            entry = next(e for e in by_id["postersZone"]["shortcuts"] if e["shortcut"] == k)
            original = entry["action"]
            entry["action"] = [native("LIVE: Grid " + direction + " received"),
                               *(original if isinstance(original, list) else [original])]
        # These diagnostic chords are deliberately distinct from accepted Cmd+R/Cmd+L.
        extra = {"⌘⌥R": native("LIVE: direct Refresh focus", "similarRefresh"),
                 "⌘⌥L": native("LIVE: direct Search focus", "similarSearch"),
                 "⌘⌥G": native("LIVE: direct Grid focus", "posters"),
                 "⌘⌥P": native("LIVE: pulse stopped", stop=True)}
        used = {k["shortcut"] for k in root["shortcuts"]}
        assert not used.intersection(extra)
        root["shortcuts"] += [{"shortcut": k, "action": a} for k, a in extra.items()]
        OUT.parent.mkdir(parents=True, exist_ok=True)
        pending = OUT.with_suffix(".tmp")
        OUT.unlink(missing_ok=True)
        pending.unlink(missing_ok=True)
        try:
            # writestr mutates ZipInfo (including header_offset). Never hand it
            # an object belonging to the source archive. Read before writing.
            with ZipFile(pending, "w", ZIP_DEFLATED) as target:
                for entry in source.infolist():
                    payload = source.read(entry)
                    if entry.filename == UI:
                        target.writestr(copy.copy(entry), json.dumps(doc, ensure_ascii=False))
                    elif entry.filename == RUN:
                        original = copy.copy(entry)
                        original.filename = REAL
                        target.writestr(original, payload)
                        target.writestr(copy.copy(entry), WRAPPER)
                    else:
                        target.writestr(copy.copy(entry), payload)
            # Reopen both files independently and verify every untouched entry,
            # launcher bytes and executable permissions before publishing.
            with ZipFile(SOURCE) as original, ZipFile(pending) as target:
                assert original.testzip() is None
                assert target.testzip() is None
                expected = set(original.namelist()) | {REAL}
                assert set(target.namelist()) == expected
                assert len(target.namelist()) == len(expected)
                for name in original.namelist():
                    if name not in (UI, RUN):
                        assert target.read(name) == original.read(name), name
                assert target.read(REAL) == original.read(RUN)
                assert target.read(RUN) == WRAPPER.encode()
                assert json.loads(target.read(UI)) == doc
                for name in (RUN, REAL):
                    assert target.getinfo(name).external_attr == original.getinfo(RUN).external_attr
            pending.replace(OUT)
        finally:
            pending.unlink(missing_ok=True)
    print(OUT)
    print("Install only for diagnosis; original archive and binary unchanged.")
    print("Reinstall original archive to restore the uninstrumented workflow.")

if __name__ == "__main__":
    main()
