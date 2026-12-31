#!/usr/bin/env python3
"""Finds free ground for the baked Chennai landmark models and writes data/world/city_props.json.

  water_tower   TWAD overhead tanks: one near each neighbourhood, on open ground clear of
                buildings and roads.
  slum_cluster  canal-side settlements: along the Buckingham Canal / Cooum banks, long side
                parallel to the water, canal wall facing it.
  street shops  tea stalls, fruit carts and biryani stalls on real kerbs city-wide
                (add_street_shops; needs data/world/dress, so run build_street_dressing.py first).
                seen on the skyline from the north end of Kamarajar Salai and Napier Bridge.

Reads only generated world data (chunks, road graph, areas) - re-run after an OSM rebuild.
Usage: python3 tools/osm/place_city_props.py
"""
from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORLD = ROOT / "data" / "world"
OUT = WORLD / "city_props.json"

ORIGIN = (13.049, 80.259)
M_PER_DEG_LAT = 110540.0
M_PER_DEG_LON = 111320.0 * math.cos(math.radians(ORIGIN[0]))


def project(lat: float, lon: float) -> tuple[float, float]:
    return ((lon - ORIGIN[1]) * M_PER_DEG_LON, -(lat - ORIGIN[0]) * M_PER_DEG_LAT)


def load():
    manifest = json.loads((WORLD / "manifest.json").read_text())
    blds = []
    for c in manifest["chunks"]:
        d = json.loads((WORLD / "chunks" / f"c_{c[0]}_{c[1]}.json").read_text())
        for b in d.get("blds", []):
            p = b["p"]
            pts = [(p[i], p[i + 1]) for i in range(0, len(p), 2)]
            xs = [q[0] for q in pts]
            zs = [q[1] for q in pts]
            blds.append((min(xs), min(zs), max(xs), max(zs), pts))
    graph = json.loads((WORLD / "road_graph.json").read_text())
    segs = []
    for e in graph["edges"]:
        pts = e["pts"]
        for i in range(1, len(pts)):
            segs.append((pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], float(e["w"]) * 0.5))
    areas = json.loads((WORLD / "areas.json").read_text())
    return manifest, blds, segs, areas


class Grid:
    def __init__(self, items, box, cell=50.0):
        self.cell = cell
        self.g: dict = {}
        for it in items:
            x0, z0, x1, z1 = box(it)
            for i in range(int(math.floor(x0 / cell)), int(math.floor(x1 / cell)) + 1):
                for j in range(int(math.floor(z0 / cell)), int(math.floor(z1 / cell)) + 1):
                    self.g.setdefault((i, j), []).append(it)

    def near(self, x0, z0, x1, z1):
        seen = set()
        for i in range(int(math.floor(x0 / self.cell)), int(math.floor(x1 / self.cell)) + 1):
            for j in range(int(math.floor(z0 / self.cell)), int(math.floor(z1 / self.cell)) + 1):
                for it in self.g.get((i, j), []):
                    if id(it) not in seen:
                        seen.add(id(it))
                        yield it


def seg_dist(px, pz, s) -> float:
    ax, az, bx, bz, _ = s
    dx, dz = bx - ax, bz - az
    L = dx * dx + dz * dz
    t = 0.0 if L == 0 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / L))
    return math.hypot(px - (ax + dx * t), pz - (az + dz * t))


def point_in(px, pz, poly) -> bool:
    inside = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, zi = poly[i]
        xj, zj = poly[j]
        if (zi > pz) != (zj > pz) and px < (xj - xi) * (pz - zi) / (zj - zi + 1e-12) + xi:
            inside = not inside
        j = i
    return inside


def rect_corners(cx, cz, yaw, hx, hz):
    c, s = math.cos(yaw), math.sin(yaw)
    out = []
    for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1), (0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
        lx, lz = sx * hx, sz * hz
        out.append((cx + lx * c + lz * s, cz - lx * s + lz * c))
    return out


def free(cx, cz, yaw, hx, hz, bgrid, sgrid, water, road_gap=3.0) -> bool:
    r = math.hypot(hx, hz)
    for b in bgrid.near(cx - r, cz - r, cx + r, cz + r):
        if b[2] < cx - r or b[0] > cx + r or b[3] < cz - r or b[1] > cz + r:
            continue
        for (px, pz) in rect_corners(cx, cz, yaw, hx, hz):
            if point_in(px, pz, b[4]):
                return False
        for (bx, bz) in b[4]:
            # building corner inside our rectangle
            c, s = math.cos(-yaw), math.sin(-yaw)
            lx = (bx - cx) * c + (bz - cz) * s
            lz = -(bx - cx) * s + (bz - cz) * c
            if abs(lx) < hx and abs(lz) < hz:
                return False
    for sg in sgrid.near(cx - r - 20, cz - r - 20, cx + r + 20, cz + r + 20):
        for (px, pz) in rect_corners(cx, cz, yaw, hx, hz):
            if seg_dist(px, pz, sg) < sg[4] + road_gap:
                return False
    for poly in water:
        for (px, pz) in rect_corners(cx, cz, yaw, hx, hz):
            if point_in(px, pz, poly):
                return False
    return True


def clear_buildings(manifest, cx, cz, yaw, hx, hz) -> int:
    """Remove generated buildings overlapping a rotated rectangle from the chunk files."""
    c, s = math.cos(-yaw), math.sin(-yaw)

    def inside(x, z):
        lx = (x - cx) * c + (z - cz) * s
        lz = -(x - cx) * s + (z - cz) * c
        return abs(lx) < hx and abs(lz) < hz
    removed = 0
    corners = rect_corners(cx, cz, yaw, hx, hz)
    for ch in manifest["chunks"]:
        path = WORLD / "chunks" / f"c_{ch[0]}_{ch[1]}.json"
        d = json.loads(path.read_text())
        keep = []
        for b in d.get("blds", []):
            pts = [(b["p"][i], b["p"][i + 1]) for i in range(0, len(b["p"]), 2)]
            hit = any(inside(x, z) for x, z in pts) or any(point_in(x, z, pts) for x, z in corners)
            if hit:
                removed += 1
            else:
                keep.append(b)
        if len(keep) != len(d.get("blds", [])):
            d["blds"] = keep
            path.write_text(json.dumps(d, separators=(",", ":")))
    return removed


# Roadside shops (tools/assets/bake_street_shops.py): kind -> variants, half footprint (x along the
# kerb, z across it, model front at -Z facing the road), how many, spacing, which road classes.
# The footprint includes the customer/parking apron each kind brings.
SHOP_KINDS = {
    "biryani_stall": {"variants": "abcd", "half": (2.6, 3.3), "count": 55, "spacing": 130.0,
                      "classes": ("primary", "secondary", "tertiary"), "flag": "biryani_cluster",
                      "footprint": [3.7, 3.0, 4.3]},
    "tea_stall": {"variants": "abcd", "half": (2.2, 1.9), "count": 180, "spacing": 65.0,
                  "classes": ("primary", "secondary", "tertiary", "residential"), "flag": "street_shop",
                  "footprint": [3.8, 3.5, 3.5]},
    "fruit_cart": {"variants": "abcd", "half": (1.1, 0.9), "count": 220, "spacing": 50.0,
                   "classes": ("primary", "secondary", "tertiary", "residential", "living_street"),
                   "flag": "street_shop", "footprint": [1.75, 2.3, 1.4]},
}
SHOP_SIDEWALK_GAP = 0.9   # carriageway edge -> shop front (people and parked bikes stand here)
SHOP_MIN_GAP = 18.0       # distinct shops, with a clear walking apron
SHOP_SEED = 600004


def _load_dress_points(extra=False):
    """Kerb clutter from data/world/dress as (x, z, clearance radius): EB poles, trees,
    transformer structures and parked vehicles (run build_street_dressing.py and
    build_roadside_parking.py first)."""
    pts = []
    for f in sorted((WORLD / "dress").glob("c_*.json")):
        d = json.loads(f.read_text())
        pts += [(float(q[0]), float(q[1]), 0.3) for q in d.get("poles", [])]
        pts += [(float(q[0]), float(q[1]), 0.9) for q in d.get("trees", [])]
        pts += [(float(q[0]), float(q[1]), 2.2) for q in d.get("xfmr", [])]
        pts += [(float(q[0]), float(q[1]), 1.0 if int(q[3]) == 0 else 2.2) for q in d.get("parking", [])]
        if extra:
            for key, radius in (("stalls", 1.6), ("carts", 1.5), ("lamps", 0.4), ("booths", 1.9), ("shop_people", 0.25)):
                pts += [(float(q[0]), float(q[1]), radius) for q in d.get(key, [])]
    return Grid(pts, lambda q: (q[0], q[1], q[0], q[1]), cell=20.0)


def add_street_shops(manifest, blds, segs, areas, props, kinds=None):
    """Tea stalls, fruit carts and biryani stalls on real kerbs across the whole map.

    Each shop sits beside an actual OSM road of a fitting class, front to the road, its whole
    footprint (with customers / parked bikes) clear of buildings, the carriageway, water, beach,
    EB poles, trees, transformers and every other prop. Deterministic (seeded) so re-runs match.
    No real businesses are named or placed: signs carry generic words only.
    """
    import random
    bgrid = Grid(blds, lambda b: (b[0], b[1], b[2], b[3]))
    sgrid = Grid(segs, lambda sg: (min(sg[0], sg[2]) - sg[4], min(sg[1], sg[3]) - sg[4],
                                   max(sg[0], sg[2]) + sg[4], max(sg[1], sg[3]) + sg[4]))
    water = [[(q[0], q[1]) for q in poly] for poly in
             areas.get("water", []) + areas.get("sea", []) + areas.get("beach", [])]
    dress = _load_dress_points(extra=kinds is not None)
    marks = [(float(l["x"]), float(l["z"])) for l in manifest.get("landmarks", [])]
    marks += [(float(s["x"]), float(s["z"])) for s in manifest.get("auto_stands", [])]
    graph = json.loads((WORLD / "road_graph.json").read_text())
    by_class: dict = {}
    for e in graph["edges"]:
        pts = e["pts"]
        for i in range(1, len(pts)):
            by_class.setdefault(e["c"], []).append(
                (pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], float(e["w"]) * 0.5))
    zones = manifest.get("zones", [])

    def zone_of(x, z):
        best, bd = "", 1e9
        for zz in zones:
            d = math.hypot(x - zz["x"], z - zz["z"])
            if d < zz["r"] and d < bd:
                best, bd = zz["id"], d
        return best

    def dress_clear(cx, cz, yaw, hx, hz):
        c, s = math.cos(-yaw), math.sin(-yaw)
        r = math.hypot(hx, hz) + 2.5
        for (x, z, rad) in dress.near(cx - r, cz - r, cx + r, cz + r):
            lx = (x - cx) * c + (z - cz) * s
            lz = -(x - cx) * s + (z - cz) * c
            if abs(lx) < hx + rad and abs(lz) < hz + rad:
                return False
        return True

    rng = random.Random(SHOP_SEED)
    shops = [(float(p["x"]), float(p["z"])) for p in props
             if p.get("street_shop") or p.get("biryani_cluster") or p.get("tea_cluster")]
    others = [(float(p["x"]), float(p["z"])) for p in props]
    report = {}
    for kind, cfg in (SHOP_KINDS if kinds is None else kinds).items():
        hx, hz = cfg["half"]
        cands = sorted(sg for cls in cfg["classes"] for sg in by_class.get(cls, [])
                       if math.hypot(sg[2] - sg[0], sg[3] - sg[1]) >= 2.0 * hx + 8.0)
        rng.shuffle(cands)
        # Dense market districts fill first; retain the quieter coast's open character.
        cands.sort(key=lambda sg: 0 if zone_of((sg[0] + sg[2]) / 2, (sg[1] + sg[3]) / 2) in ("mylapore", "t_nagar") else 1)
        mine = []
        for sg in cands:
            if len(mine) >= cfg["count"]:
                break
            ax, az, bx, bz, hw = sg
            length = math.hypot(bx - ax, bz - az)
            dx, dz = (bx - ax) / length, (bz - az) / length
            done = False
            for frac in (0.5, 0.3, 0.7):
                mx, mz = ax + dx * length * frac, az + dz * length * frac
                for side in ((1.0, -1.0) if rng.random() < 0.5 else (-1.0, 1.0)):
                    nx, nz = -dz * side, dx * side
                    off = hw + SHOP_SIDEWALK_GAP + hz
                    px, pz = mx + nx * off, mz + nz * off
                    if any(math.hypot(px - qx, pz - qz) < cfg["spacing"] for qx, qz in mine):
                        continue
                    if any(math.hypot(px - qx, pz - qz) < SHOP_MIN_GAP for qx, qz in shops):
                        continue
                    if any(math.hypot(px - qx, pz - qz) < 15.0 for qx, qz in others):
                        continue
                    if kind == "parotta_stall" and any(math.hypot(px - float(p["x"]), pz - float(p["z"])) < 140.0 for p in props if p["model"] == kind):
                        continue
                    if any(math.hypot(px - qx, pz - qz) < 40.0 for qx, qz in marks):
                        continue
                    yaw = math.atan2(nx, nz)  # local +Z away from the road: the front faces it
                    if not free(px, pz, yaw, hx, hz, bgrid, sgrid, water, SHOP_SIDEWALK_GAP - 0.1):
                        continue
                    if not dress_clear(px, pz, yaw, hx, hz):
                        continue
                    variant = cfg["variants"][len(mine) % len(cfg["variants"])]
                    prop = {"model": kind, "asset": cfg.get("asset", f"res://assets/models/city/shops/{kind}_{variant}.glb"),
                            "x": round(px, 2), "z": round(pz, 2), "yaw": round(yaw, 3), "scale": 1.0,
                            "zone": zone_of(px, pz), cfg["flag"]: True,
                            "landmark_footprint": cfg["footprint"], "block": cfg.get("block", [hx, hz])}
                    if "parotta_variant" in cfg:
                        prop["parotta_variant"] = cfg["parotta_variant"]
                    props.append(prop)
                    mine.append((px, pz))
                    shops.append((px, pz))
                    others.append((px, pz))
                    done = True
                    break
                if done:
                    break
        report[kind] = len(mine)
    print("street shops:", report)
    return report


def restyle_tea_clusters(props) -> None:
    """The hand-authored tea kadais (with their regulars) use the re-baked stall now."""
    k = 0
    for p in props:
        if p.get("tea_cluster"):
            v = "abcd"[k % 4]
            k += 1
            p.update({"model": "tea_stall", "asset": f"res://assets/models/city/shops/tea_stall_{v}.glb",
                      "scale": 1.0, "landmark_footprint": SHOP_KINDS["tea_stall"]["footprint"],
                      "block": list(SHOP_KINDS["tea_stall"]["half"])})


def settle_tea_clusters(manifest, blds, segs, areas, props) -> None:
    """Hand-authored kadais were placed by hand at the old model's size: some now overlap the
    carriageway. Move each one to the nearest clear kerb spot (front to the road), within 60 m."""
    bgrid = Grid(blds, lambda b: (b[0], b[1], b[2], b[3]))
    sgrid = Grid(segs, lambda sg: (min(sg[0], sg[2]) - sg[4], min(sg[1], sg[3]) - sg[4],
                                   max(sg[0], sg[2]) + sg[4], max(sg[1], sg[3]) + sg[4]))
    water = [[(q[0], q[1]) for q in poly] for poly in
             areas.get("water", []) + areas.get("sea", []) + areas.get("beach", [])]
    dress = _load_dress_points()
    hx, hz = SHOP_KINDS["tea_stall"]["half"]
    for p in props:
        if not p.get("tea_cluster"):
            continue
        x0, z0, yaw0 = float(p["x"]), float(p["z"]), float(p["yaw"])
        others = [(float(q["x"]), float(q["z"])) for q in props if q is not p]
        if free(x0, z0, yaw0, hx, hz, bgrid, sgrid, water, SHOP_SIDEWALK_GAP - 0.1):
            continue
        best = None
        for sg in sgrid.near(x0 - 60, z0 - 60, x0 + 60, z0 + 60):
            ax, az, bx, bz, hw = sg
            L = math.hypot(bx - ax, bz - az)
            if L < 2 * hx + 4:
                continue
            dx, dz = (bx - ax) / L, (bz - az) / L
            for i in range(1, 12):
                t = i / 12.0
                mx, mz = ax + (bx - ax) * t, az + (bz - az) * t
                for side in (1.0, -1.0):
                    nx, nz = -dz * side, dx * side
                    off = hw + SHOP_SIDEWALK_GAP + hz
                    px, pz = mx + nx * off, mz + nz * off
                    d = math.hypot(px - x0, pz - z0)
                    if d > 60 or (best is not None and d >= best[0]):
                        continue
                    if any(math.hypot(px - qx, pz - qz) < 12.0 for qx, qz in others):
                        continue
                    yaw = math.atan2(nx, nz)
                    if free(px, pz, yaw, hx, hz, bgrid, sgrid, water, SHOP_SIDEWALK_GAP - 0.1):
                        best = (d, px, pz, yaw)
        if best is not None:
            p.update({"x": round(best[1], 2), "z": round(best[2], 2), "yaw": round(best[3], 3)})
            print(f"  tea kadai moved {best[0]:.0f} m to a clear kerb")
        else:
            p["tea_cluster"] = False
            p["street_shop"] = False
            print(f"  tea kadai at {x0},{z0}: no clear kerb nearby, dropped")
    props[:] = [p for p in props if p.get("tea_cluster") is not False]



def add_parotta_shops(manifest, blds, segs, areas, props):
    """Add distinct size-checked shops without removing existing props. Wide sites first."""
    for variant, width, depth in ((2, 5.10, 3.30), (0, 3.74, 2.80), (1, 2.70, 2.12)):
        suffix = "" if variant == 0 else f"_{variant}"
        cfg = {"variants": "a", "half": (width / 2 + 0.18, depth / 2 + 0.90),
               "count": 5, "spacing": 180.0, "classes": ("primary", "secondary", "tertiary", "residential"),
               "flag": "street_shop", "footprint": [width, 2.4, depth],
               "asset": f"res://assets/models/city/shops/parotta_showcase{suffix}.glb",
               "block": [width / 2, depth / 2], "parotta_variant": variant}
        add_street_shops(manifest, blds, segs, areas, props, {"parotta_stall": cfg})

def main() -> int:
    manifest, blds, segs, areas = load()
    bgrid = Grid(blds, lambda b: (b[0], b[1], b[2], b[3]))
    sgrid = Grid(segs, lambda s: (min(s[0], s[2]) - s[4], min(s[1], s[3]) - s[4], max(s[0], s[2]) + s[4], max(s[1], s[3]) + s[4]))
    water = [[(p[0], p[1]) for p in poly] for poly in areas.get("water", []) + areas.get("sea", []) + areas.get("beach", [])]
    marks = [(float(l["x"]), float(l["z"])) for l in manifest.get("landmarks", [])]
    marks += [(float(s["x"]), float(s["z"])) for s in manifest.get("auto_stands", [])]

    def clear_of_marks(px: float, pz: float, r: float) -> bool:
        return all(math.hypot(px - mx, pz - mz) > r for mx, mz in marks)
    meta = json.loads((ROOT / "assets" / "models" / "city" / "city_models.json").read_text())
    props = []
    # Water towers: near each zone centre, spiralling out to the first free spot.
    wt = meta["water_tower"]["size_m"]
    for z in manifest["zones"]:
        placed = False
        for ring in range(20, 80):
            rr = ring * 12.0
            for k in range(int(2 * math.pi * rr / 12.0) + 1):
                a = k * 12.0 / rr
                px, pz = z["x"] + math.cos(a) * rr, z["z"] + math.sin(a) * rr
                if clear_of_marks(px, pz, 150.0) and free(px, pz, 0.0, wt[0] * 0.5 + 2.0, wt[2] * 0.5 + 2.0, bgrid, sgrid, water, 4.0):
                    props.append({"model": "water_tower", "x": round(px, 1), "z": round(pz, 1), "yaw": round(a, 3),
                                  "zone": z["id"]})
                    placed = True
                    break
            if placed:
                break
    # Slums: walk the long canal/river polygons, try spots just off the bank on the land side.
    sl = meta["slum_cluster"]["size_m"]
    hx, hz = sl[0] * 0.5, sl[2] * 0.5
    placed = []
    for poly in sorted(areas.get("water", []), key=lambda p: -len(p)):
        if len(poly) < 8:
            continue
        for i in range(0, len(poly)):
            if len(placed) >= 10:
                break
            ax, az = poly[i - 1]
            bx, bz = poly[i]
            L = math.hypot(bx - ax, bz - az)
            if L < 12.0:
                continue
            mx, mz = (ax + bx) * 0.5, (az + bz) * 0.5
            nx, nz = (bz - az) / L, -(bx - ax) / L
            for sign in (1.0, -1.0):
                px, pz = mx + nx * sign * (hz + 3.0), mz + nz * sign * (hz + 3.0)
                if point_in(px, pz, poly):
                    continue
                if any(math.hypot(px - q[0], pz - q[1]) < 250.0 for q in placed):
                    continue
                # Long side along the bank; the model's canal wall (+Z side) faces the water.
                yaw = math.atan2(-sign * nx, -sign * nz)
                if clear_of_marks(px, pz, 150.0) and free(px, pz, yaw, hx, hz, bgrid, sgrid, water, 2.0):
                    props.append({"model": "slum_cluster", "x": round(px, 1), "z": round(pz, 1), "yaw": round(yaw, 3)})
                    placed.append((px, pz))
                    break
    # LPG autogas stations: one per LPG service point, forecourt (model -Z side, with the sign
    # tower) facing the road the bunk is on, set just back from the kerb on a free lot nearby.
    if "gas_station" in meta:
        gsz = meta["gas_station"]["size_m"]
        ghx, ghz = gsz[0] * 0.5, gsz[2] * 0.5
        for sv in manifest.get("services", []):
            if sv["kind"] != "lpg":
                continue
            rx, rz = float(sv.get("road_x", sv["x"])), float(sv.get("road_z", sv["z"]))
            best = None
            for sg in sgrid.near(rx - 30, rz - 30, rx + 30, rz + 30):
                d = seg_dist(rx, rz, sg)
                if best is None or d < best[0]:
                    best = (d, sg)
            if best is None:
                continue
            ax, az, bx, bz, hw = best[1]
            L = math.hypot(bx - ax, bz - az) or 1.0
            dx, dz = (bx - ax) / L, (bz - az) / L
            done = False
            # Full size first; dense bazaars (T. Nagar) get the compact forecourt.
            for scale in (1.0, 0.8, 0.65):
                hx2, hz2 = ghx * scale, ghz * scale
                for k in range(0, 31):
                    slide = (k // 2) * 6.0 * (1 if k % 2 == 0 else -1)
                    for side in (1.0, -1.0):
                        nx, nz = -dz * side, dx * side
                        off = hw + 2.0 + hz2
                        px, pz = rx + dx * slide + nx * off, rz + dz * slide + nz * off
                        yaw = math.atan2(nx, nz)  # local -Z (forecourt) faces the road
                        if clear_of_marks(px, pz, 30.0) and free(px, pz, yaw, hx2, hz2, bgrid, sgrid, water, 0.5):
                            fx, fz = px - nx * hz2 * 0.45, pz - nz * hz2 * 0.45
                            props.append({"model": "gas_station", "x": round(px, 1), "z": round(pz, 1), "yaw": round(yaw, 3),
                                          "scale": scale, "service": sv["id"], "fx": round(fx, 1), "fz": round(fz, 1)})
                            done = True
                            break
                    if done:
                        break
                if done:
                    break
            if not done:
                # Dense bazaar: no empty lot. Take the plot like a real bunk would: compact station
                # on the frontage, generated buildings under it removed from the chunk data.
                for k in range(0, 31):
                    slide = (k // 2) * 6.0 * (1 if k % 2 == 0 else -1)
                    for side in (1.0, -1.0):
                        nx, nz = -dz * side, dx * side
                        hx2, hz2 = ghx * 0.65, ghz * 0.65
                        off = hw + 2.0 + hz2
                        px, pz = rx + dx * slide + nx * off, rz + dz * slide + nz * off
                        yaw = math.atan2(nx, nz)
                        if clear_of_marks(px, pz, 30.0) and free(px, pz, yaw, hx2, hz2, Grid([], lambda b: b), sgrid, water, 0.5):
                            fx, fz = px - nx * hz2 * 0.45, pz - nz * hz2 * 0.45
                            props.append({"model": "gas_station", "x": round(px, 1), "z": round(pz, 1), "yaw": round(yaw, 3),
                                          "scale": 0.65, "service": sv["id"], "fx": round(fx, 1), "fz": round(fz, 1)})
                            cleared = clear_buildings(manifest, px, pz, yaw, hx2 + 1.0, hz2 + 1.0)
                            print(f"  gas_station at {sv['id']}: compact, {cleared} buildings cleared for the lot")
                            done = True
                            break
                    if done:
                        break
            if not done:
                print(f"  gas_station: no lot near {sv['id']}, keeps the marker")
    # Keep hand-authored street dressing that the procedural rebuild does not own.
    # Do not restore removed station landmarks from previously generated props.
    if OUT.exists():
        prior = json.loads(OUT.read_text()).get("props", [])
        for p in prior:
            if p.get("model") not in ("chennai_central", "ripon_building") and (
                    p.get("tea_cluster") or p.get("parked_two_wheeler")
                    or p.get("maintenance_display") or (p.get("barricade_type") and not p.get("generated_safety_barrier"))):
                props.append(p)
    restyle_tea_clusters(props)
    settle_tea_clusters(manifest, blds, segs, areas, props)
    add_street_shops(manifest, blds, segs, areas, props)
    add_parotta_shops(manifest, blds, segs, areas, props)
    OUT.write_text(json.dumps({"_note": "made by tools/osm/place_city_props.py", "props": props}, indent=1))
    for p in props:
        print(p)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
