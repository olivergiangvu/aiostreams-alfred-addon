#!/usr/bin/env python3
"""Build isolated native focus probes from the actual 4.11 UI, no Swift or network."""
import copy
import json
import plistlib
import sys
from pathlib import Path
from uuid import NAMESPACE_DNS, uuid5
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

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

def mock_script(route="noop", async_=False):
    return {"type": "script", "src": "mock", "args": [route], "async": async_}

def index(root):
    return {n["id"]: n for n in nodes(root) if "id" in n}

def mark_native(original, message):
    result = copy.deepcopy(original)
    assert result["type"] == "json"
    result["src"]["update"]["ids"]["status"] = {"text": message}
    return result

def binding_document(mode):
    # Preserve every real shortcut registration, including Tab aliases, hidden
    # panels and root key inventory. Replace unrelated actions with harmless
    # native no-ops, and explicitly mock the relevant script routes.
    lifecycle = mode in ("lifecycle", "pulse")
    doc = make_document("transition" if lifecycle else "static")
    doc["window"]["title"] = NAME + " · " + mode
    real = build.ui()
    doc["variablesconfig"] = copy.deepcopy(real["variablesconfig"])
    real_nodes = index(real["window"]["root"])
    probe_nodes = index(doc["window"]["root"])
    for identifier, real_node in real_nodes.items():
        node = probe_nodes.get(identifier)
        if node is None:
            continue
        for prop in ("shortcut", "shortcuts", "events"):
            if prop not in real_node:
                continue
            if prop == "shortcut":
                node[prop] = copy.deepcopy(real_node[prop])
                continue
            node[prop] = []
            for entry in real_node[prop]:
                action_entry = copy.deepcopy(entry)
                original = entry["action"]
                if isinstance(original, list):
                    action_entry["action"] = [{"type": "json", "src": {}} for _ in original]
                else:
                    action_entry["action"] = {"type": "json", "src": {}}
                node[prop].append(action_entry)

    def set_key(identifier, k, a):
        keys = probe_nodes[identifier].setdefault("shortcuts", [])
        keys[:] = [entry for entry in keys if entry["shortcut"] != k]
        keys.append(key(k, a))

    for identifier, k, message in (
            ("similarSearchInputZone", "↓", "Search Down received → Refresh"),
            ("similarRefreshZone", "↑", "Refresh Up received → Search"),
            ("similarRefreshZone", "↓", "Refresh Down received → Grid")):
        original = next(e["action"] for e in real_nodes[identifier]["shortcuts"] if e["shortcut"] == k)
        set_key(identifier, k, mark_native(original, message))

    refresh = [mock_script("refresh-begin"), mock_script("refresh-load", True)]
    # Keep the production Return/click action shape (sync script + async script)
    # without server or Swift. In bindings mode compare direct native activation.
    refresh_action = refresh if lifecycle else action("Refresh activation received")
    set_key("similarRefreshZone", "↩", refresh_action)
    probe_nodes["similarRefresh"]["events"] = event(refresh_action)
    for identifier, target in (("similarSearchInputZone", "similarRefresh"),
                               ("similarRefreshZone", "posters"),
                               ("postersZone", "similarSearch")):
        for entry in probe_nodes[identifier]["shortcuts"]:
            if entry["shortcut"] in ("⇥", "\t", "⇧⇥", "⇧\t", "\u0019"):
                entry["action"] = action("Tab received", target)
    # Restore actual grid movement (Round 2 had replaced it with no-ops).
    # No scripts or server requests are needed for these four native functions.
    for k, direction in (("↑", "up"), ("↓", "down"), ("←", "left"), ("→", "right")):
        original = next(e["action"] for e in real_nodes["postersZone"]["shortcuts"] if e["shortcut"] == k)
        # 4.12+ routes Up through a context-aware Swift handler. This offline
        # diagnostic deliberately exercises only the native movement function.
        if isinstance(original, dict) and original.get("type") == "script":
            original = {"type": "function", "src": "posters", "args": "select" + direction}
        set_key("postersZone", k, copy.deepcopy(original))
    # Keep root key registrations; override only diagnostic controls. Cmd+R
    # deliberately remains a direct-focus control, not the production refresh.
    set_key("root", "⌘1", action("Regular screen", "search", screen(False)))
    set_key("root", "⌘2", [mock_script("begin"), mock_script("render-" + mode, True)]
            if lifecycle else action("Similar screen", "similarSearch", screen(True)))
    set_key("root", "⌘L", mock_script("focus-search") if lifecycle
            else action("Cmd+L → Similar Search", "similarSearch"))
    set_key("postersZone", "⌘L", mock_script("focus-search") if lifecycle
            else action("Cmd+L → Similar Search", "similarSearch"))
    set_key("root", "⌘R", action("Cmd+R → Refresh (direct focus)", "similarRefresh"))
    set_key("root", "⌘⇧P", {"type": "json", "src": {"pulse": {"interval": 0},
            "update": {"ids": {"status": {"text": "Pulse stopped · Cmd+L to retest"}}}}})
    probe_nodes["buildVersion"]["text"] = "Diagnostic · " + mode
    probe_nodes["keyboardLegend"]["text"] = "Cmd+2 Similar · Cmd+L Search · Cmd+R direct focus · Cmd+Shift+P stop pulse"
    probe_nodes["status"]["text"] = ("BINDINGS: Cmd+L then Down" if not lifecycle
                                    else mode.upper() + ": Cmd+2 then Cmd+L and Down")
    for n in nodes(doc):
        if n.get("type") == "script":
            assert n.get("src") == "mock" and n.get("args") in [
                ["begin"], ["render-lifecycle"], ["render-pulse"], ["refresh-begin"],
                ["refresh-load"], ["focus-search"]]
        if n.get("type") == "function":
            assert n.get("src") == "posters" and n.get("args") in ("selectup", "selectdown", "selectleft", "selectright")
    return doc

def mock_files(doc, mode):
    # Mirror the relevant production render response shape, not private data.
    # This mock deliberately has no account, executable binary or external I/O.
    by_id = index(doc["window"]["root"])
    data = copy.deepcopy(by_id["posters"]["data"])
    ids = screen(True)
    ids.update({
        "windowBackdrop": {"hidden": True}, "windowBackdropWash": {"hidden": True},
        "browseBackdropLayer": {"hidden": True},
        "hero": {"hidden": True}, "episodePanel": {"hidden": True},
        "infoPanel": {"hidden": True}, "catalogPanel": {"hidden": True},
        "sourcePanel": {"hidden": True}, "settingsPanel": {"hidden": True},
        "sourceLoading": {"hidden": True}, "shortcutOverlay": {"hidden": True},
        "searchIndicator": {"hidden": True}, "searchScopes": {"hidden": True},
        "resultsZone": {"hidden": True}, "results": {"hidden": True},
        "postersZone": {"hidden": False},
        "posters": {"hidden": False, "data": data, "focus": True, "select": "1"},
        "status": {"text": "Mock render completed · Cmd+L then Down"},
    })
    pulse = {"interval": 0}
    if mode == "pulse":
        pulse = {"src": "mock", "args": ["pulse"], "interval": 0.2, "intervalmode": "delay"}
    render = {"variables": {"activeView": "grid", "browseMode": "similar", "focusZone": "posters",
                             "contentFocus": "posters", "requestID": "synthetic", "helpOpen": "0",
                             "sourceLoadingActive": "0"},
              "update": {"relayout": True, "ids": ids}, "pulse": pulse}
    focus_search = action("Cmd+L → Similar Search", "similarSearch")["src"]
    focus_search["variables"] = {"focusZone": "similarSearch"}
    begin = {"variables": {"requestID": "synthetic"}, "pulse": {"interval": 0},
             "update": {"relayout": False, "ids": {"status": {"text": "Mock begin"}}}}
    row = copy.deepcopy(data["src"][-1])
    row["posterSubtitle.text"] = "Mock artwork pulse"
    # Modify a non-selected cell and never request focus or rewrite status.
    pulse_update = {"update": {"relayout": False, "ids": {"posters": {
        "data": {"type": "basic", "modify": {"replace": {"autoselect": False,
                 "srcmap": {row["uid"]: row}}}}}}}}
    return {"begin": begin, "render-" + mode: render, "refresh-begin": begin,
            "refresh-load": render, "focus-search": focus_search, "pulse": pulse_update}

def uid(name):
    return str(uuid5(NAMESPACE_DNS, BUNDLE + "/" + name)).upper()

def package(documents):
    meta = {"name": NAME, "bundleid": BUNDLE, "version": "1.1.1", "category": "Tools",
            "description": "Isolated native focus diagnostic; no network or account.",
            "readme": "Run aiop-probe-bindings, aiop-probe-lifecycle, aiop-probe-pulse. No production workflow changes.",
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
            folder = mode + ".alfredui/"
            z.writestr(folder + "ui.json", json.dumps(doc, ensure_ascii=False))
            if mode in ("lifecycle", "pulse"):
                # Fixed allowlisted routes, local packaged JSON only.
                mock = ZipInfo(folder + "mock")
                mock.create_system = 3
                mock.external_attr = 0o100755 << 16
                z.writestr(mock, '#!/bin/sh\ncase "$1" in\nbegin|render-lifecycle|render-pulse|refresh-begin|refresh-load|focus-search|pulse) cat "$(dirname "$0")/$1.json";;\n*) printf "{}\\n";;\nesac\n')
                for route, payload in mock_files(doc, mode).items():
                    z.writestr(folder + route + ".json", json.dumps(payload, ensure_ascii=False))
    with ZipFile(result) as z:
        assert z.testzip() is None
        assert len(z.namelist()) == len(set(z.namelist()))
        for mode in documents:
            assert mode + ".alfredui/ui.json" in z.namelist()
    return result

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    docs = {mode: make_document(mode) for mode in ("static", "transition")}
    docs.update({mode: binding_document(mode) for mode in ("bindings", "lifecycle", "pulse")})
    for mode, doc in docs.items():
        (OUT / (mode + ".json")).write_text(json.dumps(doc, ensure_ascii=False, indent=2))
    print(package(docs))
    print("Five isolated probes generated, including mock script and pulse; production package untouched.")

if __name__ == "__main__":
    main()
