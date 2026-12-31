#!/usr/bin/env python3
"""A continuous wall of buildings along Anna Salai (and Binny Road), right behind the footpath.

Nov 27 owner report (with aerial photos of Anna Salai round the LIC Building): "look how
compacted the buildings are. The roads will be wide, but just after the roads there will be
buildings. There will be no empty spaces." The OSM footprints there are sparse and the infill
(build_world "f": 1, fill_empty_lots "f": 2) stands back from the kerb in loose squares, so the
corridor read as gaps and car parks.

This pass walks both sides of every FRONTAGE_ROADS carriageway, finds where the drawn road and
footpath end, and lines that edge with attached lots ("f": 4): 6.5-15 m wide, 11-22 m deep,
heights from the Anna Salai zone (mostly 3-6 floors, some taller). A lot never covers a road,
footpath, water, park, a real OSM building, a lodge, a landmark model's site, a quest stop, a
bus stop, a city prop, a service bay or an auto stand; infill squares in the way are removed, and
so are trees / parked vehicles / stalls / plot and compound walls / name boards standing on a
new lot. Lots are attached: each starts where the last ended, so the street front is unbroken
except at side roads and real buildings. Deterministic and idempotent (previous "f": 4 lots
are removed first). Run after add_lodges_eateries.py and before classify_buildings.py:
    python3 tools/osm/build_frontage.py
"""
from __future__ import annotations

import json
import math
import random
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from place_street_life import SHOP_BAY_M, SHOP_MODELS, h01

ROOT = Path(__file__).resolve().parents[2]
WORLD = ROOT / "data" / "world"
FRONTAGE_ROADS = ("Anna Salai (Mount Road)", "Anna Salai", "Binny Road")  # Binny Road: the old LIC placeholder plot
CELL = 0.5
SEED = 270011
STEP = 0.5            # station spacing along the carriageway
MAX_REACH = 32.0      # how far out from the centre line the street (road + footpath) may reach
FRONT_GAP = 0.4       # building front this far behind the footpath edge
WIDTHS = (6.5, 15.0)
DEPTHS = (11.0, 22.0)
MIN_DEPTH = 7.0
STREET = ("road", "walk", "junction", "lane", "centre", "road_up", "walk_up", "junction_up", "lane_up", "centre_up")
POINT_KEYS = ("trees", "parking", "stalls", "shop_people", "kolams", "dogs")
# Kerb fixtures a lot must stand clear of (dress key -> keep-out radius, m).
FIXTURES = {"booths": 3.5, "poles": 0.9, "lamps": 0.9, "xfmr": 3.5, "barricades": 1.0, "carts": 2.5, "beach_fence": 1.0}
# World files whose points (lists [x, z, ...] or dicts with x / z) are kerb things to keep clear of.
FIXTURE_FILES = ("signal_posts.json", "street_signs.json", "police_booths.json", "carts.json", "road_works.json",
                 "roundabouts.json", "sound_spots.json")
ZONE = "anna_salai"
ZONES: list = []  # manifest zones, filled by main()
# Dec 31 owner report: round Parthasarathy Temple the real streets (Triplicane) are unbroken
# fronts of narrow 1-4 floor houses with shops below. Same pass, narrower and lower lots, only
# inside this box, flagged "f": 5 so each pass replaces only its own lots.
PASSES = (
    {"flag": 4, "roads": FRONTAGE_ROADS, "box": None, "zone": ZONE, "widths": WIDTHS, "depths": DEPTHS,
     "min_depth": MIN_DEPTH, "floors": ((0.6, 3, 3), (0.9, 6, 3), (1.01, 9, 3))},
    {"flag": 5, "roads": None, "box": (1740.0, -640.0, 2080.0, -460.0), "zone": "mylapore", "widths": (4.0, 8.0),
     "depths": (7.0, 13.0), "min_depth": 4.0, "floors": ((0.18, 1, 1), (0.5, 2, 1), (0.85, 3, 1), (1.01, 4, 1))},
    # Dec 31: no gaps along Mylapore's Mada Streets (shops and houses up to the footpath).
    {"flag": 6, "roads": ("South Mada Street", "East Mada Street", "North Mada Street", "West Mada Street"),
     "box": (940.0, 1570.0, 1360.0, 1910.0), "zone": "mylapore", "widths": (4.0, 9.0), "depths": (7.0, 13.0),
     "min_depth": 4.0, "floors": ((0.2, 1, 1), (0.65, 2, 1), (1.01, 3, 1)),
     "water_margin": 10.0,  # the temple tank's side of the street stays open
     # Plots the fill skips because a street prop stands in front: a house set back behind it
     # (East Mada tea stall, beside Kalathi). Corners: front, front, back, back.
     "set_back": [[(1305.2, 1854.7), (1301.5, 1864.5), (1307.1, 1866.6), (1310.8, 1856.8)]]},
    # Dec 31 owner: the side streets round the Mada Streets too, fronts without gaps.
    {"flag": 7, "roads": None, "box": (880.0, 1430.0, 1450.0, 2000.0), "zone": "mylapore", "widths": (4.0, 9.0),
     "depths": (6.0, 13.0), "min_depth": 3.5, "floors": ((0.25, 1, 1), (0.7, 2, 1), (1.01, 3, 1)),
     "water_margin": 10.0},
    # Dec 31 owner: the same along every road in the map; lots take the zone they stand in.
    {"flag": 8, "roads": None, "box": None, "zone": None, "widths": (4.5, 11.0), "depths": (7.0, 14.0),
     "min_depth": 4.0, "floors": ((0.22, 1, 1), (0.68, 2, 1), (0.93, 3, 1), (1.01, 4, 2)), "water_margin": 4.0, "keep_greenery": True},
)


def zone_at(x: float, z: float) -> str:
    """The manifest zone (marina, mylapore ...) a point is in, else ""."""
    best, best_d = "", math.inf
    for zn in ZONES:
        d = math.hypot(x - zn["x"], z - zn["z"])
        if d <= zn["r"] and d < best_d:
            best, best_d = zn["id"], d
    return best


def load(path: Path):
    return json.loads(path.read_text())


def inside(box, x: float, z: float) -> bool:
    return box is None or (box[0] <= x <= box[2] and box[1] <= z <= box[3])


def main() -> int:
    ZONES.extend(load(WORLD / "manifest.json").get("zones", []))
    only = {int(a.split("=")[1]) for a in sys.argv[1:] if a.startswith("--flag=")}
    for cfg in PASSES:
        if not only or cfg["flag"] in only:
            frontage(cfg)
    return 0


def frontage(cfg: dict) -> None:
    flag, zone = cfg["flag"], cfg["zone"]
    graph = load(WORLD / "road_graph.json")
    edges = [e for e in graph["edges"] if (cfg["roads"] is None or e.get("n") in cfg["roads"]) and len(e["pts"]) >= 2
             and any(inside(cfg["box"], p[0], p[1]) for p in e["pts"])]
    xs = [p[0] for e in edges for p in e["pts"]]
    zs = [p[1] for e in edges for p in e["pts"]]
    ox, oz = min(xs) - 80.0, min(zs) - 80.0
    w, h = int((max(xs) + 80.0 - ox) / CELL) + 1, int((max(zs) + 80.0 - oz) / CELL) + 1
    px = lambda x, z: ((x - ox) / CELL, (z - oz) / CELL)  # noqa: E731
    size = float(load(WORLD / "manifest.json")["chunk_size"])
    c0 = (int(math.floor(ox / size)), int(math.floor(oz / size)))
    c1 = (int(math.floor((ox + w * CELL) / size)), int(math.floor((oz + h * CELL) / size)))

    street_img = Image.new("1", (w, h), 0)
    road_img = Image.new("1", (w, h), 0)  # the carriageway alone (no footpaths)
    dr = ImageDraw.Draw(road_img)
    block_img = Image.new("1", (w, h), 0)
    ds, db = ImageDraw.Draw(street_img), ImageDraw.Draw(block_img)
    chunks: dict[Path, dict] = {}
    removed_prev = 0
    for i in range(c0[0], c1[0] + 1):
        for j in range(c0[1], c1[1] + 1):
            f = WORLD / "chunks" / f"c_{i}_{j}.json"
            if not f.exists():
                continue
            d = load(f)
            before = len(d.get("blds", []))
            d["blds"] = [b for b in d.get("blds", []) if b.get("f") != flag]
            removed_prev += before - len(d["blds"])
            chunks[f] = d
            for kind, part in d.get("surf", {}).items():
                if kind not in STREET:
                    continue
                v, idx = part["v"], part["i"]
                for t in range(0, len(idx) - 2, 3):
                    tri = [px(v[2 * idx[t + k]], v[2 * idx[t + k] + 1]) for k in range(3)]
                    ds.polygon(tri, fill=1)
                    if not kind.startswith("walk"):
                        dr.polygon(tri, fill=1)
            for b in d["blds"]:
                if b.get("f") in (1, 2):
                    continue  # infill gives way to the street front
                p = b["p"]
                db.polygon([px(p[k], p[k + 1]) for k in range(0, len(p), 2)], fill=1)
    areas = load(WORLD / "areas.json")
    for kind in ("water", "sea", "beach", "park"):
        for poly in areas.get(kind, []):
            if len(poly) >= 3:
                db.polygon([px(float(q[0]), float(q[1])) for q in poly], fill=1)
                if kind == "water" and cfg.get("water_margin"):
                    ring = [px(float(q[0]), float(q[1])) for q in poly]
                    db.line(ring + ring[:1], fill=1, width=int(2 * cfg["water_margin"] / CELL))
    for model in load(WORLD / "landmark_models.json").get("models", []):
        for key in ("clear", "clear_fill"):
            if len(model.get(key, [])) >= 3:
                db.polygon([px(float(q[0]), float(q[1])) for q in model[key]], fill=1)

    def dot(x: float, z: float, r: float) -> None:
        a, b = px(x, z)
        db.ellipse([a - r / CELL, b - r / CELL, a + r / CELL, b + r / CELL], fill=1)

    # Roundabout islands and the flyover decks: nothing is built on or under them.
    for isl in load(WORLD / "roundabouts.json")["islands"]:
        p = isl["poly"]
        db.polygon([px(p[k], p[k + 1]) for k in range(0, len(p), 2)], fill=1)
    decks = load(WORLD / "flyovers.json")["decks"]
    loop = [d for d in decks if d["flyover"] == "Anna Flyover"][-1]
    db.polygon([px(q[0], q[2]) for q in loop["pts"]], fill=1)  # the lawn inside the loop ramp
    for deck in decks:
        db.line([px(q[0], q[2]) for q in deck["pts"]], fill=1, width=int((deck["w"] + 2.0) / CELL))

    manifest = load(WORLD / "manifest.json")
    for lm in manifest["landmarks"]:
        if lm["kind"] not in ("model", "park"):
            dot(lm["x"], lm["z"], 20.0)
    for s in manifest.get("auto_stands", []) + manifest.get("services", []):
        dot(s["x"], s["z"], 12.0)
    for p in load(WORLD / "city_props.json").get("props", []):
        dot(float(p["x"]), float(p["z"]), 16.0 if p.get("model") == "slum_cluster" else 4.0)
    stops = load(WORLD / "bus_stops.json")
    for s in stops.get("stops", []) if isinstance(stops, dict) else stops:
        dot(float(s["x"]), float(s["z"]), 6.0)
    for f in sorted((ROOT / "data/missions/side_quests").glob("sq_*.tres")):
        for a, b in re.findall(r"Vector3\((-?[\d.]+), 0, (-?[\d.]+)\)", f.read_text()):
            dot(float(a), float(b), 11.0)
    def points(obj):
        if isinstance(obj, dict):
            if "x" in obj and "z" in obj and isinstance(obj["x"], (int, float)):
                yield float(obj["x"]), float(obj["z"])
            for v in obj.values():
                yield from points(v)
        elif isinstance(obj, list):
            if len(obj) >= 2 and all(isinstance(v, (int, float)) for v in obj[:2]) and abs(obj[0]) < 5000 and abs(obj[1]) < 5000:
                yield float(obj[0]), float(obj[1])
            else:
                for v in obj:
                    yield from points(v)

    for name in FIXTURE_FILES:
        f = WORLD / name
        if f.exists():
            for x, z in points(load(f)):
                if ox <= x <= ox + w * CELL and oz <= z <= oz + h * CELL:
                    dot(x, z, 1.5)
    for i in range(c0[0], c1[0] + 1):
        for j in range(c0[1], c1[1] + 1):
            f = WORLD / "dress" / f"c_{i}_{j}.json"
            if f.exists():
                d = load(f)
                for key, r in FIXTURES.items():
                    for it in d.get(key, []):
                        if isinstance(it, list) and len(it) >= 2 and isinstance(it[0], (int, float)):
                            dot(float(it[0]), float(it[1]), r)
    lc = load(WORLD / "landmark_compounds.json")
    for segs in list(lc.get("walls", {}).values()) + list(lc.get("gates", {}).values()):
        for s in segs:
            db.line([px(s[1], s[2]), px(s[3], s[4])], fill=1, width=3)
    street = np.array(street_img, dtype=bool)
    road = np.array(road_img, dtype=bool)
    blocked = np.array(block_img, dtype=bool) | street

    def cell(x: float, z: float):
        a, b = int((x - ox) / CELL), int((z - oz) / CELL)
        return (b, a) if 0 <= a < w and 0 <= b < h else None

    def is_street(x: float, z: float) -> bool:
        c = cell(x, z)
        return c is not None and bool(street[c])

    def quad_cells(q):
        """(row slice, col slice, local mask) of a lot: rastered in a small window, not the map."""
        pts = [px(*p) for p in q]
        a0 = max(0, int(min(p[0] for p in pts)) - 1)
        a1 = min(w, int(max(p[0] for p in pts)) + 2)
        b0 = max(0, int(min(p[1] for p in pts)) - 1)
        b1 = min(h, int(max(p[1] for p in pts)) + 2)
        img = Image.new("1", (max(1, a1 - a0), max(1, b1 - b0)), 0)
        ImageDraw.Draw(img).polygon([(p[0] - a0, p[1] - b0) for p in pts], fill=1)
        return slice(b0, b1), slice(a0, a1), np.array(img, dtype=bool)

    # Stations along every carriageway: centre point, unit direction, normal.
    lots = []
    rng = random.Random(SEED)
    for e in sorted(edges, key=lambda e: (round(e["pts"][0][0], 1), round(e["pts"][0][1], 1))):
        pts = e["pts"]
        stations = []
        for a, b in zip(pts, pts[1:]):
            seg = math.dist(a, b)
            if seg < 0.1:
                continue
            ux, uz = (b[0] - a[0]) / seg, (b[1] - a[1]) / seg
            for k in range(int(seg / STEP)):
                t = k * STEP
                x, z = a[0] + ux * t, a[1] + uz * t
                stations.append((x, z, ux, uz) if inside(cfg["box"], x, z) else (math.inf, math.inf, ux, uz))
        for side in (-1.0, 1.0):
            front = []
            for x, z, ux, uz in stations:
                nx, nz = -uz * side, ux * side
                d = None
                if not math.isinf(x) and (is_street(x, z) or is_street(x + nx * 2.0, z + nz * 2.0)):
                    t = 0.5
                    while t < MAX_REACH:
                        if not is_street(x + nx * t, z + nz * t):
                            # Must stay off the street for a while (not a median gap).
                            if all(not is_street(x + nx * (t + s), z + nz * (t + s)) for s in (1.0, 3.0, 6.0)):
                                d = t
                            break
                        t += 0.5
                front.append(None if d is None else (x + nx * (d + FRONT_GAP), z + nz * (d + FRONT_GAP), nx, nz))
            k = 0
            while k < len(front):
                if front[k] is None:
                    k += 1
                    continue
                width = rng.uniform(*cfg["widths"])
                n_st = max(2, int(width / STEP))
                j = min(k + n_st, len(front) - 1)
                # The lot ends early at a gap (side road) or a jump in the street edge.
                end = k
                while end + 1 <= j and front[end + 1] is not None and \
                        math.dist(front[end + 1][:2], front[end][:2]) < STEP * 3.0:
                    end += 1
                if (end - k) * STEP < min(4.0, cfg["widths"][0] - 0.5):
                    k = end + 1
                    continue
                a, b = front[k], front[end]
                fx, fz = b[0] - a[0], b[1] - a[1]
                fl = math.hypot(fx, fz)
                nx, nz = (a[2] + b[2]) / 2, (a[3] + b[3]) / 2
                nl = math.hypot(nx, nz) or 1.0
                nx, nz = nx / nl, nz / nl
                placed = False
                depth = rng.uniform(*cfg["depths"])
                while depth >= cfg["min_depth"]:
                    q = [(a[0], a[1]), (b[0], b[1]), (b[0] + nx * depth, b[1] + nz * depth), (a[0] + nx * depth, a[1] + nz * depth)]
                    rs, cs, mask = quad_cells(q)
                    if not (mask & blocked[rs, cs]).any():
                        blocked[rs, cs] |= mask
                        lots.append((q, fl))
                        placed = True
                        break
                    depth -= 2.0
                k = end + 1 if placed else k + 2

    lots += [(q, math.dist(q[0], q[1])) for q in cfg.get("set_back", [])]

    # Write the lots, removing infill they overlap.
    def tri_area(q):
        return sum(q[i - 1][0] * q[i][1] - q[i][0] * q[i - 1][1] for i in range(len(q))) / 2.0

    lot_masks_img = Image.new("1", (w, h), 0)
    dl = ImageDraw.Draw(lot_masks_img)
    for q, _ in lots:
        dl.polygon([px(*p) for p in q], fill=1)
    lot_mask = np.array(lot_masks_img, dtype=bool)

    def on_lot(x: float, z: float) -> bool:
        c = cell(x, z)
        return c is not None and bool(lot_mask[c])

    gone_fill = []
    for f, d in chunks.items():
        kept = []
        for b in d["blds"]:
            p = b["p"]
            if b.get("f") in (1, 2):
                n = len(p) // 2
                cx, cz = sum(p[0::2]) / n, sum(p[1::2]) / n
                hits = sum(on_lot(p[2 * m], p[2 * m + 1]) for m in range(n)) + on_lot(cx, cz)
                if hits:
                    gone_fill.append(p)
                    continue
            kept.append(b)
        d["blds"] = kept
    heights_rng = random.Random(SEED + 1)
    added = 0
    for q, fl in lots:
        if tri_area(q) > 0:  # same winding as the shipped footprints
            q = [q[0], q[3], q[2], q[1]]
        cx = sum(p[0] for p in q) / 4
        cz = sum(p[1] for p in q) / 4
        r = heights_rng.random()
        floors = next(base + int(heights_rng.random() * spread) for limit, base, spread in cfg["floors"] if r < limit)
        bld = {"p": [round(v, 2) for p in q for v in p], "h": round(floors * 3.2 + heights_rng.uniform(0.2, 1.2), 2), "k": "",
               "z": zone if zone is not None else zone_at(cx, cz), "s": heights_rng.randrange(9973), "f": flag}
        if any(set(map(tuple, q)) == set(s) for s in cfg.get("set_back", [])):
            bld["sb"] = 1  # behind a street prop: no named shop goes here
        f = WORLD / "chunks" / f"c_{int(math.floor(cx / size))}_{int(math.floor(cz / size))}.json"
        if f not in chunks:
            continue
        chunks[f]["blds"].append(bld)
        added += 1
    for f, d in chunks.items():
        f.write_text(json.dumps(d, separators=(",", ":")))

    # City-wide pass: trees and dogs are not removed, they move out to the footpath edge in front
    # of the building that took their place (Chennai keeps its street trees).
    lot_id = None
    if cfg.get("keep_greenery"):
        ids = Image.new("I", (w, h), 0)
        di = ImageDraw.Draw(ids)
        for n_, (q, _) in enumerate(lots):
            di.polygon([px(*p) for p in q], fill=n_ + 1)
        lot_id = np.array(ids, dtype=np.int32)

    def to_front(x: float, z: float):
        """Just in front of the lot standing at (x, z), or None if that is not clear."""
        c = cell(x, z)
        n_ = int(lot_id[c]) - 1 if c is not None else -1
        if n_ < 0:
            return None
        q = lots[n_][0]
        (ax, az), (bx, bz) = q[0], q[1]
        ln = math.hypot(bx - ax, bz - az) or 1.0
        tx, tz = (bx - ax) / ln, (bz - az) / ln
        u = min(max((x - ax) * tx + (z - az) * tz, 0.3), ln - 0.3)
        nx, nz = -tz, tx
        if (sum(p[0] for p in q) / 4 - ax) * nx + (sum(p[1] for p in q) / 4 - az) * nz > 0:
            nx, nz = -nx, -nz
        out = (round(ax + tx * u + nx * 0.25, 2), round(az + tz * u + nz * 0.25, 2))
        c = cell(*out)
        r = int(1.2 / CELL)  # trunk and root flare stay off the carriageway
        if c is None or on_lot(*out) or road[max(0, c[0] - r):c[0] + r + 1, max(0, c[1] - r):c[1] + r + 1].any():
            return None
        return out

    # Things standing on the new lots: dress points, plot and compound walls, name boards.
    dress_gone = walls_gone = boards_gone = 0
    for i in range(c0[0], c1[0] + 1):
        for j in range(c0[1], c1[1] + 1):
            f = WORLD / "dress" / f"c_{i}_{j}.json"
            if f.exists():
                d = load(f)
                changed = False
                for key in POINT_KEYS:
                    items = d.get(key, [])
                    kept = []
                    for it in items:
                        if not on_lot(float(it[0]), float(it[1])):
                            kept.append(it)
                        elif lot_id is not None and key in ("trees", "dogs"):
                            moved = to_front(float(it[0]), float(it[1]))
                            if moved is not None:
                                kept.append([moved[0], moved[1], *it[2:]])
                                changed = True
                    if len(kept) != len(items):
                        dress_gone += len(items) - len(kept)
                        d[key] = kept
                        changed = True
                if changed:
                    f.write_text(json.dumps(d, separators=(",", ":")))
            f = WORLD / "plots" / f"c_{i}_{j}.json"
            if f.exists():
                d = load(f)
                changed = False
                for key in ("walls", "gates"):
                    segs = d.get(key, [])
                    kept = [s for s in segs if not (on_lot(s[0], s[1]) or on_lot(s[2], s[3]) or on_lot((s[0] + s[2]) / 2, (s[1] + s[3]) / 2))]
                    if len(kept) != len(segs):
                        walls_gone += len(segs) - len(kept)
                        d[key] = kept
                        changed = True
                if changed:
                    f.write_text(json.dumps(d, separators=(",", ":")))
    comp = load(WORLD / "compounds.json")
    for key, segs in comp.get("chunks", {}).items():
        kept = [s for s in segs if not (on_lot(s[0], s[1]) or on_lot(s[2], s[3]))]
        walls_gone += len(segs) - len(kept)
        comp["chunks"][key] = kept
    (WORLD / "compounds.json").write_text(json.dumps(comp, separators=(",", ":")))
    names = load(WORLD / "building_names.json")
    gone_cells = Image.new("1", (w, h), 0)
    dg = ImageDraw.Draw(gone_cells)
    for p in gone_fill:
        dg.polygon([px(p[k], p[k + 1]) for k in range(0, len(p), 2)], fill=1)
    gone_mask = np.array(gone_cells, dtype=bool)
    kept = []
    for n in names:
        c = cell(float(n[0]), float(n[1]))
        near = c is not None and (gone_mask[max(0, c[0] - 4):c[0] + 5, max(0, c[1] - 4):c[1] + 5].any())
        if near or on_lot(float(n[0]), float(n[1])):
            boards_gone += 1
        else:
            kept.append(n)
    (WORLD / "building_names.json").write_text(json.dumps(kept, separators=(",", ":")))
    # Shopkeepers and customers at the new shop fronts (place_street_life.py rules: a keeper
    # 0.8 m out of every 7 m bay, one or two customers facing the shop). Shop people already
    # standing at a lot's front (an earlier run's) are replaced, so the pass stays idempotent.
    fronts = []
    for q, fl in lots:
        (ax, az), (bx, bz) = q[0], q[1]
        ln = math.hypot(bx - ax, bz - az)
        if ln < 3.0:
            continue
        tx, tz = (bx - ax) / ln, (bz - az) / ln
        cx, cz = sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4
        nx, nz = -tz, tx
        if (cx - ax) * nx + (cz - az) * nz > 0:  # point away from the lot, at the street
            nx, nz = -nx, -nz
        fronts.append((ax, az, tx, tz, nx, nz, ln))
    keepers = 0
    for i in range(c0[0], c1[0] + 1):
        for j in range(c0[1], c1[1] + 1):
            f = WORLD / "dress" / f"c_{i}_{j}.json"
            if not f.exists():
                continue
            d = load(f)
            x0, z0, x1, z1 = i * size, j * size, (i + 1) * size, (j + 1) * size
            mine = [fr for fr in fronts if x0 - 20 <= fr[0] < x1 + 20 and z0 - 20 <= fr[1] < z1 + 20]
            if not mine:
                continue

            def at_front(x: float, z: float) -> bool:
                for ax, az, tx, tz, nx, nz, ln in mine:
                    u = (x - ax) * tx + (z - az) * tz
                    v = (x - ax) * nx + (z - az) * nz
                    if -0.5 <= u <= ln + 0.5 and 0.0 <= v <= 2.6:
                        return True
                return False

            people = [p for p in d.get("shop_people", []) if int(p[4]) == 2 or not at_front(float(p[0]), float(p[1]))]
            busy = [(float(t[0]), float(t[1]), 0.7) for t in d.get("trees", []) + d.get("poles", []) + d.get("lamps", [])]
            busy += [(float(t[0]), float(t[1]), 1.3) for t in d.get("parking", [])]
            busy += [(float(t[0]), float(t[1]), 1.7) for t in d.get("stalls", []) + d.get("carts", [])]
            for ax, az, tx, tz, nx, nz, ln in mine:
                if not (x0 <= ax < x1 and z0 <= az < z1):
                    continue  # each front is written once, into the chunk its first corner is in
                bays = max(1, int(round(ln / SHOP_BAY_M)))
                out_yaw = math.atan2(nx, nz)
                for k in range(bays):
                    c = (k + 0.5) / bays * ln
                    cx, cz = ax + tx * c, az + tz * c
                    spots = [(0.35 * (h01(cx, cz, 20.0) - 0.5), 0.8, out_yaw, 0)]
                    for q in range(1 + int(h01(cx, cz, 21.0) * 2.2)):
                        side = (h01(cx, cz, 22.0 + q) - 0.5) * 2.6
                        spots.append((side, 1.55 + 0.6 * h01(cx, cz, 25.0 + q), out_yaw + math.pi + (h01(cx, cz, 28.0 + q) - 0.5) * 0.9, 1))
                    for along, out, yaw, kind in spots:
                        px_, pz_ = cx + tx * along + nx * out, cz + tz * along + nz * out
                        if on_lot(px_, pz_) or any(math.hypot(px_ - bx_, pz_ - bz_) < r for bx_, bz_, r in busy):
                            continue
                        if any(math.hypot(px_ - float(q_[0]), pz_ - float(q_[1])) < 0.6 for q_ in people[-6:]):
                            continue
                        people.append([round(px_, 2), round(pz_, 2), round(yaw, 2), int(h01(px_, pz_, 31.0) * SHOP_MODELS), kind])
                        keepers += 1
            d["shop_people"] = people
            f.write_text(json.dumps(d, separators=(",", ":")))
    print(f"Street frontage: {keepers} shop people at the new fronts")
    print(f"Street frontage: {added} lots (replacing {len(gone_fill)} infill blocks, {removed_prev} old lots); "
          f"cleared {dress_gone} dress points, {walls_gone} walls, {boards_gone} name boards")


if __name__ == "__main__":
    raise SystemExit(main())
