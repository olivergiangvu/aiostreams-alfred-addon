#!/usr/bin/env python3
"""Build the isolated AIOStreams native Alfred UI preview on macOS."""
import json
import plistlib
import subprocess
import sys
from pathlib import Path
from uuid import NAMESPACE_DNS, uuid5
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from poster_ui import view, inline, label, button, dataview, event, shortcut, region

BUNDLE = "local.alfred.aiostreams-addon.preview"
PACKAGE = "AIOStreams.alfredui"
NAME = "AIOStreams Add-on Preview"

def action(*args):
    return {"type": "script", "src": "run", "args": ["ui", *args], "async": False}

def ui():
    selected = ("{value:results.selected.uid}", "{value:results.selected.kind}", "{value:results.selected.resume}")
    search = {
        "type": "textfield", "id": "search", "focus": True,
        "placeholder": "Search titles, or enter a catalog filter",
        "font": {"size": 15}, "events": [event("actioned", action("search", "{value:search.text}"))],
        "constraints": {"size": {"height": 36}}
    }
    toolbar = inline("horizontal", [
        button("find", "Search", action("search", "{value:search.text}")),
        button("resume", "Continue Watching", action("resume")),
        button("next", "Next Up", action("next")),
        button("catalogs", "Catalogs", action("catalogs", "{value:search.text}")),
        button("details", "Open Details", action("details", *selected))
    ], spacing=8)
    row = view("border", [
        region(label("rowTitle", size=14, weight="semibold"), "top", {"height": 24}),
        region(label("rowSubtitle", size=12, secondary=True), "centre")
    ], id="resultRow", padding=8, cornerradius=7)
    results = dataview("results", row, 58, events=[event("actioned", action("open", *selected))],
                       constraints={"size": {"height": 405}}, accessibility={"label": "Media results"})
    root = inline("vertical", [
        search, toolbar, label("heading", NAME, size=21, weight="semibold"),
        results, label("status", "Connecting…", size=11, secondary=True)
    ], spacing=10, padding=18, id="root",
        events=[event("preload", action("init", "{var:query}")),
                event("launched", action("search", "{var:query}"))],
        shortcuts=[shortcut("⌘L", {"type": "json", "src": {"update": {"ids": {"search": {"focus": True}}}}})])
    return {"bundleid": BUNDLE, "variablesconfig": {"query": {"src": "args[0]", "default": ""}},
            "window": {"title": NAME, "size": {"width": 900, "height": 600}, "padding": 0,
                       "blur": True, "borderless": True, "cornerradius": 18,
                       "movablebybackground": True, "root": root}}

def metadata():
    keyword = str(uuid5(NAMESPACE_DNS, BUNDLE + "/keyword")).upper()
    browser = str(uuid5(NAMESPACE_DNS, BUNDLE + "/browser")).upper()
    return {
        "name": NAME, "bundleid": BUNDLE, "version": "0.1.0-preview.1", "category": "Entertainment",
        "description": "Native Jellyfin-only AIOStreams integration preview.",
        "createdby": "Truong Giang Vu (UI foundation inspired by Popped / Emilio Ayala)",
        "objects": [
            {"uid": keyword, "type": "alfred.workflow.input.keyword", "version": 1,
             "config": {"keyword": "aiop", "text": NAME, "subtext": "Browse AIOStreams", "argumenttype": 1, "withspace": True}},
            {"uid": browser, "type": "alfred.workflow.userinterface.alfredui", "version": 1,
             "config": {"path": PACKAGE, "launchmode": 0, "stackview": False}}
        ],
        "connections": {keyword: [{"destinationuid": browser, "modifiers": 0, "modifiersubtext": "", "vitoclose": False}]},
        "uidata": {keyword: {"xpos": 55, "ypos": 62}, browser: {"xpos": 255, "ypos": 62}}
    }

def main():
    if sys.platform != "darwin":
        raise SystemExit("Build on macOS with Xcode command line tools.")
    out = ROOT / ".build" / "aio-preview"
    out.mkdir(parents=True, exist_ok=True)
    slices = []
    for arch in ("arm64", "x86_64"):
        target = out / arch
        subprocess.run(["swiftc", "-O", "-target", f"{arch}-apple-macos13.0",
                        str(ROOT / "foundation/JellyfinClient.swift"),
                        str(ROOT / "preview/Credentials.swift"), str(ROOT / "preview/Preview.swift"),
                        "-o", str(target)], check=True)
        slices.append(str(target))
    binary = out / "aio-preview"
    subprocess.run(["/usr/bin/lipo", "-create", *slices, "-output", str(binary)], check=True)
    subprocess.run(["/usr/bin/codesign", "--force", "--identifier", BUNDLE, "--sign", "-", str(binary)], check=True)
    result = out / "AIOStreams-Addon-Preview.alfredworkflow"
    with ZipFile(result, "w", ZIP_DEFLATED) as z:
        z.writestr("info.plist", plistlib.dumps(metadata(), sort_keys=False))
        z.write(binary, "aio-preview")
        z.writestr(f"{PACKAGE}/ui.json", json.dumps(ui(), ensure_ascii=False))
        run = ZipInfo(f"{PACKAGE}/run")
        run.create_system = 3
        run.external_attr = 0o100755 << 16
        z.writestr(run, '#!/bin/zsh -f\nexec "$' + '{0:A:h}/../aio-preview" "$@"\n')
    print(result)

if __name__ == "__main__":
    main()
