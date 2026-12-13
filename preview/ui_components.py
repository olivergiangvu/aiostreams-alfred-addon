"""Minimal Alfred UI construction helpers for AIOStreams Add-on.

Extracted unchanged from the inherited Popped poster_ui.py (Emilio Ayala).
Original source, attribution and project history are retained in this repo.
"""

SELECTED = {"light": "#00000024", "dark": "#FFFFFF30"}


def view(layout, components, **props):
    return {"type": "view", "layout": layout, "components": components, **props}


def region(component, edge, size=None, **insets):
    position = {"region": edge}
    if size:
        position["size"] = size
    if insets:
        position["insets"] = insets
    return {**component, "constraints": position}


def inline(direction, components, spacing=8, **props):
    return view("inline", components, direction=direction, spacing=spacing, **props)


def label(identifier, text="", size=13, weight="regular", secondary=False, **props):
    return {"type": "label", "id": identifier, "text": text,
            "font": {"size": size, "weight": weight}, "textalign": "left",
            "colour": "secondaryLabelColor" if secondary else "labelColor",
            "linebreak": "truncatetail", **props}


def event(trigger, action):
    return {"triggers": trigger, "action": action}


def shortcut(key, action):
    return {"shortcut": key, "action": action}


def tab_keys(action, backwards=False):
    forms = ("⇧⇥", "⇧\t", "\u0019") if backwards else ("⇥", "\t")
    return [shortcut(key, action) for key in forms]


def button(identifier, title, action, **props):
    return {"type": "button", "id": identifier, "text": title, **props,
            "events": [event("actioned", action)]}


def dataview(identifier, root, height, *, row_insets=None, **props):
    cell_root = root
    if row_insets:
        # Keep the native row hit area and move the visible highlight away from the scroller.
        inset = {**root, "constraints": {"insets": row_insets}}
        cell_root = view("stack", [inset])
    return {
        "type": "dataview", "id": identifier, "data": {"type": "basic", "src": []},
        "cell": {"height": height, "root": cell_root,
                 "init": {f"{root['id']}.background": None},
                 "selected": {f"{root['id']}.background": SELECTED}},
        "behaviour": {"selection": {"allowempty": False}}, **props,
    }
