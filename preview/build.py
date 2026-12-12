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
VERSION = "0.1.0-preview.3.1"

def action(*args):
    return {"type": "script", "src": "run", "args": ["ui", *args], "async": False}

def ui():
    def selection(target):
        return tuple("{value:" + target + ".selected." + field + "}" for field in ("itemID", "kind", "resume", "version"))
    selected = selection("results")
    poster_selected = selection("posters")
    def dispatch(command):
        return action("dispatch", command, "{var:activeView}", *selected, *poster_selected)
    def page(direction):
        return action("page", direction, "{var:browseMode}|{var:browseKey}", "{var:browseOffset}", "{var:browsePageSize}")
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
        button("details", "Details", dispatch("hero")),
        button("desktop", "Desktop", dispatch("details")),
        button("sources", "Sources", dispatch("sources"))
    ], spacing=8)
    row = view("border", [
        region(label("rowTitle", size=14, weight="semibold"), "top", {"height": 24}),
        region(label("rowSubtitle", size=12, secondary=True), "centre")
    ], id="resultRow", padding=8, cornerradius=7)
    results = dataview("results", row, 58, events=[event("actioned", action("open", *selected))],
                       constraints={"size": {"height": 405}}, accessibility={"label": "Media results"})
    poster = view("border", [
        region(view("stack", [
            {"type": "imageview", "id": "posterImage", "resize": "fit", "cornerradius": 7}
        ], background="#342E43", cornerradius=7, cliptobounds=True), "top", {"height": 158}),
        region(inline("vertical", [label("posterTitle", size=12, weight="semibold"),
                                    label("posterSubtitle", size=10, secondary=True)], spacing=2), "centre")
    ], id="posterRow", padding=5, cornerradius=8)
    posters = dataview("posters", poster, 205, cols=6, spacing=5, hidden=True,
                       events=[event("actioned", action("open", *poster_selected))],
                       constraints={"size": {"height": 415}}, accessibility={"label": "Media poster grid"})
    hero_selected = tuple("{value:heroRows.selected." + field + "}" for field in ("itemID", "kind", "resume"))
    hero_image = {"type": "imageview", "id": "heroImage", "resize": "fit", "cornerradius": 8}
    hero_header = view("border", [
        region(hero_image, "left", {"width": 122}, right=12),
        region(view("border", [
            region(label("heroTitle", size=25, weight="bold"), "top", {"height": 32}),
            region(label("heroFacts", size=12, secondary=True), "top", {"height": 24}),
            region(label("heroOverview", size=13, linebreak="wordwrap"), "centre"),
        ]), "centre")
    ], padding=6, background={"light": "#00000008", "dark": "#FFFFFF09"}, cornerradius=9)
    hero_row = view("border", [
        region({"type": "imageview", "id": "heroRowImage", "resize": "fit", "cornerradius": 4, "hidden": True},
               "left", {"width": 76}, right=9),
        region(view("border", [
            region(label("heroRowTitle", size=13, weight="semibold"), "top", {"height": 21}),
            region(label("heroRowSubtitle", size=11, secondary=True), "centre")
        ]), "centre")
    ], id="heroRow", padding=5, cornerradius=6)
    hero_rows = dataview("heroRows", hero_row, 52, events=[
        event("actioned", action("hero-row", "{var:heroID}", *hero_selected))
    ], accessibility={"label": "Seasons and episodes"})
    hero_buttons = inline("horizontal", [
        button("heroPlay", "Play / Resume", action("open", "{var:heroID}", "{var:heroKind}", "{var:heroResume}", "")),
        button("heroSources", "Sources", action("sources", "{var:heroID}", "{var:heroKind}", "{var:heroResume}", "")),
        button("heroDesktop", "Open in Desktop", action("details", "{var:heroID}", "{var:heroKind}", "{var:heroResume}", "")),
        button("heroSeasonBack", "All seasons", action("hero-seasons", "{var:heroID}"), hidden=True),
        button("heroEpisodeSources", "Episode sources", action("sources", *hero_selected, ""), hidden=True)
    ], spacing=6)
    hero_pages = inline("horizontal", [
        button("heroPrevious", "‹ Episodes", action("hero-episode-page", "{var:heroID}", "{var:heroSeasonID}", "{var:heroOffset}", "previous"), hidden=True),
        button("heroNext", "Episodes ›", action("hero-episode-page", "{var:heroID}", "{var:heroSeasonID}", "{var:heroOffset}", "next"), hidden=True)
    ], spacing=6)
    hero_panel = view("border", [
        region(hero_header, "top", {"height": 167}, bottom=6),
        region(hero_buttons, "top", {"height": 29}),
        region(label("heroSection", "Seasons", size=14, weight="semibold"), "top", {"height": 23}),
        region(hero_rows, "centre"),
        region(hero_pages, "bottom", {"height": 28})
    ], id="hero", hidden=True)
    content = view("stack", [results, posters, hero_panel], constraints={"size": {"height": 415}})
    pager = inline("horizontal", [
        button("back", "‹ Back", action("back", "{var:browseMode}", "{var:browseKey}", "{var:browseOffset}")),
        button("previousPage", "‹ Previous", page("previous"), enabled=False),
        button("nextPage", "Next ›", page("next"), enabled=False),
        label("status", "Connecting…", size=11, secondary=True),
        label("buildVersion", VERSION, size=10, secondary=True)
    ], spacing=8)
    root = inline("vertical", [
        search, toolbar, label("heading", NAME, size=21, weight="semibold"),
        content, pager
    ], spacing=10, padding=18, id="root",
        events=[event("preload", action("init", "{var:query}")),
                event("launched", action("search", "{var:query}"))],
        shortcuts=[shortcut("⌘L", {"type": "json", "src": {"update": {"ids": {"search": {"focus": True}}}}})])
    return {"bundleid": BUNDLE, "variablesconfig": {"query": {"src": "args[0]", "default": ""},
            "activeView": {"default": "list"}, "browseMode": {"default": "resume"},
            "browseKey": {"default": ""}, "browseOffset": {"default": "0"}, "browsePageSize": {"default": "0"},
            "heroID": {"default": ""}, "heroKind": {"default": ""}, "heroResume": {"default": "0"},
            "heroSeasonID": {"default": ""}, "heroOffset": {"default": "0"}},
            "window": {"title": NAME, "size": {"width": 900, "height": 600}, "padding": 0,
                       "blur": True, "borderless": True, "cornerradius": 18,
                       "movablebybackground": True, "root": root}}

def metadata():
    keyword = str(uuid5(NAMESPACE_DNS, BUNDLE + "/keyword")).upper()
    browser = str(uuid5(NAMESPACE_DNS, BUNDLE + "/browser")).upper()
    return {
        "name": NAME, "bundleid": BUNDLE, "version": VERSION, "category": "Entertainment",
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
    result = out / "AIOStreams-Addon-Preview.alfredworkflow"
    pending = out / "AIOStreams-Addon-Preview.tmp"
    # Never leave an installable stale package at the advertised output path.
    result.unlink(missing_ok=True)
    pending.unlink(missing_ok=True)
    ui_json = json.dumps(ui(), ensure_ascii=False)
    info_plist = plistlib.dumps(metadata(), sort_keys=False)
    tests = out / "foundation-tests"
    subprocess.run(["swiftc", str(ROOT / "foundation/JellyfinClient.swift"),
                    str(ROOT / "Tests/FoundationTests.swift"), "-o", str(tests)], check=True)
    subprocess.run([str(tests)], check=True)
    presentation_tests = out / "presentation-tests"
    subprocess.run(["swiftc", str(ROOT / "foundation/JellyfinClient.swift"),
                    str(ROOT / "preview/Presentation.swift"),
                    str(ROOT / "Tests/PreviewPresentationTests.swift"),
                    "-o", str(presentation_tests)], check=True)
    subprocess.run([str(presentation_tests)], check=True)
    slices = []
    for arch in ("arm64", "x86_64"):
        target = out / arch
        subprocess.run(["swiftc", "-O", "-target", f"{arch}-apple-macos13.0",
                        str(ROOT / "foundation/JellyfinClient.swift"),
                        str(ROOT / "preview/Credentials.swift"), str(ROOT / "preview/Preview.swift"),
                        str(ROOT / "preview/Artwork.swift"), str(ROOT / "preview/Presentation.swift"),
                        "-o", str(target)], check=True)
        slices.append(str(target))
    binary = out / "aio-preview"
    subprocess.run(["/usr/bin/lipo", "-create", *slices, "-output", str(binary)], check=True)
    subprocess.run(["/usr/bin/codesign", "--force", "--identifier", BUNDLE, "--sign", "-", str(binary)], check=True)
    with ZipFile(pending, "w", ZIP_DEFLATED) as z:
        z.writestr("info.plist", info_plist)
        z.write(binary, "aio-preview")
        z.writestr(f"{PACKAGE}/ui.json", ui_json)
        run = ZipInfo(f"{PACKAGE}/run")
        run.create_system = 3
        run.external_attr = 0o100755 << 16
        z.writestr(run, '#!/bin/zsh -f\nexec "$' + '{0:A:h}/../aio-preview" "$@"\n')
    with ZipFile(pending) as z:
        if z.testzip() is not None:
            raise RuntimeError("Workflow archive verification failed")
    pending.replace(result)
    print(f"Build succeeded: {VERSION}")
    print(result)

if __name__ == "__main__":
    main()
