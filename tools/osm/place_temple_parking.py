#!/usr/bin/env python3
"""Parked vehicles, police barricades and kolams round Parthasarathy Temple (owner requests, 31 Dec).

Two-wheelers in rows along the temple's north and south walls (kind 0), and cars (1) and share
autos (2) along the kerbs of the streets round it. A parked car or auto keeps LANE_M clear on
each side of the centre line, so the traffic lanes stay open. Writes "parking" records into
data/world/dress; its own rows carry a fifth field (MARK), so a second run replaces them.
"""
import json
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_street_signs import TriGrid  # noqa: E402

WORLD = Path(__file__).resolve().parents[2] / "data" / "world"
# Wall runs (from the OSM outline), inset from the corners and gates; the side faces the street.
RUNS = (((1830.0, -531.6), (1940.0, -527.3), 1.0), ((1830.0, -574.4), (1938.0, -566.5), -1.0))
OUT_M = 1.05
BOX = (1780.0, -620.0, 2030.0, -490.0)  # x0, z0, x1, z1: streets that get parked cars and autos
FORECOURT = (1940.0, -558.0, 1968.0, -532.0)  # the temple's open east forecourt
LANE_M = 2.4   # nearest any parked car or auto comes to a road centre line
HALF = {1: (1.9, 0.85), 2: (1.45, 0.7)}  # half length, half width
SIZE = 250.0
MARK = 1231
# Police barricades flanking the east gate (x, z), in a line north-south; the way in stays open.
BARRICADES = ((1949.5, -557.0), (1949.5, -554.8), (1949.5, -545.2), (1949.5, -543.0))
MAX_KOLAMS = 45
KOLAM_Y = -98.0  # below -50: take the drawn ground


def seg_dist(p, a, b) -> float:
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz or 1.0)))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dz)


def in_poly(p, poly) -> bool:
    inside = False
    for i in range(len(poly)):
        (ax, az), (bx, bz) = poly[i - 1], poly[i]
        if (az > p[1]) != (bz > p[1]) and p[0] < (bx - ax) * (p[1] - az) / (bz - az) + ax:
            inside = not inside
    return inside


def chunk_of(x, z):
    return math.floor(x / SIZE), math.floor(z / SIZE)


def main() -> int:
    rng = random.Random(MARK)
    roads = []
    graph = json.loads((WORLD / "road_graph.json").read_text())
    degree: dict = {}
    for e in graph["edges"]:
        for n in (e["a"], e["b"]):
            degree[n] = degree.get(n, 0) + 1
    junctions = [graph["nodes"][n] for n, k in degree.items() if k >= 3]
    for e in graph["edges"]:
        pts = e["pts"]
        for a, b in zip(pts, pts[1:]):
            roads.append((tuple(a), tuple(b), e["w"] * 0.5))
    x0, z0, x1, z1 = BOX
    keys = {chunk_of(x, z) for x in (x0 - 20, x1 + 20) for z in (z0 - 20, z1 + 20)}
    keys |= {chunk_of(x, z) for x, z, *_ in ((1830.0, -531.0), (1940.0, -574.0))}
    dress, blds, homes = {}, [], []
    drawn = TriGrid()  # the drawn carriageway, which can be wider than the graph's width
    for i, j in keys:
        f = WORLD / "dress" / f"c_{i}_{j}.json"
        if f.exists():
            d = json.loads(f.read_text())
            for key, n in (("parking", 4), ("barricades", 4)):
                if key in d:
                    d[key] = [p for p in d[key] if not (len(p) > n and p[n] == MARK)]
            if "kolams" in d:  # these records take no extra field: the height marks ours
                d["kolams"] = [k for k in d["kolams"] if k[4] != KOLAM_Y]
            dress[(i, j)] = d
        c = WORLD / "chunks" / f"c_{i}_{j}.json"
        if c.exists():
            chunk = json.loads(c.read_text())
            for kind, part in chunk.get("surf", {}).items():
                if kind.removesuffix("_up") in ("road", "lane", "junction", "centre"):
                    v, idx = part["v"], part["i"]
                    for t in range(0, len(idx), 3):
                        drawn.add(*[(v[2 * idx[t + m]], v[2 * idx[t + m] + 1]) for m in range(3)])
            for b in chunk.get("blds", []):
                p = b["p"]
                blds.append(list(zip(p[0::2], p[1::2])))
                if b.get("t") in ("ah", "hs", "ih", "tn", "ap") and b.get("fw"):
                    homes.append((blds[-1], b["fw"][0][0]))
    # The hand-built street pieces (tools/art/temple_street.py): nothing parks into them.
    for m in json.loads((WORLD / "landmark_models.json").read_text())["models"]:
        if not m["id"].startswith("triplicane_"):
            continue
        mc, ms = math.cos(m["yaw"]), math.sin(m["yaw"])
        for cx, _cy, cz, sx, _sy, sz, byaw in m["boxes"]:
            c, s = math.cos(byaw), math.sin(byaw)
            rect = []
            for ux, uz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                lx, lz = ux * (sx * 0.5 + 0.35), uz * (sz * 0.5 + 0.35)
                px, pz = cx + lx * c + lz * s, cz - lx * s + lz * c
                rect.append((m["x"] + px * mc + pz * ms, m["z"] - px * ms + pz * mc))
            blds.append(rect)
    for x, z in BARRICADES:
        d = dress.get(chunk_of(x, z))
        if d is not None:
            d.setdefault("barricades", []).append([x, z, 0.0, 0, MARK])
    kolams = 0
    for poly, wall in sorted(homes, key=lambda h: h[0][0]):
        (ax, az), (bx, bz) = poly[wall - 1], poly[wall]
        ln = math.hypot(bx - ax, bz - az)
        mx, mz = (ax + bx) * 0.5, (az + bz) * 0.5
        if not (x0 <= mx <= x1 and z0 <= mz <= z1) or ln < 2.4 or kolams >= MAX_KOLAMS:
            continue
        nx, nz = (bz - az) / ln, -(bx - ax) / ln
        if in_poly((mx + nx * 0.3, mz + nz * 0.3), poly):
            nx, nz = -nx, -nz
        x, z = mx + nx * 0.95, mz + nz * 0.95
        d = dress.get(chunk_of(x, z))
        near_road = any(seg_dist((x, z), a, b) < h + 0.15 for a, b, h in roads)
        if d is None or near_road or any(in_poly((x, z), q) for q in blds) \
                or any(math.hypot(x - k[0], z - k[1]) < 2.0 for k in d.get("kolams", [])):
            continue
        d.setdefault("kolams", []).append([round(x, 2), round(z, 2), round(math.atan2(nx, nz), 3), rng.randrange(4), KOLAM_Y])
        kolams += 1
    busy = []  # (x, z, radius)
    for d in dress.values():
        for key, r in (("trees", 0.6), ("poles", 0.4), ("lamps", 0.4), ("stalls", 1.6), ("barricades", 1.4), ("xfmr", 1.8),
                       ("shop_people", 0.5), ("kolams", 0.8)):
            busy += [(float(t[0]), float(t[1]), r) for t in d.get(key, [])]
        busy += [(p[0], p[1], 0.5 if p[3] == 0 else 2.0) for p in d["parking"]]
    # The gates, the stalls and pandal of StreetFront.gd stay open.
    busy += [(1946.0, -550.0, 9.0), (1826.0, -552.0, 9.0), (1954.5, -557.8, 2.0), (1961.5, -540.5, 2.0),
             (1821.4, -560.5, 2.0), (1821.2, -543.0, 2.0)]

    def free(x, z, r) -> bool:
        return all(math.hypot(x - a, z - b) > r + br for a, b, br in busy)

    added = {0: 0, 1: 0, 2: 0}

    def put(x, z, yaw, kind) -> None:
        d = dress.get(chunk_of(x, z))
        if d is None:
            return
        d["parking"].append([round(x, 2), round(z, 2), round(yaw, 4), kind, MARK])
        busy.append((x, z, 0.4 if kind == 0 else HALF[kind][0]))
        added[kind] += 1

    for (ax, az), (bx, bz), side in RUNS:
        ln = math.hypot(bx - ax, bz - az)
        ux, uz = (bx - ax) / ln, (bz - az) / ln
        nx, nz = -uz * side, ux * side
        d = 0.0
        while d < ln:
            d += rng.choice((0.8, 0.85, 0.9, 1.0, 3.2))
            x, z = ax + ux * d + nx * OUT_M, az + uz * d + nz * OUT_M
            yaw = math.atan2(-nx, -nz) + rng.uniform(0.25, 0.55)  # nose to the wall, at a slant
            if free(x, z, 0.3) and not drawn.hit(x, z, 0.15):
                put(x, z, yaw, 0)

    for a, b, half in roads:
        ln = math.hypot(b[0] - a[0], b[1] - a[1])
        if ln < 6.0:
            continue
        ux, uz = (b[0] - a[0]) / ln, (b[1] - a[1]) / ln
        for side in (1.0, -1.0):  # 1: the left of travel a->b (India drives on the left)
            nx, nz = uz * side, -ux * side
            d = rng.uniform(2.0, 7.0)
            while d < ln - 2.0:
                kind = 1 if rng.random() < 0.6 else 2
                hl, hw = HALF[kind]
                off = max(LANE_M + hw, half + 0.1)
                x, z = a[0] + ux * d + nx * off, a[1] + uz * d + nz * off
                d += 2 * hl + rng.uniform(1.0, 9.0)
                if not (x0 <= x <= x1 and z0 <= z <= z1) or (FORECOURT[0] <= x <= FORECOURT[2] and FORECOURT[1] <= z <= FORECOURT[3]):
                    continue
                corners = [(x + ux * s * hl + nx * t * hw, z + uz * s * hl + nz * t * hw)
                           for s in (-1, 0, 1) for t in (-1, 1)]
                if any(seg_dist(c, ra, rb) < LANE_M - 0.02 for c in corners for ra, rb, _ in roads):
                    continue
                if any(in_poly(c, poly) for c in corners for poly in blds):
                    continue
                if any(math.hypot(x - jx, z - jz) < 9.0 + hl for jx, jz in junctions):
                    continue
                if free(x, z, hl) and not drawn.hit(x, z, 0.0):
                    put(x, z, math.atan2(ux * side, uz * side), kind)

    for (i, j), d in dress.items():
        (WORLD / "dress" / f"c_{i}_{j}.json").write_text(json.dumps(d, separators=(",", ":")))
    print(f"temple barricades: {len(BARRICADES)}, kolams: {kolams}")
    print(f"temple parking: {added[0]} two-wheelers, {added[1]} cars, {added[2]} autos")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
