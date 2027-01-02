#!/usr/bin/env python3
"""Put the kerb stalls back after the city-wide street frontage pass.

Dec 31: build_frontage.py's city-wide pass removed every stall standing where a new lot went,
which took the map from ~1,500 stalls to ~700 (tests/test_city_density.py needs 1,200). This
pass keeps the stalls still there and adds more on free kerb, markets first: the whole footprint
is off the carriageway, outside buildings, landmark sites, water and flyover decks, and clear of
the other things already standing on the footpath. Deterministic; run it last, after the dress
and frontage passes. It only adds, up to TARGET.
    python3 tools/osm/restore_stalls.py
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

ROOT = Path(__file__).resolve().parents[2]
WORLD = ROOT / "data" / "world"
CELL = 0.4
TARGET = 1350          # the test floor is 1,200; leave room for later clearing
HW, HD = 1.75, 1.2     # half width / depth of the largest stall (3.4 m x 2.4 m)
SPACING = 9.0
KERB_GAPS = (0.35, 0.9, 1.8, 3.0)  # stall front this far behind the carriageway edge
SEED = 270102
MARKETS = {"mylapore": 3.0, "t_nagar": 3.0, "anna_salai": 2.0}
# dress key / world file -> keep-out radius (m) round each point
DRESS = {"trees": 0.8, "poles": 0.6, "lamps": 0.6, "xfmr": 2.6, "parking": 1.4, "barricades": 0.9,
         "carts": 1.6, "booths": 2.5, "beach_fence": 0.8, "dogs": 0.4, "kolams": 0.8}
FILES = {"signal_posts.json": 1.0, "street_signs.json": 1.0, "police_booths.json": 2.5, "carts.json": 1.6,
         "road_works.json": 6.0, "roundabouts.json": 12.0, "sound_spots.json": 1.0, "bus_stops.json": 7.0}


def load(path: Path):
    return json.loads(path.read_text())


def points(obj):
    """Every (x, z) in a world file: dicts with x / z, or number lists [x, z, ...]."""
    if isinstance(obj, dict):
        if "x" in obj and "z" in obj:
            yield float(obj["x"]), float(obj["z"])
        else:
            for v in obj.values():
                yield from points(v)
    elif isinstance(obj, list):
        if len(obj) >= 2 and all(isinstance(v, (int, float)) for v in obj[:2]):
            yield float(obj[0]), float(obj[1])
        else:
            for v in obj:
                yield from points(v)


def main() -> int:
    manifest = load(WORLD / "manifest.json")
    size = float(manifest["chunk_size"])
    graph = load(WORLD / "road_graph.json")
    xs = [p[0] for e in graph["edges"] for p in e["pts"]]
    zs = [p[1] for e in graph["edges"] for p in e["pts"]]
    x0, z0 = min(xs) - 60.0, min(zs) - 60.0
    w, h = int((max(xs) + 60.0 - x0) / CELL) + 1, int((max(zs) + 60.0 - z0) / CELL) + 1
    px = lambda x, z: ((x - x0) / CELL, (z - z0) / CELL)  # noqa: E731
    img = Image.new("1", (w, h), 0)
    draw = ImageDraw.Draw(img)

    def dot(x: float, z: float, r: float) -> None:
        a, b = px(x, z)
        draw.ellipse([a - r / CELL, b - r / CELL, a + r / CELL, b + r / CELL], fill=1)

    def line(a, b, width: float) -> None:
        draw.line([px(*a), px(*b)], fill=1, width=max(1, int(width / CELL)))

    for ch in manifest["chunks"]:
        d = load(WORLD / "chunks" / f"c_{ch[0]}_{ch[1]}.json")
        for kind, part in d.get("surf", {}).items():
            if kind.removesuffix("_up") not in ("road", "lane", "junction", "centre"):
                continue
            v, idx = part["v"], part["i"]
            for k in range(0, len(idx), 3):
                tri = [px(v[2 * idx[k + m]], v[2 * idx[k + m] + 1]) for m in range(3)]
                draw.polygon(tri, fill=1, outline=1)
        for b in d.get("blds", []):
            p = b["p"]
            draw.polygon([px(p[n], p[n + 1]) for n in range(0, len(p), 2)], fill=1, outline=1)
    for e in graph["edges"]:
        for a, b in zip(e["pts"], e["pts"][1:]):
            line(a, b, float(e["w"]) + 0.4)
    flyovers = load(WORLD / "flyovers.json")
    decks = list(flyovers["decks"])
    if "thiruvika" in flyovers:
        decks.append({"pts": flyovers["thiruvika"]["deck"], "w": 7.0})
    for deck in decks:
        for a, b in zip(deck["pts"], deck["pts"][1:]):
            line(a[:2], b[:2], float(deck.get("w", 8.0)) + 3.0)
    areas = load(WORLD / "areas.json")
    for name in ("water", "sea", "beach"):
        for poly in areas.get(name, []):
            if len(poly) >= 3:
                draw.polygon([px(q[0], q[1]) for q in poly], fill=1)
    for m in load(WORLD / "landmark_models.json")["models"]:
        for key in ("clear", "clear_fill"):
            if len(m.get(key, [])) >= 3:
                draw.polygon([px(*q) for q in m[key]], fill=1)
    for walls in load(WORLD / "compounds.json")["chunks"].values():
        for s in walls:
            line((s[0], s[1]), (s[2], s[3]), 0.5)
    for f in sorted((WORLD / "plots").glob("c_*.json")):
        d = load(f)
        for s in d.get("walls", []) + d.get("gates", []):
            line((s[0], s[1]), (s[2], s[3]), 0.5)
    for lm in manifest["landmarks"]:
        dot(lm["x"], lm["z"], 14.0)
    for s in manifest.get("auto_stands", []) + manifest.get("services", []):
        dot(s["x"], s["z"], 10.0)
    for name, r in FILES.items():
        if (WORLD / name).exists():
            for x, z in points(load(WORLD / name)):
                dot(x, z, r)
    for p in load(WORLD / "city_props.json").get("props", []):
        dot(float(p["x"]), float(p["z"]), 16.0 if p.get("model") == "slum_cluster" else 3.5)

    for f in sorted((ROOT / "data/missions/side_quests").glob("sq_*.tres")):
        for a, b in re.findall(r"Vector3\((-?[\d.]+), 0, (-?[\d.]+)\)", f.read_text()):
            dot(float(a), float(b), 9.0)
    dress = {f: load(f) for f in sorted((WORLD / "dress").glob("c_*.json"))}
    stalls = []
    for d in dress.values():
        for key, r in DRESS.items():
            for it in d.get(key, []):
                dot(float(it[0]), float(it[1]), r)
        stalls += [(float(s[0]), float(s[1])) for s in d.get("stalls", [])]
    blocked = np.array(img, dtype=bool)

    grid: dict = {}

    def taken(x: float, z: float) -> bool:
        i, j = int(x // SPACING), int(z // SPACING)
        return any(math.hypot(x - a, z - b) < SPACING
                   for di in (-1, 0, 1) for dj in (-1, 0, 1) for a, b in grid.get((i + di, j + dj), ()))

    def keep(x: float, z: float) -> None:
        grid.setdefault((int(x // SPACING), int(z // SPACING)), []).append((x, z))

    for x, z in stalls:
        keep(x, z)
    a_ = np.arange(-HW, HW + 0.01, CELL)
    b_ = np.arange(-HD, HD + 0.01, CELL)
    aa, bb = (m.ravel() for m in np.meshgrid(a_, b_))

    def free(cx: float, cz: float, ux: float, uz: float) -> bool:
        ix = ((cx + aa * ux - bb * uz - x0) / CELL).astype(int)
        iz = ((cz + aa * uz + bb * ux - z0) / CELL).astype(int)
        if ix.min() < 0 or iz.min() < 0 or ix.max() >= w or iz.max() >= h:
            return False
        return not blocked[iz, ix].any()

    zones = manifest["zones"]

    def zone_at(x: float, z: float) -> str:
        near = [(math.hypot(x - q["x"], z - q["z"]), q["id"]) for q in zones]
        near = [n for n, q in zip(near, zones) if n[0] < q["r"]]
        return min(near)[1] if near else ""

    rng = random.Random(SEED)
    spots = []
    for e in graph["edges"]:
        if e["c"] in ("trunk", "motorway"):
            continue
        for a, b in zip(e["pts"], e["pts"][1:]):
            length = math.dist(a, b)
            if length < 2.0 * HW + 1.0:
                continue
            ux, uz = (b[0] - a[0]) / length, (b[1] - a[1]) / length
            t = HW + rng.random() * 3.0
            while t < length - HW:
                for side in (-1.0, 1.0):
                    weight = MARKETS.get(zone_at(a[0] + ux * t, a[1] + uz * t), 1.0)
                    spots.append((rng.random() ** (1.0 / weight), a, ux, uz, t, side, float(e["w"]) * 0.5))
                t += SPACING
    spots.sort(key=lambda s: -s[0])

    types = sorted({int(s[3]) for d in dress.values() for s in d.get("stalls", [])})
    new: dict = {}
    total = len(stalls)
    for _key, a, ux, uz, t, side, half in spots:
        if total >= TARGET:
            break
        nx, nz = -uz * side, ux * side
        for gap in KERB_GAPS:
            off = half + gap + HD
            cx, cz = a[0] + ux * t + nx * off, a[1] + uz * t + nz * off
            if taken(cx, cz) or not free(cx, cz, ux, uz):
                continue
            key = WORLD / "dress" / f"c_{math.floor(cx / size)}_{math.floor(cz / size)}.json"
            if key not in dress:
                continue
            new.setdefault(key, []).append(
                [round(cx, 2), round(cz, 2), round(math.atan2(-nx, -nz), 3), rng.choice(types)])
            keep(cx, cz)
            total += 1
            break
    for f, rows in new.items():
        d = dress[f]
        d["stalls"] = d.get("stalls", []) + rows
        # Shopkeepers placed at the building fronts give way where a stall now stands.
        d["shop_people"] = [p for p in d.get("shop_people", [])
                            if not any(math.hypot(float(p[0]) - r[0], float(p[1]) - r[1]) < 1.9 for r in rows)]
        f.write_text(json.dumps(d, separators=(",", ":")))
    print(f"stalls: {len(stalls)} kept, {total - len(stalls)} added, {total} now")
    return 0 if total >= 1200 else 1


if __name__ == "__main__":
    sys.exit(main())
