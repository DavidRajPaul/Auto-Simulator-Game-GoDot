#!/usr/bin/env python3
"""The showrooms along the T. Nagar (Usman Road) flyover: called by build_flyover.py.

Each stands where the real one does along the road (from the map's own points), facing the deck,
as close as the ground roads allow. Names, emblems and façades are our own (make_usman_art.py).
The chunk buildings they replace are removed; each leaves a footprint marked "x" (drawn by
ShowroomKit.gd) so walkers, plots and later passes still see a building there.
"""
import gzip
import json
import math
import random
from pathlib import Path

WORLD = Path(__file__).resolve().parents[2] / "data" / "world"
DEPTH_M = 14.0

# (x, z of the real shop, width, height, style, sign cell). Placed in this order: the big ones first.
SHOPS = [
    (-2924, 1067, 34, 30, "sails", 1),      # silk store with curved ribs
    (-2986, 984, 26, 33, "grid", 0),        # white grid, mannequins in every window
    (-2913, 945, 24, 27, "tower", 2),       # stone drum tower and a white lift shaft
    (-2862, 535, 24, 28, "arch", 3),        # blue mosaic with gilded arches
    (-2955, 887, 18, 25, "gold", 4),        # gold cladding, vertical signs
    (-2975, 945, 18, 16, "classic", 5),     # cream classical under red roofs
    (-2928, 983, 18, 21, "lattice", 6),     # gold lattice over white mosaic
    (-2960, 857, 24, 23, "diamond", 7),     # diamond screen and a saree billboard
    (-2956, 830, 24, 29, "steps", 15),      # white stepped tower with brown panels
    (-2941, 852, 16, 17, "porthole", 8),
    (-2871, 946, 16, 18, "victorian", 9),   # red brick, iron balconies, spire
    (-2930, 954, 14, 15, "gold", 10),
    (-2861, 699, 22, 16, "arcade", 11),     # long cream arches
    (-3016, 944, 20, 30, "steps", 12),
    (-3041, 951, 14, 11, "tiles", 13),      # low, terracotta roof
    (-2939, 799, 16, 24, "grid", 15),
    (-3032, 1326, 18, 19, "gold", 12),
    (-3040, 1361, 14, 14, "porthole", 13),
    (-2950, 760, 18, 20, "diamond", 14),
    (-2860, 610, 18, 18, "grid", 8),
]
CLEAR_KEYS = ("shop_people", "stalls", "carts", "parking", "trees", "poles", "lamps", "kolams")


def seg_gap(x, z, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz or 1.0)))
    return math.hypot(x - a[0] - t * dx, z - a[1] - t * dz)


class Ground:
    """The ground roads near the flyover, for keeping buildings and stalls off them."""

    def __init__(self, graph, skip, box=(-3250, -2750, 350, 1550)):
        self.segs = []
        for i, e in enumerate(graph["edges"]):
            if i in skip:
                continue
            for a, b in zip(e["pts"], e["pts"][1:]):
                # Any part of the segment in the box counts: some mapped ones are 180 m long.
                if max(a[0], b[0]) > box[0] and min(a[0], b[0]) < box[1] and max(a[1], b[1]) > box[2] and min(a[1], b[1]) < box[3]:
                    self.segs.append((a, b, e["w"] / 2))

    def gap(self, x, z):
        return min((seg_gap(x, z, a, b) - h for a, b, h in self.segs
                    if min(a[0], b[0]) - 120 < x < max(a[0], b[0]) + 120), default=99.0)


def deck_at(line, z):
    """Deck centre x and unit direction (southwards) at z."""
    for a, b in zip(line, line[1:]):
        if a[1] <= z <= b[1] and b[1] > a[1]:
            t = (z - a[1]) / (b[1] - a[1])
            d = math.hypot(b[0] - a[0], b[1] - a[1])
            return a[0] + (b[0] - a[0]) * t, (b[0] - a[0]) / d, (b[1] - a[1]) / d
    return None


def rect(cx, cz, ox, oz, w, d):
    """Corners (and whether a point is inside) of a lot whose front centre faces (ox, oz)."""
    rx, rz = oz, -ox
    return [(cx - rx * w / 2, cz - rz * w / 2), (cx + rx * w / 2, cz + rz * w / 2),
            (cx + rx * w / 2 - ox * d, cz + rz * w / 2 - oz * d), (cx - rx * w / 2 - ox * d, cz - rz * w / 2 - oz * d)]


def within(x, z, lot, grow=0.0, front=0.0):
    cx, cz, ox, oz, w, d = lot
    u = (x - cx) * oz - (z - cz) * ox
    v = (x - cx) * ox + (z - cz) * oz
    return abs(u) <= w / 2 + grow and -d - grow <= v <= front + grow


def samples(lot, step=2.0, grow=0.0):
    cx, cz, ox, oz, w, d = lot
    w, d = w + 2 * grow, d + 2 * grow
    nu, nv = int(w / step) + 1, int(d / step) + 1
    for i in range(nu + 1):
        u = -w / 2 + w * i / nu
        for j in range(nv + 1):
            v = grow - d * j / nv
            yield cx + oz * u + ox * v, cz - ox * u + oz * v


def keep_points():
    """Things a showroom must not be built over."""
    pts = []
    for p in json.loads((WORLD / "police_booths.json").read_text()).get("booths", []):
        pts.append((p[0], p[1]) if isinstance(p, list) else (p["x"], p["z"]))
    stops = json.loads((WORLD / "bus_stops.json").read_text())
    for s in stops.get("stops", []) if isinstance(stops, dict) else stops:
        pts.append((s["x"], s["z"]))
    manifest = json.loads((WORLD / "manifest.json").read_text())
    for s in manifest.get("auto_stands", []) + manifest.get("services", []):
        pts.append((s["x"], s["z"]))
    return pts


def place(line, ground, deck_w):
    keep = keep_points()
    lots, out = [], []
    for sx, sz, width, height, style, sign in SHOPS:
        here = deck_at(line, sz)
        if here is None:
            continue
        side = 1.0 if sx > here[0] else -1.0  # east of the deck or west of it
        found = None
        for w in (width, width * 0.8, width * 0.62):
            for dz in sorted(range(-70, 71, 2), key=abs):
                at = deck_at(line, sz + dz)
                if at is None:
                    continue
                x, tx, tz = at
                nx, nz = tz * side, -tx * side  # from the deck towards the shop
                for off in [deck_w / 2 + 4.0 + 0.5 * k for k in range(0, 41)]:
                    cx, cz = x + nx * off, sz + dz + nz * off
                    lot = (cx, cz, -nx, -nz, w, DEPTH_M)
                    pts = list(samples(lot))
                    if any(ground.gap(px, pz) < 1.0 for px, pz in pts):
                        continue
                    if any(within(px, pz, o, 0.6) for o in lots for px, pz in pts) \
                            or any(within(px, pz, lot, 0.6) for o in lots for px, pz in samples(o)) \
                            or any(within(px, pz, lot, 1.5, 2.0) for px, pz in keep):
                        continue
                    found = lot
                    break
                if found:
                    break
            if found:
                break
        if not found:
            print(f"usman: no room for sign {sign} near ({sx}, {sz})")
            continue
        lots.append(found)
        cx, cz, ox, oz, w, d = found
        out.append({"x": round(cx, 2), "z": round(cz, 2), "ox": round(ox, 4), "oz": round(oz, 4),
                    "w": round(w, 1), "d": d, "h": height, "style": style, "sign": sign})
    return lots, out


def clear(lots):
    removed = 0
    # Only the chunks within reach of a lot: testing the whole map took minutes.
    near = {f"c_{math.floor((l[0] + dx) / 250)}_{math.floor((l[1] + dz) / 250)}"
            for l in lots for dx in (-200, 0, 200) for dz in (-200, 0, 200)}
    for path in sorted(p for p in (WORLD / "chunks").glob("c_*.json") if p.stem in near):
        data = json.loads(path.read_text())
        blds = [b for b in data.get("blds", []) if not b.get("x")]
        old = [b for b in data.get("blds", []) if b.get("x")]  # earlier footprints stay
        keep = []
        for b in blds:
            p = b["p"]
            ring = list(zip(p[0::2], p[1::2]))
            cx, cz = sum(q[0] for q in ring) / len(ring), sum(q[1] for q in ring) / len(ring)
            hit = any(within(cx, cz, l, 0.5, 3.0) or any(within(x, z, l, 0.3) for x, z in ring)
                      or (abs(cx - l[0]) < 60 and any(inside(x, z, ring) for x, z in samples(l))) for l in lots)
            removed += hit
            if not hit:
                keep.append(b)
        key = tuple(int(v) for v in path.stem.split("_")[1:])
        marks = []
        for l in lots:
            if (math.floor(l[0] / 250), math.floor(l[1] / 250)) == key:
                flat = [round(v, 2) for q in rect(*l) for v in q]
                marks.append({"p": flat, "h": 12.0, "x": 1, "t": "sh"})
        marks = old + [m for m in marks if m not in old]
        if len(keep) + len(marks) != len(data.get("blds", [])) or marks != old:
            data["blds"] = keep + marks
            path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False))
    for path in sorted(p for p in (WORLD / "dress").glob("c_*.json") if p.stem in near):
        data = json.loads(path.read_text())
        changed = False
        for key in CLEAR_KEYS:
            rows = data.get(key, [])
            rows2 = [r for r in rows if not (isinstance(r[0], (int, float)) and any(within(r[0], r[1], l, 0.8, 3.0) for l in lots))]
            if len(rows2) != len(rows):
                data[key] = rows2
                changed = True
        if changed:
            data["wires"] = [w for w in data.get("wires", [])
                             if not any(within(w[0], w[1], l, 0.8, 3.0) or within(w[2], w[3], l, 0.8, 3.0) for l in lots)]
            path.write_text(json.dumps(data, separators=(",", ":")))
    for path in sorted(p for p in (WORLD / "plots").glob("c_*.json") if p.stem in near):
        data = json.loads(path.read_text())
        changed = False
        for key in ("walls", "gates"):
            rows = data.get(key, [])
            rows2 = [r for r in rows if not any(within(x, z, l, 1.0, 2.0) for l in lots
                     for x, z in ((r[0], r[1]), (r[2], r[3]), ((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)))]
            if len(rows2) != len(rows):
                data[key] = rows2
                changed = True
        if changed:
            path.write_text(json.dumps(data, separators=(",", ":")))
    return removed


def inside(x, z, ring):
    hit = False
    for (ax, az), (bx, bz) in zip(ring, ring[1:] + ring[:1]):
        if (az > z) != (bz > z) and x < (bx - ax) * (z - az) / (bz - az) + ax:
            hit = not hit
    return hit


# The suburban lines under the Kodambakkam bridge: the strip they run in, fenced and built over by nothing.
from build_street_signs import TriGrid

RAIL_X, RAIL_Z = (-3037.0, -3008.0), (-700.0, -420.0)


# The main line beside Bazulla, north to south, as far as the south-west arm's landing.
LINE_X, LINE_Z = (-3240.0, -3000.0), (-420.0, 560.0)
TRACK_LOTS = []  # filled by railway(); nothing else may be built on these


def main_line(graph, osm, nodes):
    """Track pieces [x1, z1, x2, z2] of the mapped line, left off where a ground road crosses."""
    ground = Ground(graph, set(), (*LINE_X, *LINE_Z))
    tracks = []
    for way in osm:
        if way["type"] != "way" or way.get("tags", {}).get("railway") != "rail":
            continue
        pts = way.get("geometry") or [nodes[i] for i in way["nodes"] if i in nodes]
        pts = [((p["lon"] - 80.259) * 108445, -(p["lat"] - 13.049) * 110800) for p in pts]
        for a, b in zip(pts, pts[1:]):
            n = max(1, math.ceil(math.dist(a, b) / 10.0))
            for i in range(n):
                p, q = [(a[0] + (b[0] - a[0]) * t / n, a[1] + (b[1] - a[1]) * t / n) for t in (i, i + 1)]
                mid = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
                if not (LINE_X[0] < mid[0] < LINE_X[1] and LINE_Z[0] <= mid[1] <= LINE_Z[1]):
                    continue
                if any(ground.gap(x, z) < 2.0 for x, z in (p, mid, q)):
                    continue
                tracks.append([round(p[0], 2), round(p[1], 2), round(q[0], 2), round(q[1], 2)])
    return tracks


def beside_tracks(x, z, tracks, reach):
    return any(seg_gap(x, z, (t[0], t[1]), (t[2], t[3])) < reach for t in tracks
               if abs(t[0] - x) < 30 and abs(t[1] - z) < 30)


def railway(graph):
    """The mapped tracks inside the strip, after clearing the houses that were drawn over them."""
    lots = [(RAIL_X[1], z + 20.0, 1.0, 0.0, 40.0, RAIL_X[1] - RAIL_X[0])
            for z in range(int(RAIL_Z[0]), int(RAIL_Z[1]), 40)]
    lots.append((-3144.8, -564.0, 1.0, 0.0, 11.0, 11.4))  # two shops drawn where the deck passes
    osm = json.loads(gzip.decompress((WORLD.parent / "osm" / "chennai_mvp.osm.json.gz").read_bytes()))["elements"]
    nodes = {e["id"]: e for e in osm if e["type"] == "node"}
    line = main_line(graph, osm, nodes)
    TRACK_LOTS.clear()
    for x1, z1, x2, z2 in line:
        length = math.hypot(x2 - x1, z2 - z1)
        nx, nz = -(z2 - z1) / length, (x2 - x1) / length
        TRACK_LOTS.append(((x1 + x2) / 2 + nx * 3.5, (z1 + z2) / 2 + nz * 3.5, nx, nz, length + 0.5, 7.0))
    removed = clear(lots + TRACK_LOTS)
    tracks = []
    for way in osm:
        if way["type"] != "way" or way.get("tags", {}).get("railway") != "rail":
            continue
        pts = way.get("geometry") or [nodes[i] for i in way["nodes"] if i in nodes]
        pts = [((p["lon"] - 80.259) * 108445, -(p["lat"] - 13.049) * 110800) for p in pts]
        for a, b in zip(pts, pts[1:]):
            lo, hi = sorted((a[1], b[1]))
            z0, z1 = max(lo, RAIL_Z[0]), min(hi, RAIL_Z[1])
            if z1 - z0 < 0.5:
                continue
            ends = [a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) for z in (z0, z1)]
            if all(RAIL_X[0] < x < RAIL_X[1] for x in ends):
                tracks.append([round(ends[0], 2), round(z0, 2), round(ends[1], 2), round(z1, 2)])
    print(f"railway: {len(tracks)} track pieces, {removed} buildings cleared")
    return {"x": list(RAIL_X), "z": list(RAIL_Z), "tracks": tracks + line}


# Along Arcot Road both ends of the Kodambakkam bridge: the temple tower by its west foot and the
# white mosque with its minaret farther east, both on the north side and both drawn from outside only.
MOSQUE_X = -3180.0
TEMPLE_FRONT = (-3367.0, -576.0)  # the middle of the east compound wall
STALL_X, STALL_Z = (-3356.0, -3350.1, -3344.2), -572.0
TEMPLE_TREES = [[-3376.5, -562.9, 14, 0.85, 31], [-3388.0, -570.0, 16, 1.0, 77]]
TEMPLE_BIKES = [[-3368.4, -562.4, 1.5708, 0], [-3365.9, -568.4, 0.15, 0], [-3365.8, -583.5, -0.1, 0]]
SIGN_COUNT, BOARD_COUNT = 32, 8


def arcot(graph, decks):
    """A packed row of buildings each side of the bridge, beyond its service roads."""
    pts = sorted((p[0], p[2]) for d in decks for p in d["pts"])
    zs = [p[1] for p in pts]
    ground = Ground(graph, {d["edge"] for d in decks}, (pts[0][0] - 150, pts[-1][0] + 150, min(zs) - 100, max(zs) + 100))
    keep = keep_points()
    taken = []
    for path in (WORLD / "chunks").glob("c_*.json"):
        for b in json.loads(path.read_text()).get("blds", []):
            if b.get("x") and pts[0][0] - 60 < b["p"][0] < pts[-1][0] + 60 and min(zs) - 80 < b["p"][1] < max(zs) + 80:
                taken.append(list(zip(b["p"][0::2], b["p"][1::2])))

    def at(x):
        for a, b in zip(pts, pts[1:]):
            if a[0] <= x <= b[0] and b[0] > a[0]:
                d = math.hypot(b[0] - a[0], b[1] - a[1])
                return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]), (b[0] - a[0]) / d, (b[1] - a[1]) / d
        end = pts[0] if x < pts[0][0] else pts[-1]
        return end[1], 1.0, 0.0

    def fit(x, side, w, depth, lots):
        z, ux, uz = at(x)
        nx, nz = uz * side, -ux * side  # side +1 is north
        past = 7.2
        for k in range(0, 19):  # clear the service road first, so shops face across it
            off = 7.2 + k * 0.5
            if ground.gap(x + nx * off, z + nz * off) < 1.0:
                past = off + 0.5
        for k in range(0, 31):
            off = past + 0.5 * k
            lot = (x + nx * off, z + nz * off, -nx, -nz, w, depth)
            mine = list(samples(lot, 1.5))
            if any(ground.gap(px, pz) < 0.9 or RAIL_X[0] - 0.5 < px < RAIL_X[1] + 0.5 for px, pz in mine):
                continue
            if any(inside(px, pz, ring) for ring in taken for px, pz in mine) \
                    or any(within(px, pz, o, 0.15) for o in lots for px, pz in mine) \
                    or any(within(px, pz, lot, 0.15) for o in lots for px, pz in samples(o, 1.5)) \
                    or any(within(px, pz, lot, 1.5, 2.0) for px, pz in keep):
                continue
            return lot
        return None

    def row(lot, **more):
        cx, cz, ox, oz, w, d = lot
        return {"x": round(cx, 2), "z": round(cz, 2), "ox": round(ox, 4), "oz": round(oz, 4),
                "w": round(w, 1), "d": round(d, 1), **more}

    # The temple corner is fixed to the real junction: its tower faces east onto Varadarajapet
    # Main Road, with the stalls across the corner facing south onto Arcot Road.
    temple = (TEMPLE_FRONT[0], TEMPLE_FRONT[1], 1.0, 0.0, 22.0, 18.0)
    stalls = [(x, STALL_Z, 0.0, 1.0, 5.8, 8.0) for x in STALL_X]
    road = (TEMPLE_FRONT[0] + 6.5, -565.0, 1.0, 0.0, 70.0, 6.3)  # the side road, drawn only
    approach = (pts[0][0], pts[0][1], 1.0, 0.0, 10.0, 28.0)  # the way onto the west ramp stays open
    lots, out = [temple, road, approach, *stalls], {"temple": row(temple), "stalls": [row(s) for s in stalls]}
    for key, x0, w, depth in (("mosque", MOSQUE_X, 24.0, 12.0),):
        for dx in sorted(range(-60, 61, 3), key=abs):
            lot = fit(x0 + dx, 1.0, w, depth, lots) or fit(x0 + dx, 1.0, w, 7.0, lots)
            if lot:
                lots.append(lot)
                out[key] = row(lot)
                break
    rng = random.Random(9612)
    names = list(range(SIGN_COUNT))
    rng.shuffle(names)
    shops = []
    for side in (1.0, -1.0):
        x = pts[0][0] - 20.0
        while x < pts[-1][0] - 6.0:
            w = rng.uniform(8.0, 15.0)
            lot = None
            for tw, depth in ((w, 11.0), (w * 0.8, 8.0), (6.0, 6.0), (4.5, 4.5)):
                lot = fit(x + tw / 2, side, tw, depth, lots)
                if lot:
                    break
            if not lot:
                x += 2.0
                continue
            lots.append(lot)
            floors = rng.choice((2, 3, 3, 4, 4, 5))
            shops.append(row(lot, floors=floors, style=rng.randrange(8), sign=names[len(shops) % SIGN_COUNT],
                             blade=names[(len(shops) + 11) % SIGN_COUNT] if rng.random() < 0.45 else -1,
                             board=rng.randrange(BOARD_COUNT) if rng.random() < 0.22 and lot[4] > 7 else -1))
            x += lot[4] + 0.35
    removed = clear(lots)
    for key, rows in (("trees", TEMPLE_TREES), ("parking", TEMPLE_BIKES)):
        for row_ in rows:
            path = WORLD / "dress" / f"c_{math.floor(row_[0] / 250)}_{math.floor(row_[1] / 250)}.json"
            data = json.loads(path.read_text())
            if row_ not in data.get(key, []):
                data[key] = data.get(key, []) + [row_]
                path.write_text(json.dumps(data, separators=(",", ":")))
    print(f"arcot: {len(shops)} frontages, temple True, mosque {'mosque' in out}, {removed} buildings replaced")
    return {**out, "shops": shops}


def clear_under(decks, step=10.0):
    """Removes buildings standing where a deck or its ramp runs."""
    lots = []
    for d in decks:
        for a, b in zip(d["pts"], d["pts"][1:]):
            length = math.hypot(b[0] - a[0], b[2] - a[2])
            if length > 0.5:
                lots.append((b[0], b[2], (b[0] - a[0]) / length, (b[2] - a[2]) / length, d["w"] + 1.0, length))
    return clear(lots)


BAZULLA_SIGNS = 24  # frontage boards in bazulla_signs.png (the rest are landmark and barrier boards)
# North Usman Road corner: the black showroom, and the buildings in the owner's views up the ramp.
SHOWROOM = (-2841.0, 180.5, 0.0, -1.0, 22.0, 15.0)
LANDMARKS = {"apartment": (-2893.0, 148.0, 0.0, 1.0, 17.0, 11.0), "glass": (-2873.0, 149.0, 0.0, 1.0, 14.0, 11.0),
             "inn": (-2934.0, 171.0, 0.0, -1.0, 13.0, 9.0)}


# Past the map edge the south-west arm runs down beside the railway and lands near Subramaniyan
# Nagar: traced by position from the owner's map, scenery only (no road-graph edges out there).
TAIL = [(-3160.0, 197.0), (-3167.0, 260.0), (-3180.0, 375.0), (-3195.0, 420.0), (-3208.0, 462.0), (-3215.0, 505.0)]
TAIL_HEIGHT = [(197.0, 5.8), (375.0, 5.8), (420.0, 3.6), (462.0, 1.6), (505.0, 0.0)]
SERVICE_OFF = 6.0  # centre of the lane beside the tail, west of the deck's centre line


def tail():
    """[x, y, z] every 6 m or so down the south-west arm."""
    out = []
    for a, b in zip(TAIL, TAIL[1:]):
        n = max(1, round(math.dist(a, b) / 6.0))
        for i in range(0 if not out else 1, n + 1):
            x, z = a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n
            y = next((p[1] + (q[1] - p[1]) * (z - p[0]) / (q[0] - p[0])
                      for p, q in zip(TAIL_HEIGHT, TAIL_HEIGHT[1:]) if p[0] <= z <= q[0]), 5.8)
            out.append([round(x, 2), round(y, 2), round(z, 2)])
    return out


def tree_strip(ground, decks, lots):
    """The green strip the arms run through: trees wherever the deck passes close to the line."""
    rng = random.Random(3107)
    drawn = TriGrid()  # every drawn carriageway, which is wider than its edge at junctions
    for path in sorted((WORLD / "chunks").glob("c_-13_*.json")):
        for kind, part in json.loads(path.read_text()).get("surf", {}).items():
            if kind.removesuffix("_up") in ("road", "lane", "junction", "centre"):
                v, idx = part["v"], part["i"]
                for k in range(0, len(idx), 3):
                    drawn.add(*[(v[2 * idx[k + m]], v[2 * idx[k + m] + 1]) for m in range(3)])
    pts = [(p[0], p[2]) for d in decks for p in d["pts"]]
    rows, placed = {}, []
    for x, y, z, ux, uz in _cross(None, decks, 6.0):
        for side in (1.0, -1.0):
            for off in (5.5, 9.0, 13.0):
                tx, tz = x + uz * side * off + rng.uniform(-1.2, 1.2), z - ux * side * off + rng.uniform(-1.2, 1.2)
                near_line = any(within(tx, tz, t, 9.0) for t in TRACK_LOTS)
                if (not near_line or drawn.hit(tx, tz, 0.6) or any(within(tx, tz, t, 1.5) for t in TRACK_LOTS) or ground.gap(tx, tz) < 2.5
                        or any(math.dist((tx, tz), q) < 5.0 for q in pts) or any(within(tx, tz, l, 1.5) for l in lots)
                        or any(math.dist((tx, tz), q) < 4.5 for q in placed)):
                    continue
                placed.append((tx, tz))
                key = f"c_{math.floor(tx / 250)}_{math.floor(tz / 250)}"
                rows.setdefault(key, []).append([round(tx, 2), round(tz, 2), rng.randrange(5),
                                                 round(rng.uniform(0.8, 1.15), 2), rng.randrange(1000)])
    for key, new in rows.items():
        path = WORLD / "dress" / f"{key}.json"
        if path.exists():
            data = json.loads(path.read_text())
            data["trees"] = data.get("trees", []) + new
            path.write_text(json.dumps(data, separators=(",", ":")))
    return len(placed)


def bazulla(graph, decks, closed):
    """The corner showroom, three buildings from the photos and houses along both sides."""
    down = tail()
    pts = [(p[0], p[2]) for d in decks for p in d["pts"]] + [(p[0], p[2]) for p in down]
    box = (min(p[0] for p in pts) - 60, max(p[0] for p in pts) + 60, min(p[1] for p in pts) - 60, max(p[1] for p in pts) + 60)
    ground = Ground(graph, {d["edge"] for d in decks} | closed, box)
    keep = keep_points()

    def free(lot, lots):
        mine = list(samples(lot, 1.5))
        return not (any(within(x, z, t, 1.0) for t in TRACK_LOTS for x, z in mine)
                    or any(ground.gap(x, z) < 0.9 for x, z in mine)
                    or any(math.dist((x, z), q) < 3.6 for x, z in mine for q in pts)
                    or any(within(x, z, o, 0.15) for o in lots for x, z in mine)
                    or any(within(x, z, lot, 0.15) for o in lots for x, z in samples(o, 1.5))
                    or any(within(x, z, lot, 1.5, 2.0) for x, z in keep))

    def row(lot, **more):
        cx, cz, ox, oz, w, d = lot
        return {"x": round(cx, 2), "z": round(cz, 2), "ox": round(ox, 4), "oz": round(oz, 4),
                "w": round(w, 1), "d": round(d, 1), **more}

    lots, out = [], {}
    # The deck and the lane beside it first, so nothing is left standing in them.
    for a, b in zip(down, down[1:]):
        length = math.hypot(b[0] - a[0], b[2] - a[2])
        nx, nz = -(b[2] - a[2]) / length, (b[0] - a[0]) / length  # west
        edge = SERVICE_OFF + 2.7
        lots.append(((a[0] + b[0]) / 2 + nx * edge, (a[2] + b[2]) / 2 + nz * edge, nx, nz, length + 0.5, edge + 3.0))
    for key, want in {"showroom": SHOWROOM, **LANDMARKS}.items():
        cx, cz, ox, oz, w, d = want
        for step in [(u, v) for v in range(0, 13) for u in sorted(range(-12, 13, 2), key=abs)]:
            lot = (cx + step[0], cz - oz * step[1] * 0.5, ox, oz, w, d)
            if free(lot, lots):
                lots.append(lot)
                out[key] = row(lot)
                break
    rng = random.Random(2701)
    houses = []
    for deck, sides, near in [(d, (1.0, -1.0), 5.0) for d in decks] + [({"pts": down}, (-1.0,), SERVICE_OFF + 3.0)]:
        run = 0.0
        for a, b in zip(deck["pts"], deck["pts"][1:]):
            ux, uz = b[0] - a[0], b[2] - a[2]
            length = math.hypot(ux, uz)
            run += length
            if length < 0.5 or run < 5.0:
                continue
            ux, uz = ux / length, uz / length
            for side in sides:
                nx, nz = uz * side, -ux * side
                w = rng.uniform(7.0, 12.0)
                for k in range(0, 18):
                    off = near + k * 0.6
                    lot = (b[0] + nx * off, b[2] + nz * off, -nx, -nz, w, 8.0)
                    if free(lot, lots):
                        lots.append(lot)
                        houses.append(row(lot, floors=rng.choice((2, 3, 3, 4, 4, 5)), style=rng.randrange(8),
                                          sign=len(houses) % BAZULLA_SIGNS, blade=-1,
                                          board=rng.randrange(BOARD_COUNT) if rng.random() < 0.12 else -1))
                        run = 0.0
                        break
    # Second pass: narrower houses wherever a full one would not fit, so no frontage is left bare.
    for deck in decks:
        for x, y, z, ux, uz in _cross(None, [deck], 4.0):
            for side in (1.0, -1.0):
                nx, nz = uz * side, -ux * side
                if any(within(x + nx * o, z + nz * o, l, 1.0) for l in lots for o in range(5, 22, 2)):
                    continue
                for w, off in [(w, 5.0 + k * 0.6) for w in (6.0, 4.5) for k in range(0, 18)]:
                    lot = (x + nx * off, z + nz * off, -nx, -nz, w, w)
                    if free(lot, lots):
                        lots.append(lot)
                        houses.append(row(lot, floors=rng.choice((2, 3, 3, 4)), style=rng.randrange(8),
                                          sign=len(houses) % BAZULLA_SIGNS, blade=-1, board=-1))
                        break
    removed = clear(lots)
    trees = tree_strip(Ground(graph, set(), box), decks + [{"pts": down, "w": 5.0}], lots)
    print(f"bazulla: {trees} trees between the deck and the tracks")
    print(f"bazulla: {len(houses)} frontages, landmarks {sorted(out)}, {removed} buildings replaced")
    return {**out, "shops": houses, "tail": down}


def platform_shops(lots, ground, umbrellas):
    """Kerb stalls on the pavement in front of the showrooms (no new nodes or draw calls)."""
    rng = random.Random(1231)
    added = {}
    for l in lots:
        cx, cz, ox, oz, w, _ = l
        u = -w / 2 + 2.0
        while u < w / 2 - 1.5:
            x, z = cx + oz * u + ox * 1.3, cz - ox * u + oz * 1.3
            if ground.gap(x, z) > 0.9 and rng.random() < 0.7:
                key = f"c_{math.floor(x / 250)}_{math.floor(z / 250)}"
                added.setdefault(key, []).append([round(x, 2), round(z, 2), round(math.atan2(ox, oz), 3), rng.randrange(7)])
                if len(added[key]) % 2:
                    umbrellas.append([round(x, 2), round(z, 2)])
            u += 3.4
    for key, rows in added.items():
        path = WORLD / "dress" / f"{key}.json"
        if path.exists():
            data = json.loads(path.read_text())
            data["stalls"] = data.get("stalls", []) + rows
            path.write_text(json.dumps(data, separators=(",", ":")))
    return sum(map(len, added.values()))


def _cross(graph, decks, step):
    """Points every `step` metres along each deck: (x, y, z, ux, uz) with u the unit direction."""
    for d in decks:
        for a, b in zip(d["pts"], d["pts"][1:]):
            length = math.hypot(b[0] - a[0], b[2] - a[2])
            if length < 0.01:
                continue
            ux, uz = (b[0] - a[0]) / length, (b[2] - a[2]) / length
            u = d.setdefault("_carry", 0.0)
            while u < length:
                t = u / length
                yield (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, ux, uz)
                u += step
            d["_carry"] = u - length
        d.pop("_carry", None)


def drawn_roads(box):
    """The road triangles drawn on the ground (not the bridges) in the chunks touching `box`."""
    grid = TriGrid()
    for path in (WORLD / "chunks").glob("c_*.json"):
        cx, cz = (int(v) * 250 for v in path.stem.split("_")[1:])
        if cx + 250 < box[0] or cx > box[1] or cz + 250 < box[2] or cz > box[3]:
            continue
        for kind, part in json.loads(path.read_text()).get("surf", {}).items():
            if kind in ("road", "lane", "junction", "centre"):
                v, idx = part["v"], part["i"]
                for k in range(0, len(idx), 3):
                    grid.add(*[(v[2 * idx[k + m]], v[2 * idx[k + m] + 1]) for m in range(3)])
    return grid


def under_deck(graph, decks, keep_out=()):
    """The space under the bridge: a railed strip (each side as wide as the roads leave) full of
    parked two-wheelers. Returns the rail samples [x, z, ux, uz, left, right] (0 = no rail)."""
    xs = [p[0] for d in decks for p in d["pts"]]
    zs = [p[2] for d in decks for p in d["pts"]]
    box = (min(xs) - 150, max(xs) + 150, min(zs) - 100, max(zs) + 100)
    ground = Ground(graph, {d["edge"] for d in decks}, box)
    rails = []
    for x, y, z, ux, uz in _cross(graph, decks, 2.5):
        width = []
        for side in (1.0, -1.0):  # left of u, then right
            f = 3.9
            while f >= 1.5 and ground.gap(x + uz * side * f, z - ux * side * f) < 0.3:
                f -= 0.2
            out = any(lo < x < hi for lo, hi in keep_out)  # nothing on the railway
            width.append(round(f, 2) if f >= 1.5 and y >= 2.8 and not out else 0)
        rails.append([round(x, 2), round(z, 2), round(ux, 4), round(uz, 4), width[0], width[1]])
    drawn = drawn_roads(box)
    rng = random.Random(712)
    bikes, left_in_row = {}, {1.0: 0, -1.0: 0}
    for x, y, z, ux, uz in _cross(graph, decks, 0.85):
        for side in (1.0, -1.0):
            if left_in_row[side] == 0:
                if rng.random() < 0.06:
                    left_in_row[side] = rng.randrange(4, 9)
                continue
            left_in_row[side] -= 1
            f = 3.9
            while f >= 2.7 and ground.gap(x + uz * side * f, z - ux * side * f) < 0.3:
                f -= 0.2
            if y < 3.6 or f < 2.7 or any(lo < x < hi for lo, hi in keep_out):
                continue
            off = min(f - 1.1, 2.3)
            bx, bz = x + uz * side * off, z - ux * side * off
            if ground.gap(bx, bz) < 1.15 or math.hypot(bx + 3108.65, bz - 1575.15) < 2.5 or math.hypot(bx - 540.7, bz + 537.2) < 2.5:  # a drawn junction wider than its road
                continue
            yaw = math.atan2(uz * side, -ux * side) + rng.uniform(-0.18, 0.18)
            if drawn.hit(bx, bz, 0.0):  # the mapped surface reaches past its road here
                continue
            key = f"c_{math.floor(bx / 250)}_{math.floor(bz / 250)}"
            bikes.setdefault(key, []).append([round(bx, 2), round(bz, 2), round(yaw, 3), 0])
    for path in sorted((WORLD / "dress").glob("*.json")):
        data = json.loads(path.read_text())
        rows = data.get("parking", [])
        keep = [r for r in rows if not _under(r[0], r[1], decks)]
        new = keep + bikes.get(path.stem, [])
        if new != rows:
            data["parking"] = new
            path.write_text(json.dumps(data, separators=(",", ":")))
    print(f"{sum(map(len, bikes.values()))} two-wheelers parked under a deck")
    return rails


def _under(x, z, decks):
    for d in decks:
        for a, b in zip(d["pts"], d["pts"][1:]):
            ax, az, bx, bz = a[0], a[2], b[0], b[2]
            if abs(ax - x) > 30 or abs(az - z) > 30 or max(a[1], b[1]) < 3.5:
                continue
            dx, dz = bx - ax, bz - az
            t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz or 1.0)))
            if math.hypot(x - ax - t * dx, z - az - t * dz) < d["w"] / 2:
                return True
    return False


def build(graph, decks, skip_edges):
    line = []
    for d in decks:
        pts = [(p[0], p[2]) for p in d["pts"]]
        if pts[0][1] > pts[-1][1]:
            pts = pts[::-1]
        line += pts
    line.sort(key=lambda q: q[1])
    ground = Ground(graph, skip_edges)
    lots, shops = place(line, ground, decks[0]["w"])
    removed = clear(lots)
    umbrellas = []
    stalls = platform_shops(lots, ground, umbrellas)
    print(f"usman: {len(shops)} showrooms, {removed} buildings replaced, {stalls} platform stalls")
    return {"showrooms": shops, "under": under_deck(graph, decks), "umbrellas": umbrellas}


# Gopathi Narayana flyover: (metres from the south-west foot, side, kind, width, depth). side +1 is
# north-west, -1 south-east. Order and shapes follow the real street; the names are ours.
GOPATHI_MARKS = [
    (85, 1, "mural", 15.0, 11.0), (106, 1, "tower", 12.0, 11.0), (135, 1, "office", 24.0, 12.0), (192, 1, "silk", 22.0, 13.0),
    (272, 1, "wedding", 17.0, 12.0), (298, 1, "frame", 18.0, 13.0), (338, 1, "glass", 18.0, 11.0), (384, 1, "cream", 12.0, 11.0),
    (412, 1, "louvre", 20.0, 12.0),
    (95, -1, "commercial", 18.0, 12.0), (122, -1, "bungalow", 12.0, 10.0), (212, -1, "hall", 20.0, 12.0), (262, -1, "hotel", 34.0, 13.0),
    (320, -1, "flats", 22.0, 12.0), (346, -1, "grill", 14.0, 11.0), (368, -1, "temple", 13.0, 10.0), (404, -1, "screen", 24.0, 12.0),
]


def centre_line(decks):
    """One line down the middle of a pair of one-way carriageways: [x, y, z] from the south-west."""
    one = [p for d in decks for p in d["pts"]]
    ne = sorted((p for d in decks if d["pts"][-1][0] > d["pts"][0][0] for p in d["pts"]), key=lambda p: p[0])
    sw = [p for d in decks if d["pts"][-1][0] < d["pts"][0][0] for p in d["pts"]]
    out = []
    for p in ne or one:
        q = min(sw, key=lambda q: math.dist((p[0], p[2]), (q[0], q[2])))
        if not out or math.dist((out[-1][0], out[-1][2]), ((p[0] + q[0]) / 2, (p[2] + q[2]) / 2)) > 1.0:
            out.append([round((p[0] + q[0]) / 2, 2), p[1], round((p[2] + q[2]) / 2, 2)])
    return out


def _at(line, s):
    for a, b in zip(line, line[1:]):
        length = math.hypot(b[0] - a[0], b[2] - a[2])
        if s <= length and length > 0:
            ux, uz = (b[0] - a[0]) / length, (b[2] - a[2]) / length
            return a[0] + ux * s, a[2] + uz * s, ux, uz
        s -= length
    return None


def gopathi(graph, decks, line):
    """The landmarks beside the flyover, then shop houses until no frontage is bare."""
    xs, zs = [p[0] for p in line], [p[2] for p in line]
    box = (min(xs) - 70, max(xs) + 70, min(zs) - 70, max(zs) + 70)
    ground = Ground(graph, {d["edge"] for d in decks}, box)
    keep = keep_points()
    pts = [(p[0], p[2]) for d in decks for p in d["pts"]]

    def free(lot, lots):
        mine = list(samples(lot, 1.5))
        return not (any(ground.gap(x, z) < 0.9 for x, z in mine)
                    or any(math.dist((x, z), q) < 4.5 for x, z in mine for q in pts)
                    or any(within(x, z, o, 0.15) for o in lots for x, z in mine)
                    or any(within(x, z, lot, 0.15) for o in lots for x, z in samples(o, 1.5))
                    or any(within(x, z, lot, 1.5, 2.0) for x, z in keep))

    def row(lot, **more):
        cx, cz, ox, oz, w, d = lot
        return {"x": round(cx, 2), "z": round(cz, 2), "ox": round(ox, 4), "oz": round(oz, 4),
                "w": round(w, 1), "d": round(d, 1), **more}

    lots, marks, houses = [], [], []

    def put(s, side, w, d, shifts, offs):
        for ds in shifts:
            here = _at(line, s + ds)
            if here is None:
                continue
            x, z, ux, uz = here
            nx, nz = uz * side, -ux * side
            for off in offs:
                lot = (x + nx * off, z + nz * off, -nx, -nz, w, d)
                if free(lot, lots):
                    lots.append(lot)
                    return lot
        return None

    for s, side, kind, w, d in GOPATHI_MARKS:
        shifts = sorted(range(-14, 15, 2), key=abs)
        lot = put(s, side, w, d, shifts, [10 + k * 0.8 for k in range(22)]) \
            or put(s, side, w * 0.7, d * 0.75, shifts, [10 + k * 0.8 for k in range(24)])
        if lot:
            marks.append(row(lot, kind=kind))
        else:
            print(f"gopathi: no room for {kind}")
    rng = random.Random(912)
    length = sum(math.hypot(b[0] - a[0], b[2] - a[2]) for a, b in zip(line, line[1:]))
    for widths in ((10.0, 8.0), (6.0, 4.5)):
        for side in (1, -1):
            s = 4.0
            while s < length:
                for w in widths:
                    lot = put(s, side, w, min(w, 8.0), (0,), [10 + k * 0.7 for k in range(20)])
                    if lot:
                        houses.append(row(lot, floors=rng.choice((2, 3, 3, 4, 4, 5)), style=rng.randrange(8),
                                          sign=len(houses) % 16, blade=-1,
                                          board=rng.randrange(BOARD_COUNT) if rng.random() < 0.1 else -1))
                        break
                s += 3.0
    removed = clear(lots)
    print(f"gopathi: {len(marks)} landmarks, {len(houses)} frontages, {removed} buildings replaced")
    return {"marks": marks, "shops": houses}


# Sathyam (Peters Road) flyover: distance along the deck from the west foot, side (1 = north).
SATHYAM_MARKS = [  # (s, side, kind, width, depth, nearest offset from the deck's centre line)
    (262, 1, "whitetower", 40.0, 16.0, 28), (4, 1, "travels", 12.0, 9.0, 10), (27, 1, "tyre", 11.0, 10.0, 10),
    (43, 1, "guest", 15.0, 10.0, 10), (170, 1, "hq", 20.0, 12.0, 10), (195, 1, "redband", 13.0, 11.0, 10),
    (232, 1, "netsite", 28.0, 12.0, 10), (390, 1, "netsite", 30.0, 10.0, 10), (455, 1, "brick", 16.0, 11.0, 10),
    (24, -1, "apartment", 17.0, 12.0, 10), (85, -1, "wall", 50.0, 8.0, 10), (178, -1, "brown", 14.0, 11.0, 10),
    (196, -1, "cafe", 18.0, 12.0, 10), (385, -1, "bank", 60.0, 12.0, 10), (440, -1, "dept", 36.0, 4.0, 10),
    (470, -1, "kiosk", 4.0, 3.0, 10),
]


SATHYAM_MARK = 4205


ROYAPETTAH_MARKS = [  # as SATHYAM_MARKS; s from the west foot
    (75, 1, "college", 24.0, 12.0, 10), (132, 1, "grove", 60.0, 6.0, 10), (200, 1, "ymca", 22.0, 10.0, 10),
    (224, 1, "chapel", 18.0, 12.0, 10), (277, 1, "metro", 26.0, 10.0, 10), (305, 1, "towers", 30.0, 14.0, 10),
    (382, 1, "flats", 20.0, 12.0, 10), (407, 1, "glass", 14.0, 12.0, 10), (428, 1, "greyhouse", 13.0, 10.0, 10),
    (447, 1, "tiled", 13.0, 9.0, 10), (486, 1, "bluetop", 14.0, 10.0, 10),
    (24, -1, "xerox", 10.0, 8.0, 10), (82, -1, "arched", 18.0, 11.0, 10), (103, -1, "chambers", 16.0, 12.0, 10),
    (122, -1, "mahal", 18.0, 12.0, 10), (141, -1, "hotel", 15.0, 12.0, 10), (212, -1, "fins", 24.0, 12.0, 10),
    (292, -1, "hospital", 66.0, 12.0, 10), (355, -1, "toilet", 10.0, 6.0, 10), (376, -1, "fuel", 17.0, 11.0, 10),
    (394, -1, "orange", 10.0, 10.0, 10), (405, -1, "balcony", 10.0, 10.0, 10), (418, -1, "lattice", 11.0, 11.0, 10),
    (436, -1, "old", 14.0, 10.0, 10), (476, -1, "hardware", 22.0, 8.0, 10),
]


ROYAPETTAH_MARK = 4206


MUSIC_MARKS = [  # as SATHYAM_MARKS; s from the west foot
    (14, 1, "gatewall", 24.0, 6.0, 12), (36, 1, "grace", 16.0, 12.0, 12), (58, 1, "siteframe", 18.0, 10.0, 12),
    (78, 1, "commerce", 18.0, 12.0, 12), (100, 1, "tyres", 20.0, 12.0, 12), (130, 1, "netted", 22.0, 12.0, 12),
    (158, 1, "oldflats", 20.0, 10.0, 12), (205, 1, "academy", 40.0, 22.0, 13), (282, 1, "tower", 30.0, 18.0, 13),
    (348, 1, "mural", 30.0, 4.0, 12), (385, 1, "hotel", 30.0, 16.0, 14), (440, 1, "lodge", 30.0, 14.0, 13),
    (20, -1, "samson", 18.0, 12.0, 12), (84, -1, "bank", 16.0, 11.0, 12), (118, -1, "bamboo", 30.0, 8.0, 12),
    (155, -1, "school", 26.0, 14.0, 12), (215, -1, "diner", 28.0, 14.0, 12), (292, -1, "quotes", 62.0, 18.0, 12),
    (370, -1, "quotes", 62.0, 8.0, 12), (452, -1, "glasstower", 26.0, 14.0, 13),
]


MUSIC_MARK = 4207


def music(graph, decks, line):
    return peters_road(graph, decks, MUSIC_MARKS, MUSIC_MARK, "music", 1607, False, line, 12.0)


ALWARPET_MARKS = [  # s from the north foot, side 1=east/-1=west, kind, w, d, near offset
    (14, -1, "jewel", 22.0, 12.0, 11), (30, 1, "shophouse", 20.0, 10.0, 11), (110, 1, "oldwall", 44.0, 6.0, 11),
    (130, -1, "bunk", 20.0, 10.0, 11), (196, 1, "autoshow", 24.0, 14.0, 12), (245, 1, "homestore", 30.0, 14.0, 11),
    (250, -1, "blueblock", 22.0, 12.0, 11), (312, 1, "louvre", 34.0, 16.0, 12), (355, 1, "silver", 18.0, 10.0, 11),
    (350, -1, "glassblue", 24.0, 12.0, 12), (405, -1, "acflats", 30.0, 12.0, 11), (470, 1, "sheets", 24.0, 8.0, 11),
    (505, -1, "woodgate", 36.0, 20.0, 12), (515, 1, "hospital", 34.0, 16.0, 12), (570, 1, "longwall", 46.0, 6.0, 11),
    (575, -1, "gardenwall", 34.0, 6.0, 11),
]


ALWARPET_MARK = 4208


def alwarpet(graph, decks, line):
    return peters_road(graph, decks, ALWARPET_MARKS, ALWARPET_MARK, "alwarpet", 2027, False, line, 11.0)


THIRUVIKA_MARKS = [  # s from the north foot, side 1=east/-1=west, kind, w, d, near offset
    (24, 1, "hotel", 30.0, 16.0, 11), (45, -1, "house", 20.0, 10.0, 11), (78, -1, "cornerglass", 24.0, 12.0, 11),
    (105, 1, "house", 18.0, 10.0, 11), (135, 1, "glasshosp", 30.0, 14.0, 12), (170, 1, "arched", 26.0, 12.0, 11),
    (180, -1, "sheets", 22.0, 8.0, 11), (258, 1, "marine", 20.0, 12.0, 11), (262, -1, "cornerglass", 22.0, 12.0, 11),
    (295, 1, "showroom", 28.0, 14.0, 11), (298, -1, "clinic", 24.0, 12.0, 11), (335, 1, "frame", 18.0, 10.0, 11),
    (368, 1, "institute", 34.0, 12.0, 11), (385, -1, "house", 22.0, 10.0, 11), (412, 1, "tealfence", 42.0, 6.0, 11),
    (428, -1, "lab", 26.0, 14.0, 11),
]
THIRUVIKA_MARK = 4209


def thiruvika(graph, decks, line):
    return peters_road(graph, decks, THIRUVIKA_MARKS, THIRUVIKA_MARK, "thiruvika", 2033, False, line, 11.0)


MOOPANAR_MARKS = [  # s from the north foot, side 1=east/-1=west, kind, w, d, near offset
    (6, -1, "archshow", 24.0, 12.0, 11), (8, 1, "sheets", 30.0, 6.0, 11), (36, 1, "carshow", 28.0, 14.0, 11),
    (34, -1, "grove", 20.0, 6.0, 11), (52, -1, "pergola", 22.0, 12.0, 11), (66, 1, "kitchen", 24.0, 6.0, 11),
    (76, -1, "whiteflats", 20.0, 12.0, 11), (102, -1, "bank", 24.0, 14.0, 11), (124, 1, "meeting", 18.0, 9.0, 11),
    (165, -1, "cafe", 22.0, 12.0, 11), (205, -1, "arena", 24.0, 14.0, 11), (262, -1, "towerblock", 20.0, 14.0, 11),
    (302, -1, "prashanth", 30.0, 12.0, 11), (310, 1, "grove", 40.0, 6.0, 11), (344, -1, "creamflats", 26.0, 12.0, 11),
    (352, 1, "grove", 30.0, 6.0, 11), (384, -1, "gableflats", 28.0, 14.0, 11), (392, 1, "tower", 24.0, 18.0, 12),
]
MOOPANAR_MARK = 4210


def moopanar(graph, decks, line):
    return peters_road(graph, decks, MOOPANAR_MARKS, MOOPANAR_MARK, "moopanar", 2039, False, line, 11.0)


def royapettah(graph, decks):
    return peters_road(graph, decks, ROYAPETTAH_MARKS, ROYAPETTAH_MARK, "royapettah", 1411, False)


def sathyam(graph, decks):
    return peters_road(graph, decks, SATHYAM_MARKS, SATHYAM_MARK, "sathyam", 1305, True)


def back_off_booths(graph, box):
    """A police booth whose junction moved with a service road steps back from it again."""
    path = WORLD / "police_booths.json"
    data = json.loads(path.read_text())
    for b in data["booths"]:
        if not (box[0] < b[0] < box[1] and box[2] < b[1] < box[3]):
            continue
        node = graph["nodes"][b[4]]
        away = math.dist((b[0], b[1]), (node[0], node[-1]))
        if away >= 6.4:
            continue
        x, z = (round(n + (v - n) * 7.0 / away, 2) for v, n in ((b[0], node[0]), (b[1], node[-1])))
        dress = WORLD / "dress" / f"c_{math.floor(b[0] / 250)}_{math.floor(b[1] / 250)}.json"
        d = json.loads(dress.read_text())
        for row in d.get("booths", []):
            if row[:2] == b[:2]:
                row[:2] = [x, z]
        dress.write_text(json.dumps(d, separators=(",", ":")))
        b[:2] = [x, z]
        print(f"police booth moved back to {x}, {z}")
    path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")))


def peters_road(graph, decks, table, mark, tag, seed, with_gantry, middle=None, near_m=10.0):
    """The buildings beside Peters Road in street order, shop houses between them, the gantry."""
    line = middle or sorted({(p[0], p[1], p[2]) for d in decks for p in d["pts"]})  # one carriageway, west to east
    xs, zs = [p[0] for p in line], [p[2] for p in line]
    ground = Ground(graph, {d["edge"] for d in decks}, (min(xs) - 90, max(xs) + 90, min(zs) - 90, max(zs) + 90))
    keep = keep_points()
    pts = [(p[0], p[2]) for d in decks for p in d["pts"]]
    lots, marks, houses = [], [], []

    def free(lot):
        mine = list(samples(lot, 1.5))
        return not (any(ground.gap(x, z) < 0.9 for x, z in mine)
                    or any(math.dist((x, z), q) < 4.5 for x, z in mine for q in pts)
                    or any(within(x, z, o, 0.15) for o in lots for x, z in mine)
                    or any(within(x, z, lot, 0.15) for o in lots for x, z in samples(o, 1.5))
                    or any(within(x, z, lot, 1.5, 2.0) for x, z in keep))

    def put(s, side, w, d, shifts, near):
        for ds in shifts:
            here = _at(line, s + ds)
            if here is None:
                continue
            x, z, ux, uz = here
            nx, nz = uz * side, -ux * side
            for k in range(24):
                off = near + k * 0.8
                lot = (x + nx * off, z + nz * off, -nx, -nz, w, d)
                if free(lot):
                    lots.append(lot)
                    return lot
        return None

    def row(lot, **more):
        cx, cz, ox, oz, w, d = lot
        return {"x": round(cx, 2), "z": round(cz, 2), "ox": round(ox, 4), "oz": round(oz, 4),
                "w": round(w, 1), "d": round(d, 1), **more}

    shifts = sorted(range(-14, 15, 2), key=abs)
    for s, side, kind, w, d, near in table:
        lot = put(s, side, w, d, shifts, near) or put(s, side, w * 0.7, d * 0.75, shifts, near)
        if lot:
            marks.append(row(lot, kind=kind))
        else:
            print(f"{tag}: no room for {kind}")
    rng = random.Random(seed)
    length = sum(math.hypot(b[0] - a[0], b[2] - a[2]) for a, b in zip(line, line[1:]))
    for widths in ((10.0, 8.0), (6.0, 4.5)):
        for side in (1, -1):
            s = 4.0
            while s < length:
                for w in widths:
                    lot = put(s, side, w, min(w, 8.0), (0,), near_m)
                    if lot:
                        houses.append(row(lot, floors=rng.choice((2, 3, 3, 4, 4, 5)), style=rng.randrange(8),
                                          sign=rng.randrange(16), blade=-1,
                                          board=rng.randrange(BOARD_COUNT) if rng.random() < 0.1 else -1))
                        break
                s += 3.0
    gantry = []
    x, z, ux, uz = _at(line, 0.0)
    gx = x - 22.0
    for k in range(0, 60 if with_gantry else 0):
        gz = z - 6.0 - k * 0.2
        if ground.gap(gx, gz) >= 0.3 and ground.gap(gx, gz + 1.0) < 0.3:
            gantry.append([round(gx, 2), round(gz, 2), 0.0, 1.0])
            break
    removed = clear(lots)
    back_off_booths(graph, (min(xs) - 30, max(xs) + 30, min(zs) - 30, max(zs) + 30))
    # The game's own trees: behind the college wall, and wherever the kerb has room for one.
    trees: dict = {}
    spots = []
    for m in marks:
        if m["kind"] in ("wall", "grove"):
            for i in range(int(m["w"] / 5.0)):
                u, v = i * 5.0 - m["w"] / 2 + 2.5, -3.5 - rng.random() * 2.0
                spots.append((m["x"] + m["oz"] * u + m["ox"] * v, m["z"] - m["ox"] * u + m["oz"] * v, 1.1))
    s = 8.0
    while s < length:
        for side in (1, -1):
            x, z, ux, uz = _at(line, s)
            for off in (near_m + k for k in (0.5, 1.5, 2.5, 3.5, 4.5, 5.5)):
                tx, tz = x + uz * side * off, z - ux * side * off
                if 0.5 < ground.gap(tx, tz) < 2.5 and not any(within(tx, tz, o, 1.0) for o in lots) \
                        and all(math.dist((tx, tz), (p[0], p[1])) > 9.0 for p in spots):
                    spots.append((tx, tz, 0.8))
                    break
        s += 12.0
    drawn = _drawn()  # junctions are wider than their edges
    spots = [p for p in spots if not drawn.hit(p[0], p[1], 0.8)]
    for tx, tz, size in spots:
        key = f"c_{math.floor(tx / 250)}_{math.floor(tz / 250)}"
        trees.setdefault(key, []).append([round(tx, 2), round(tz, 2), rng.choice((0, 0, 2, 3, 4)),
                                          round(size * rng.uniform(0.85, 1.15), 2), mark])
    # Barricades standing where the service roads moved to.
    for path in sorted((WORLD / "dress").glob("c_*.json")):
        data = json.loads(path.read_text())
        rows = data.get("barricades", [])
        left = [r for r in rows if not (min(xs) - 30 < r[0] < max(xs) + 30 and min(zs) - 30 < r[1] < max(zs) + 30
                                        and ground.gap(r[0], r[1]) < 0.1)]
        if len(left) != len(rows):
            data["barricades"] = left
            path.write_text(json.dumps(data, separators=(",", ":")))
    for path in sorted((WORLD / "dress").glob("c_*.json")):
        data = json.loads(path.read_text())
        old = data.get("trees", [])
        new = [t for t in old if t[4] != mark] + trees.get(path.stem, [])
        if new != old:
            data["trees"] = new
            path.write_text(json.dumps(data, separators=(",", ":")))
    print(f"{tag}: {len(spots)} trees")
    print(f"{tag}: {len(marks)} landmarks, {len(houses)} frontages, gantry {len(gantry)}, {removed} buildings replaced")
    return {"marks": marks, "shops": houses, "gantry": gantry}


RAIL_GAP = 3.2  # the wall stands this far outside the outer line


def railway_walls(graph, tracks, decks):
    """A compound wall down both sides of the line, overhead masts, and wild shrubs inside it."""
    zlo = min(min(t[1], t[3]) for t in tracks)
    zhi = max(max(t[1], t[3]) for t in tracks)
    ground = Ground(graph, {d["edge"] for d in decks}, (LINE_X[0] - 20, LINE_X[1] + 20, zlo - 20, zhi + 20))
    rng = random.Random(57)
    rows = []
    z = zlo
    while z <= zhi + 0.01:
        xs = [t[0] + (t[2] - t[0]) * (z - t[1]) / (t[3] - t[1]) for t in tracks
              if min(t[1], t[3]) <= z <= max(t[1], t[3]) and abs(t[3] - t[1]) > 0.5]
        rows.append((z, min(xs) - RAIL_GAP, max(xs) + RAIL_GAP) if xs else None)
        z += 5.0

    drawn = _drawn()

    def blocked(x, z):
        if ground.gap(x, z) < 0.12 or drawn.hit(x, z, 0.12):
            return True
        return any(p[1] < 2.4 and math.dist((x, z), (p[0], p[2])) < 4.0 for d in decks for p in d["pts"])

    # Where a road runs close beside the line, the wall stands nearer the outer track instead.
    for i, r in enumerate(rows):
        if not r:
            continue
        z, left, right = r
        sides = []
        for x, inward in ((left, 1.0), (right, -1.0)):
            sides.append(next((x + inward * k for k in (0.0, 0.4, 0.8, 1.2, 1.5) if not blocked(x + inward * k, z)), None))
        rows[i] = (z, *sides)

    walls, masts, shrubs = [], [], {}
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        if not a or not b:
            continue
        for side, way in ((1, 1.0), (2, -1.0)):
            if a[side] is None or b[side] is None or abs(b[side] - a[side]) > 6.0:
                continue
            mx, mz = (a[side] + b[side]) / 2, (a[0] + b[0]) / 2
            if blocked(mx, mz):
                continue
            walls.append([round(a[side], 2), round(a[0], 2), round(b[side], 2), round(b[0], 2)])
            if rng.random() < 0.9:
                x, sz = mx + way * 1.1, mz + rng.uniform(-2.0, 2.0)
                if not blocked(x, sz) and not drawn.hit(x, sz, 0.7):
                    key = f"c_{math.floor(x / 250)}_{math.floor(sz / 250)}"
                    shrubs.setdefault(key, []).append([round(x, 2), round(sz, 2), rng.choice((0, 2, 3, 4)),
                                                       round(rng.uniform(0.25, 0.55), 2), RAIL_MARK])
        if k % 8 == 0 and a[1] is not None and a[2] is not None and a[2] - a[1] < 60 and not any(math.dist(((a[1] + a[2]) / 2, a[0]), (p[0], p[2])) < 22
                                                       for d in decks for p in d["pts"]):
            masts.append([round(a[1] + 0.6, 2), round(a[2] - 0.6, 2), round(a[0], 2)])
    for path in sorted((WORLD / "dress").glob("c_*.json")):
        data = json.loads(path.read_text())
        old = data.get("trees", [])
        new = [t for t in old if t[4] != RAIL_MARK] + shrubs.get(path.stem, [])
        if new != old:
            data["trees"] = new
            path.write_text(json.dumps(data, separators=(",", ":")))
    length = 5.0 * sum(1 for r in rows if r)
    print(f"railway: walls cover {100 * sum(math.dist((w[0], w[1]), (w[2], w[3])) for w in walls) / (2 * length):.0f}% of both sides")
    print(f"railway: {len(walls)} wall pieces, {len(masts)} masts, {sum(map(len, shrubs.values()))} shrubs")
    return walls, masts


RAIL_MARK = 4191


def _drawn():
    """Every drawn carriageway triangle (junctions are wider than their edges)."""
    from build_street_signs import TriGrid
    grid = TriGrid()
    for path in (WORLD / "chunks").glob("c_*.json"):
        for kind, part in json.loads(path.read_text()).get("surf", {}).items():
            if kind.removesuffix("_up") not in ("road", "lane", "junction", "centre"):
                continue
            v, idx = part["v"], part["i"]
            for k in range(0, len(idx), 3):
                grid.add(*[(v[2 * idx[k + m]], v[2 * idx[k + m] + 1]) for m in range(3)])
    return grid


def mark_bridged(decks):
    """The flat strip drawn under a raised deck is the ground below a bridge: file it with the
    mapped bridges ("_up"), so the parking under it does not count as standing on a road."""
    moved = 0
    for path in (WORLD / "chunks").glob("c_*.json"):
        data = json.loads(path.read_text())
        surf = data.get("surf", {})
        changed = False
        for kind in ("road", "lane", "junction", "centre"):
            part = surf.get(kind)
            if not part:
                continue
            v, idx = part["v"], part["i"]
            keep, up = [], []
            for k in range(0, len(idx), 3):
                tri = idx[k:k + 3]
                under = _under(sum(v[2 * i] for i in tri) / 3, sum(v[2 * i + 1] for i in tri) / 3, decks)
                (up if under else keep).extend(tri)
            if not up:
                continue
            high = surf.setdefault(kind + "_up", {"v": [], "i": []})
            base, names = len(high["v"]) // 2, {}
            for i in up:
                if i not in names:
                    names[i] = base + len(names)
                    high["v"] += [v[2 * i], v[2 * i + 1]]
                high["i"].append(names[i])
            part["i"] = keep
            changed = True
            moved += len(up) // 3
        if changed:
            path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False))
    return moved
