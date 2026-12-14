#!/usr/bin/env python3
"""Turn the boards recorded by extract.mjs into a FigCraft command script.

Usage: emit.py <project-dir> <extract-dir> <out.json> [--only Board.dc.html ...] [--no-components]
Pages, board positions, titles and sticky notes follow canvas.json; every board is a top-level
frame (clipped to its canvas size); links between boards on the same page become click-navigate
prototype interactions, and each page gets a flow starting at its first board.

M11 final (2026-12-11):
- Components: a frame subtree that the browser drew identically (same boxes, paints, text, relative
  positions; at least MIN_NODES layers; no link to another board inside) two or more times across
  the boards becomes a main component where it first appears, and every later copy is an instance
  of it (instance.create). Editing the main changes every copy; text stays editable per instance.
- Round boards (Wear OS): the board frame keeps the root's 50 % corner radius, fill and border, so
  the frame is the round screen and nothing is painted in the corners of the square canvas.
"""
import base64, collections, json, os, sys

PROJECT, EXTRACT, OUT = sys.argv[1:4]
ONLY = set(a for a in sys.argv[sys.argv.index("--only") + 1:] if not a.startswith("--")) if "--only" in sys.argv else None
COMPONENTS = "--no-components" not in sys.argv
MIN_NODES = 4
canvas = json.load(open(os.path.join(PROJECT, "canvas.json")))
MONO = "Liberation Mono"
# FigCraft's Inter has Regular, SemiBold and Bold only: Medium (500) keeps its emphasis as SemiBold.
STYLE = {100: "Regular", 200: "Regular", 300: "Regular", 400: "Regular", 500: "SemiBold", 600: "SemiBold", 700: "Bold", 800: "Bold", 900: "Bold"}
NOTE = {"teal": ("#d5f5ef", "#0f3d37"), "orange": ("#fde6cf", "#4a2a0c"), "yellow": ("#fdf3c4", "#3d3410")}

steps, refs = [], [0]
stats = {"frames": 0, "texts": 0, "svgs": 0, "links": 0, "links_cross_page": 0, "notes": 0, "components": 0, "instances": 0}


def canon(n, ox, oy):
    """What the browser drew for this subtree, positions relative to its own top-left."""
    d = {k: v for k, v in n.items() if k not in ("children", "x", "y", "name")}
    d["x"], d["y"] = round(n["x"] - ox, 1), round(n["y"] - oy, 1)
    if n["t"] == "frame":
        d["children"] = [canon(c, ox, oy) for c in n["children"]]
    return d


def size(n):
    return 1 + sum(size(c) for c in n.get("children", []))


def board_link(n):
    h = n.get("href") or ""
    return (".dc.html" in h) or any(board_link(c) for c in n.get("children", []))


def signature(n):
    return json.dumps(canon(n, n["x"], n["y"]), sort_keys=True)


SIG_COUNT = collections.Counter()
MAINS = {}  # signature -> ref of the main component


def ref():
    refs[0] += 1
    return f"r{refs[0]}"


def rnd(v):
    return round(v, 2)


def frame_props(n, top=False):
    p = {"fill": n.get("fill") or "none"}
    if n.get("clip") or top:
        p["clip"] = True
    rad = n.get("radius") or [0, 0, 0, 0]
    if any(rad):
        p["cornerRadius"] = rad[0] if len(set(rad)) == 1 else [rnd(x) for x in rad]
    b = n.get("border")
    if b:
        w = b["w"]
        p["stroke"] = b["c"]
        p["strokeAlign"] = "inside"
        if len(set(w)) == 1:
            p["strokeWeight"] = w[0]
        else:
            p["strokeTopWeight"], p["strokeRightWeight"], p["strokeBottomWeight"], p["strokeLeftWeight"] = w
        if b.get("dashed"):
            p["dashes"] = [4, 3]
    elif n.get("outline") and n["outline"].get("c"):
        p["stroke"] = n["outline"]["c"]
        p["strokeWeight"] = n["outline"]["w"]
        p["strokeAlign"] = "outside"
    eff = []
    for s in n.get("shadows") or []:
        eff.append({"type": "innerShadow" if s["inset"] else "dropShadow", "color": s["color"],
                    "offset": [s["x"], s["y"]], "radius": s["blur"], "spread": s["spread"]})
    if eff:
        p["effects"] = eff
    if n.get("opacity") is not None:
        p["opacity"] = n["opacity"]
    return p


def text_step(n, parent, ox, oy):
    family = MONO if n["fam"] == "mono" else "Inter"
    style = STYLE.get(round(n["weight"] / 100) * 100, "Regular")
    if family == MONO:
        style = "Bold" if n["weight"] >= 500 else "Regular"
    if n.get("italic"):
        style = "Italic" if style == "Regular" else style + " Italic"
    props = {"fontFamily": family, "fontStyle": style, "fontSize": n["size"], "fill": n["color"]}
    if n.get("ls"):
        props["letterSpacing"] = n["ls"]
    if n.get("decoration") and "underline" in n["decoration"]:
        props["textDecoration"] = "underline"
    elif n.get("decoration") and "line-through" in n["decoration"]:
        props["textDecoration"] = "strikethrough"
    x, y, w = n["x"] - ox, n["y"] - oy, n["w"]
    params = {"parent": {"$ref": parent}, "type": "text", "text": n["text"], "select": False}
    if n.get("trunc") and n["lines"] == 1:
        props.update(textAutoResize="truncate", maxLines=1)
        params.update(x=rnd(x), y=rnd(y), width=rnd(max(n["trunc"]["w"], 4)), height=rnd(n["lineH"]))
    elif n["lines"] > 1 or n.get("pre") and "\n" in n["text"]:
        lh = n["lh"] or n["lineH"]
        props.update(textAutoResize="height", lineHeight=rnd(lh))
        if n["align"] in ("center", "right"):
            props["textAlign"] = n["align"]
        params.update(x=rnd(x), y=rnd(y - (lh - n["lineH"]) / 2), width=rnd(w + 3))
    else:
        props["textAutoResize"] = "widthAndHeight"
        params.update(x=rnd(x), y=rnd(y))
    params["props"] = props
    stats["texts"] += 1
    steps.append({"command": "node.create", "params": params})


def emit(n, parent, ox, oy, links):
    t = n["t"]
    if t == "text":
        text_step(n, parent, ox, oy)
        return
    if t == "svg":
        r = ref()
        stats["svgs"] += 1
        steps.append({"command": "file.import", "as": r, "params": {"data": base64.b64encode(n["svg"].encode()).decode(), "name": n["name"] + ".svg", "x": 0, "y": 0}})
        steps.append({"command": "node.reparent", "params": {"ids": [{"$ref": r}], "parent": {"$ref": parent}}})
        steps.append({"command": "node.set", "params": {"id": {"$ref": r}, "name": n["name"], "x": rnd(n["x"] - ox), "y": rnd(n["y"] - oy)}})
        return
    b = n.get("border")
    if b and not n["children"] and not n.get("fill") and sum(1 for x in b["w"] if x > 0) == 1:
        # A rule (one border edge, nothing else): a line keeps its dashes, which FigCraft
        # draws only on uniform strokes.
        side = [i for i, x in enumerate(b["w"]) if x > 0][0]
        wt = b["w"][side]
        x0, y0 = n["x"] - ox, n["y"] - oy
        if side in (0, 2):
            y = y0 + (wt / 2 if side == 0 else n["h"] - wt / 2)
            path = f"M0 0H{rnd(n['w'])}"
            pos = dict(x=rnd(x0), y=rnd(y))
        else:
            x = x0 + (wt / 2 if side == 3 else n["w"] - wt / 2)
            path = f"M0 0V{rnd(n['h'])}"
            pos = dict(x=rnd(x), y=rnd(y0))
        props = {"stroke": b["c"], "strokeWeight": wt, "fill": "none"}
        if b.get("dashed"):
            props["dashes"] = [4, 3]
        stats["frames"] += 1
        steps.append({"command": "vector.create", "params": {"parent": {"$ref": parent}, "path": path, "name": "Rule", "select": False, **pos, "props": props}})
        return
    sig = None
    if COMPONENTS and not n.get("href") and size(n) >= MIN_NODES:
        sig = signature(n)
        if SIG_COUNT[sig] < 2:
            sig = None
    if sig and sig in MAINS:
        r = ref()
        stats["instances"] += 1
        steps.append({"command": "instance.create", "as": r, "params": {"component": {"$ref": MAINS[sig]}, "parent": {"$ref": parent},
                                                                        "x": rnd(n["x"] - ox), "y": rnd(n["y"] - oy)}})
        return
    r = ref()
    stats["frames"] += 1
    steps.append({"command": "frame.create", "as": r, "params": {"parent": {"$ref": parent}, "name": n["name"][:60], "select": False,
                                                                   "x": rnd(n["x"] - ox), "y": rnd(n["y"] - oy), "width": max(rnd(n["w"]), 0.01), "height": max(rnd(n["h"]), 0.01),
                                                                   "props": frame_props(n)}})
    if n.get("href"):
        links.append((r, n["href"]))
    for c in n["children"]:
        emit(c, r, n["x"], n["y"], links)
    if sig:
        steps.append({"command": "component.create", "params": {"ids": [{"$ref": r}]}})
        MAINS[sig] = r
        stats["components"] += 1


def title_step(note):
    steps.append({"command": "node.create", "params": {"type": "text", "text": note["text"], "x": note["x"], "y": note["y"], "select": False, "name": "Title",
                                                       "props": {"fontFamily": "Inter", "fontStyle": "Bold", "fontSize": 96, "fill": "#1f2125", "textAutoResize": "widthAndHeight"}}})


def sticky_step(note):
    bg, fg = NOTE.get(note.get("color"), NOTE["yellow"])
    r = ref()
    stats["notes"] += 1
    head, _, rest = note["text"].partition("\n\n")
    steps.append({"command": "frame.create", "as": r, "params": {"x": note["x"], "y": note["y"], "width": note.get("w", 400), "name": "Note · " + head[:40], "select": False,
                                                                   "props": {"fill": bg, "cornerRadius": 4, "layout": "vertical", "gap": 12, "padding": 24, "sizingH": "fixed", "sizingV": "hug",
                                                                             "effects": [{"type": "dropShadow", "color": "#0000001f", "offset": [0, 4], "radius": 12, "spread": 0}]}}})
    steps.append({"command": "node.create", "params": {"parent": {"$ref": r}, "type": "text", "text": head, "select": False,
                                                       "props": {"fontFamily": "Inter", "fontStyle": "Bold", "fontSize": 20, "fill": fg, "sizingH": "fill", "textAutoResize": "height"}}})
    if rest:
        steps.append({"command": "node.create", "params": {"parent": {"$ref": r}, "type": "text", "text": rest, "select": False,
                                                           "props": {"fontFamily": "Inter", "fontStyle": "Regular", "fontSize": 16, "lineHeight": 24, "fill": fg, "sizingH": "fill", "textAutoResize": "height"}}})


if COMPONENTS:
    # Count every frame subtree once per place it is drawn (subtrees with a link to another board are left
    # out: their interactions belong to that copy).
    def count(n):
        for c in n.get("children", []):
            if c["t"] == "frame":
                if not board_link(c) and size(c) >= MIN_NODES:
                    SIG_COUNT[signature(c)] += 1
                count(c)
    roots = [json.load(open(os.path.join(EXTRACT, f.replace(".dc.html", ".json"))))["root"]
             for p in canvas["pages"] for f in canvas["order"]
             if canvas["boards"].get(f, {}).get("page") == p["id"] and (not ONLY or f in ONLY)]
    for rt in roots:
        count(rt)
    # Dry run in emission order: a repeat inside a copy that is itself an instance is never drawn on its
    # own, so only subtrees that are really placed two or more times become components.
    uses, seen = collections.Counter(), set()
    def sim(n):
        for c in n.get("children", []):
            if c["t"] != "frame":
                continue
            sg = signature(c) if (not c.get("href") and size(c) >= MIN_NODES) else None
            if sg and SIG_COUNT[sg] >= 2:
                uses[sg] += 1
                if sg in seen:
                    continue
                seen.add(sg)
            sim(c)
    for rt in roots:
        sim(rt)
    SIG_COUNT = collections.Counter({k: v for k, v in uses.items() if v >= 2})

first = True
for page in canvas["pages"]:
    boards = [f for f in canvas["order"] if canvas["boards"].get(f, {}).get("page") == page["id"] and (not ONLY or f in ONLY)]
    if not boards:
        continue
    if first:
        steps.append({"command": "page.rename", "params": {"name": page["name"]}})
        first = False
    else:
        steps.append({"command": "page.add", "params": {"name": page["name"]}})
    for note in canvas["notes"].values():
        if note.get("page") != page["id"]:
            continue
        title_step(note) if note.get("kind", "").startswith("title") else sticky_step(note)
    board_ref, links = {}, []
    for f in boards:
        meta = canvas["boards"][f]
        data = json.load(open(os.path.join(EXTRACT, f.replace(".dc.html", ".json"))))
        root = data["root"]
        r = ref()
        board_ref[f] = r
        props = frame_props(root, top=True)
        props["fill"] = root.get("fill") or "#0f1012"
        props.pop("effects", None)
        rad = root.get("radius") or [0, 0, 0, 0]
        if min(rad) >= min(meta["w"], meta["h"]) / 2 - 0.5:
            # a round board (Wear OS): the frame is the round screen
            props["cornerRadius"] = min(meta["w"], meta["h"]) / 2
        else:
            props.pop("cornerRadius", None)
            props.pop("stroke", None), props.pop("strokeWeight", None), props.pop("strokeAlign", None)
        steps.append({"command": "frame.create", "as": r, "params": {"name": meta.get("title", f), "x": meta["x"], "y": meta["y"], "width": meta["w"], "height": max(meta["h"], data.get("overflowH") or 0),
                                                                       "select": False, "props": props}})
        stats["frames"] += 1
        if root.get("href"):
            links.append((r, root["href"]))
        for c in root["children"]:
            emit(c, r, root["x"], root["y"], links)
    for src, href in links:
        target = href.split("#")[0].lstrip("./").lstrip("/")
        if target in board_ref:
            steps.append({"command": "proto.interaction.add", "params": {"id": {"$ref": src}, "dest": {"$ref": board_ref[target]},
                                                                         "transition": {"type": "dissolve"}, "durationMs": 200}})
            stats["links"] += 1
        elif target in canvas["boards"]:
            stats["links_cross_page"] += 1
    steps.append({"command": "proto.flow.add", "params": {"start": {"$ref": board_ref[boards[0]]}, "name": page["name"]}})

json.dump(steps, open(OUT, "w"))
print(json.dumps({"steps": len(steps), **stats}))
