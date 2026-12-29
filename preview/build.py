#!/usr/bin/env python3
"""Validate or build the standalone AIOStreams native Alfred workflow."""
import hashlib
import json
import os
import plistlib
import subprocess
import sys
from pathlib import Path
from uuid import NAMESPACE_DNS, uuid5
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from preview.ui_components import view, inline, label, button as native_button, dataview, event, shortcut, region, tab_keys
from preview.icon import workflow_icon_png

BUNDLE = "local.alfred.aiostreams-addon.preview"
PACKAGE = "AIOStreams.alfredui"
NAME = "AIOStreams Add-on"
VERSION = "2.2.3-beta.1"
HERO_RATING_SLOTS = 12
CREDIT_CELL_HEIGHT = 88
CREDIT_RAIL_HEIGHT = 110

# Shared inventory for button hints, shortcut help and binding validation.
SHORTCUT_GROUPS = (
    ("Navigation", (
        ("⌘L", "Focus search", ()), ("⌘1", "Return to search results", ()),
        ("⌘2", "Continue Watching", ("resume",)), ("⌘3", "Catalogs", ("catalogs",)),
        ("⌘4", "Favorites", ("watchlist",)), ("⌘5", "Pinned Catalogs", ("pinnedCatalogs",)),
        ("⌘↓", "Focus content", ()), ("⌘⇧↑", "Focus screen controls", ()),
        ("⌘⇧↓", "Focus footer", ()), ("⌘[", "Back / Done / Cancel", ("back", "settingsDone", "sourceCancel")),
        ("⌘⇧←", "Back (alternative)", ()), ("⌘←", "Previous page", ("previousPage", "heroPrevious")),
        ("⌘→", "Next page", ("nextPage", "heroNext")), ("⌘K", "Keyboard shortcuts", ("shortcutHelp",)),
        ("⌘⇧K", "Close shortcuts", ("shortcutDone",)),
    )),
    ("Title & Playback", (
        ("⌘I", "Details / Info", ("details", "heroMore")), ("⌘D", "Open in Desktop", ("desktop", "heroDesktop", "episodeDesktop")),
        ("⌘S", "Select source", ("sources", "heroSources", "heroEpisodeSources")),
        ("⌘P", "Play / Resume", ("heroPlay", "episodePlay")), ("⌘↑", "Seasons", ("heroSeasonBack",)),
        ("⌘⇧M", "More Like This", ("heroSimilar",)),
        ("⌘R", "Refresh current screen", ("sourceRefresh", "similarRefresh")), ("⌘⇧D", "Desktop source selector", ("sourceNative",)),
        ("⌘C", "Copy stream link (Sources) / field (Info)", ("sourceCopyLink",)),
        ("⌘⇧C", "Copy all metadata (Info)", ()),
        ("⌘⇧B", "Add / remove title from Favorites", ("watchToggle", "heroFavorite")),
        ("⌘⇧W", "Mark title watched / unwatched (Detail)", ("heroWatched",)),
        ("⌘⇧A", "More Actions", ("moreActions",)),
    )),
    ("Catalogs", (
        ("⌘F", "Focus source / catalog filter", ()), ("⌘⇧F", "Clear source filter", ("sourceFilterClear",)), ("⌥1", "All (Search / Catalogs)", ("cat-all", "searchAll")),
        ("⌥2", "Shows / Series", ("cat-series", "searchShows")), ("⌥3", "Movies", ("cat-movies", "searchMovies")),
        ("⌥4", "Collections / Profile / Filmography", ("cat-collections", "personProfile")), ("⌥5", "Other", ("cat-other",)),
        ("⌥6", "Pinned Catalogs", ("cat-favorites",)), ("⌘⇧P", "Pin / unpin selected catalog", ("catalogFavorite",)),
    )),
    ("Settings", (
        ("⌘,", "Settings", ("settingsButton",)), ("⌘⌥1", "Browse backdrop", ("settingBrowse",)),
        ("⌘⌥2", "Detail backdrop", ("settingDetail",)), ("⌘⌥3", "Metadata prefetch", ("settingPrefetch",)),
        ("⌘⌥4", "Clear metadata cache", ("clearMetadata",)), ("⌘⌥5", "Clear artwork cache", ("clearArtwork",)),
        ("⌘⌥6", "Combine movie/show search", ("settingSearch",)),
        ("⌘⌥7", "Cycle default home view", ("settingHome",)),
        ("⌘⌥8", "Show timing in footer", ("settingTimings",)),
        ("⌘⌥9", "Prioritize pinned catalogs", ("settingPinOrder",)),
        ("⌘⌥0", "Assume IMDb episode ratings", ("settingEpisodeIMDb",)),
        ("⌘⌥W", "Cycle Continue Watching limit", ("settingCWLimit",)),
        ("⌘⌥D", "Run connection diagnostics", ("diagnosticRun",)),
        ("⌘⌥C", "Copy support report", ("diagnosticCopy",)),
    )),
)
BUTTON_SHORTCUTS = {identifier: (title, key) for _, entries in SHORTCUT_GROUPS
                    for key, title, identifiers in entries for identifier in identifiers}
BUTTON_SHORTCUTS["find"] = BUTTON_SHORTCUTS["similarFind"] = ("Submit search", "↩")
# Command-C belongs to the focused content zone, not the window/search field.
ROOT_SHORTCUTS = {key for _, entries in SHORTCUT_GROUPS for key, _, _ in entries} - {"⌘C"}

def button(identifier, title, command, **props):
    name, key = BUTTON_SHORTCUTS[identifier]
    props["tooltip"] = name + " · " + key
    props.setdefault("accessibility", {"label": name})
    return native_button(identifier, title, command, **props)

def action(*args):
    if args[0] == "copy-source-link":
        return [
            {"type": "json", "src": {"update": {"relayout": False, "ids": {"status": {"text": "Resolving stream link…"}}}}},
            {"type": "script", "src": "run", "args": ["ui", *args], "async": True},
        ]
    if args[0] in ("init", "focus-content", "focus-filter", "help-toggle", "focus-zone", "window-tab", "detail-arrow", "search-down", "similar-focus", "search-focus", "collection-up", "collection-down", "collection-bottom", "secondary-nav", "info-focus", "info-selection", "copy-source-filename", "copy-info", "source-filter", "diagnostic-copy"):
        return {"type": "script", "src": "run", "args": ["ui", *args], "async": False}
    # Match Popped's short begin + asynchronous load pattern.
    return [
        {"type": "script", "src": "run", "args": ["begin", *args], "async": False},
        {"type": "script", "src": "run", "args": ["load", "{var:requestID}", *args], "async": True},
    ]

def ui():
    def focus(target):
        return {"type": "json", "variables": {"focusZone": target},
                "src": {"update": {"relayout": False, "ids": {target: {"focus": True}}}}}
    def search_focus():
        return action("search-focus", "{var:activeView}", "{var:browseMode}", "{var:sourceLoadingActive}", "{var:helpOpen}")
    # Shared ordered inventory; Swift decodes the corresponding flags. Only
    # controls whose enabled/hidden state varies need state variables.
    dynamic_controls = ("details", "desktop", "sources", "watchToggle", "personProfile",
                        "searchAll", "searchMovies", "searchShows", "catalogFavorite",
                        "sourceFilter", "sourceFilterClear", "previousPage", "nextPage", "diagnosticCopy", "heroSeasonBack")
    secondary_widths = {
        "resume": 166, "catalogs": 76, "watchlist": 32, "pinnedCatalogs": 32, "moreActions": 32,
        "details": 36, "desktop": 36, "sources": 36, "watchToggle": 36, "settingsButton": 32,
        "searchAll": 52, "searchMovies": 68, "searchShows": 64, "personProfile": 83,
        "cat-all": 113, "cat-series": 122, "cat-movies": 122, "cat-collections": 147,
        "cat-other": 116, "cat-favorites": 125, "catalogFavorite": 110,
        "sourceFilterClear": 28, "back": 55, "previousPage": 32, "nextPage": 32, "shortcutHelp": 32,
        "settingBrowse": 68, "settingDetail": 68, "settingHome": 146, "settingPinOrder": 68, "settingCWLimit": 68,
        "settingPrefetch": 68, "settingSearch": 68, "settingTimings": 68, "settingEpisodeIMDb": 68,
        "clearMetadata": 160, "clearArtwork": 160, "diagnosticRun": 100, "diagnosticCopy": 112, "settingsDone": 70,
        "heroPrevious": 32, "heroNext": 32, "heroSeasonBack": 82,
    }
    def secondary_state():
        return "|".join("{var:nav" + prop + "_" + identifier + "}" for identifier in dynamic_controls
                        for prop in ("Hidden", "Disabled"))
    def secondary_nav(origin, direction):
        state = secondary_state()
        return action("secondary-nav", "{var:activeView}", "{var:browseMode}", origin, direction,
                      "{var:contentFocus}", "{var:sourceLoadingActive}", "{var:helpOpen}",
                      state, "{var:canPrevious}", "{var:canNext}", "{var:navFooterReturn}")
    def secondary_scope(control):
        identifier = control["id"]
        size = control.get("constraints", {}).get("size", {})
        constraint = dict(control.get("constraints", {}))
        constraint["size"] = {"width": size.get("width", secondary_widths[identifier]),
                              "height": size.get("height", 26)}
        child = {**control, "constraints": {"size": constraint["size"]}}
        # The scope collapses with its native child; emit mirrors later
        # visibility changes. Never replace live shortcut arrays.
        return view("stack", [child], id=identifier + "SecondaryZone",
                    hidden=control.get("hidden", False), constraints=constraint,
                    shortcuts=[*[shortcut(k, secondary_nav(identifier, d)) for k, d in
                                 (("↑", "up"), ("↓", "down"), ("←", "left"), ("→", "right"))],
                               shortcut("↩", control["events"][0]["action"])])
    def add_secondary_scopes(node):
        # Traverse actual layout components only, not DataView cell templates.
        if node.get("type") == "button" and node.get("id") in secondary_widths:
            return secondary_scope(node)
        if "components" in node:
            node["components"] = [add_secondary_scopes(child) for child in node["components"]]
        return node
    def tab_focus(target, backwards=False):
        return tab_keys(focus(target), backwards=backwards)
    def tab_content(backwards=False):
        return tab_keys(action("focus-zone", "{var:activeView}|{var:contentFocus}|{var:sourceLoadingActive}|{var:helpOpen}|{var:infoCastFirst}|{var:infoCrewFirst}|{var:infoFieldFirst}|{var:infoFieldSelected}"), backwards=backwards)
    def disarm():
        return {"type": "json", "variables": {"clickArm": "", "clickBefore": ""}, "src": {}}
    def move(target, direction):
        steps = [disarm(), {"type": "json", "variables": {"focusZone": target}, "src": {}},
                 {"type": "function", "src": target, "args": "select" + direction}]
        # Deliberate keyboard selection counts as focus in detail screens.
        # Do not arm in changed: mouse selection also fires that event.
        if target in ("seasonGrid", "heroRows"):
            steps.append({"type": "json", "variables": {
                "clickArm": target + "|{value:" + target + ".selected.uid}"
            }, "src": {}})
        return steps
    boundary_collections = ("posters", "results", "catalogRows", "sourceRows")
    def bottom_action(target):
        return action("collection-bottom", "{var:activeView}", target,
                      "{value:" + target + ".selected.uid}", "{var:navBottom_" + target + "}",
                      "{var:sourceLoadingActive}", "{var:helpOpen}",
                      "{var:navDisabled_heroSeasonBack}", "{var:canPrevious}", "{var:canNext}")
    def collection_down(target, origin):
        return action("collection-down", "{var:activeView}", target, "{var:navTop_" + target + "}",
                      "{var:sourceLoadingActive}", "{var:helpOpen}", origin, "{var:browseMode}")
    def keys(target, activate, grid=False):
        # Boundary UIDs are published from the actual visible rows.
        up = action("collection-up", "{var:activeView}", "{var:browseMode}", target,
                    "{value:" + target + ".selected.uid}", "{var:navTop_" + target + "}",
                    "{var:sourceLoadingActive}", "{var:helpOpen}") if target in boundary_collections else move(target, "up")
        down = bottom_action(target) if target in (*boundary_collections, "heroRows", "seasonGrid") else move(target, "down")
        return [shortcut("↑", up), shortcut("↓", down),
                *([shortcut("←", move(target, "left")), shortcut("→", move(target, "right"))] if grid else []),
                shortcut("↩", activate), shortcut("⌘L", search_focus() if target == "posters" else focus("search")),
                *(tab_keys(search_focus()) if target == "posters" else tab_focus({"catalogRows": "catalogFilter", "sourceRows": "sourceFilter",
                            "heroRows": "episodePlay", "seasonGrid": "heroMore"}.get(target, "search"))),
                *(tab_keys(search_focus(), backwards=True) if target == "posters" else tab_focus({"catalogRows": "catalogFilter", "sourceRows": "sourceNative",
                            "heroRows": "search", "seasonGrid": "search"}.get(target, "search"), backwards=True))]
    # Native actioned, one activation handler only. Remember clicked UID
    # independently of selection-change ordering and mouse hover.
    click_selection = {"selection": {"allowempty": False, "hover": False}}
    def native_activation(target, activate, changed=None):
        uid = "{value:" + target + ".selected.uid}"
        snapshot = {"type": "json", "variables": {"clickBefore": "{var:clickArm}"}, "src": {}}
        remember = {"type": "json", "variables": {"clickArm": target + "|" + uid, "focusZone": target}, "src": {}}
        dispatch = {"type": "script", "src": "run", "async": True,
                    "args": ["focused-click", "{var:requestID}", "{var:clickBefore}",
                             target, uid, *activate[1]["args"][2:]]}
        steps = [snapshot, remember, dispatch]
        if target in ("posters", "heroRows"):
            # A confirmed mouse activation uses the same immediate loading UI as Return.
            prepare = {**dispatch, "async": False, "args": ["focused-prepare", *dispatch["args"][1:]]}
            load = {"type": "script", "src": "run", "async": True,
                    "args": ["focused-load", "{var:requestID}", "{var:focusedReady}", *activate[1]["args"][2:]]}
            steps = [snapshot, remember, prepare, load]
        return ([event("changed", changed)] if changed else []) + [event("actioned", steps)]
    def sized(component, height, width=None):
        size = {"height": height}
        if width is not None:
            size["width"] = width
        return {**component, "constraints": {"size": size}}
    def icon_button(identifier, title, symbol, command, **props):
        # Alfred overlays button image and text. Use one or the other.
        if identifier in ("details", "desktop", "sources", "settingsButton", "watchlist", "watchToggle", "pinnedCatalogs", "find", "heroFavorite", "heroWatched"):
            return button(identifier, "", command,
                          image={"type": "symbol", "src": symbol, "size": {"width": 16}},
                          constraints={"size": {"width": secondary_widths.get(identifier, 36), "height": 28}},
                          accessibility={"label": title}, **props)
        return button(identifier, title, command, accessibility={"label": title}, **props)
    def picture_frame(frame_id, image_id, width, height, placeholder=None, badge=None):
        components = []
        if placeholder:
            components.append(placeholder)
        components.append({"type": "imageview", "id": image_id, "resize": "fit", "cornerradius": 6,
                           "constraints": {"position": "centre", "size": {"width": width, "height": height}}})
        if badge:
            components.append(view("stack", [
                label(badge + "Text", size=11, weight="semibold", colour="#FFFFFF", textalign="centre"),
                label(badge + "Clock", "◷", size=15, weight="semibold", colour="#FFFFFF", textalign="centre", hidden=True)
            ], id=badge, hidden=True, background="#6548BF", cornerradius=10,
                constraints={"position": "topright", "size": {"width": 29, "height": 20},
                             "insets": {"top": 5, "right": 5}}))
        return view("stack", components, id=frame_id, cornerradius=8, cliptobounds=True,
                    constraints={"position": "centre", "size": {"width": width + 6, "height": height + 6}})
    def compact_focus(data, row_id, frame_id):
        data["cell"]["init"][frame_id + ".background"] = None
        data["cell"]["selected"][row_id + ".background"] = None
        data["cell"]["selected"][frame_id + ".background"] = {"light": "#292929", "dark": "#F0F0F0"}
    def rating_slot(index):
        key = f"rating{index}"
        return inline("horizontal", [
            {"type": "imageview", "id": key + "Icon", "resize": "fit", "hidden": True,
             "constraints": {"size": {"width": 25, "height": 15}}},
            label(key + "Value", size=12, weight="medium", colour="#FFFFFF")
        ], id=key, hidden=True, spacing=3)
    def back_action():
        return action("navigate-back", "{var:activeView}", "{var:heroID}", "{var:browseMode}", "{var:browseKey}", "{var:browseOffset}", "{var:heroOriginID}", "{var:catalogGroup}", "{var:catalogTerm}", "{var:heroSeasonID}", "{var:heroOffset}", "{var:sourceReturn}", "{var:sourceOriginID}", "{var:settingsOriginView}", "{var:settingsOriginUID}", "{var:sourceKind}", "{var:sourceResume}", "{var:sourceTitle}", "{var:contentFocus}", "{var:sourceLoadingActive}", "{var:personProfileReturn}")
    def page_key(direction):
        allowed = "canPrevious" if direction == "previous" else "canNext"
        return {"type": "script", "src": "run", "async": True,
                "args": ["page-key", "{var:requestID}", direction, "{var:activeView}", "{var:" + allowed + "}",
                         "{var:browseMode}", "{var:browseKey}", "{var:browseOffset}", "{var:browsePageSize}",
                         "{var:heroID}", "{var:heroSeasonID}|{var:heroOffset}", "{var:heroOriginID}"]}
    def selection(target):
        return tuple("{value:" + target + ".selected." + field + "}" for field in ("itemID", "kind", "resume", "version"))
    selected = selection("results")
    poster_selected = selection("posters")
    hero_selected = tuple("{value:heroRows.selected." + field + "}" for field in ("itemID", "kind", "resume"))
    source_selected = selection("sourceRows")
    def context_key(key):
        return action("context-key", key, "{var:activeView}",
                      *selected, "{value:results.selected.sourceContext}",
                      *poster_selected, "{value:posters.selected.sourceContext}",
                      *hero_selected, "{value:sourceRows.selected.version}", "{value:heroRows.selected.sourceContext}",
                      "{var:heroTargetID}", "{var:heroTargetKind}", "{var:heroResume}", "{var:heroSourceTitle}",
                      "{var:heroID}", "{var:heroKind}",
                      *source_selected[:3], "{var:heroOriginID}", "{var:heroSeasonID}", "{var:browseMode}")
    info_action = context_key("info")
    poster_activate = action("browse-open", *poster_selected, "{var:browseMode}", "{value:posters.selected.sourceContext}")
    def dispatch(command):
        return action("dispatch", command, "{var:activeView}", *selected, *poster_selected,
                      "{value:results.selected.sourceContext}", "{value:posters.selected.sourceContext}")
    def page(direction):
        return action("page", direction, "{var:browseMode}|{var:browseKey}", "{var:browseOffset}", "{var:browsePageSize}")
    # Native textfield actioned handles Return, including text composition.
    # Immediate JSON feedback does not wait for a helper or network request.
    def search_action(mode, *args, similar=False):
        return [
            {"type": "json", "src": {"pulse": {"interval": 0},
                "update": {"relayout": True, "ids": {
                    "heading": {"hidden": True},
                    "searchIndicator": {"hidden": False},
                    "searchIndicatorText": {"text": "Searching…" if mode == "submit" else "Opening search results…"},
                    "status": {"text": "Searching…" if mode == "submit" else "Opening search results…"}}}}},
            {"type": "script", "src": "run", "args": ["search-action-similar" if similar else "search-action", mode, *args], "async": True}
        ]
    submit_search = search_action("submit", "{value:search.text}")
    return_search = search_action("return", "{var:lastSearchKey}", "{var:lastSearchOffset}")
    search = {
        "type": "textfield", "id": "search", "focus": True,
        "placeholder": "Search movies and series…",
        "font": {"size": 15}, "events": [event("actioned", search_action("submit", "{value:self.text}"))],
        "constraints": {"size": {"height": 36}}
    }
    # Separate, statically declared Search responder for Similar only. Never
    # mutate a live view's shortcuts or hide the focusable child itself.
    similar_search = {**search, "id": "similarSearch", "focus": False,
        "events": [event("actioned", search_action("submit", "{value:self.text}", similar=True))]}
    similar_find = button("similarFind", "", search_action("submit", "{value:similarSearch.text}", similar=True),
                          image={"type": "symbol", "src": "magnifyingglass", "size": {"width": 16}})
    settings_action = action("settings", "{var:activeView}", "{value:posters.selected.uid}", "{value:results.selected.uid}", "{value:heroRows.selected.uid}", "{var:seasonRailSelected}", "{value:catalogRows.selected.uid}", "{value:sourceRows.selected.uid}")
    watch_toggle = action("watch-toggle", "{var:activeView}", "{value:posters.selected.itemID}", "{value:posters.selected.kind}",
                          "{value:results.selected.itemID}", "{value:results.selected.kind}", "{var:heroID}", "{var:heroKind}",
                          "{var:browseMode}", "{var:browseKey}", "{var:browseOffset}", "{var:sourceLoadingActive}", "{var:helpOpen}")
    def title_state(kind, flag):
        return action("title-state", "{var:activeView}", "{var:heroID}", "{var:heroKind}", kind,
                      flag, "{var:seasonRailSelected}", "{var:heroOffset}",
                      "{var:sourceLoadingActive}", "{var:helpOpen}")
    title_favorite = title_state("favorite", "{var:heroMenuFavorite}")
    title_watched = title_state("watched", "{var:heroMenuWatched}")
    # PoC: one shared popup anchor. Capture selection in the synchronous
    # menu-open script; action routes contain the captured IDs, not live getters.
    def menu_open(probe=""):
        return {"type": "script", "src": "run", "async": False, "args": [
            "ui", "menu-open", "{var:requestID}", probe, "{var:activeView}",
            "{var:sourceLoadingActive}", "{var:helpOpen}", "{var:browseMode}", "{var:browseKey}", "{var:browseOffset}",
            *poster_selected, "{value:posters.selected.sourceContext}", *selected, "{value:results.selected.sourceContext}",
            "{value:heroRows.selected.itemID}", "{value:heroRows.selected.kind}", "{value:heroRows.selected.resume}", "{value:heroRows.selected.sourceContext}",
            "{var:heroID}", "{var:heroKind}", "{var:heroOffset}", "{var:heroTargetID}", "{var:heroTargetKind}", "{var:heroResume}", "{var:heroSourceTitle}",
            "{value:catalogRows.selected.uid}", "{value:catalogRows.selected.catalogName}", "{var:catalogGroup}", "{var:catalogTerm}",
            "{var:seasonRailSelected}", "{var:heroSeasonID}",
            "{value:posters.selected.menuWatched}", "{value:posters.selected.menuFavorite}",
            "{value:results.selected.menuWatched}", "{value:results.selected.menuFavorite}",
            "{value:heroRows.selected.menuWatched}", "{var:heroMenuFavorite}",
            "{value:catalogRows.selected.menuPinned}", "{var:heroMenuWatched}", "{var:heroTargetWatched}"]}
    more_actions = menu_open()
    def cell_context_menu(collection):
        target = collection["id"]
        root = collection["cell"]["root"]
        args = list(menu_open()["args"])[:-1]  # Root target watch flag is not a cell field.
        args[1] = "menu-cell-open"
        args[3] = target
        fields = {
            "posters": (10, ("itemID", "kind", "resume", "version", "sourceContext")),
            "results": (15, ("itemID", "kind", "resume", "version", "sourceContext")),
            "heroRows": (20, ("itemID", "kind", "resume", "sourceContext")),
            "seasonGrid": (35, ("itemID",)),
            "catalogRows": (31, ("uid", "catalogName")),
        }
        start, names = fields[target]
        args[start:start + len(names)] = ["{data:" + name + "}" for name in names]
        state_fields = {"posters": (37, ("menuWatched", "menuFavorite")),
                        "results": (39, ("menuWatched", "menuFavorite")),
                        "heroRows": (41, ("menuWatched",)),
                        "catalogRows": (43, ("menuPinned",))}
        if target in state_fields:
            state_index, state_names = state_fields[target]
            args[state_index:state_index + len(state_names)] = ["{data:" + name + "}" for name in state_names]
        args += ["{data:uid}", "{value:" + target + ".selected.uid}"]
        fallback = [{"text": "More Actions…", "action": {"type": "script", "src": "run", "async": False, "args": args}}]
        root["menu"] = fallback
        collection["cell"]["init"][root["id"] + ".menu"] = fallback
    toolbar = inline("horizontal", [
        icon_button("resume", "Continue Watching", "play.circle", action("resume")),
        icon_button("catalogs", "Catalogs", "square.grid.2x2", action("catalogs", "")),
        icon_button("watchlist", "Favorites", "heart", action("watchlist")),
        icon_button("pinnedCatalogs", "Pinned Catalogs", "pin", action("catalogs", "", "favorites")),
        button("moreActions", "", more_actions, image={"type": "symbol", "src": "ellipsis.circle", "size": {"width": 16}}, constraints={"size": {"width": 32, "height": 28}}),
        icon_button("settingsButton", "Settings", "gearshape", settings_action)
    ], id="navigationToolbar", spacing=5, constraints={"size": {"height": 30}})
    # Keep legacy action IDs for runtime compatibility outside the visible row.
    migrated_header = view("stack", [
        icon_button("details", "Details", "info.circle", dispatch("hero"), hidden=True),
        icon_button("desktop", "Desktop", "display", dispatch("details"), hidden=True),
        icon_button("sources", "Sources", "list.bullet.rectangle", dispatch("sources"), hidden=True),
        icon_button("watchToggle", "Add / remove Favorites", "plusminus.circle", watch_toggle, hidden=True)
    ], id="migratedHeaderControls", hidden=True)
    row = view("border", [
        region(label("rowTitle", size=14, weight="semibold"), "top", {"height": 24}),
        region(label("rowSubtitle", size=12, secondary=True), "centre")
    ], id="resultRow", padding=8, cornerradius=7)
    list_activate = action("browse-open", *selected, "{var:browseMode}", "{value:results.selected.sourceContext}", "list")
    results = dataview("results", row, 58, events=native_activation("results", list_activate), behaviour=click_selection,
                       constraints={"size": {"height": 405}}, accessibility={"label": "Media results"})
    cell_context_menu(results)
    results_zone = view("stack", [results], id="resultsZone",
                        shortcuts=keys("results", list_activate))
    poster = view("border", [
        region(view("stack", [picture_frame("posterFrame", "posterImage", 120, 180, {
            "type": "imageview", "id": "posterPlaceholder", "resize": "centre",
            "image": {"type": "symbol", "src": "film", "size": {"width": 32}}
        }, badge="posterCount")]),
               "top", {"height": 186}),
        region(inline("vertical", [label("posterTitle", size=12, weight="semibold"),
                                    label("posterSubtitle", size=10, secondary=True)], spacing=1), "centre")
    ], id="posterRow", padding=3, cornerradius=8)
    prefetch_selection = {"type": "json", "variables": {
        "prefetchID": "{value:posters.selected.itemID}",
        "prefetchKind": "{value:posters.selected.kind}",
        "browseBackdropPath": "{value:posters.selected.browseBackdropPath}"},
        "src": {"update": {"relayout": False, "ids": {
            "browseBackdrop": {"image": {"type": "file", "src": "{var:browseBackdropPath}"}}
        }}}}
    posters = dataview("posters", poster, 220, cols=6, spacing=5, hidden=True,
                       events=native_activation("posters", poster_activate, changed=prefetch_selection), behaviour=click_selection,
                       constraints={"size": {"height": 445}}, accessibility={"label": "Media poster grid"})
    cell_context_menu(posters)
    compact_focus(posters, "posterRow", "posterFrame")
    posters["cell"]["init"].update({"posterCount.hidden": True, "posterCountText.text": "", "posterCountText.hidden": False, "posterCountClock.hidden": True})
    posters_zone = view("stack", [posters], id="postersZone", hidden=True,
                        shortcuts=keys("posters", poster_activate, grid=True))
    hero_image = {"type": "imageview", "id": "heroImage", "resize": "fit", "cornerradius": 7,
                  "constraints": {"position": "centre", "size": {"width": 120, "height": 180}}}
    def arrow_action_row(controls, widths, *, episode=False):
        names = [control["id"] for control in controls]
        rows = []
        for index, control in enumerate(controls):
            identifier = names[index]
            # Scope each arrow to the actual button, not a stale focus variable.
            arrows = [shortcut("↑", focus("heroRows" if episode else "search")),
                      shortcut("↓", action("detail-arrow", "{var:activeView}", identifier, "down", "{var:heroTargetKind}"))]
            if index > 0:
                arrows.append(shortcut("←", action("detail-arrow", "{var:activeView}", identifier, "left", "{var:heroTargetKind}")))
            elif episode:
                arrows.append(shortcut("←", focus("heroRows")))
            if index + 1 < len(names):
                arrows.append(shortcut("→", action("detail-arrow", "{var:activeView}", identifier, "right", "{var:heroTargetKind}")))
            if identifier in ("heroSimilar", "heroFavorite", "heroWatched", "heroMore"):
                # Native focus alone does not reliably deliver Return to this button.
                arrows.append(shortcut("↩", control["events"][0]["action"]))
            # Keep the original buttons and action events; only add a shortcut scope.
            rows.append(view("stack", [control], id=identifier + "ArrowZone", shortcuts=arrows,
                             hidden=control.get("hidden", False), constraints={"size": {"width": widths[index], "height": 30 if episode else 28}}))
        return rows
    similar_action = action("similar-open", "{var:activeView}", "{var:heroID}", "{var:heroKind}",
                            "{var:heroOriginID}", "{var:seasonRailSelected}", "{var:heroOffset}",
                            "{var:browseMode}", "{var:browseKey}", "{var:browseOffset}",
                            "{var:sourceLoadingActive}", "{var:helpOpen}", "{var:heroName}")
    # Resolve the shared shortcut before beginning either existing refresh route.
    refresh_context = action("refresh-context", "{var:activeView}", "{var:browseMode}", "{var:browseKey}",
                             "{var:browseOffset}", "{value:posters.selected.uid}",
                             "{var:sourceLoadingActive}", "{var:helpOpen}",
                             "{var:sourceOriginID}", "{var:sourceKind}", "{var:sourceResume}",
                             "{var:sourceReturn}", "{var:sourceTitle}", "{value:sourceRows.selected.uid}", "{var:sourceFilterTerm}",
                              "{value:results.selected.uid}", "{var:heroID}", "{var:heroOriginID}",
                              "{var:heroSeasonID}", "{var:heroOffset}", "{var:seasonRailSelected}",
                              "{value:heroRows.selected.uid}", "{var:catalogGroup}", "{var:catalogTerm}",
                              "{value:catalogRows.selected.uid}", "{var:personProfileReturn}", "{var:personProfileOffset}",
                              "{var:personProfileSelection}", "{var:focusZone}", "{value:infoRows.selected.uid}",
                              "{value:castRows.selected.uid}", "{value:crewRows.selected.uid}")
    similar_refresh = refresh_context
    # Same native button + single shortcut scope pattern as the accepted hero actions.
    similar_refresh_row = button("similarRefresh", "Refresh", similar_refresh, bordered=True,
                                 constraints={"size": {"width": 100, "height": 24}})
    # Keep the original single Alpha.4.3 Search shortcut on its regular scope.
    search_down = action("search-down", "{var:heroTargetKind}",
                         "{var:activeView}|{var:contentFocus}|{var:sourceLoadingActive}|{var:helpOpen}|{var:infoCastFirst}|{var:infoCrewFirst}|{var:infoFieldFirst}|{var:infoFieldSelected}")
    # Literal targets as in the accepted probe. Only the containing scope is
    # toggled; the native button and its shortcuts are constructed together.
    native_refresh_down = collection_down("posters", "similarRefresh")
    hero_buttons = inline("horizontal", arrow_action_row([
        icon_button("heroPlay", "Play", "play.fill", action("smart-resume", "{var:heroTargetID}", "{var:heroTargetKind}", "{var:heroResume}", "", "{var:activeView}", "{var:heroSourceTitle}"),
                    constraints={"size": {"width": 190, "height": 28}}),
        icon_button("heroSources", "Sources", "list.bullet.rectangle", action("sources", "{var:heroTargetID}", "{var:heroTargetKind}", "{var:heroResume}", "", "{var:activeView}", "{var:heroSourceTitle}"), hidden=True),
        icon_button("heroDesktop", "Desktop", "display", action("details", "{var:heroID}", "{var:heroKind}", "{var:heroResume}", ""), hidden=True),
        icon_button("heroFavorite", "Favorites", "heart", title_favorite),
        icon_button("heroWatched", "Watch state", "checkmark.circle", title_watched),
        icon_button("heroMore", "Info", "info.circle", info_action),
        icon_button("heroSimilar", "More Like This", "square.stack", similar_action)
    ], [190, 1, 1, 36, 36, 50, 130]), spacing=6)
    hero_text = inline("vertical", [
        sized(view("stack", [
            label("heroTitle", size=24, weight="bold", colour="#FFFFFF",
                  constraints={"position": "left", "stretch": "horizontal"}),
            {"type": "imageview", "id": "heroLogo", "resize": "fit", "hidden": True,
             "constraints": {"position": "left", "size": {"width": 224, "height": 48}}}
        ]), 48),
        sized(label("heroFacts", size=12, colour="#E6E6E6"), 17),
        sized(view("border", [region(inline("horizontal", [*[rating_slot(i) for i in range(HERO_RATING_SLOTS)],
                                     label("ratingOverflow", size=11, colour="#E6E6E6", hidden=True)],
                     id="heroScores", spacing=6), "left")]), 19),
        sized(label("heroGenres", size=12, colour="#E6E6E6"), 16),
        sized(label("heroOverview", size=12, colour="#FFFFFF", linebreak="wordwrap"), 48),
    ], spacing=2)
    hero_header = view("stack", [
        {"type": "imageview", "id": "heroBackdrop", "resize": "fill", "hidden": True},
        view("stack", [], id="heroBackdropWash", background="#000000B5", hidden=True),
        view("border", [
            region(view("stack", [hero_image]), "left", {"width": 120}, right=14),
            region(view("border", [
                region(hero_text, "centre"),
                region(view("border", [region(hero_buttons, "left")]), "bottom", {"height": 28})
            ]), "centre")
        ], padding=10)
    ], id="heroHeader", background="#24242B", cornerradius=10, cliptobounds=True)
    # Selection updates preview locally. A guarded click or Return plays.
    ep_fields = ("previewTitle", "previewFacts", "previewOverview",
                 "previewImage", "previewPlay")
    episode_changed = {"type": "json",
        "variables": {field: "{value:heroRows.selected." + field + "}" for field in ep_fields},
        "src": {"update": {"relayout": False, "ids": {
            "episodeTitle": {"text": "{var:previewTitle}"},
            "episodeFacts": {"text": "{var:previewFacts}"},
            "episodeOverview": {"text": "{var:previewOverview}"},
            "episodeImage": {"image": {"type": "file", "src": "{var:previewImage}"}},
            "episodePlay": {"text": "{var:previewPlay}"}
        }}}}
    hero_row = view("border", [
        region(inline("vertical", [
            sized(label("heroRowTick", size=14, weight="semibold", colour="#B39AFA", textalign="right"), 18),
            # Fixed slots: 24pt logo + 5pt gap + 27pt score. The text starts
            # at the same x coordinate regardless of its intrinsic width.
            # Keep the generic star label independently right-aligned.
            sized(view("border", [region(view("stack", [
                view("border", [
                    region(view("stack", [
                        {"type": "imageview", "id": "heroRowRatingIcon", "resize": "fit", "hidden": True,
                         "constraints": {"position": "centre", "size": {"width": 24, "height": 13}}}
                    ], id="heroRowRatingIconSlot"), "left", {"width": 24}),
                    region(label("heroRowIMDbValue", size=11, weight="medium", secondary=True,
                                 textalign="left"), "right", {"width": 27})
                ], id="heroRowIMDbGroup"),
                label("heroRowRating", size=11, weight="medium", secondary=True, textalign="right",
                      constraints={"position": "centre", "stretch": "horizontal"})
            ], id="heroRowRatingGroup"), "right", {"width": 56})]), 14)
        ], spacing=1), "right", {"width": 64}, left=6),
        region(inline("vertical", [
            sized(label("heroRowTitle", size=13, weight="semibold"), 17),
            sized(label("heroRowSubtitle", size=11, secondary=True), 12),
            sized({"type": "progress", "id": "heroRowProgress", "style": "linear",
                   "progress": 0.0, "thickness": 4, "colour": "#A176EF",
                   "background": "#626269", "hidden": True}, 4)
        ], spacing=1), "centre")
    ], id="heroRow", padding=4, cornerradius=6)
    hero_activate = action("hero-row", "{var:heroID}", *hero_selected, "{value:heroRows.selected.sourceContext}")
    hero_rows = dataview("heroRows", hero_row, 44, spacing=2,
                         events=native_activation("heroRows", hero_activate, episode_changed), behaviour=click_selection,
                         accessibility={"label": "Episodes. Click to select; click the focused episode or press Return to play."})
    cell_context_menu(hero_rows)
    hero_rows_zone = view("stack", [hero_rows], id="heroRowsZone",
                          shortcuts=[k for k in keys("heroRows", hero_activate) if k["shortcut"] not in ("⇥", "\t", "⇧⇥", "⇧\t")] + [shortcut("←", focus("search")), shortcut("→", focus("episodePlay"))])
    # At the 900pt default window the right pane is ~490 x 276pt.
    # Let imageview fill the allocated region, not a fixed 370pt inner box.
    episode_art = view("stack", [
        {"type": "imageview", "id": "episodeImage", "resize": "fit", "cornerradius": 8}
    ], background="#19191D", cornerradius=8, cliptobounds=True)
    episode_controls = inline("horizontal", arrow_action_row([
        button("episodePlay", "Play", hero_activate, tooltip="⌘P", constraints={"size": {"width": 190, "height": 30}}),
        button("heroEpisodeSources", "Sources", action("sources", *hero_selected, "", "episode", "{value:heroRows.selected.sourceContext}"), tooltip="⌘S", hidden=True),
        button("episodeDesktop", "Desktop", action("details", *hero_selected, ""), tooltip="⌘D", hidden=True)
    ], [190, 75, 75], episode=True), spacing=7)
    # Border supports one component per region. Keep title and facts in a
    # sequential vertical header, not several competing top regions.
    episode_detail_header = inline("vertical", [
        sized(label("episodeTitle", "Select an episode", size=18, weight="semibold"), 23),
        sized(label("episodeFacts", size=11, secondary=True), 17)
    ], spacing=2)
    episode_copy = view("border", [
        region(episode_detail_header, "top", {"height": 42}, bottom=4),
        region(view("border", [region(episode_controls, "left")]), "bottom", {"height": 32}),
        region(view("stack", [
            {"type": "textarea", "id": "episodeOverview", "editable": False, "selectable": True,
             "background": None, "font": {"size": 12},
             "behaviour": {"mode": "replace", "scroll": "start"},
             "textinsets": {"horizontal": 1, "vertical": 1}, "autoadjustcontentinsets": False,
             "accessibility": {"label": "Episode synopsis. Scroll to read the full description."}}
        ], id="episodeSynopsisZone", shortcuts=[
            shortcut("←", focus("heroRows")), shortcut("⇥", focus("search")),
            shortcut("⇧⇥", focus("episodePlay"))]), "centre", bottom=4)
    ], padding=3)
    episode_panel = view("border", [
        region(view("border", [
            region(label("episodeListHeading", size=12, secondary=True), "top", {"height": 22}),
            region(inline("horizontal", [
                button("heroSeasonBack", "‹ Seasons", action("hero-seasons", "{var:heroOriginID}", "{var:heroSeasonID}"), tooltip="⌘↑"),
                button("heroPrevious", "‹", page_key("previous"), tooltip="Previous episode page", hidden=True, enabled=False),
                button("heroNext", "›", page_key("next"), tooltip="Next episode page", hidden=True, enabled=False)
            ], spacing=5), "bottom", {"height": 28}, top=5),
            region(hero_rows_zone, "centre")
        ]), "left", {"width": 366}, right=12),
        region(view("border", [
            region(episode_art, "top", {"height": 276}, bottom=6),
            region(episode_copy, "centre")
        ]), "centre")
    ], id="episodePanel", hidden=True, shortcuts=[shortcut("⌘L", focus("search"))])
    # Horizontal native-hosted WebKit rail; no remote content or player.
    rail_args = ["{value:seasonGrid.src}", "{var:requestID}", "{var:activeView}",
                 "{var:seasonRailToken}", "{var:seasonRailIDs}", "{var:heroID}",
                 "{var:heroTargetID}", "{var:sourceLoadingActive}", "{var:helpOpen}"]
    season_grid = {"type": "webkitview", "id": "seasonGrid", "hidden": True,
                   "text": "", "openlinksexternally": False, "accessibility": {"label": "Seasons"},
                   "constraints": {"size": {"height": 195}},
                   "events": [event("changed", [
                       {"type": "script", "src": "run", "args": ["ui", "season-rail-event", *rail_args], "async": False},
                       {"type": "script", "src": "run", "args": ["season-rail-open", *rail_args], "async": True}
                   ])]}
    season_zone = view("stack", [season_grid], id="seasonZone", hidden=True,
                       shortcuts=[shortcut("↑", action("detail-arrow", "{var:activeView}", "seasonGrid", "up", "{var:heroTargetKind}")),
                                  shortcut("↓", focus("back")), shortcut("⌘L", focus("search"))])
    movie_summary = inline("vertical", [
        sized(label("movieTagline", size=15, weight="semibold", linebreak="wordwrap"), 30),
        label("movieCreditsHeading", "Cast", size=12, secondary=True),
        sized(label("movieCredits", size=13, linebreak="wordwrap"), 25),
        label("movieStudioHeading", "Production", size=12, secondary=True),
        sized(label("movieStudio", size=13, linebreak="wordwrap"), 25),
        label("movieRelease", size=12, secondary=True)
    ], id="movieSummary", hidden=True, spacing=3, padding=8)
    hero_content = view("stack", [season_zone,
                                     {**movie_summary, "constraints": {"position": "top", "stretch": "horizontal", "size": {"height": 158}}}])
    hero_panel = view("border", [
        region(hero_header, "top", {"height": 205}, bottom=5),
        region(view("border", [
            region(label("heroSection", "Seasons", size=14, weight="semibold"), "top", {"height": 24}),
            region(hero_content, "centre")
        ]), "centre")
    ], id="hero", hidden=True)
    def info_focus(origin, direction):
        return action("info-focus", "|".join(("{var:activeView}", origin, direction,
                      "{var:infoCastFirst}", "{var:infoCrewFirst}", "{var:infoFieldFirst}",
                      "{value:infoRows.selected.uid}", "{var:infoFieldLast}", "{var:infoFieldSelected}")))
    def credit_section(prefix, title):
        target = prefix + "Rows"
        activate = action("person-open", "{var:activeView}", "{value:" + target + ".selected.personID}",
                          "{value:" + target + ".selected.personName}", "{var:heroID}", "{var:heroOriginID}",
                          "{var:browseMode}", "{var:browseKey}", "{var:browseOffset}")
        cell = view("border", [
            region(view("stack", [
              view("stack", [
                {"type": "imageview", "id": prefix + "Placeholder", "resize": "centre",
                 "image": {"type": "symbol", "src": "person.crop.circle", "size": {"width": 38}}},
                {"type": "imageview", "id": prefix + "Photo", "resize": "fill", "hidden": True}
              ], cornerradius=25, cliptobounds=True,
                 constraints={"position": "centre", "size": {"width": 50, "height": 50}})
            ]), "top", {"height": 52}),
            region(label(prefix + "Role", size=10, secondary=True, textalign="centre"), "bottom", {"height": 15}),
            region(label(prefix + "Name", size=11, weight="semibold", textalign="centre"), "centre")
        ], id=prefix + "Cell", padding=2, cornerradius=5)
        rows = dataview(target, cell, CREDIT_CELL_HEIGHT, cols=8, spacing=3, events=[event("actioned", activate)],
                        behaviour={"selection": {"allowempty": True, "hover": False}},
                        accessibility={"label": title + " — open person profile"})
        rows["cell"]["init"].update({prefix + "Photo.hidden": True, prefix + "Placeholder.hidden": False})
        zone = view("stack", [rows], id=prefix + "Zone", shortcuts=[
            shortcut("←", move(target, "left")), shortcut("→", move(target, "right")),
            shortcut("↩", activate), shortcut("↑", info_focus(target, "up")),
            shortcut("↓", info_focus(target, "down"))])
        return view("border", [
            region(label(prefix + "Heading", title, size=13, weight="semibold"), "top", {"height": 18}, bottom=2),
            region(zone, "centre")
        ], id=prefix + "Section", hidden=True)
    cast_section = credit_section("cast", "Cast")
    crew_section = credit_section("crew", "Crew")
    profile_activate = action("profile-filmography", "{var:activeView}", "{var:personProfileReturn}", "{var:personProfileOffset}", "{var:personProfileSelection}")
    profile_cell = view("border", [
        region(view("stack", [
          view("stack", [
            {"type": "imageview", "id": "profilePlaceholder", "resize": "centre",
             "image": {"type": "symbol", "src": "person.crop.circle", "size": {"width": 42}}},
            {"type": "imageview", "id": "profilePhoto", "resize": "fill", "hidden": True}
          ], cornerradius=28, cliptobounds=True, constraints={"position": "centre", "size": {"width": 56, "height": 56}})
        ]), "left", {"width": 68}, right=10),
        region(inline("vertical", [
            sized(label("profileName", size=20, weight="semibold"), 26),
            label("profileFacts", size=12, secondary=True, linebreak="wordwrap")
        ], spacing=3), "centre"),
        region(label("profileRowHint", "Filmography ›", size=12, secondary=True, textalign="right"), "right", {"width": 100}, left=8)
    ], id="profilePortraitCell", cornerradius=8, padding=4)
    profile_portrait = dataview("profilePortrait", profile_cell, 64, cols=1, spacing=0,
        events=[event("actioned", profile_activate)], behaviour={"selection": {"allowempty": True, "hover": False}},
        accessibility={"label": "Person profile — open filmography"})
    profile_zone = view("stack", [profile_portrait], id="profilePortraitZone", shortcuts=[
        shortcut("↩", profile_activate), shortcut("↑", info_focus("profilePortrait", "up")),
        shortcut("↓", info_focus("profilePortrait", "down")), shortcut("→", info_focus("profilePortrait", "down"))])
    profile_header = view("stack", [profile_zone], id="profileHeader", hidden=True, padding=4)
    info_row = view("border", [
        region(label("infoLabel", size=12, weight="medium"), "centre")
    ], id="infoRow", padding=5, cornerradius=5)
    info_selection = action("info-selection", "{var:activeView}", "{value:infoRows.selected.uid}",
                            "{value:infoRows.selected.copyLabel}", "{value:infoRows.selected.copyValue}")
    info_rows = dataview("infoRows", info_row, 28,
                        behaviour={"selection": {"allowempty": True, "hover": False}},
                        events=[event("changed", info_selection)],
                        accessibility={"label": "Metadata fields"})
    info_copy = action("copy-info", "{var:activeView}", "{var:sourceLoadingActive}", "{var:helpOpen}",
                       "{var:infoReadLabel}", "{var:infoReadValue}")
    info_zone = view("stack", [info_rows], id="infoFieldsZone", shortcuts=[
        shortcut("↑", info_focus("infoRows", "up")), shortcut("↓", info_focus("infoRows", "down")),
        shortcut("→", info_focus("infoRows", "next")), shortcut("⌘C", info_copy), shortcut("↩", info_copy)])
    reader_zone = view("border", [
        region(label("infoReaderHeading", "Details", size=13, weight="semibold"), "top", {"height": 20}),
        region({"type": "textarea", "id": "infoReader", "editable": False, "selectable": True,
                "background": None, "font": {"size": 12}, "behaviour": {"mode": "replace", "scroll": "start"},
                "textinsets": {"horizontal": 3, "vertical": 2}, "autoadjustcontentinsets": False}, "centre")
    ], id="infoReaderZone", shortcuts=[
        shortcut("←", info_focus("infoReader", "previous")), shortcut("⌘C", info_copy), shortcut("↩", info_copy)])
    info_panel = view("border", [
        region(view("stack", [
            view("border", [region(cast_section, "top", {"height": CREDIT_RAIL_HEIGHT}),
                            region(crew_section, "centre")], id="infoCreditHeader", hidden=True),
            profile_header
        ], id="infoPeopleHeader"), "top", {"height": CREDIT_RAIL_HEIGHT * 2}, bottom=5),
        region(view("border", [
            region(label("extraHeading", "Additional details", size=13, weight="semibold"), "top", {"height": 19}),
            region(info_zone, "left", {"width": 132}, right=10),
            region(reader_zone, "centre")
        ]), "centre")
    ], id="infoPanel", hidden=True, shortcuts=[shortcut("⌘L", info_focus("search", "home"))])
    catalog_open = action("catalog", "{value:catalogRows.selected.itemID}", "{value:catalogRows.selected.catalogName}")
    catalog_filter = {"type": "textfield", "id": "catalogFilter", "placeholder": "Filter by name or provider…",
                      "font": {"size": 13}, "events": [event("actioned", action("catalog-filter", "{var:catalogGroup}", "{value:catalogFilter.text}"))]}
    catalog_filters = inline("horizontal", [
        button("cat-" + key, title, action("catalog-filter", key, "{value:catalogFilter.text}"), tooltip="⌥" + str(("all", "series", "movies", "collections", "other", "favorites").index(key) + 1))
        for key, title in [("all", "All"), ("series", "Series"), ("movies", "Movies"),
                           ("collections", "Collections"), ("other", "Other"), ("favorites", "Pinned")]
    ], spacing=8)
    catalog_favorite = action("catalog-favorite", "{var:activeView}", "{value:catalogRows.selected.uid}",
                              "{var:catalogGroup}", "{var:catalogTerm}", "{var:sourceLoadingActive}", "{var:helpOpen}")
    catalog_card = view("border", [
        region({"type": "imageview", "id": "catalogRowIcon", "resize": "centre",
                "image": {"type": "symbol", "src": "folder", "size": {"width": 19}}},
               "left", {"width": 30}, right=8),
        region(label("catalogRowType", size=11, secondary=True, textalign="right"),
               "right", {"width": 78}, left=6),
        region(label("catalogRowTitle", size=13, weight="medium"), "centre")
    ], id="catalogCard", padding=7, cornerradius=6)
    catalog_rows = dataview("catalogRows", catalog_card, 40, cols=2, spacing=4,
                           events=native_activation("catalogRows", catalog_open), behaviour=click_selection, accessibility={"label": "Catalogs"})
    cell_context_menu(catalog_rows)
    catalog_zone = view("stack", [catalog_rows], id="catalogRowsZone", shortcuts=keys("catalogRows", catalog_open, grid=True))
    catalog_panel = view("border", [
        region(inline("vertical", [
            sized(view("border", [
                region(inline("horizontal", [label("catalogSummary", size=11, secondary=True, textalign="right"),
                    button("catalogFavorite", "Pin / Unpin", catalog_favorite, enabled=False, hidden=True)], spacing=6), "right", {"width": 170}, left=8),
                region(view("stack", [catalog_filter], id="catalogFilterZone", shortcuts=[
                    shortcut("↑", focus("search")), shortcut("↓", collection_down("catalogRows", "catalogFilter")),
                    shortcut("→", secondary_nav("catalogFilter", "right")),
                    *tab_content(), *tab_focus("search", backwards=True)]), "centre")
            ]), 30),
            sized(catalog_filters, 28)
        ], spacing=4), "top", {"height": 66}, bottom=6),
        region(catalog_zone, "centre")
    ], id="catalogPanel", hidden=True)
    def source_metric(identifier, symbol):
        return view("border", [
            region({"type": "imageview", "resize": "fit", "image": {"type": "symbol", "src": symbol, "size": {"width": 12}}}, "left", {"width": 15}, right=3),
            region(label(identifier, size=10, opacity=0.85), "centre")
        ])
    # Popped-inspired three-line row: title/provider, original release,
    # then compact metadata. Fixed slots keep long language lists from
    # pushing subtitle/audio information out of the available width.
    def source_copy_action(version):
        return action("copy-source-link", "{var:activeView}", "{var:sourceLoadingActive}", "{var:helpOpen}",
                      "{var:requestID}", "{var:sourceSnapshot}", "{var:sourceOriginID}", version)
    source_copy = source_copy_action("{value:sourceRows.selected.version}")
    row_copy = source_copy_action("{data:version}")
    source_cell = view("border", [
        region(button("sourceCopyLink", "", row_copy, bordered=False,
                      image={"type": "symbol", "src": "square.on.square", "size": {"width": 12}},
                      tooltip="Copy stream link (⌘C)",
                      accessibility={"label": "Copy this source stream link"}), "right", {"width": 28}, left=6),
        region(view("border", [
        region(view("border", [
            region(label("sourceName", size=13, weight="semibold"), "centre"),
            region(label("sourceProvider", size=10, opacity=0.82, textalign="right"),
                   "right", {"width": 350}, left=8)
        ]), "top", {"height": 18}),
        region(label("sourceFilename", "Filename not reported", size=10, opacity=0.75,
                     linebreak="truncatemiddle"), "centre", top=1, bottom=1),
        region(view("border", [
            region(source_metric("sourceVideo", "tv"), "left", {"width": 225}, right=6),
            region(view("border", [
                region(source_metric("sourceAudio", "speaker.wave.2"), "left", {"width": 195}, right=6),
                region(source_metric("sourceLanguages", "globe"), "centre")
            ]), "centre"),
            region(source_metric("sourceSubtitles", "captions.bubble"), "right", {"width": 130}, left=6)
        ]), "bottom", {"height": 16})
        ]), "centre")
    ], id="sourceCell", padding=7, cornerradius=7)
    source_activate = action("open", *source_selected)
    source_rows = dataview("sourceRows", source_cell, 64, spacing=3,
                           events=[event("actioned", source_activate)], behaviour=click_selection,
                           accessibility={"label": "Playable versions"})
    source_zone = view("stack", [source_rows], id="sourceRowsZone",
                       shortcuts=keys("sourceRows", source_activate) + [shortcut("⌘C", source_copy)])
    source_retry = refresh_context
    source_native = action("source-native", "{var:activeView}", "{var:sourceOriginID}", "{var:sourceResume}")
    info_copy_all = action("copy-info", "{var:activeView}", "{var:sourceLoadingActive}", "{var:helpOpen}",
                           "metadata", "{var:infoCopyAll}")
    def source_filter_action(query):
        return action("source-filter", "{var:activeView}", "{var:sourceLoadingActive}", "{var:helpOpen}",
                      "{var:requestID}", "{var:sourceSnapshot}", "{var:sourceOriginID}", query,
                      "{value:sourceRows.selected.uid}")
    source_filter = {"type": "textfield", "id": "sourceFilter",
                     "placeholder": "Filter sources… (Return)", "font": {"size": 12},
                     "accessibility": {"label": "Filter loaded sources by release or metadata"},
                     "events": [event("actioned", source_filter_action("{value:sourceFilter.text}"))]}
    source_filter_clear = source_filter_action("")
    def source_art(identifier, width, height):
        return {"type": "imageview", "id": identifier, "resize": "fit", "hidden": True,
                "constraints": {"size": {"width": width, "height": height}}}
    source_media_header = inline("vertical", [
        view("stack", [
            source_art("sourceHeaderLogo", 230, 36),
            label("sourceHeaderTitle", size=17, weight="semibold", textalign="centre")
        ], constraints={"size": {"height": 38}}),
        sized(label("sourceHeaderContext", size=12, secondary=True, textalign="centre", hidden=True), 17)
    ], id="sourceMediaHeader", hidden=True, spacing=2, padding=2)
    source_panel = view("border", [
        region(view("border", [
            region(source_media_header, "top", {"height": 60}, bottom=4),
            region(view("border", [
            region(view("border", [
                region(view("stack", [source_filter], id="sourceFilterZone", shortcuts=[
                       shortcut("↑", focus("search")), shortcut("↓", collection_down("sourceRows", "sourceFilter")),
                       shortcut("→", secondary_nav("sourceFilter", "right")),
                       *tab_content(), *tab_focus("sourceRefresh", backwards=True)]), "centre"),
                region(button("sourceFilterClear", "", source_filter_clear,
                       image={"type": "symbol", "src": "xmark.circle", "size": {"width": 14}}),
                       "right", {"width": 28}, left=4)
            ]), "left", {"width": 247}, right=8),
            region(label("sourceSummary", size=11, secondary=True), "centre"),
            region(inline("horizontal", [
                view("stack", [button("sourceNative", "Desktop selector", source_native, tooltip="⌘⇧D")],
                     id="sourceNativeArrowZone", constraints={"size": {"width": 139, "height": 28}},
                     shortcuts=[shortcut("↑", focus("search")), shortcut("↓", collection_down("sourceRows", "sourceNative")),
                                shortcut("←", secondary_nav("sourceNative", "left")),
                                shortcut("→", focus("sourceRefresh")), shortcut("↩", source_native)]),
                view("stack", [button("sourceRefresh", "Refresh", source_retry, tooltip="⌘R")],
                     id="sourceRefreshArrowZone", constraints={"size": {"width": 100, "height": 28}},
                     shortcuts=[shortcut("↑", focus("search")), shortcut("↓", collection_down("sourceRows", "sourceRefresh")),
                                shortcut("←", focus("sourceNative")), shortcut("↩", source_retry)])
            ], spacing=6, shortcuts=[*tab_content(), *tab_focus("sourceFilter", backwards=True)]),
                   "right", {"width": 245}, left=8)
            ]), "centre")
         ]), "top", {"height": 96}, bottom=4),
        region(source_zone, "centre")
    ], id="sourcePanel", hidden=True)
    # The loading scene owns one window-level backdrop, not a second
    # content-sized copy of the title artwork.
    loading_panel = view("stack", [
        inline("vertical", [
            view("stack", [
                source_art("sourceLoadingLogo", 400, 90),
                label("sourceLoadingTitle", "Selected title", size=24, weight="semibold",
                      textalign="centre", colour="#FFFFFF")
            ], constraints={"size": {"height": 94}}),
            sized(label("sourceLoadingContext", size=14, textalign="centre", colour="#E4E4EA", hidden=True), 22),
            view("stack", [
                view("stack", [
                    {"type": "webkitview", "id": "sourceSpinner",
                     "text": """<!doctype html><html><head><meta name="color-scheme" content="dark"><style>html,body{margin:0;width:100%;height:100%;overflow:hidden;background:#19191f;color:#b49aff}body{display:grid;place-items:center}svg{width:20px;height:20px;animation:turn 1.6s ease-in-out infinite;transform-origin:center}@keyframes turn{0%,35%{transform:rotate(0deg)}50%,85%{transform:rotate(180deg)}100%{transform:rotate(360deg)}}@media(prefers-reduced-motion:reduce){svg{animation:none}}</style></head><body><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" role="img" aria-label="Loading"><path d="M5 3h14M5 21h14M7 3v4c0 2 3 4 5 5-2 1-5 3-5 5v4M17 3v4c0 2-3 4-5 5 2 1 5 3 5 5v4M8 18h8"/></svg></body></html>""",
                     "constraints": {"size": {"width": 30, "height": 30}}}
                ], background="#19191F", cornerradius=15, cliptobounds=True,
                   constraints={"position": "centre", "size": {"width": 30, "height": 30}})
            ], constraints={"size": {"height": 36}}),
            label("sourceLoadingCaption", "Finding available sources…", size=15, textalign="centre", colour="#FFFFFF"),
            label("sourceLoadingNote", "Waiting for AIOStreams · ⌘[ Cancel", size=12, secondary=True, textalign="centre", colour="#B8B8C2"),
            view("stack", [dict(button("sourceCancel", "Cancel", back_action()),
                                constraints={"position": "centre", "size": {"width": 130, "height": 30}})],
                 constraints={"size": {"height": 32}})
        ], spacing=8, constraints={"position": "centre", "size": {"width": 680, "height": 260}})
    ], id="sourceLoading", hidden=True, cornerradius=9, cliptobounds=True,
        shortcuts=[*tab_focus("sourceCancel"), *tab_focus("sourceCancel", backwards=True)])
    def setting_action(key):
        return action("setting-toggle", "{var:activeView}", key)
    def clear_action(key):
        return action("setting-clear", "{var:activeView}", key)
    def preference_row(identifier, title, description, key, hint):
        return sized(view("border", [
            region(button(identifier, "On", setting_action(key), tooltip=hint), "right", {"width": 146 if key == "home" else 68}, left=6),
            region(inline("vertical", [
                label(identifier + "Title", title, size=13, weight="semibold"),
                label(identifier + "Description", description, size=11, secondary=True)
            ], spacing=3), "centre")
        ], padding=3), 36)
    diagnostic_run = action("diagnostic-run", "{var:activeView}", "{var:helpOpen}", "{var:lastHandlerSeconds}", "{var:lastSourceSeconds}")
    diagnostic_copy = action("diagnostic-copy", "{var:activeView}", "{var:helpOpen}", "{var:diagnosticReport}")
    settings_panel = inline("vertical", [
        sized(view("border", [
            region(inline("vertical", [
                label("settingsAppearance", "Appearance & Navigation", size=15, weight="semibold"),
                preference_row("settingBrowse", "Browse backdrop", "Cached background artwork.", "browse", "⌘⌥1"),
                preference_row("settingDetail", "Detail backdrop", "Cinematic title artwork.", "detail", "⌘⌥2"),
                preference_row("settingHome", "Default home", "Cycle startup screen.", "home", "⌘⌥7"),
                preference_row("settingPinOrder", "Pinned first", "Off: keep provider order.", "pin-order", "⌘⌥9"),
                preference_row("settingCWLimit", "Continue Watching limit", "Maximum recent titles across both lists.", "cw-limit", "⌘⌥W")
            ], spacing=3), "left", {"width": 420}, right=12),
            region(inline("vertical", [
                label("settingsPerformance", "Search & Performance", size=15, weight="semibold"),
                preference_row("settingPrefetch", "Metadata prefetch", "One bounded background request.", "prefetch", "⌘⌥3"),
                preference_row("settingSearch", "Combine search", "Off: separate movies and shows.", "search", "⌘⌥6"),
                preference_row("settingTimings", "Show timing", "Latency in footer; profiling stays on.", "timings", "⌘⌥8"),
                preference_row("settingEpisodeIMDb", "Episode IMDb logo", "Assumed provider; personal server only.", "episode-imdb", "⌘⌥0")
            ], spacing=3), "centre")
        ]), 217),
        label("settingsCache", "Cache management", size=15, weight="semibold"),
        inline("horizontal", [
            button("clearMetadata", "Clear metadata cache", clear_action("metadata"), tooltip="⌘⌥4"),
            button("clearArtwork", "Clear artwork cache", clear_action("artwork"), tooltip="⌘⌥5")
        ], spacing=8),
        label("settingsMessage", "", size=11, secondary=True, linebreak="wordwrap"),
        label("diagnosticHeading", "Diagnostics", size=15, weight="semibold"),
        label("diagnosticSummary", "Check connection and local cache health.", size=11, secondary=True),
        label("diagnosticTiming", "", size=11, secondary=True),
        label("diagnosticProfile", "Session profile: run checks for statistics.", size=11, secondary=True, linebreak="wordwrap"),
        inline("horizontal", [
            button("diagnosticRun", "Run checks", diagnostic_run),
            button("diagnosticCopy", "Copy report", diagnostic_copy, enabled=False),
            button("settingsDone", "Done", back_action())
        ], spacing=8)
    ], id="settingsPanel", hidden=True, spacing=5, padding=8)
    def help_action(show):
        return action("help-toggle", "toggle" if show else "close", "{var:activeView}",
                      "{var:helpOpen}", "{var:focusZone}", "{var:helpOriginFocus}",
                      "{var:contentFocus}", "{var:sourceLoadingActive}", "{var:browseMode}",
                      secondary_state(), "{var:canPrevious}", "{var:canNext}")
    def help_column(index, groups):
        rows = []
        for group, entries in groups:
            rows.append(sized(label("helpGroup" + str(index) + group.replace(" ", "").replace("&", ""), group, size=13, weight="semibold", colour="#FFFFFF"), 20))
            for pos, (key, title, _) in enumerate(entries):
                row_id = "help" + str(index) + group.replace(" ", "").replace("&", "") + str(pos)
                rows.append(sized(view("border", [
                    region(label(row_id + "Name", title, size=11, colour="#FFFFFF"), "centre"),
                    region(label(row_id + "Key", key, size=11, secondary=True, textalign="right", colour="#B8B8C2"), "right", {"width": 78}, left=6)
                ]), 15))
        return inline("vertical", rows, spacing=1)
    help_overlay = view("stack", [
        view("stack", [], background="#19191FFB"),
        view("border", [
            region(view("border", [
                region(label("helpTitle", "Keyboard Shortcuts", size=19, weight="semibold", colour="#FFFFFF"), "centre"),
                region(button("shortcutDone", "Done", help_action(False)), "right", {"width": 85})
            ]), "top", {"height": 30}, bottom=7),
            region(view("border", [
                region(help_column(0, SHORTCUT_GROUPS[:1]), "left", {"width": 250}, right=12),
                region(help_column(2, SHORTCUT_GROUPS[3:]), "right", {"width": 244}, left=12),
                region(help_column(1, SHORTCUT_GROUPS[1:3]), "centre")
            ]), "centre"),
            region(label("helpNavigation", "↑ ↓ ← → Move selection    ·    ↵ Open / Play    ·    Tab / ⇧Tab Focus zones", size=11, secondary=True, colour="#B8B8C2"), "bottom", {"height": 20})
        ], padding=15)
    ], id="shortcutOverlay", hidden=True, cornerradius=9,
        shortcuts=[shortcut("⌘[", help_action(False)), shortcut("⎋", help_action(False)),
                   *tab_focus("shortcutDone"), *tab_focus("shortcutDone", backwards=True)])
    normal_content = view("stack", [results_zone, posters_zone, hero_panel, episode_panel, info_panel, catalog_panel, source_panel, settings_panel], id="normalContentLayer", hidden=False)
    content = view("stack", [normal_content, help_overlay, loading_panel], constraints={"size": {"height": 445}})
    pager = inline("vertical", [
        sized(view("border", [
            region(inline("horizontal", [
                button("back", "Back", back_action()),
                button("previousPage", "‹", page_key("previous"), enabled=False),
                button("nextPage", "›", page_key("next"), enabled=False),
            ], spacing=5), "left", {"width": 166}, right=8),
            region(inline("horizontal", [
                label("buildVersion", VERSION, size=10, secondary=True),
                button("shortcutHelp", "", help_action(True),
                       image={"type": "symbol", "src": "keyboard", "size": {"width": 18}},
                       constraints={"size": {"width": 32, "height": 25}})
            ], spacing=6), "right", {"width": 162}, left=8),
            region(label("status", "Connecting…", size=11, secondary=True, textalign="centre"), "centre")
        ]), 28),
        sized(label("keyboardLegend", "⌘L Search · ⌘2 Continue Watching · ⌘3 Catalogs · ⌘K Shortcuts", size=11,
                    secondary=True, textalign="centre"), 15)
    ], spacing=2)
    def category_key(group):
        return action("category-key", "{var:activeView}", "{var:browseMode}", group,
                      "{value:catalogFilter.text}", "{var:searchTerm}", "{var:browseKey}", "{value:posters.selected.uid}",
                      "{var:browseOffset}", "{var:personProfileReturn}", "{var:personProfileOffset}", "{var:personProfileSelection}")
    search_scopes = inline("horizontal", [
        button("searchAll", "All", category_key("all")),
        button("searchMovies", "Movies", category_key("movies")),
        button("searchShows", "Shows", category_key("series")),
        button("personProfile", "Profile", category_key("collections"), hidden=True)
    ], id="searchScopes", hidden=True, spacing=4)
    # Reuse the existing 24-point title row; no extra banner or grid resize.
    search_indicator = view("stack", [
        label("searchIndicatorText", "Searching…", size=16, weight="semibold",
              colour="#FFFFFF", textalign="centre")
    ], id="searchIndicator", hidden=True, background="#6548BF", cornerradius=6,
       constraints={"position": "left", "size": {"width": 240, "height": 24}})
    heading_zone = view("stack", [
        label("heading", NAME, size=19, weight="semibold"),
        search_indicator
    ], id="headingZone")
    root = inline("vertical", [
        view("border", [
            region(toolbar, "right", {"width": 410}, left=10),
            region(view("stack", [
                view("border", [
                    region(icon_button("find", "Submit search", "magnifyingglass", submit_search), "right", {"width": 36}, left=4),
                    region(view("stack", [search],
                                id="searchInputZone", shortcuts=[shortcut("→", secondary_nav("search", "right")), shortcut("↓", search_down),
                                           *tab_content(), *tab_content(backwards=True)]), "centre")
                ], id="searchGroup"),
                view("border", [
                    region(similar_find, "right", {"width": 36}, left=4),
                    region(view("stack", [similar_search], id="similarSearchInputZone",
                                shortcuts=[shortcut("→", secondary_nav("similarSearch", "right")), shortcut("↓", focus("similarRefresh")),
                                           *tab_focus("similarRefresh"), *tab_focus("similarRefresh", backwards=True)]), "centre")
                ], id="similarSearchGroup", hidden=True)
            ], id="searchGroupHost"), "centre")
        ], constraints={"size": {"height": 36}}),
        sized(view("border", [region(heading_zone, "centre"),
                             region(view("stack", [search_scopes,
                                 view("stack", [similar_refresh_row],
                                     id="similarRefreshZone", hidden=True,
                                     constraints={"position": "right", "size": {"width": 100, "height": 24}},
                                     shortcuts=[shortcut("↩", similar_refresh),
                                                shortcut("↓", native_refresh_down),
                                                shortcut("↑", focus("similarSearch")),
                                                *tab_focus("posters"), *tab_focus("similarSearch", backwards=True)])
                             ]), "right", {"width": 308}, left=8)]), 24),
        content, pager
    ], spacing=8, padding=16, id="foreground")
    root = view("stack", [
        view("stack", [
            {"type": "imageview", "id": "windowBackdrop", "resize": "fill", "hidden": True},
            view("stack", [], id="windowBackdropWash", background="#101018C4", hidden=True),
            view("stack", [
                {"type": "imageview", "id": "browseBackdrop", "resize": "fill"},
                view("stack", [], background="#101018D9")
            ], id="browseBackdropLayer", hidden=True)
        ], id="normalBackdropLayer", hidden=False),
        view("stack", [
            {"type": "imageview", "id": "sourceLoadingBackdrop", "resize": "fill", "hidden": True},
            view("stack", [], id="sourceLoadingWash", background="#101018B8", hidden=True)
        ], id="loadingBackdropLayer", background="#16161E", hidden=True),
        migrated_header,
        root
    ], id="root", cliptobounds=True,
        events=[event("preload", action("init", "{var:query}")),
                event("launched", [
                    {"type": "json", "src": {"pulse": {"interval": 0}, "update": {"relayout": False, "ids": {"status": {"text": "Loading…"}}}}},
                    {"type": "script", "src": "run", "args": ["launch-load", "{var:query}"], "async": True}
                ])],
        shortcuts=[shortcut("⌘L", search_focus()),
                   shortcut("⌘F", action("focus-filter", "{var:activeView}", "{var:sourceLoadingActive}", "{var:helpOpen}", "{var:browseMode}")),
                   shortcut("⌘⇧F", source_filter_clear),
                   shortcut("⌘K", help_action(True)),
                   shortcut("⌘⇧K", help_action(False)),
                   shortcut("⌘↓", action("focus-zone", "{var:activeView}|{var:contentFocus}|{var:sourceLoadingActive}|{var:helpOpen}|{var:infoCastFirst}|{var:infoCrewFirst}|{var:infoFieldFirst}|{var:infoFieldSelected}")),
                   shortcut("⌘⇧↑", secondary_nav("header", "enter")),
                   shortcut("⌘⇧↓", secondary_nav("footer", "enter")),
                   shortcut("⌘←", page_key("previous")),
                   shortcut("⌘→", page_key("next")),
                   shortcut("⌘[", back_action()),
                   shortcut("⌘⇧←", back_action()),
                   shortcut("⌘1", return_search),
                   shortcut("⌘2", action("resume")),
                   shortcut("⌘3", action("catalogs", "")),
                   shortcut("⌘4", action("watchlist")),
                   shortcut("⌘5", action("catalogs", "", "favorites")),
                   shortcut("⌘⇧B", watch_toggle),
                   shortcut("⌘⇧W", title_watched),
                   shortcut("⌘⇧A", more_actions),
                   shortcut("⌘⇧P", catalog_favorite),
                   shortcut("⌘I", info_action),
                   shortcut("⌘D", context_key("desktop")),
                   shortcut("⌘S", context_key("sources")),
                   shortcut("⌘P", context_key("play")),
                   shortcut("⌘⇧M", similar_action),
                   shortcut("⌘↑", context_key("seasons")),
                   shortcut("⌘R", source_retry),
                   shortcut("⌘⇧D", source_native),
                   shortcut("⌘⇧C", info_copy_all),
                   shortcut("⌘,", settings_action),
                   shortcut("⌘⌥1", setting_action("browse")),
                   shortcut("⌘⌥2", setting_action("detail")),
                   shortcut("⌘⌥3", setting_action("prefetch")),
                   shortcut("⌘⌥4", clear_action("metadata")),
                   shortcut("⌘⌥5", clear_action("artwork")),
                   shortcut("⌘⌥6", setting_action("search")),
                   shortcut("⌘⌥7", setting_action("home")),
                   shortcut("⌘⌥8", setting_action("timings")),
                   shortcut("⌘⌥9", setting_action("pin-order")),
                   shortcut("⌘⌥0", setting_action("episode-imdb")),
                   shortcut("⌘⌥W", setting_action("cw-limit")),
                   shortcut("⌘⌥D", diagnostic_run), shortcut("⌘⌥C", diagnostic_copy),
                   *[shortcut("⌥" + str(i + 1), category_key(group))
                     for i, group in enumerate(("all", "series", "movies", "collections", "other", "favorites"))]])
    root = add_secondary_scopes(root)
    def layout_nodes(node):
        yield node
        for child in node.get("components", []):
            yield from layout_nodes(child)
    initial = {node.get("id"): node for node in layout_nodes(root)}
    return {"bundleid": BUNDLE,
            "variablesconfig": {"query": {"src": "args[0]", "default": ""},
            "requestID": {"default": ""}, "clickArm": {"default": ""}, "clickBefore": {"default": ""}, "focusedReady": {"default": ""}, "activeView": {"default": "list"}, "browseMode": {"default": "resume"},
            "prefetchID": {"default": ""}, "prefetchKind": {"default": ""},
            "prefetchSampleID": {"default": ""}, "prefetchSampleKind": {"default": ""},
            "browseBackdropPath": {"default": ""},
            "browseKey": {"default": ""}, "searchTerm": {"default": ""}, "lastSearchKey": {"default": ""}, "lastSearchOffset": {"default": "0"}, "browseOffset": {"default": "0"}, "browsePageSize": {"default": "0"},
            "heroID": {"default": ""}, "heroKind": {"default": ""}, "heroResume": {"default": "0"},
            "heroSeasonID": {"default": ""}, "heroOffset": {"default": "0"},
            **{key: {"default": ""} for key in ("seasonRailToken", "seasonRailIDs", "seasonRailSelected")},
            "heroTargetID": {"default": ""}, "heroTargetKind": {"default": ""}, "heroOriginID": {"default": ""},
            "catalogGroup": {"default": "all"}, "catalogTerm": {"default": ""},
            "sourceReturn": {"default": ""}, "sourceOriginID": {"default": ""},
            "sourceTitle": {"default": ""}, "sourceKind": {"default": ""}, "sourceResume": {"default": "0"},
            "sourceSnapshot": {"default": ""}, "sourceFilterTerm": {"default": ""},
            "personProfileReturn": {"default": ""}, "personProfileOffset": {"default": "0"}, "personProfileSelection": {"default": ""},
            **{key: {"default": ""} for key in ("infoCastFirst", "infoCrewFirst", "infoFieldFirst", "infoFieldLast", "infoFieldSelected", "infoReadLabel", "infoReadValue")},
            "sourceLoadingActive": {"default": "0"}, "helpOpen": {"default": "0"}, "infoCopyAll": {"default": ""},
            "focusZone": {"default": "search"}, "contentFocus": {"default": "results"},
            **{"navTop_" + target: {"default": ""} for target in boundary_collections},
            **{"navBottom_" + target: {"default": ""} for target in (*boundary_collections, "seasonGrid", "heroRows")},
            "navFooterReturn": {"default": ""},
            **{"nav" + prop + "_" + identifier: {"default": "1" if
                (initial[identifier].get("hidden", False) if prop == "Hidden" else
                 not initial[identifier].get("enabled", True)) else "0"}
                for identifier in dynamic_controls for prop in ("Hidden", "Disabled")},
            "helpOriginFocus": {"default": ""},
            "heroSourceTitle": {"default": ""}, "heroName": {"default": ""}, "heroMenuFavorite": {"default": ""}, "heroMenuWatched": {"default": ""}, "heroTargetWatched": {"default": ""}, "similarHasRows": {"default": "0"}, "similarTopUIDs": {"default": ""}, "canPrevious": {"default": "0"}, "canNext": {"default": "0"},
            "settingsOriginView": {"default": ""}, "settingsOriginUID": {"default": ""},
            "lastHandlerSeconds": {"default": ""}, "lastSourceSeconds": {"default": ""},
            "diagnosticReport": {"default": ""}},
            "window": {"title": NAME, "size": {"width": 900, "height": 600}, "padding": 0,
                       "blur": True, "borderless": True, "cornerradius": 18,
                       "movablebybackground": True, "root": root}}

def metadata():
    keyword = str(uuid5(NAMESPACE_DNS, BUNDLE + "/keyword")).upper()
    browser = str(uuid5(NAMESPACE_DNS, BUNDLE + "/browser")).upper()
    launch = str(uuid5(NAMESPACE_DNS, BUNDLE + "/launch-hotkey")).upper()
    connect_keyword = str(uuid5(NAMESPACE_DNS, BUNDLE + "/connect-keyword")).upper()
    connect_script = str(uuid5(NAMESPACE_DNS, BUNDLE + "/connect-script")).upper()
    return {
        "name": NAME, "bundleid": BUNDLE, "version": VERSION, "category": "Entertainment",
        "description": "Native keyboard-first AIOStreams companion for Alfred 6.",
        "webaddress": "https://github.com/olivergiangvu/aiostreams-alfred-addon",
        "readme": "First use: optionally configure server and username here, then run aiop-connect in Alfred. Password is prompted securely and session stored in Keychain. Open aiop or configure Double Option in the native Hotkey Trigger. Use the same server/profile as Desktop. For episode IMDb badges, open the add-on gear Settings and enable Episode IMDb logo (optional assumption).",
        "userconfigurationconfig": [
            {"type": "textfield", "variable": "aio_server", "label": "AIOStreams Jellyfin server URL",
             "description": "Optional HTTPS Jellyfin endpoint. Leave blank if the path contains private configuration credentials; enter it in aiop-connect instead.",
             "config": {"default": "", "placeholder": "https://your-server.example/jellyfin", "required": False, "trim": True}},
            {"type": "textfield", "variable": "aio_username", "label": "Username / profile",
             "description": "Optional. Use the same profile as Desktop. After changing either field, run aiop-connect to sign in. Password and token are never workflow variables.",
             "config": {"default": "", "placeholder": "Your username", "required": False, "trim": True}},
        ],
        "createdby": "Truong Giang Vu (UI foundation inspired by Popped / Emilio Ayala)",
        "objects": [
            {"uid": keyword, "type": "alfred.workflow.input.keyword", "version": 1,
             "config": {"keyword": "aiop", "text": NAME, "subtext": "Browse AIOStreams", "argumenttype": 1, "withspace": True}},
            {"uid": launch, "type": "alfred.workflow.trigger.hotkey", "version": 2,
             "config": {"action": 0, "argument": 0, "hotkey": 0, "hotmod": 0, "hotstring": "",
                        "focusedappvariable": False, "focusedappvariablename": "", "leftcursor": False,
                        "modsmode": 0, "relatedAppsMode": 0}},
            {"uid": connect_keyword, "type": "alfred.workflow.input.keyword", "version": 1,
             "config": {"keyword": "aiop-connect", "text": "Connect AIOStreams", "subtext": "Sign in, switch account or disconnect", "argumenttype": 2, "withspace": False}},
            {"uid": connect_script, "type": "alfred.workflow.action.script", "version": 2,
             "config": {"type": 0, "scriptargtype": 1, "escaping": 0, "scriptfile": "",
                        "script": 'exec ./aio-preview connect-dialog', "concurrently": False}},
            {"uid": browser, "type": "alfred.workflow.userinterface.alfredui", "version": 1,
             "config": {"path": PACKAGE, "launchmode": 0, "stackview": False}}
        ],
        "connections": {
            keyword: [{"destinationuid": browser, "modifiers": 0, "modifiersubtext": "", "vitoclose": False}],
            launch: [{"destinationuid": browser, "modifiers": 0, "modifiersubtext": "", "vitoclose": False}],
            connect_keyword: [{"destinationuid": connect_script, "modifiers": 0, "modifiersubtext": "", "vitoclose": False}]
        },
        "uidata": {keyword: {"xpos": 55, "ypos": 62}, launch: {"xpos": 55, "ypos": 190},
                   browser: {"xpos": 255, "ypos": 62},
                   connect_keyword: {"xpos": 55, "ypos": 320}, connect_script: {"xpos": 255, "ypos": 320}}
    }

def validate_workflow_metadata(data):
    objects = {obj["type"]: obj for obj in data["objects"] if obj["type"] != "alfred.workflow.input.keyword"}
    keyword = next(obj for obj in data["objects"] if obj.get("config", {}).get("keyword") == "aiop")
    connect = next(obj for obj in data["objects"] if obj.get("config", {}).get("keyword") == "aiop-connect")
    script = objects["alfred.workflow.action.script"]
    launch = objects["alfred.workflow.trigger.hotkey"]
    browser = objects["alfred.workflow.userinterface.alfredui"]
    assert keyword["config"]["keyword"] == "aiop"
    assert launch["config"]["hotmod"] == 0 and not launch["config"]["hotstring"]
    assert launch["config"]["action"] == 0 and launch["config"]["argument"] == 0
    for source in (keyword, launch):
        assert data["connections"][source["uid"]][0]["destinationuid"] == browser["uid"]
    assert len({obj["uid"] for obj in data["objects"]}) == 5
    assert data["connections"][connect["uid"]][0]["destinationuid"] == script["uid"]
    assert script["config"]["script"] == "exec ./aio-preview connect-dialog"
    config = data["userconfigurationconfig"]
    assert {field["variable"] for field in config} == {"aio_server", "aio_username"}
    assert all(field["config"]["default"] == "" and not field["config"]["required"] for field in config)
    assert data["bundleid"] == BUNDLE and data["version"] == VERSION
    print("Workflow launch metadata checks passed")

def validate_navigation_layout(document):
    """Guard native selection/activation and episode layout structure."""
    def walk(value):
        if isinstance(value, dict):
            yield value
            for child in value.values():
                yield from walk(child)
        elif isinstance(value, list):
            for child in value:
                yield from walk(child)
    nodes = list(walk(document["window"]["root"]))
    components = {n["id"]: n for n in nodes if "id" in n and "type" in n}
    launch_events = [e for e in components["root"]["events"] if e["triggers"] == "launched"]
    assert len(launch_events) == 1
    launch_steps = launch_events[0]["action"]
    assert len(launch_steps) == 2 and launch_steps[0]["type"] == "json"
    assert launch_steps[1]["type"] == "script" and launch_steps[1]["async"] is True
    assert launch_steps[1]["args"] == ["launch-load", "{var:query}"]
    for identifier in ("results", "posters", "heroRows", "catalogRows"):
        triggers = [e["triggers"] for e in components[identifier]["events"]]
        assert triggers == (["changed", "actioned"] if identifier in ("heroRows", "posters") else ["actioned"]), identifier
        assert components[identifier]["behaviour"]["selection"]["hover"] is False
        activation = components[identifier]["events"][-1]["action"]
        assert activation[0]["variables"]["clickBefore"] == "{var:clickArm}"
        assert activation[1]["variables"]["clickArm"] == identifier + "|{value:" + identifier + ".selected.uid}"
        assert activation[-1]["async"] is True and activation[-1]["args"][0] == ("focused-load" if identifier in ("posters", "heroRows") else "focused-click"), identifier
    poster_actions = components["posters"]["events"][-1]["action"]
    assert poster_actions[-2]["args"][0] == "focused-prepare" and poster_actions[-2]["async"] is False
    poster_args = poster_actions[-1]["args"]
    assert poster_args[3] == "browse-open" and poster_args[-2:] == ["{var:browseMode}", "{value:posters.selected.sourceContext}"]
    prefetch_event = components["posters"]["events"][0]["action"]
    assert prefetch_event["type"] == "json"
    assert prefetch_event["src"]["update"]["relayout"] is False
    assert prefetch_event["src"]["update"]["ids"]["browseBackdrop"]["image"]["src"] == "{var:browseBackdropPath}"
    assert components["browseBackdropLayer"]["hidden"] is True
    assert prefetch_event["variables"]["prefetchID"] == "{value:posters.selected.itemID}"
    rail = components["seasonGrid"]
    assert rail["type"] == "webkitview" and rail["openlinksexternally"] is False
    assert "background" not in components["seasonZone"] and "cornerradius" not in components["seasonZone"]
    assert rail["events"][0]["triggers"] == "changed"
    assert rail["events"][0]["action"][0]["args"][:2] == ["ui", "season-rail-event"]
    assert rail["events"][0]["action"][1]["args"][0] == "season-rail-open"
    assert rail["events"][0]["action"][0]["async"] is False and rail["events"][0]["action"][1]["async"] is True
    assert "posterCount" in components
    for badge in ("posterCount",):
        assert components[badge + "Clock"]["hidden"] is True
        assert components[badge + "Clock"]["text"] == "◷"
        assert components[badge + "Text"]["type"] == "label"
    episode_nodes = list(walk(components["episodePanel"]))
    assert not any(n.get("id") in ("heroRowImage", "heroRowDate") for n in episode_nodes)
    assert sum(n.get("id") == "episodeImage" for n in episode_nodes) == 1
    for node in episode_nodes:
        if node.get("layout") == "border":
            regions = [c.get("constraints", {}).get("region") for c in node["components"]]
            assert None not in regions and len(regions) == len(set(regions)), regions
    changed = next(e["action"] for e in components["heroRows"]["events"] if e["triggers"] == "changed")
    assert changed["type"] == "json" and not changed["src"]["update"]["relayout"]
    assert components["heroRowProgress"]["type"] == "progress"
    assert components["heroRowRatingIcon"]["type"] == "imageview"
    assert components["heroRowRatingIcon"]["hidden"] is True
    assert components["heroRowRatingGroup"]["layout"] == "stack"
    assert components["heroRowRatingGroup"]["constraints"]["size"]["width"] == 56
    assert components["heroRowIMDbGroup"]["layout"] == "border"
    icon_slot = components["heroRowRatingIconSlot"]["constraints"]
    score_slot = components["heroRowIMDbValue"]["constraints"]
    assert icon_slot["region"] == "left" and icon_slot["size"]["width"] == 24
    assert score_slot["region"] == "right" and score_slot["size"]["width"] == 27
    assert 56 - icon_slot["size"]["width"] - score_slot["size"]["width"] == 5
    assert components["heroRowIMDbValue"]["textalign"] == "left"
    assert components["heroRowRating"]["textalign"] == "right"
    assert not any(n.get("id") == "episodeRating" for n in episode_nodes)
    assert components["episodePlay"]["events"][0]["triggers"] == "actioned"
    episode_actions = components["heroRows"]["events"][-1]["action"]
    assert episode_actions[-2]["args"][0] == "focused-prepare" and episode_actions[-2]["async"] is False
    assert episode_actions[-2]["args"][5:] == episode_actions[-1]["args"][3:]
    expected_episode = ["hero-row", "{var:heroID}", "{value:heroRows.selected.itemID}", "{value:heroRows.selected.kind}", "{value:heroRows.selected.resume}", "{value:heroRows.selected.sourceContext}"]
    assert episode_actions[-1]["args"][3:] == expected_episode
    ep_play = components["episodePlay"]["events"][0]["action"]
    assert ep_play[0]["args"] == ["begin", *expected_episode]
    assert ep_play[1]["args"] == ["load", "{var:requestID}", *expected_episode]
    global_keys = {x["shortcut"]: x["action"] for x in document["window"]["root"]["shortcuts"]}
    assert global_keys["⌘←"]["args"][0] == "page-key"
    assert global_keys["⌘→"]["args"][0] == "page-key"
    assert global_keys["⌘["][1]["args"][2] == "navigate-back"
    # All context-key actions share the same Swift command payload. Verify
    # both begin/load forms and the new trailing browse mode, not just Sources.
    for shortcut_key, context_command in (("⌘I", "info"), ("⌘D", "desktop"),
                                          ("⌘S", "sources"), ("⌘P", "play"),
                                          ("⌘↑", "seasons")):
        begin, load = global_keys[shortcut_key]
        assert begin["args"][:3] == ["begin", "context-key", context_command]
        assert load["args"][:4] == ["load", "{var:requestID}", "context-key", context_command]
        assert len(begin["args"]) == 31 and len(load["args"]) == 32
        assert begin["args"][1:] == load["args"][2:]
        assert load["args"][-1] == "{var:browseMode}"
    assert components["sourcePanel"]["hidden"] and components["sourceLoading"]["hidden"]
    source_events = components["sourceRows"]["events"]
    assert len(source_events) == 1
    assert source_events[0]["triggers"] == "actioned"
    expected_source_action = action("open", *tuple(
        "{value:sourceRows.selected." + field + "}"
        for field in ("itemID", "kind", "resume", "version")
    ))
    assert source_events[0]["action"] == expected_source_action
    assert components["sourceRows"]["behaviour"]["selection"]["hover"] is False
    for key in ("⌘1", "⌘2", "⌘3", "⌘I", "⌘D", "⌘S", "⌘P", "⌘↑", "⌘R", "⌘⇧D", "⌥1", "⌥2", "⌥3", "⌥4", "⌥5"):
        assert key in global_keys
    assert components["settingsPanel"]["hidden"] is True
    assert components["settingEpisodeIMDb"]["type"] == "button"
    assert global_keys["⌘,"][1]["args"][2] == "settings"
    for key, value in (("⌘⌥1", "browse"), ("⌘⌥2", "detail"), ("⌘⌥3", "prefetch"), ("⌘⌥6", "search"), ("⌘⌥7", "home"), ("⌘⌥8", "timings"), ("⌘⌥9", "pin-order"), ("⌘⌥0", "episode-imdb"), ("⌘⌥W", "cw-limit")):
        assert global_keys[key][1]["args"][2:] == ["setting-toggle", "{var:activeView}", value]
    for key, value in (("⌘⌥4", "metadata"), ("⌘⌥5", "artwork")):
        assert global_keys[key][1]["args"][2:] == ["setting-clear", "{var:activeView}", value]
    assert set(global_keys) == ROOT_SHORTCUTS, (set(global_keys) ^ ROOT_SHORTCUTS)
    assert components["moreActions"]["events"][0]["action"] == global_keys["⌘⇧A"]
    assert global_keys["⌘⇧A"]["args"][:4] == ["ui", "menu-open", "{var:requestID}", ""]
    assert len(global_keys["⌘⇧A"]["args"]) == 46
    assert global_keys["⌘⇧A"]["args"][-1] == "{var:heroTargetWatched}"
    for target, index in (("posters", 10), ("results", 15), ("heroRows", 20), ("catalogRows", 31)):
        node = components[target]
        root = node["cell"]["root"]
        menu = root["menu"]
        assert "menu" not in node
        assert len(menu) == 1 and menu[0]["action"]["args"][:4] == ["ui", "menu-cell-open", "{var:requestID}", target]
        args = menu[0]["action"]["args"]
        assert len(args) == 47 and args[-2:] == ["{data:uid}", "{value:" + target + ".selected.uid}"]
        assert args[index] in ("{data:itemID}", "{data:uid}")
        assert node["cell"]["init"][root["id"] + ".menu"] == menu
    rendered_buttons = {identifier for identifier, node in components.items() if node["type"] == "button"}
    assert rendered_buttons == set(BUTTON_SHORTCUTS), (rendered_buttons ^ set(BUTTON_SHORTCUTS))
    for identifier in rendered_buttons:
        node = components[identifier]
        assert BUTTON_SHORTCUTS[identifier][1] in node["tooltip"]
        assert "⌘" not in node.get("text", "") and "⌥" not in node.get("text", ""), identifier
    assert components["shortcutOverlay"]["hidden"] and components["sourceLoading"]["hidden"]
    assert global_keys["⌘F"]["args"][1] == "focus-filter"
    assert "⌘⌥F" not in global_keys
    assert global_keys["⌘⇧F"]["args"][1] == "source-filter"
    assert components["sourceFilter"]["events"][0]["action"]["args"][1] == "source-filter"
    assert components["sourceFilter"]["events"][0]["action"]["async"] is False
    assert components["sourceFilterClear"]["events"][0]["action"] == global_keys["⌘⇧F"]
    assert components["sourceCancel"]["events"][0]["action"][1]["args"][-2:] == ["{var:sourceLoadingActive}", "{var:personProfileReturn}"]
    assert components["castRows"]["events"][0]["action"][1]["args"][2] == "person-open"
    assert components["castRows"]["cols"] == components["crewRows"]["cols"] == 8
    assert CREDIT_RAIL_HEIGHT >= CREDIT_CELL_HEIGHT + 20
    assert components["infoPeopleHeader"]["layout"] == "stack"
    assert components["infoCreditHeader"]["layout"] == "border"
    assert components["castSection"]["constraints"]["size"]["height"] == CREDIT_RAIL_HEIGHT
    for prefix in ("cast", "crew"):
        assert components[prefix + "Rows"]["cell"]["height"] == CREDIT_CELL_HEIGHT
        assert components[prefix + "Cell"]["layout"] == "border"
        assert components[prefix + "Role"]["constraints"]["size"]["height"] == 15
    assert components["crewRows"]["events"][0]["action"][1]["args"][2] == "person-open"
    assert components["infoReader"]["type"] == "textarea" and components["infoReader"]["editable"] is False
    synopsis = components["episodeOverview"]
    assert synopsis["type"] == "textarea" and synopsis["editable"] is False and synopsis["selectable"] is True
    assert synopsis["behaviour"] == {"mode": "replace", "scroll": "start"}
    synopsis_keys = {k["shortcut"]: k["action"] for k in components["episodeSynopsisZone"]["shortcuts"]}
    assert synopsis_keys["←"]["src"]["update"]["ids"] == {"heroRows": {"focus": True}}
    assert synopsis_keys["⇧⇥"]["src"]["update"]["ids"] == {"episodePlay": {"focus": True}}
    assert "↑" not in synopsis_keys and "↓" not in synopsis_keys
    assert components["infoRows"]["cell"]["height"] == 28
    assert components["infoRows"]["events"][0]["action"]["args"][1] == "info-selection"
    for identifier, target in (("castZone", "castRows"), ("crewZone", "crewRows"),
                               ("infoFieldsZone", "infoRows"), ("infoReaderZone", "infoReader"), ("profilePortraitZone", "profilePortrait")):
        scoped = {entry["shortcut"]: entry["action"] for entry in components[identifier]["shortcuts"]}
        assert not {"⇥", "\t", "⇧⇥"}.intersection(scoped), identifier
        key = "←" if target == "infoReader" else "↑"
        assert scoped[key]["args"][1] == "info-focus"
        assert scoped[key]["args"][-1].split("|")[1] == target
    search_tab = {entry["shortcut"]: entry["action"] for entry in components["searchInputZone"]["shortcuts"]}
    assert search_tab["⇥"]["args"][1] == "focus-zone"
    assert search_tab["⇥"]["args"][-1].split("|")[-4:] == ["{var:infoCastFirst}", "{var:infoCrewFirst}", "{var:infoFieldFirst}", "{var:infoFieldSelected}"]
    assert components["profilePortrait"]["events"][0]["action"][1]["args"][2] == "profile-filmography"
    assert {"profilePhoto", "profileName", "profileFacts", "profileRowHint"}.issubset({n.get("id") for n in walk(components["profilePortraitCell"])})
    assert components["profileHeader"]["layout"] == "stack"
    assert global_keys["⌘→"]["args"][-1] == "{var:heroOriginID}"
    assert len(components["heroScores"]["components"]) == HERO_RATING_SLOTS + 1
    assert components["heroScores"]["spacing"] == 6
    assert all(components[f"rating{i}"]["hidden"] is True for i in range(HERO_RATING_SLOTS))
    assert components["personProfile"]["hidden"] is True
    for identifier, direction in (("heroPrevious", "previous"), ("heroNext", "next")):
        assert components[identifier]["events"][0]["action"] == global_keys["⌘←" if direction == "previous" else "⌘→"]
    assert components["sourceRows"]["cell"]["height"] == 64
    assert components["sourceFilename"]["linebreak"] == "truncatemiddle"
    assert "⌘C" not in global_keys  # preserve native search/filter text copying
    assert global_keys["⌘⇧C"]["args"][1] == "copy-info"
    source_keys = {entry["shortcut"]: entry["action"] for entry in components["sourceRowsZone"]["shortcuts"]}
    keyboard_copy = source_keys["⌘C"]
    row_copy = components["sourceCopyLink"]["events"][0]["action"]
    for steps in (keyboard_copy, row_copy):
        assert len(steps) == 2 and steps[0]["type"] == "json"
        assert steps[0]["src"]["update"]["ids"]["status"]["text"] == "Resolving stream link…"
        assert steps[1]["args"][1] == "copy-source-link" and steps[1]["async"] is True
        assert len(steps[1]["args"]) == 9
    assert keyboard_copy[1]["args"][-1] == "{value:sourceRows.selected.version}"
    assert row_copy[1]["args"][-1] == "{data:version}"
    assert components["sourceCopyLink"]["text"] == ""
    assert components["sourceCopyLink"]["image"]["src"] == "square.on.square"
    assert any(node.get("id") == "sourceCopyLink" for node in walk(components["sourceCell"]))
    assert sum(node.get("id") == "sourceCopyLink" for node in walk(document)) == 1
    assert "sourceHeading" not in components
    for identifier in ("sourceHeaderLogo", "sourceLoadingLogo", "sourceLoadingBackdrop"):
        assert components[identifier]["type"] == "imageview" and components[identifier]["hidden"] is True
    assert components["sourceLoadingBackdrop"]["resize"] == "fill"
    assert components["sourceLoadingWash"]["hidden"] is True
    # Single artwork plane during loading. Parent visibility suppresses
    # normal child artwork/content without destroying selection or image state.
    assert [n.get("id") for n in components["root"]["components"]] == [
        "normalBackdropLayer", "loadingBackdropLayer", "migratedHeaderControls", "foreground"]
    compatibility = components["migratedHeaderControls"]
    assert compatibility["hidden"] is True
    assert [n.get("id") for n in compatibility["components"]] == [
        identifier + "SecondaryZone" for identifier in ("details", "desktop", "sources", "watchToggle")]
    assert all(n.get("hidden") is True and all(child.get("hidden") is True for child in n["components"])
               for n in compatibility["components"])
    assert [n.get("id") for n in components["normalBackdropLayer"]["components"]] == ["windowBackdrop", "windowBackdropWash", "browseBackdropLayer"]
    assert [n.get("id") for n in components["loadingBackdropLayer"]["components"]] == ["sourceLoadingBackdrop", "sourceLoadingWash"]
    assert components["loadingBackdropLayer"]["hidden"] is True
    assert components["normalBackdropLayer"]["hidden"] is False
    assert components["normalContentLayer"]["hidden"] is False
    assert {"hero", "episodePanel", "sourcePanel", "postersZone"}.issubset({n.get("id") for n in components["normalContentLayer"]["components"]})
    assert not any(n.get("id") in ("sourceLoadingBackdrop", "sourceLoadingWash") for n in walk(components["sourceLoading"]))
    assert not any(n.get("background") == "#16161E" for n in walk(components["sourceLoading"]))
    assert components["sourceSpinner"]["type"] == "webkitview"
    assert "@keyframes turn" in components["sourceSpinner"]["text"]
    assert "prefers-reduced-motion" in components["sourceSpinner"]["text"]
    assert "sourceHeaderPoster" not in components and "sourceLoadingPoster" not in components
    assert components["sourceHeaderTitle"]["type"] == components["sourceLoadingTitle"]["type"] == "label"
    assert global_keys["⌘K"]["args"][1] == "help-toggle"
    assert global_keys["⌘↓"]["args"][1] == "focus-zone"
    assert len(global_keys["⌘R"][1]["args"]) == 34
    for identifier in ("resultsZone", "postersZone"):
        scoped = {key["shortcut"] for key in components[identifier]["shortcuts"]}
        assert "⇥" in scoped and "⇧⇥" in scoped, identifier
    scoped = {key["shortcut"] for key in components["heroRowsZone"]["shortcuts"]}
    assert {"↑", "←", "→"}.issubset(scoped) and "⇥" not in scoped
    rail_keys = {key["shortcut"] for key in components["seasonZone"]["shortcuts"]}
    assert {"↑", "↓"}.issubset(rail_keys) and not {"←", "→", "↩"}.intersection(rail_keys)
    for identifier in ("heroPlay", "heroSources", "heroDesktop", "heroFavorite", "heroWatched", "heroMore", "heroSimilar", "episodePlay", "heroEpisodeSources", "episodeDesktop"):
        scoped = {key["shortcut"] for key in components[identifier + "ArrowZone"]["shortcuts"]}
        assert {"↑", "↓"}.issubset(scoped), identifier
    season_arrows = {entry["shortcut"]: entry["action"] for entry in components["seasonZone"]["shortcuts"]}
    assert season_arrows["↑"]["args"] == ["ui", "detail-arrow", "{var:activeView}", "seasonGrid", "up", "{var:heroTargetKind}"]
    for zone, target in (("heroRowsZone", "heroRows"),):
        down = next(e["action"] for e in components[zone]["shortcuts"] if e["shortcut"] == "↓")
        assert down["args"][1:4] == ["collection-bottom", "{var:activeView}", target]
        assert "navBottom_" + target in document["variablesconfig"]
    for zone in ("searchInputZone", "similarSearchInputZone"):
        scoped = {e["shortcut"]: e["action"] for e in components[zone]["shortcuts"]}
        assert "↑" not in scoped
        assert scoped["→"]["args"][1] == "secondary-nav"
        assert scoped["→"]["args"][5] == "right"
    for identifier in ("heroPlay", "heroSources", "heroDesktop", "heroFavorite", "heroWatched", "heroMore", "heroSimilar", "episodePlay", "heroEpisodeSources", "episodeDesktop"):
        down = next(entry["action"] for entry in components[identifier + "ArrowZone"]["shortcuts"] if entry["shortcut"] == "↓")
        assert down["args"] == ["ui", "detail-arrow", "{var:activeView}", identifier, "down", "{var:heroTargetKind}"]
    # Info must use the exact working keyboard action for both native click and scoped Return.
    assert components["heroMore"]["events"][0]["action"] == global_keys["⌘I"], "Info button dispatch differs from Cmd-I"
    info_return = [entry["action"] for entry in components["heroMoreArrowZone"]["shortcuts"] if entry["shortcut"] == "↩"]
    assert info_return == [global_keys["⌘I"]], "Info Return must dispatch once using Cmd-I route"
    assert components["heroSimilar"]["events"][0]["action"] == global_keys["⌘⇧M"]
    assert next(entry["action"] for entry in components["heroSimilarArrowZone"]["shortcuts"] if entry["shortcut"] == "↩") == global_keys["⌘⇧M"]
    assert not components["similarRefresh"].get("hidden", False)
    assert components["similarRefreshZone"]["hidden"] is True
    assert components["similarSearchGroup"]["hidden"] is True
    assert not components["searchGroup"].get("hidden", False)
    assert [child["id"] for child in components["similarSearchInputZone"]["components"]] == ["similarSearch"]
    similar_search_keys = {entry["shortcut"]: entry["action"] for entry in components["similarSearchInputZone"]["shortcuts"]}
    assert similar_search_keys["↓"]["src"]["update"]["ids"] == {"similarRefresh": {"focus": True}}
    assert similar_search_keys["↓"]["type"] == "json"
    assert components["similarSearch"]["events"][0]["action"][1]["args"] == ["search-action-similar", "submit", "{value:self.text}"]
    assert components["similarFind"]["events"][0]["action"][1]["args"] == ["search-action-similar", "submit", "{value:similarSearch.text}"]
    assert global_keys["⌘L"]["args"][1] == "search-focus"
    poster_keys = {entry["shortcut"]: entry["action"] for entry in components["postersZone"]["shortcuts"]}
    for target in ("posters", "results", "catalogRows", "sourceRows"):
        scoped = {entry["shortcut"]: entry["action"] for entry in components[target + "Zone"]["shortcuts"]}
        up = scoped["↑"]
        assert up["type"] == "script" and up["async"] is False
        assert up["args"] == ["ui", "collection-up", "{var:activeView}", "{var:browseMode}", target,
            "{value:" + target + ".selected.uid}", "{var:navTop_" + target + "}", "{var:sourceLoadingActive}", "{var:helpOpen}"]
        down = scoped["↓"]
        assert down["type"] == "script" and down["async"] is False
        assert down["args"] == ["ui", "collection-bottom", "{var:activeView}", target,
            "{value:" + target + ".selected.uid}", "{var:navBottom_" + target + "}", "{var:sourceLoadingActive}", "{var:helpOpen}",
            "{var:navDisabled_heroSeasonBack}", "{var:canPrevious}", "{var:canNext}"]
        assert "navTop_" + target in document["variablesconfig"]
        assert "navBottom_" + target in document["variablesconfig"]
    for zone, target, origin in (("catalogFilterZone", "catalogRows", "catalogFilter"),
                                 ("sourceFilterZone", "sourceRows", "sourceFilter"),
                                 ("sourceRefreshArrowZone", "sourceRows", "sourceRefresh"),
                                 ("sourceNativeArrowZone", "sourceRows", "sourceNative")):
        scoped = {entry["shortcut"]: entry["action"] for entry in components[zone]["shortcuts"]}
        assert scoped["↑"]["src"]["update"]["ids"] == {"search": {"focus": True}}
        assert scoped["↓"]["args"] == ["ui", "collection-down", "{var:activeView}", target,
            "{var:navTop_" + target + "}", "{var:sourceLoadingActive}", "{var:helpOpen}", origin, "{var:browseMode}"]
    assert next(entry["action"] for entry in components["sourceRefreshArrowZone"]["shortcuts"] if entry["shortcut"] == "↩") == global_keys["⌘R"]
    for arrow, direction in (("←", "left"), ("→", "right")):
        assert poster_keys[arrow][-1] == {"type": "function", "src": "posters", "args": "select" + direction}
    refresh_arrows = {entry["shortcut"]: entry["action"] for entry in components["similarRefreshZone"]["shortcuts"]}
    assert refresh_arrows["↩"] == global_keys["⌘R"]
    assert refresh_arrows["↑"]["type"] == "json"
    assert refresh_arrows["↓"]["args"] == ["ui", "collection-down", "{var:activeView}", "posters",
        "{var:navTop_posters}", "{var:sourceLoadingActive}", "{var:helpOpen}", "similarRefresh", "{var:browseMode}"]
    assert refresh_arrows["↑"]["src"]["update"]["ids"] == {"similarSearch": {"focus": True}}
    assert global_keys["⌘⇧M"][0]["args"][-1] == "{var:heroName}"
    assert components["similarRefresh"]["events"][0]["action"] == global_keys["⌘R"]
    assert components["sourceRefresh"]["events"][0]["action"] == global_keys["⌘R"]
    assert components["similarRefresh"]["type"] == "button" and components["similarRefresh"]["bordered"]
    assert [child["id"] for child in components["similarRefreshZone"]["components"]] == ["similarRefresh"]
    assert "similarRefreshFocus" not in components
    search_down_action = next(entry["action"] for entry in components["searchInputZone"]["shortcuts"] if entry["shortcut"] == "↓")
    assert search_down_action["type"] == "script"
    assert search_down_action["args"] == ["ui", "search-down", "{var:heroTargetKind}",
        "{var:activeView}|{var:contentFocus}|{var:sourceLoadingActive}|{var:helpOpen}|{var:infoCastFirst}|{var:infoCrewFirst}|{var:infoFieldFirst}|{var:infoFieldSelected}"]
    assert not components["searchGroup"].get("shortcuts")
    assert "⌘⇧R" not in global_keys
    begin_refresh, load_refresh = global_keys["⌘R"]
    assert begin_refresh["args"][:2] == ["begin", "refresh-context"]
    assert load_refresh["args"][:3] == ["load", "{var:requestID}", "refresh-context"]
    assert begin_refresh["args"][1:] == load_refresh["args"][2:]
    assert global_keys["⌘⇧M"][0]["args"][:2] == ["begin", "similar-open"]
    assert search_down_action["args"][1] == "search-down"
    assert components["searchScopes"]["hidden"] is True
    search_group_ids = {node.get("id") for node in walk(components["searchGroup"])}
    toolbar_ids = {node.get("id") for node in walk(components["navigationToolbar"])}
    assert {"search", "find"}.issubset(search_group_ids)
    assert not {"search", "find"}.intersection(toolbar_ids)
    for identifier in ("details", "desktop", "sources", "watchToggle", "catalogFavorite"):
        assert components[identifier]["hidden"] is True
        assert components[identifier + "SecondaryZone"]["hidden"] is True
    for identifier in ("heroSources", "heroDesktop", "heroEpisodeSources", "episodeDesktop"):
        assert components[identifier]["hidden"] is True
        assert components[identifier + "ArrowZone"]["hidden"] is True
    assert not components["moreActionsSecondaryZone"].get("hidden", False)
    header_order = ("resume", "catalogs", "watchlist", "pinnedCatalogs", "moreActions", "settingsButton")
    header = components["navigationToolbar"]
    assert [child["id"] for child in header["components"]] == [identifier + "SecondaryZone" for identifier in header_order]
    assert not {"details", "desktop", "sources", "watchToggle"}.intersection(toolbar_ids)
    assert components["migratedHeaderControls"]["hidden"] is True
    assert components["resume"]["text"] == "Continue Watching"
    widths = [components[identifier + "SecondaryZone"]["constraints"]["size"]["width"] for identifier in header_order]
    assert widths == [166, 76, 32, 32, 32, 32]
    assert sum(widths) + header["spacing"] * (len(widths) - 1) <= header["constraints"]["size"]["width"]
    scoped = {entry["shortcut"]: entry["action"] for entry in components["searchInputZone"]["shortcuts"]}
    assert "↩" not in scoped and "↩" not in global_keys
    assert [e["triggers"] for e in components["search"]["events"]] == ["actioned"]
    native_submit = components["search"]["events"][0]["action"]
    button_submit = components["find"]["events"][0]["action"]
    assert native_submit[0] == button_submit[0]
    assert native_submit[1]["args"] == ["search-action", "submit", "{value:self.text}"]
    assert button_submit[1]["args"] == ["search-action", "submit", "{value:search.text}"]
    assert global_keys["⌘1"][1]["args"] == ["search-action", "return", "{var:lastSearchKey}", "{var:lastSearchOffset}"]
    for steps in (native_submit, button_submit, global_keys["⌘1"]):
        assert len(steps) == 2 and steps[0]["type"] == "json"
        assert steps[0]["src"]["pulse"]["interval"] == 0
        assert steps[0]["src"]["update"]["relayout"] is True
        indicator_ids = steps[0]["src"]["update"]["ids"]
        assert indicator_ids["heading"]["hidden"] is True
        assert indicator_ids["searchIndicator"]["hidden"] is False
        assert indicator_ids["searchIndicatorText"]["text"] in ("Searching…", "Opening search results…")
        assert steps[1]["async"] is True
    assert components["searchIndicator"]["hidden"] is True
    assert components["searchIndicator"]["constraints"]["size"]["height"] == 24
    assert {"heading", "searchIndicator", "searchIndicatorText"}.issubset(
        {node.get("id") for node in walk(components["headingZone"])})
    for key, identifier in (("⌥1", "searchAll"), ("⌥2", "searchShows"), ("⌥3", "searchMovies")):
        assert components[identifier]["events"][0]["action"] == global_keys[key]
    assert components["watchlist"]["events"][0]["action"] == global_keys["⌘4"]
    assert components["pinnedCatalogs"]["events"][0]["action"] == global_keys["⌘5"]
    assert components["watchToggle"]["events"][0]["action"] == global_keys["⌘⇧B"]
    assert components["heroFavorite"]["image"]["src"] == "heart"
    assert components["heroWatched"]["image"]["src"] == "checkmark.circle"
    assert components["heroFavorite"]["events"][0]["action"][0]["args"][1] == "title-state"
    assert components["heroWatched"]["events"][0]["action"] == global_keys["⌘⇧W"]
    assert components["catalogFavorite"]["events"][0]["action"] == global_keys["⌘⇧P"]
    assert global_keys["⌘5"][1]["args"][2:] == ["catalogs", "", "favorites"]
    assert global_keys["⌥6"][1]["args"][2] == "category-key"
    assert components["diagnosticCopy"]["enabled"] is False
    assert document["variablesconfig"]["navDisabled_diagnosticCopy"]["default"] == "1"
    assert global_keys["⌘⇧↑"]["args"][1:2] == ["secondary-nav"]
    assert global_keys["⌘⇧↓"]["args"][1:2] == ["secondary-nav"]
    for identifier in ("resume", "details", "watchToggle", "searchAll", "personProfile", "cat-all",
                       "catalogFavorite", "sourceFilterClear", "back", "previousPage", "nextPage",
                       "shortcutHelp", "settingBrowse", "settingTimings", "clearArtwork",
                       "diagnosticRun", "diagnosticCopy", "settingsDone", "heroPrevious", "heroNext", "heroSeasonBack"):
        scope = components[identifier + "SecondaryZone"]
        assert [c["id"] for c in scope["components"]] == [identifier]
        scoped = {e["shortcut"]: e["action"] for e in scope["shortcuts"]}
        assert set(scoped) == {"↑", "↓", "←", "→", "↩"}
        assert scoped["↩"] == components[identifier]["events"][0]["action"]
        assert all(scoped[k]["args"][1] == "secondary-nav" for k in ("↑", "↓", "←", "→"))
    assert "diagnosticProfile" in components
    assert global_keys["⌘⌥D"][1]["args"][2] == "diagnostic-run"
    assert global_keys["⌘⌥C"]["args"][1] == "diagnostic-copy"
    print("Preview navigation/layout and keyboard inventory checks passed")


def validate_inputs():
    if not __debug__:
        raise RuntimeError("Run validation without Python optimization (-O).")
    if f'static let version = "{VERSION}"' not in (ROOT / "preview/Presentation.swift").read_text():
        raise RuntimeError("Diagnostics and package version mismatch")
    document = ui()
    validate_navigation_layout(document)
    workflow_metadata = metadata()
    validate_workflow_metadata(workflow_metadata)
    return document, workflow_metadata


def package_assets():
    directory = ROOT / "preview/assets"
    files = [directory / "episode-placeholder.svg", directory / "browse-neutral.svg"]
    files += sorted((directory / "ratings").glob("*.svg"))
    assert (directory / "ratings/imdb-episode.svg") in files
    if len(files) < 3 or any(not path.is_file() or path.is_symlink() for path in files):
        raise RuntimeError("Missing or invalid workflow assets")
    return {f"{PACKAGE}/assets/{path.relative_to(directory).as_posix()}": path for path in files}


def main():
    if sys.argv[1:] == ["--validate-only"]:
        validate_inputs()
        package_assets()
        print(f"RC static validation passed: {VERSION}")
        return
    local_native = sys.argv[1:] == ["--local-native"]
    if sys.argv[1:] and not local_native:
        raise SystemExit("Usage: python3 preview/build.py [--validate-only | --local-native]")
    if sys.platform != "darwin":
        raise SystemExit("Build on macOS with Xcode command line tools.")
    # Local QA is intentionally separate from canonical universal release output.
    # Never let a native-only installer occupy the release artifact path.
    native_arch = os.uname().machine
    if local_native and native_arch not in {"arm64", "x86_64"}:
        raise SystemExit(f"Unsupported local process architecture: {native_arch}")
    build_archs = (native_arch,) if local_native else ("arm64", "x86_64")
    out = ROOT / ".build" / ("aio-local" if local_native else "aio-preview")
    out.mkdir(parents=True, exist_ok=True)
    stem = "AIOStreams-Addon-Preview-local" if local_native else "AIOStreams-Addon-Preview"
    result = out / (stem + ".alfredworkflow")
    pending = out / (stem + ".tmp")
    print("Build mode:", "LOCAL QA" if local_native else "UNIVERSAL", ", ".join(build_archs), flush=True)
    # Never leave an installable stale package at the advertised output path.
    result.unlink(missing_ok=True)
    pending.unlink(missing_ok=True)
    document, workflow_metadata = validate_inputs()
    assets = package_assets()
    ui_json = json.dumps(document, ensure_ascii=False)
    info_plist = plistlib.dumps(workflow_metadata, sort_keys=False)
    icon_png = workflow_icon_png()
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
    for arch in build_archs:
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
    # Query the actual slices without the ambiguous variadic -verify_arch syntax.
    archs = set(subprocess.check_output(["/usr/bin/lipo", "-archs", str(binary)], text=True).split())
    if archs != set(build_archs):
        raise RuntimeError(f"Unexpected binary architectures: {sorted(archs)}; expected {build_archs}")
    print("Local binary architecture checks passed" if local_native else "Universal binary architecture checks passed")
    subprocess.run(["/usr/bin/codesign", "--verify", "--strict", str(binary)], check=True)
    with ZipFile(pending, "w", ZIP_DEFLATED) as z:
        z.writestr("info.plist", info_plist)
        z.writestr("icon.png", icon_png)
        z.write(binary, "aio-preview")
        z.writestr(f"{PACKAGE}/ui.json", ui_json)
        for name, path in assets.items():
            z.write(path, name)
        run = ZipInfo(f"{PACKAGE}/run")
        run.create_system = 3
        run.external_attr = 0o100755 << 16
        z.writestr(run, '#!/bin/zsh -f\nexec "$' + '{0:A:h}/../aio-preview" "$@"\n')
    with ZipFile(pending) as z:
        if z.testzip() is not None:
            raise RuntimeError("Workflow archive verification failed")
        required = {"info.plist", "icon.png", "aio-preview", f"{PACKAGE}/ui.json", f"{PACKAGE}/run"}
        expected = required | set(assets)
        if set(z.namelist()) != expected or len(z.namelist()) != len(expected):
            raise RuntimeError("Workflow archive contains missing, unexpected or duplicate entries")
        for name, path in assets.items():
            if z.read(name) != path.read_bytes():
                raise RuntimeError(f"Packaged asset differs from verified input: {name}")
        if plistlib.loads(z.read("info.plist"))["version"] != VERSION:
            raise RuntimeError("Packaged version mismatch")
        if not (z.getinfo(f"{PACKAGE}/run").external_attr >> 16) & 0o111:
            raise RuntimeError("Workflow launcher not executable")
        if not (z.getinfo("aio-preview").external_attr >> 16) & 0o111:
            raise RuntimeError("Packaged runtime not executable")
        if z.read("icon.png") != icon_png or not icon_png.startswith(b"\x89PNG\r\n\x1a\n"):
            raise RuntimeError("Workflow icon verification failed")
        if z.read("aio-preview") != binary.read_bytes():
            raise RuntimeError("Packaged runtime differs from verified signed binary")
        if z.read(f"{PACKAGE}/ui.json") != ui_json.encode("utf-8"):
            raise RuntimeError("Packaged UI differs from validated UI")
        if plistlib.loads(z.read("info.plist"))["bundleid"] != BUNDLE:
            raise RuntimeError("Packaged bundle identifier mismatch")
    pending.replace(result)
    print("Workflow archive and runtime integrity checks passed")
    print("SHA256:", hashlib.sha256(result.read_bytes()).hexdigest())
    print(f"Build succeeded: {VERSION}")
    print(result)

if __name__ == "__main__":
    main()
