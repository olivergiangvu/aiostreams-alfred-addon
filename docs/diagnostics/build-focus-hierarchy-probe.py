#!/usr/bin/env python3
"""Build isolated native focus probes from the actual 4.11 UI, no Swift or network."""
import copy
import json
import plistlib
import sys
from pathlib import Path
from uuid import NAMESPACE_DNS, uuid5
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from preview import build

BUNDLE = "local.alfred.aiostreams-addon.focusprobe"
NAME = "AIO Focus Hierarchy Probe"
OUT = ROOT / ".build" / "aio-focus-probe"

def nodes(value):
    if isinstance(value, dict):
        yield value
        for child in value.values():
            yield from nodes(child)
    elif isinstance(value, list):
        for child in value:
            yield from nodes(child)

def action(message, target=None, extra=None):
    ids = {"status": {"text": message}}
    if extra:
        ids.update(copy.deepcopy(extra))
    if target:
        ids.setdefault(target, {})["focus"] = True
    return {"type": "json", "src": {"update": {"relayout": bool(extra), "ids": ids}}}

def key(k, a):
    return {"shortcut": k, "action": a}

def event(a):
    return [{"triggers": "actioned", "action": a}]

def screen(similar):
    return {
        "searchGroup": {"hidden": similar},
        "similarSearchGroup": {"hidden": not similar},
        "similarRefreshZone": {"hidden": not similar},
        "heading": {"text": "More Like This · Hierarchy test" if similar else "Regular screen · Hierarchy test"},
    }

def make_document(mode):
    doc = copy.deepcopy(build.ui())
    root = doc["window"]["root"]
    # Remove all application handlers including preload, changed and actioned events.
    # All remaining handlers are explicitly created below, purely native JSON.
    for n in list(nodes(root)):
        n.pop("events", None)
        n.pop("shortcuts", None)
        n.pop("shortcut", None)
        n.pop("focus", None)
    doc.pop("pulse", None)
    doc.pop("variablesconfig", None)
    doc.pop("variables", None)
    doc.pop("log", None)
    doc["bundleid"] = BUNDLE
    doc["window"]["title"] = NAME + " · " + mode
    by_id = {n["id"]: n for n in nodes(root) if "id" in n}
    required = {"searchGroup", "similarSearchGroup", "searchInputZone", "similarSearchInputZone",
                "similarRefreshZone", "similarRefresh", "similarSearch", "search",
                "posters", "postersZone", "resultsZone", "status", "heading"}
    assert required <= by_id.keys(), required - by_id.keys()
    for name in ("hero", "episodePanel", "infoPanel", "catalogPanel", "sourcePanel",
                 "settingsPanel", "shortcutOverlay", "sourceLoading", "resultsZone", "results",
                 "browseBackdropLayer", "windowBackdrop", "windowBackdropWash", "searchScopes",
                 "searchIndicator"):
        if name in by_id:
            by_id[name]["hidden"] = True
    by_id["postersZone"]["hidden"] = False
    by_id["posters"]["hidden"] = False
    by_id["posters"]["data"] = {"type": "basic", "src": [
        {"uid": str(i), "posterTitle.text": "Poster " + str(i), "posterSubtitle.text": "Synthetic data",
         "posterImage.hidden": True, "posterCount.hidden": True, "posterCountText.text": ""}
        for i in range(1, 13)]}
    by_id["similarRefresh"].pop("hidden", None)
    by_id["similarSearch"].pop("hidden", None)
    for name, change in screen(mode == "static").items():
        by_id[name].update(change)
    by_id["status"]["text"] = ("STATIC: Cmd+L then Down" if mode == "static"
                               else "TRANSITION: Cmd+2 first, then Cmd+L and Down")
    by_id["buildVersion"]["text"] = "Probe " + build.VERSION
    by_id["keyboardLegend"]["text"] = "Cmd+2 Similar · Cmd+1 Regular · Cmd+L Search · Cmd+R direct Refresh focus"
    by_id["search" if mode == "transition" else "similarSearch"]["focus"] = True
    by_id["searchInputZone"]["shortcuts"] = [key("↓", action("Regular Search Down", "posters"))]
    by_id["similarSearchInputZone"]["shortcuts"] = [
        key("↓", action("Search Down received → Refresh", "similarRefresh"))]
    by_id["similarRefreshZone"]["shortcuts"] = [
        key("↑", action("Refresh Up received → Search", "similarSearch")),
        key("↓", action("Refresh Down received → Grid", "posters")),
        key("↩", action("Refresh Return received"))]
    by_id["similarRefresh"]["events"] = event(action("Native button actioned"))
    by_id["postersZone"]["shortcuts"] = [
        key("↑", action("Grid Up received → Refresh", "similarRefresh")),
        key("↩", action("Grid Return received"))]
    # Root shortcuts deliberately identical across modes. Transition tests
    # the same parent visibility update as the production app.
    root["shortcuts"] = [
        key("⌘1", action("Regular screen", "search", screen(False))),
        key("⌘2", action("Transition to Similar", "similarSearch", screen(True))),
        key("⌘L", action("Cmd+L → Similar Search", "similarSearch")),
        key("⌘R", action("Cmd+R → Refresh (direct focus)", "similarRefresh"))]
    # Ensure no script/function, no remote data, no dynamic placeholders are executed.
    for n in nodes(doc):
        assert n.get("type") not in ("script", "function"), n
        if n.get("type") == "json":
            assert isinstance(n.get("src"), dict)
    return doc

def uid(name):
    return str(uuid5(NAMESPACE_DNS, BUNDLE + "/" + name)).upper()

def package(documents):
    meta = {"name": NAME, "bundleid": BUNDLE, "version": "1.0.0", "category": "Tools",
            "description": "Isolated native focus diagnostic; no network or account.",
            "readme": "Run aiop-probe-static or aiop-probe-transition. No production workflow changes.",
            "objects": [], "connections": {}, "uidata": {}}
    for i, mode in enumerate(documents):
        inp, out = uid(mode + "/keyword"), uid(mode + "/ui")
        meta["objects"] += [
            {"uid": inp, "type": "alfred.workflow.input.keyword", "version": 1,
             "config": {"keyword": "aiop-probe-" + mode, "text": NAME + " · " + mode,
                        "subtext": "Native-only diagnostic", "argumenttype": 2, "withspace": False}},
            {"uid": out, "type": "alfred.workflow.userinterface.alfredui", "version": 1,
             "config": {"path": mode + ".alfredui", "launchmode": 0, "stackview": False}}]
        meta["connections"][inp] = [{"destinationuid": out, "modifiers": 0,
                                     "modifiersubtext": "", "vitoclose": False}]
        meta["uidata"][inp] = {"xpos": 55, "ypos": 65 + i * 140}
        meta["uidata"][out] = {"xpos": 255, "ypos": 65 + i * 140}
    result = OUT / "AIO-Focus-Hierarchy-Probe.alfredworkflow"
    with ZipFile(result, "w", ZIP_DEFLATED) as z:
        z.writestr("info.plist", plistlib.dumps(meta))
        for mode, doc in documents.items():
            z.writestr(mode + ".alfredui/ui.json", json.dumps(doc, ensure_ascii=False))
    with ZipFile(result) as z:
        assert z.testzip() is None
        assert len(z.namelist()) == 3
    return result

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    docs = {mode: make_document(mode) for mode in ("static", "transition")}
    for mode, doc in docs.items():
        (OUT / (mode + ".json")).write_text(json.dumps(doc, ensure_ascii=False, indent=2))
    print(package(docs))
    print("Native-only static and transition probes generated; production package untouched.")

if __name__ == "__main__":
    main()
