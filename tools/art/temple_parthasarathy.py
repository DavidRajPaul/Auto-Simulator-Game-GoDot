"""Parthasarathy Temple, Triplicane (1.1 pilot landmark): only what is seen from the auto.

Owner rule (Dec 31): nobody drives inside a temple, so there is no interior detail - the compound
wall, the two gopurams, the tops of the vimanas, and what stands on the street at the east gate.
The compound is the real OSM outline (way 1080608337, data/osm/landmark_outlines.json). The
gopurams are PLACEHOLDERS with a small triangle count until the owner approves a Tripo model.
Model axes are the world's (no yaw): +x east, +z south; origin = ORIGIN.
"""
from __future__ import annotations

import json
import math
import random
from pathlib import Path

import mapbox_earcut as earcut
import numpy as np

from landmark_geo import LM, arch, shade

ROOT = Path(__file__).resolve().parents[2]
_WAY = [e for e in json.loads((ROOT / "data" / "osm" / "landmark_outlines.json").read_text())["parthasarathy_temple"]
        if e["type"] == "way"][0]["rings"][0]["pts"]
OUTLINE = [(float(x), float(z)) for x, z in (_WAY[:-1] if _WAY[0] == _WAY[-1] else _WAY)]
ORIGIN = (1885.0, -550.0)

WALL_H = 5.0
WALL_T = 0.6
RED, WHITE = (168, 50, 40), (238, 232, 220)
STONE, STONE_D = (178, 162, 140), (162, 146, 126)
CREAM, CREAM_D = (232, 220, 188), (204, 190, 158)
GRANITE, GRANITE_D = (150, 144, 132), (112, 106, 98)
GOLD, GOLD_D = (214, 168, 60), (170, 124, 40)
DARK = (34, 26, 22)
TEAK = (104, 66, 40)
PASTEL = [(196, 186, 170), (150, 178, 196), (206, 160, 150), (160, 188, 160), (214, 190, 140)]
PAINT = [(70, 116, 190), (206, 80, 70), (80, 150, 100), (228, 170, 60), (150, 90, 160)]
PAVING = (172, 164, 150)
# Wall edges (index of the start point in OUTLINE) left open: the gopuram fills the east gap.
EAST_GAP = {3, 4, 5, 6, 7}     # D-E, E-F, F-G, G-H, H-I
EAST_AT = (1942.0, -550.0)
WEST_AT = (1826.0, -552.0)
WEST_GATE_Z = (-556.6, -547.4)


def _inside(x: float, z: float, poly) -> bool:
    hit = False
    for i in range(len(poly)):
        (x0, z0), (x1, z1) = poly[i - 1], poly[i]
        if (z0 > z) != (z1 > z) and x < x0 + (z - z0) * (x1 - x0) / (z1 - z0):
            hit = not hit
    return hit


def _local(x: float, z: float):
    return (x - ORIGIN[0], z - ORIGIN[1])


def wall(m: LM, a, b) -> None:
    """One straight run from world a to b: the outer face sits ON the mapped outline and the
    thickness goes inwards, so no part of it can reach a road."""
    ux, uz = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(ux, uz)
    if ln < 0.4:
        return
    ux, uz = ux / ln, uz / ln
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    # Local +z of the pushed frame must point INTO the compound.
    if not _inside(mid[0] - uz * 0.5, mid[1] + ux * 0.5, OUTLINE):
        ux, uz = -ux, -uz
    cx, cz = _local(*mid)
    m.push((cx, 0.0, cz), yaw=math.atan2(-uz, ux))
    h = ln / 2
    # Lower band: narrow red and white stripes.
    n = max(1, int(round(ln / 0.45)))
    for k in range(n):
        x0, x1 = -h + ln * k / n, -h + ln * (k + 1) / n
        m.quad((x0, 0.0, 0.0), (x1, 0.0, 0.0), (x1, 2.2, 0.0), (x0, 2.2, 0.0), RED if k % 2 == 0 else WHITE, (0, 0, -1))
    # Middle band: stone blocks in two courses, joints staggered.
    for row, (y0, y1) in enumerate(((2.2, 2.9), (2.9, 3.6))):
        n = max(1, int(round(ln / 1.3)))
        step = ln / n
        x = -h
        for k in range(n + row):
            x1 = min(h, x + (step * 0.5 if row and k == 0 else step))
            m.quad((x, y0, 0.0), (x1, y0, 0.0), (x1, y1, 0.0), (x, y1, 0.0), STONE if (k + row) % 2 else STONE_D, (0, 0, -1))
            x = x1
    # White namam marks on the stone, about every 9 m.
    n = int(ln / 9.0)
    for k in range(n):
        x = -h + ln * (k + 0.5) / n
        for dx in (-0.34, 0.34):
            m.quad((x + dx - 0.09, 2.45, -0.03), (x + dx + 0.09, 2.45, -0.03), (x + dx * 1.25 + 0.09, 3.45, -0.03), (x + dx * 1.25 - 0.09, 3.45, -0.03), WHITE, (0, 0, -1))
        m.quad((x - 0.43, 2.3, -0.03), (x + 0.43, 2.3, -0.03), (x + 0.43, 2.47, -0.03), (x - 0.43, 2.47, -0.03), WHITE, (0, 0, -1))
        m.quad((x - 0.07, 2.5, -0.035), (x + 0.07, 2.5, -0.035), (x + 0.07, 3.3, -0.035), (x - 0.07, 3.3, -0.035), RED, (0, 0, -1))
    # Cream parapet, ledges, coping, and the plain inner face.
    m.quad((-h, 3.6, 0.0), (h, 3.6, 0.0), (h, WALL_H, 0.0), (-h, WALL_H, 0.0), CREAM, (0, 0, -1))
    for y in (3.6, WALL_H - 0.15):
        m.ybox(-h, h, y, y + 0.18, -0.1, WALL_T * 0.5, CREAM_D, skip="+z")
    m.quad((-h, 0.0, WALL_T), (h, 0.0, WALL_T), (h, WALL_H, WALL_T), (-h, WALL_H, WALL_T), CREAM_D, (0, 0, 1))
    m.quad((-h, WALL_H, 0.0), (h, WALL_H, 0.0), (h, WALL_H, WALL_T), (-h, WALL_H, WALL_T), CREAM, (0, 1, 0))
    m.collider((0.0, WALL_H / 2, WALL_T / 2), (ln, WALL_H, WALL_T))
    m.pop()


def kalasam(m: LM, x: float, y: float, z: float, s: float) -> None:
    m.lathe([(0.22 * s, 0.0), (0.44 * s, 0.32 * s), (0.14 * s, 0.66 * s), (0.17 * s, 0.86 * s), (0.0, 1.4 * s)], 6, GOLD, cx=x, cz=z, y=y)


def tier(m: LM, rng: random.Random, w: float, d: float, w2: float, d2: float, y0: float, h: float, ground) -> None:
    """One painted storey: wall, white ledges, a row of niches with simple figures, mini shrines."""
    m.rfrustum(w, d, w2, d2, y0, y0 + h - 0.3, ground, top=False)
    m.rfrustum(w + 0.35, d + 0.35, w + 0.35, d + 0.35, y0, y0 + 0.14, WHITE, top=False)
    m.rfrustum(w2 + 0.3, d2 + 0.3, w2 + 0.6, d2 + 0.6, y0 + h - 0.3, y0 + h, WHITE)
    for yaw, length, out in ((0.0, w, d / 2), (math.pi, w, d / 2), (math.pi / 2, d, w / 2), (-math.pi / 2, d, w / 2)):
        m.push((math.sin(yaw) * out, y0 + 0.14, math.cos(yaw) * out), yaw=yaw)
        n = max(2, int(length / 1.5))
        fh = h - 0.62
        for k in range(n):
            x = -length / 2 + length * (k + 0.5) / n
            centre = k == n // 2 and abs(math.sin(yaw)) < 0.5
            if centre:
                m.ybox(x - 0.45, x + 0.45, 0.0, fh + 0.1, -0.2, 0.06, DARK, skip="-z-y")
                continue
            m.ybox(x - 0.5, x - 0.4, 0.0, fh + 0.05, -0.15, 0.14, WHITE, skip="-z-y")
            paint = PAINT[rng.randrange(len(PAINT))]
            m.rfrustum(0.42, 0.26, 0.26, 0.18, 0.02, fh * 0.66, paint, cx=x, cz=0.04)
            m.ybox(x - 0.11, x + 0.11, fh * 0.66, fh * 0.9, -0.02, 0.18, (226, 170, 130), skip="-y")
        m.pop()
    for sx in (-1.0, -0.34, 0.34, 1.0):
        for sz in (-1.0, 1.0):
            x, z = sx * (w2 / 2 - 0.15), sz * (d2 / 2 - 0.05)
            m.ybox(x - 0.28, x + 0.28, y0 + h, y0 + h + 0.3, z - 0.22, z + 0.22, PAINT[rng.randrange(len(PAINT))], skip="-y")
            m.prism(4, 0.36, 0.0, y0 + h + 0.3, y0 + h + 0.62, WHITE, cx=x, cz=z, rot=math.pi / 4)


def gopuram(m: LM, rng: random.Random, W: float, D: float, base_h: float, tiers: int, tier_h: float) -> float:
    """Placeholder rajagopuram, width along x, gateway on +-z: stone base, painted storeys, crown."""
    m.rfrustum(W + 0.9, D + 0.9, W + 0.9, D + 0.9, 0.0, 0.5, GRANITE_D)
    m.rfrustum(W, D, W, D, 0.5, base_h - 0.5, GRANITE, top=False)
    m.rfrustum(W + 0.2, D + 0.2, W + 0.9, D + 0.9, base_h - 0.5, base_h, CREAM_D)
    door_w, door_h = W * 0.26, base_h - 1.3
    for s in (-1.0, 1.0):
        m.push((0.0, 0.0, s * D / 2), yaw=0.0 if s > 0 else math.pi)
        m.ybox(-door_w / 2 - 0.45, door_w / 2 + 0.45, 0.5, door_h + 0.45, 0.0, 0.18, CREAM_D, skip="-z-y")
        m.quad((-door_w / 2, 0.5, 0.2), (door_w / 2, 0.5, 0.2), (door_w / 2, door_h, 0.2), (-door_w / 2, door_h, 0.2), DARK, (0, 0, 1))
        m.quad((-door_w / 2, 0.5, 0.22), (-door_w * 0.3, 0.5, 0.22), (-door_w * 0.3, door_h, 0.22), (-door_w / 2, door_h, 0.22), TEAK, (0, 0, 1))
        m.quad((door_w * 0.3, 0.5, 0.22), (door_w / 2, 0.5, 0.22), (door_w / 2, door_h, 0.22), (door_w * 0.3, door_h, 0.22), TEAK, (0, 0, 1))
        for x in (-W * 0.42, -W * 0.3, W * 0.3, W * 0.42):
            m.ybox(x - 0.18, x + 0.18, 0.5, base_h - 0.5, 0.0, 0.12, CREAM, skip="-z-y")
        m.pop()
    m.collider((0.0, base_h / 2, 0.0), (W + 0.9, base_h, D + 0.9))
    y, w, d = base_h, W - 0.9, D - 0.9
    step_w, step_d = (w - W * 0.46) / tiers, (d - D * 0.34) / tiers
    for t in range(tiers):
        h = tier_h - t * 0.07
        tier(m, rng, w, d, w - step_w * 0.55, d - step_d * 0.55, y, h, PASTEL[t % len(PASTEL)])
        y += h
        w, d = w - step_w, d - step_d
    # Crown: barrel vault along x, horseshoe ends, a row of golden kalasams.
    m.ybox(-w / 2 - 0.2, w / 2 + 0.2, y, y + 0.7, -d / 2 - 0.1, d / 2 + 0.1, PASTEL[2], skip="-y")
    yv, r = y + 0.7, d / 2
    prof = [(r * math.cos(math.pi * i / 6), r * 0.95 * math.sin(math.pi * i / 6)) for i in range(7)]
    for a, b in zip(prof, prof[1:]):
        m.quad((-w / 2, yv + a[1], a[0]), (w / 2, yv + a[1], a[0]), (w / 2, yv + b[1], b[0]), (-w / 2, yv + b[1], b[0]),
               PASTEL[1], (0, (a[1] + b[1]) * 0.5, (a[0] + b[0]) * 0.5))
    for s in (-1.0, 1.0):
        m.push((s * w / 2, 0.0, 0.0), yaw=s * math.pi / 2)
        outer = arch(d * 1.15, yv - 0.3, yv + 0.1, "horseshoe", n=4)
        m.extrude(outer, -0.05, 0.25, PAINT[3], back=False)
        m.pop()
    top = yv + r * 0.95
    for k in range(5):
        kalasam(m, -w / 2 + 0.4 + (w - 0.8) * k / 4, top - 0.05, 0.0, 1.05)
    return top + 1.4 * 1.05


def vimana(m: LM, x: float, z: float) -> None:
    """A gilded shrine tower top showing above the wall (the shrine below is never seen)."""
    m.ybox(x - 3.0, x + 3.0, 0.0, 6.4, z - 3.0, z + 3.0, CREAM_D, skip="-y")
    m.rfrustum(5.0, 5.0, 4.2, 4.2, 6.4, 7.6, GOLD_D)
    m.rfrustum(4.4, 4.4, 4.4, 4.4, 7.6, 7.85, GOLD)
    m.rfrustum(3.0, 3.0, 2.7, 2.7, 7.85, 8.7, GOLD_D)
    m.lathe([(1.9, 0.0), (2.15, 0.5), (1.7, 1.25), (0.7, 1.75), (0.0, 1.9)], 8, GOLD, cx=x, cz=z, y=8.7, rot=math.pi / 8)
    kalasam(m, x, 10.5, z, 0.9)
    m.collider((x, 3.2, z), (6.0, 6.4, 6.0))


def mandapam(m: LM) -> None:
    """The open stone-pillared mandapam in front of the east gopuram (street side)."""
    x0, z0 = _local(1950.5, -554.0)
    x1, z1 = _local(1964.0, -545.5)
    for i in range(5):
        for z in (z0 + 0.4, z1 - 0.4):
            x = x0 + 0.4 + (x1 - x0 - 0.8) * i / 4
            m.ybox(x - 0.34, x + 0.34, 0.0, 0.6, z - 0.34, z + 0.34, GRANITE_D, skip="-y")
            m.prism(8, 0.26, 0.23, 0.6, 3.9, GRANITE, top=False, cx=x, cz=z)
            m.ybox(x - 0.42, x + 0.42, 3.9, 4.25, z - 0.42, z + 0.42, GRANITE_D)
            m.collider((x, 2.1, z), (0.68, 4.2, 0.68))
    m.ybox(x0, x1, 4.25, 4.75, z0, z1, GRANITE)
    m.ybox(x0 - 0.3, x1 + 0.3, 4.75, 4.95, z0 - 0.3, z1 + 0.3, CREAM_D)
    m.ybox(x0, x1, 4.95, 5.35, z0, z1, CREAM, skip="-y")


def temple_car(m: LM) -> None:
    """The wooden ther parked behind its railing beside the east gate."""
    x, z = _local(1953.0, -536.0)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            m.push((x + sx * 1.5, 0.95, z + sz * 1.9), yaw=0.0)
            wheel = [(0.95 * math.cos(2 * math.pi * i / 10), 0.95 * math.sin(2 * math.pi * i / 10)) for i in range(10)]
            m.extrude(wheel, -0.18, 0.18, TEAK)
            m.pop()
    m.ybox(x - 1.8, x + 1.8, 0.9, 1.5, z - 1.7, z + 1.7, shade(TEAK, 0.8))
    m.rfrustum(3.0, 2.8, 4.2, 4.0, 1.5, 3.6, TEAK, cx=x, cz=z)
    m.rfrustum(4.5, 4.3, 4.5, 4.3, 3.6, 3.9, GOLD_D, cx=x, cz=z)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            m.ybox(x + sx * 1.5 - 0.1, x + sx * 1.5 + 0.1, 3.9, 5.6, z + sz * 1.4 - 0.1, z + sz * 1.4 + 0.1, TEAK)
    colours = [(196, 44, 44), (236, 188, 60), (52, 120, 76), (236, 232, 220)]
    for i, (r0, r1, y0, y1) in enumerate(((2.5, 2.1, 5.6, 6.2), (2.0, 1.55, 6.2, 7.0), (1.45, 0.9, 7.0, 7.9))):
        m.prism(12, r0, r1, y0, y1, colours[i], bottom=True, cx=x, cz=z, cols=[colours[i], colours[3]])
    m.prism(12, 0.85, 0.0, 7.9, 9.0, colours[0], cx=x, cz=z, cols=[colours[0], colours[1]])
    kalasam(m, x, 8.8, z, 0.6)
    m.collider((x, 2.8, z), (4.4, 5.6, 4.4))
    # Railing round it.
    for a, b in (((-3.2, -3.2), (3.2, -3.2)), ((3.2, -3.2), (3.2, 3.2)), ((3.2, 3.2), (-3.2, 3.2)), ((-3.2, 3.2), (-3.2, -3.2))):
        for k in range(9):
            px, pz = x + a[0] + (b[0] - a[0]) * k / 8, z + a[1] + (b[1] - a[1]) * k / 8
            m.ybox(px - 0.04, px + 0.04, 0.0, 1.5, pz - 0.04, pz + 0.04, (90, 92, 96), skip="-y")
        m.bar((x + a[0], 1.4, z + a[1]), (x + b[0], 1.4, z + b[1]), 0.05, (90, 92, 96), 4)


def parthasarathy() -> LM:
    m = LM()
    rng = random.Random(8)
    # Paved ground inside the walls.
    pts = np.array([_local(x, z) for x, z in OUTLINE], dtype=np.float64)
    idx = earcut.triangulate_float64(pts, np.array([len(pts)], dtype=np.uint32))
    for t in range(0, len(idx), 3):
        a, b, c = (pts[idx[t + k]] for k in range(3))
        m.tri((a[0], 0.04, a[1]), (b[0], 0.04, b[1]), (c[0], 0.04, c[1]), PAVING, (0, 1, 0))
    n = len(OUTLINE)
    for i in range(n):
        a, b = OUTLINE[i], OUTLINE[(i + 1) % n]
        if i in EAST_GAP:
            continue
        if i == 1:  # west edge: open for the west gateway
            for z0, z1 in ((a[1], WEST_GATE_Z[0]), (WEST_GATE_Z[1], b[1])):
                p = [(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]), z) for z in (z0, z1)]
                wall(m, p[0], p[1])
            for z in WEST_GATE_Z:  # short returns to the gopuram, so nothing can slip in behind the wall
                xw = a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1])
                wall(m, (xw + 0.3, z), (WEST_AT[0] - 2.6, z))
            continue
        wall(m, a, b)
    # Close the two corners beside the east gopuram.
    wall(m, OUTLINE[3], (1946.8, -543.0))
    wall(m, OUTLINE[8], (1945.0, -557.2))
    for at, w, dep, base, tiers, th in ((EAST_AT, 12.5, 8.0, 5.0, 5, 1.8), (WEST_AT, 8.6, 5.6, 4.6, 5, 1.6)):
        x, z = _local(*at)
        m.push((x, 0.0, z), yaw=math.pi / 2)
        start = len(m.p)
        tip = gopuram(m, rng, w, dep, base, tiers, th)
        print(f"  gopuram at {at}: top {tip:.1f} m, {(len(m.p) - start) // 3} triangles")
        m.pop()
    vimana(m, *_local(1874.0, -548.5))
    vimana(m, *_local(1897.0, -551.0))
    mandapam(m)
    temple_car(m)
    return m


def clear_outline():
    """Where the generated buildings and dress points go: the compound and the temple car's plot."""
    pts = OUTLINE[:4] + [(1957.5, -527.6), (1957.5, -544.3)] + OUTLINE[5:]
    return pts
