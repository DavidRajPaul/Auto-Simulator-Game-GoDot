#!/usr/bin/env python3
"""Marina stretch (Kamarajar Salai) landmarks, David 2 Jan 2027.

Four Tripo models made game-sized (textured) and the rest built here (vertex-coloured, one mesh
per piece): memorial arch and columns, the white arch over the road, plinths, college fences,
the swimming pool and the beach-side lamps. Everything is placed from the road graph, clear of
the carriageway. Reference: claude/Plan_1_1_Marina_Stretch.md (Street View, layout only).

Run from the repo root, then: python3 tools/osm/clear_landmark_sites.py
    python3 tools/art/make_marina.py
"""
from __future__ import annotations

import io
import json
import math

import numpy as np
from PIL import Image

from landmark_geo import LM, arch
from process_gopuram import PLACEMENTS, ROOT, accessor, read, view, write

WORLD = ROOT / "data" / "world"
OUT = ROOT / "assets" / "models" / "landmarks"
SRC = ROOT / "assets_src" / "models"
ROAD = "Kamarajar Salai"

WHITE = (238, 236, 229)
CREAM = (222, 212, 188)
GOLD = (212, 168, 58)
MAROON = (96, 30, 34)
STONE = (150, 146, 138)
GRANITE = (112, 108, 104)
IRON = (30, 32, 34)
GREEN = (44, 66, 54)
GLOBE = (252, 238, 200)
WATER = (58, 150, 190)
BLUE = (30, 96, 176)

graph = json.loads((WORLD / "road_graph.json").read_text())
EDGES = [e for e in graph["edges"] if e["n"] == ROAD]


# ------------------------------------------------------------ the road
def kerbs(z: float, reach: float = 60.0) -> tuple[float, float]:
    """West and east kerb x of Kamarajar Salai (both carriageways) at world z."""
    lo, hi = math.inf, -math.inf
    for e in EDGES:
        for a, b in zip(e["pts"], e["pts"][1:]):
            if min(a[1], b[1]) <= z <= max(a[1], b[1]) and a[1] != b[1]:
                x = a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1])
                lo, hi = min(lo, x - e["w"] / 2), max(hi, x + e["w"] / 2)
    if lo > hi:
        if reach <= 0.0:
            raise ValueError(f"no {ROAD} at z={z}")
        a, b = kerbs(z - 20.0, reach - 20.0), kerbs(z + 20.0, reach - 20.0)  # across a junction gap
        return (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    return lo, hi


def normal(z: float) -> tuple[float, float]:
    """Unit normal of the road at z, pointing to the sea (east)."""
    dx = (sum(kerbs(z + 20)) - sum(kerbs(z - 20))) / 2.0
    ln = math.hypot(dx, 40.0)
    return 40.0 / ln, -dx / ln


def spot(side: str, z: float, off: float) -> tuple[float, float, float]:
    """World x, z and yaw (model +z looks at the road), `off` metres back from that side's kerb."""
    w, e = kerbs(z)
    nx, nz = normal(z)
    s = 1.0 if side == "sea" else -1.0
    edge = e if side == "sea" else w
    return edge + s * nx * off, z + s * nz * off, math.atan2(-s * nx, -s * nz)


def to_local(x: float, z: float, ox: float, oz: float, yaw: float) -> tuple[float, float]:
    dx, dz = x - ox, z - oz
    c, s = math.cos(yaw), math.sin(yaw)
    return dx * c - dz * s, dx * s + dz * c


def rect(x: float, z: float, yaw: float, x0: float, x1: float, z0: float, z1: float) -> list:
    """World outline of a model-space rectangle."""
    c, s = math.cos(yaw), math.sin(yaw)
    return [[round(x + lx * c + lz * s, 2), round(z - lx * s + lz * c, 2)] for lx, lz in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]


def strip(side: str, z0: float, z1: float, depth: float, step: float = 40.0) -> list:
    """Outline of the ground beside the kerb between z0 and z1, `depth` metres deep."""
    zs = list(np.arange(z0, z1, step)) + [z1]
    near = [spot(side, float(z), 0.2)[:2] for z in zs]
    far = [spot(side, float(z), depth)[:2] for z in zs]
    return [[round(a, 2), round(b, 2)] for a, b in near + far[::-1]]


def inside(x: float, z: float, poly: list) -> bool:
    odd = False
    for (ax, az), (bx, bz) in zip(poly, poly[1:] + poly[:1]):
        if (az > z) != (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az):
            odd = not odd
    return odd


# ------------------------------------------------------------ Tripo models
def tripo(name: str, size: tuple, texture: int, lift: float = 0.0, turn: float = 0.0, gamma: float = 1.0) -> int:
    """Scale a Tripo GLB to size (w, h, d in metres after `turn`), stand it `lift` above ground."""
    doc, blob = read(SRC / f"{name}_src.glb")
    prim = doc["meshes"][0]["primitives"][0]
    pos = accessor(doc, blob, prim["attributes"]["POSITION"]).astype(np.float64)
    nor = accessor(doc, blob, prim["attributes"]["NORMAL"]).astype(np.float64)
    uv = accessor(doc, blob, prim["attributes"]["TEXCOORD_0"])
    idx = accessor(doc, blob, prim["indices"])
    c, s = math.cos(turn), math.sin(turn)
    r = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    pos, nor = pos @ r.T, nor @ r.T
    lo, hi = pos.min(0), pos.max(0)
    ext = hi - lo
    scale = np.array([v if v is not None else 0.0 for v in size]) / ext
    uniform = size[1] / ext[1]
    scale = np.array([uniform if size[k] is None else scale[k] for k in range(3)])
    pos = (pos - np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])) * scale + np.array([0.0, lift, 0.0])
    nor = nor / scale
    nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
    img = Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")
    buf = io.BytesIO()
    if gamma != 1.0:  # dark bronze / stone reads as a black lump on a phone without a lift
        img = img.point([round(255 * (v / 255) ** gamma) for v in range(256)] * 3)
    img.resize((texture, texture), Image.LANCZOS).save(buf, "JPEG", quality=86)
    write(OUT / f"marina_{name}.glb", pos, nor, uv, idx, buf.getvalue())
    return len(idx) // 3


# ------------------------------------------------------------ code-built pieces
def doorways(x0: float, x1: float, top: float, doors) -> list:
    """Wall outline with round-headed openings cut from the ground: doors = (centre, half, spring)."""
    pts = [(x0, 0.0)]
    for cx, half, spring in sorted(doors):
        pts += [(cx - half, 0.0), (cx - half, spring)]
        pts += [(cx - half * math.cos(math.pi * i / 10), spring + half * math.sin(math.pi * i / 10)) for i in range(1, 10)]
        pts += [(cx + half, spring), (cx + half, 0.0)]
    return pts + [(x1, 0.0), (x1, top), (x0, top)]


def anna_arch() -> LM:
    m = LM()
    m.extrude(doorways(-11, 11, 11.0, [(0, 4.0, 6.0), (-7.5, 1.5, 3.4), (7.5, 1.5, 3.4)]), -2.4, 0.0, WHITE, CREAM)
    for x in (-10.4, -9.4, -5.5, -4.5, 4.5, 5.5, 9.4, 10.4):
        m.cbox((x, 5.0, 0.2), (0.62, 10.0, 0.45), WHITE)
        m.cbox((x, 10.25, 0.3), (0.85, 0.5, 0.7), CREAM)
        m.cbox((x, 0.35, 0.3), (0.85, 0.7, 0.7), STONE)
    m.cbox((0, 11.25, -1.0), (23.4, 0.55, 3.6), CREAM)
    m.cbox((0, 12.55, -1.1), (22.0, 2.1, 2.4), WHITE)
    m.cbox((0, 12.55, 0.13), (15.0, 1.6, 0.08), MAROON)
    m.cbox((0, 13.75, -1.1), (22.8, 0.35, 3.0), CREAM)
    for x in (-11.0, -3.6, 3.6, 11.0):
        m.prism(8, 0.42, 0.0, 13.9, 14.9, GOLD, cx=x, cz=-1.0)
    for s in (-1.0, 1.0):  # the two white curved blades inside the middle arch
        prev = None
        for i in range(9):
            t = i / 8
            p = (s * (3.3 - 3.0 * t * t), 0.2 + 7.8 * math.sin(t * math.pi / 2), -1.0)
            if prev:
                m.bar(prev, p, 0.34 * (1.0 - 0.7 * t) + 0.05, (250, 250, 246), 6)
            prev = p
        m.bar((s * 14.5, 0, -5.0), (s * 14.5, 17.0, -5.0), 0.16, STONE, 6)
        m.cbox((s * 14.5, 17.3, -4.9), (1.8, 0.7, 0.35), IRON)
    for x, w in ((-10.0, 2.4), (-5.0, 2.2), (5.0, 2.2), (10.0, 2.4)):
        m.collider((x, 2.5, -1.2), (w, 5.0, 2.6))
    return m


def column_memorial() -> LM:
    m = LM()
    m.cbox((0, 0.2, -1.0), (17.0, 0.4, 5.0), STONE)
    for s in (-1.0, 1.0):
        for x in (4.6, 6.8):
            m.prism(8, 0.62, 0.48, 0.4, 11.4, WHITE, cx=s * x, cz=-1.5)
            m.cbox((s * x, 0.7, -1.5), (1.5, 0.6, 1.5), CREAM)
        m.cbox((s * 5.7, 11.65, -1.5), (4.2, 0.5, 2.0), WHITE)
        m.collider((s * 5.7, 3.0, -1.5), (3.6, 6.0, 1.6))
    # Centre: a post with a lamp flame (the real one carries a party symbol, which we leave out).
    m.prism(8, 0.7, 0.45, 0.4, 7.6, WHITE, cz=-1.5)
    m.lathe([(0.0, 7.5), (1.3, 8.4), (1.5, 8.9), (0.5, 9.0)], 12, GOLD, cz=-1.5)
    m.lathe([(0.5, 9.0), (0.75, 9.8), (0.35, 10.6), (0.0, 11.5)], 10, (240, 150, 40), cz=-1.5)
    m.collider((0, 2.0, -1.5), (1.6, 4.0, 1.6))
    m.cbox((0, 1.25, 1.2), (8.4, 1.7, 0.5), MAROON)  # name wall
    m.cbox((0, 2.2, 1.2), (8.8, 0.2, 0.7), GOLD)
    m.collider((0, 1.1, 1.2), (8.6, 2.2, 0.7))
    # The horse's white plinth, beside the columns.
    m.cbox((12.0, 1.5, 0.0), (3.6, 3.0, 2.8), WHITE)
    m.cbox((12.0, 3.1, 0.0), (4.0, 0.2, 3.2), CREAM)
    m.cbox((12.0, 0.2, 0.0), (4.6, 0.4, 3.8), STONE)
    m.collider((12.0, 1.6, 0.0), (4.2, 3.2, 3.4))
    return m


def labour_plinth() -> LM:
    m = LM()
    m.cbox((0, 0.2, 0), (10.0, 0.4, 5.6), STONE)
    m.cbox((0, 1.05, 0), (8.4, 1.3, 4.2), GRANITE)
    m.cbox((0, 1.75, 0), (8.8, 0.1, 4.6), STONE)
    m.cbox((0, 1.05, 2.13), (6.2, 0.9, 0.06), (60, 40, 34))
    m.collider((0, 1.0, 0), (9.0, 2.0, 4.8))
    return m


def road_arch(half_road: float) -> LM:
    """The white commemorative arch: grey stone piers off the carriageway, 5.8 m+ clear."""
    m = LM()
    inner, outer, spring, top = half_road + 1.4, half_road + 3.8, 6.0, 9.6
    soffit = [(x, spring + 1.7 * math.cos(x / inner * math.pi / 2)) for x in np.linspace(inner, -inner, 17)]
    span = [(-inner, spring)] + soffit[::-1][1:-1] + [(inner, spring), (outer, spring), (outer, top), (-outer, top), (-outer, spring)]
    m.extrude(span, -0.8, 0.8, WHITE, CREAM)
    for s in (-1.0, 1.0):
        cx = s * (inner + outer) / 2
        m.cbox((cx, spring / 2, 0), (outer - inner, spring, 1.8), STONE)
        m.cbox((cx, 0.5, 0), (outer - inner + 0.3, 1.0, 2.1), GRANITE)
        m.cbox((cx, spring + 0.1, 0), (outer - inner + 0.4, 0.4, 2.2), CREAM)
        m.cbox((cx, top + 0.9, 0), (1.5, 1.1, 1.5), WHITE)
        m.prism(8, 0.85, 0.0, top + 1.45, top + 2.4, GOLD, cx=cx)
        m.collider((cx, 3.0, 0), (outer - inner, 6.0, 1.8))
    m.cbox((0, top + 0.18, 0), (2 * outer + 0.6, 0.36, 2.2), CREAM)
    for z in (0.83, -0.83):
        m.cbox((0, spring + 2.75, z), (inner * 1.5, 1.25, 0.06), MAROON)
    return m


def fence(ox: float, oz: float, yaw: float, z0: float, z1: float, gate_z: float | None, wall: bool = False) -> LM:
    """A college fence along the land side (black iron, gold finials) or a white wall."""
    m = LM()
    zs = [float(v) for v in np.arange(z0, z1 + 0.01, 3.0)]
    pts = [to_local(*spot("land", z, 3.2)[:2], ox, oz, yaw) for z in zs]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        if gate_z is not None and abs((zs[i] + zs[i + 1]) / 2 - gate_z) < 4.5:
            continue
        dx, dz = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dz)
        turn = math.atan2(-dz, dx)
        m.push((a[0], 0, a[1]), turn)
        if wall:
            m.cbox((ln / 2, 1.0, 0), (ln, 2.0, 0.3), WHITE)
            m.cbox((ln / 2, 2.08, 0), (ln, 0.16, 0.45), CREAM)
        else:
            m.cbox((ln / 2, 0.35, 0), (ln, 0.7, 0.4), STONE)
            for y in (1.0, 2.2):
                m.cbox((ln / 2, y, 0), (ln, 0.09, 0.07), IRON)
            for k in range(1, int(ln / 0.4)):
                m.bar((k * 0.4, 0.7, 0), (k * 0.4, 2.45, 0), 0.03, IRON, 3)
                m.prism(4, 0.07, 0.0, 2.45, 2.65, GOLD, top=False, cx=k * 0.4)
        m.cbox((0, 1.35, 0), (0.55, 2.7, 0.55), STONE if not wall else CREAM)
        m.prism(4, 0.42, 0.0, 2.7, 3.1, CREAM, cx=0, rot=math.pi / 4)
        m.collider((ln / 2, 1.2, 0), (ln, 2.4, 0.4))
        m.pop()
    if gate_z is not None:
        gx, gz, gyaw = spot("land", gate_z, 3.2)
        lx, lz = to_local(gx, gz, ox, oz, yaw)
        m.push((lx, 0, lz), gyaw - yaw)
        for s in (-1.0, 1.0):
            m.cbox((s * 4.4, 2.2, 0), (1.1, 4.4, 1.1), STONE)
            m.cbox((s * 4.4, 4.5, 0), (1.4, 0.25, 1.4), CREAM)
            m.prism(8, 0.6, 0.0, 4.6, 5.5, MAROON, cx=s * 4.4)
            m.collider((s * 4.4, 2.2, 0), (1.1, 4.4, 1.1))
        m.cbox((0, 4.75, 0), (7.8, 1.25, 0.25), MAROON)
        m.pop()
    return m


def name_board() -> LM:
    m = LM()
    for x in (-2.0, 2.0):
        m.cbox((x, 1.5, 0), (0.18, 3.0, 0.18), IRON)
    m.cbox((0, 3.4, 0), (4.8, 1.15, 0.2), MAROON)
    m.cbox((0, 4.02, 0), (5.0, 0.1, 0.3), GOLD)
    m.collider((0, 1.2, 0), (4.8, 2.4, 0.3))
    return m


def pool() -> LM:
    """Marina Swimming Pool as the road sees it (Street View, Jan 2025): a tall banded stone wall,
    black gate pillars with silver balls, black and gold leaves and a blue board high over the gate.
    The water (about 100 x 26 m, along the road) is hidden inside. +z faces the road, +x is south."""
    m = LM()
    gate, half = 38.0, 3.0
    bands = ((0.0, 0.55, IRON), (0.55, 0.9, STONE), (0.9, 1.35, IRON), (1.35, 1.7, STONE), (1.7, 2.15, IRON),
             (2.15, 2.5, STONE), (2.5, 2.65, WHITE))
    runs = [(-62.0, gate - half, 24.0, 0.4), (gate + half, 62.0, 24.0, 0.4), (-62.0, 62.0, -24.0, 0.4)]
    for x0, x1, z, t in runs:
        for y0, y1, col in bands:
            m.ybox(x0, x1, y0, y1, z - t / 2, z + t / 2, col)
        m.collider(((x0 + x1) / 2, 1.35, z), (x1 - x0, 2.7, t))
        for x in np.arange(x0, x1, 5.0):
            m.cbox((float(x) + 0.2, 1.4, z), (0.4, 2.8, 0.55), WHITE)
    for x in (-62.0, 62.0):
        for y0, y1, col in bands:
            m.ybox(x - 0.2, x + 0.2, y0, y1, -24.0, 24.0, col)
        m.collider((x, 1.35, 0), (0.4, 2.7, 48.0))
    for s in (-1.0, 1.0):  # gate pillars and their silver balls
        m.cbox((gate + s * (half + 0.4), 2.1, 24.0), (0.9, 4.2, 0.9), IRON)
        for y in (3.0, 3.5, 4.0, 4.5):
            m.prism(6, 0.22, 0.22, y - 0.2, y + 0.2, (200, 204, 210), cx=gate + s * (half + 1.0), cz=24.3)
        m.cbox((gate + s * (half + 0.4), 4.9, 23.4), (0.22, 3.4, 0.22), BLUE)
        for k in range(1, 8):  # the two leaves
            x = gate + s * (half - k * 0.36)
            top = 2.9 - 0.09 * k
            m.bar((x, 0.2, 23.9), (x, top, 23.9), 0.04, IRON, 4)
            m.prism(4, 0.09, 0.0, top, top + 0.22, GOLD, cx=x, cz=23.9)
        for y in (0.4, 1.9):
            m.cbox((gate + s * half / 2, y, 23.9), (half, 0.1, 0.08), GOLD)
    m.collider((gate, 1.5, 23.9), (2 * half, 3.0, 0.3))
    m.cbox((gate, 6.2, 23.4), (8.6, 2.5, 0.25), BLUE)
    # Inside: deck, water, lane ropes, the small round pool, changing rooms at both ends.
    m.flat_y(-55, 50, -18, 14, 0.1, CREAM)
    m.flat_y(-52, 47, -15, 11, 0.14, WATER)
    for z in (-11.0, -7.0, -3.0, 1.0, 5.0):
        m.ybox(-52.0, 47.0, 0.15, 0.2, z - 0.05, z + 0.05, WHITE)
    m.prism(12, 5.0, 5.0, 0.0, 0.5, WHITE, cx=20.0, cz=19.0)
    m.prism(12, 4.4, 4.4, 0.5, 0.52, WATER, cx=20.0, cz=19.0)
    for x, w in ((-58.0, 6.0), (56.0, 8.0)):
        m.cbox((x, 1.9, -2.0), (w, 3.8, 26.0), WHITE)
        m.cbox((x, 3.95, -2.0), (w + 0.6, 0.3, 26.6), BLUE)
    return m


def memorial_wall(ox: float, oz: float, yaw: float, z0: float, z1: float, gaps: list) -> LM:
    """The low white wall with railings the memorial frontage stands behind; gaps = (z, half)."""
    m = LM()
    zs = [float(v) for v in np.arange(z0, z1 + 0.01, 4.0)]
    pts = [to_local(*spot("sea", z, 4.6)[:2], ox, oz, yaw) for z in zs]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        if any(abs((zs[i] + zs[i + 1]) / 2 - g) < h for g, h in gaps):
            continue
        dx, dz = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dz)
        m.push((a[0], 0, a[1]), math.atan2(-dz, dx))
        m.cbox((ln / 2, 0.4, 0), (ln, 0.8, 0.35), WHITE)
        m.cbox((ln / 2, 0.84, 0), (ln, 0.08, 0.45), CREAM)
        m.cbox((ln / 2, 1.55, 0), (ln, 0.07, 0.06), MAROON)
        for k in range(1, int(ln / 0.35)):
            m.bar((k * 0.35, 0.85, 0), (k * 0.35, 1.72, 0), 0.022, MAROON, 3)
        m.cbox((0, 0.95, 0), (0.45, 1.9, 0.45), WHITE)
        m.collider((ln / 2, 0.95, 0), (ln, 1.9, 0.35))
        m.pop()
    return m


def lamps(ox: float, oz: float, yaw: float, zs: list) -> LM:
    """Twin-arm promenade posts on the sea-side footpath."""
    m = LM()
    for z in zs:
        x, wz, face = spot("sea", z, 1.9)
        lx, lz = to_local(x, wz, ox, oz, yaw)
        m.push((lx, 0, lz), face - yaw)
        m.prism(6, 0.24, 0.18, 0.0, 0.7, GREEN)
        m.bar((0, 0.7, 0), (0, 5.4, 0), 0.08, GREEN, 5)
        for s in (-1.0, 1.0):
            m.bar((0, 4.8, 0), (s * 0.75, 5.35, 0), 0.04, GREEN, 4)
            m.prism(6, 0.13, 0.26, 5.35, 5.6, GLOBE, cx=s * 0.75)
            m.prism(6, 0.26, 0.0, 5.6, 5.88, GREEN, cx=s * 0.75)
        m.collider((0, 1.5, 0), (0.35, 3.0, 0.35))
        m.pop()
    return m


# ------------------------------------------------------------ placing
models: list[dict] = []


def place(ident: str, glb: str, x: float, z: float, yaw: float, tris: int, boxes=(), **extra) -> None:
    entry = {"x": round(x, 3), "z": round(z, 3), "yaw": round(yaw, 6), "id": ident,
             "glb": f"res://assets/models/landmarks/{glb}.glb", "tris": tris, "boxes": list(boxes), "clear": []}
    entry.update(extra)
    models.append(entry)


def code(ident: str, mesh: LM, x: float, z: float, yaw: float, **extra) -> None:
    tris = mesh.write(OUT / f"{ident}.glb", ident)
    place(ident, ident, x, z, yaw, tris, [list(c) + list(s) + [y] for c, s, y in mesh.boxes], **extra)


def label(x: float, y: float, z: float, text: str, height: float, colour: str = "ffdc78", yaw: float = 0.0) -> list:
    return [x, y, z, yaw, text, height, colour]


# ------------------------------------------------------------ frontages and barricades
# Street View (2 Jan 2027): a stone-post and two-pipe guard rail on both kerbs the whole way,
# black gold-tipped iron fencing behind the land-side footpath where no building stands, a white
# pillar wall in the south, blue Metro works hoardings on the sea side and trees behind the rail.
RAIL_Z = (-2085.0, 1100.0)
METRO_Z = (380.0, 1050.0)
STATUE_GAPS = (629.0, 880.0, 916.0)  # Gandhi, Veeramamunivar, Kamarajar show through the hoarding
WHITE_WALL_Z = (760.0, 1000.0)
FENCE_Z = (-2060.0, WHITE_WALL_Z[1])
FENCE_SKIP = ((-1550.0, -1445.0), (-1282.0, -1102.0), (-42.0, 42.0), (144.0, 276.0))  # their own walls
ENTRANCES = {"sea": ((-1861.0, 13.0), (-1751.0, 6.0), (-1107.0, 6.0), (-359.4, 5.0)),
             "land": ((-1190.0, 6.0), (210.0, 6.0), (2.0, 5.0))}
TREE_MARK = 990077  # the tree seed slot; far outside real seeds
PIPE = (172, 176, 180)
POST = (168, 164, 152)
BLUE = (30, 96, 176)
ORANGE = (224, 96, 28)
YELLOW = (232, 184, 24)
BLACK = (20, 20, 20)
SIDE_ROADS = [(a, b, e["w"] / 2) for e in graph["edges"] if e["n"] != ROAD
              for a, b in zip(e["pts"], e["pts"][1:]) if max(a[0], b[0]) > 2000 and min(a[0], b[0]) < 2900]


def seg_dist(x: float, z: float, a, b) -> float:
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz or 1.0)))
    return math.hypot(x - a[0] - t * dx, z - a[1] - t * dz)


def is_open(side: str, z: float, off: float) -> bool:
    """False where a side road or an entrance needs the edge left open."""
    if any(abs(z - at) < half + 1.5 for at, half in ENTRANCES[side]):
        return False
    x, wz, _ = spot(side, z, off)
    return not any(seg_dist(x, wz, a, b) < half + 2.0 for a, b, half in SIDE_ROADS)


def buildings_by_road() -> list[tuple[float, float, float, float]]:
    out = []
    for path in (WORLD / "chunks").glob("*.json"):
        for b in json.loads(path.read_text()).get("blds", []):
            xs, zs = b["p"][0::2], b["p"][1::2]
            if max(xs) > 2000 and min(xs) < 2900:
                out.append((min(xs), max(xs), min(zs), max(zs)))
    return out


def run(m: LM, kind: str, a: tuple, b: tuple) -> None:
    """One 3 m bay of an edge between two local points."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dz)
    m.push((a[0], 0, a[1]), math.atan2(-dz, dx))
    mid = ln / 2
    if kind == "rail":
        m.cbox((0, 0.45, 0), (0.26, 0.9, 0.26), POST)
        m.cbox((0, 0.94, 0), (0.34, 0.09, 0.34), WHITE)
        for y in (0.45, 0.78):
            m.bar((0, y, 0), (ln, y, 0), 0.045, PIPE, 4)
        m.collider((mid, 0.5, 0), (ln, 1.0, 0.24))
    elif kind == "iron":
        m.cbox((mid, 0.25, 0), (ln, 0.5, 0.35), STONE)
        m.cbox((0, 1.15, 0), (0.45, 2.3, 0.45), STONE)
        m.cbox((0, 2.36, 0), (0.6, 0.14, 0.6), CREAM)
        for y in (0.75, 1.9):
            m.cbox((mid, y, 0), (ln, 0.08, 0.06), IRON)
        for k in range(1, int(ln / 0.46)):
            m.bar((k * 0.46, 0.5, 0), (k * 0.46, 2.1, 0), 0.028, IRON, 3)
            if k % 2:
                m.prism(3, 0.065, 0.0, 2.1, 2.3, GOLD, top=False, cx=k * 0.46)
        m.collider((mid, 1.1, 0), (ln, 2.2, 0.35))
    elif kind == "white":
        m.cbox((mid, 0.3, 0), (ln, 0.6, 0.35), WHITE)
        m.cbox((0, 1.6, 0), (0.5, 3.2, 0.5), WHITE)
        m.cbox((0, 3.28, 0), (0.68, 0.16, 0.68), CREAM)
        for y in (0.9, 2.2):
            m.cbox((mid, y, 0), (ln, 0.08, 0.06), IRON)
        for k in range(1, int(ln / 0.5)):
            m.bar((k * 0.5, 0.6, 0), (k * 0.5, 2.4, 0), 0.028, IRON, 3)
        m.collider((mid, 1.2, 0), (ln, 2.4, 0.35))
    else:  # Metro works hoarding
        m.cbox((mid, 1.25, 0), (ln - 0.06, 2.1, 0.12), BLUE)
        m.cbox((mid, 2.4, 0), (ln - 0.06, 0.24, 0.16), ORANGE)
        for k in range(6):
            m.cbox(((k + 0.5) * ln / 6, 0.12, 0), (ln / 6, 0.24, 0.18), YELLOW if k % 2 else BLACK)
        m.cbox((0, 1.35, 0), (0.1, 2.7, 0.18), PIPE)
        m.collider((mid, 1.25, 0), (ln, 2.5, 0.2))
    m.pop()


def edge_pieces(name: str, side: str, off: float, kind: str, z0: float, z1: float, wanted, view: float) -> None:
    """The edge in 150 m pieces (far ones are culled), skipping the bays `wanted` turns down."""
    for n, start in enumerate(np.arange(z0, z1, 150.0)):
        end = min(float(start) + 150.0, z1)
        ox, oz, yaw = spot(side, (float(start) + end) / 2, off)
        m, names = LM(), []
        zs = [float(v) for v in np.arange(start, end, 3.0)] + [end]
        for za, zb in zip(zs, zs[1:]):
            if zb - za < 1.0 or not wanted((za + zb) / 2):
                continue
            a, b = (to_local(*spot(side, z, off)[:2], ox, oz, yaw) for z in (za, zb))
            if side == "land":
                a, b = b, a
            run(m, kind, a, b)
            if kind == "metro" and int(za / 3) % 9 == 0:
                nx, nz = a[1] - b[1], b[0] - a[0]  # square to this bay, then turned to the road side
                ln = math.copysign(math.hypot(nx, nz), nz)
                nx, nz = nx / ln, nz / ln
                names.append(label((a[0] + b[0]) / 2 + nx * 0.14, 1.55, (a[1] + b[1]) / 2 + nz * 0.14,
                                   "சென்னை மெட்ரோ ரயில்\nCHENNAI METRO RAIL", 0.34, "ffffff", math.atan2(nx, nz)))
        if m.boxes:
            extra = {"labels": names} if names else {}
            code(f"marina_{name}_{n:02d}", m, ox, oz, yaw, view=view, **extra)


def edges() -> None:
    blds = buildings_by_road()

    def built(z: float) -> bool:
        w, _ = kerbs(z)
        return any(z0 - 1.0 < z < z1 + 1.0 and x0 < w - 0.5 and x1 > w - 14.0 for x0, x1, z0, z1 in blds)

    def metro(z: float) -> bool:
        return METRO_Z[0] <= z <= METRO_Z[1]

    edge_pieces("rail_sea", "sea", 0.35, "rail", *RAIL_Z, lambda z: not metro(z) and is_open("sea", z, 0.35), 200.0)
    edge_pieces("rail_land", "land", 0.35, "rail", *RAIL_Z, lambda z: is_open("land", z, 0.35), 200.0)
    edge_pieces("metro", "sea", 0.7, "metro", *METRO_Z,
                lambda z: is_open("sea", z, 0.7) and all(abs(z - s) > 13.0 for s in STATUE_GAPS), 300.0)
    # No invented shops between the works hoarding and the beach.
    next(m for m in models if m["id"] == "marina_metro_00")["clear_fill"] = strip("sea", 290.0, 1150.0, 45.0)
    edge_pieces("iron", "land", 3.2, "iron", *FENCE_Z,
                lambda z: not any(a <= z <= b for a, b in FENCE_SKIP) and not WHITE_WALL_Z[0] <= z <= WHITE_WALL_Z[1]
                and not built(z) and is_open("land", z, 3.2), 240.0)
    edge_pieces("white", "land", 3.2, "white", *WHITE_WALL_Z, lambda z: not built(z) and is_open("land", z, 3.2), 260.0)


def plant_trees() -> None:
    """Rows of trees between the sea-side footpath and the beach (replaces its own rows)."""
    size = float(json.loads((WORLD / "manifest.json").read_text())["chunk_size"])
    keep_out = [m["clear"] for m in models if len(m.get("clear", [])) >= 3]
    rows: dict[tuple[int, int], list] = {}
    n = 0
    for off, step, start in ((5.6, 11.0, -2060.0), (13.5, 14.0, -2055.0), (24.0, 19.0, -2048.0)):
        for z in np.arange(start, METRO_Z[0] - 5.0, step):
            n += 1
            zz = float(z) + (n * 7 % 5 - 2) * 0.9
            x, wz, _ = spot("sea", zz, off + (n * 3 % 4 - 1.5) * 0.7)
            if not is_open("sea", zz, off) or any(inside(x, wz, poly) for poly in keep_out):
                continue
            rows.setdefault((math.floor(x / size), math.floor(wz / size)), []).append(
                [round(x, 2), round(wz, 2), (3, 3, 0, 3, 1)[n % 5], round(0.82 + (n % 7) * 0.05, 2), TREE_MARK])
    anna = next(m for m in models if m["id"] == "marina_anna_arch")
    for side in (-1.0, 1.0):  # palms down both sides of the memorial grounds
        for k, lz in enumerate(np.arange(-40.0, -160.0, -13.0)):
            c, s = math.cos(anna["yaw"]), math.sin(anna["yaw"])
            lx = AXIS_X + side * 27.0
            x, wz = anna["x"] + lx * c + float(lz) * s, anna["z"] - lx * s + float(lz) * c
            rows.setdefault((math.floor(x / size), math.floor(wz / size)), []).append(
                [round(x, 2), round(wz, 2), 1, round(0.9 + (k % 3) * 0.08, 2), TREE_MARK])
    # The college garden: trees behind the fence, leaving the gate's view of the building.
    for k, dz in enumerate((-78.0, -66.0, -55.0, -45.0, -35.0, -22.0, 22.0, 35.0, 45.0, 55.0, 66.0, 78.0)):
        for off in ((8.0, 18.0, 32.0, 45.0) if abs(dz) > 38.0 else (11.0,)):
            x, wz, _ = spot("land", -1190.0 + dz + (off % 7) - 2.0, off)
            rows.setdefault((math.floor(x / size), math.floor(wz / size)), []).append(
                [round(x, 2), round(wz, 2), (3, 0, 3, 3)[k % 4], round(0.72 + (k % 5) * 0.06, 2), TREE_MARK])
    for path in sorted((WORLD / "dress").glob("*.json")):
        i, j = (int(v) for v in path.stem.split("_")[1:])
        dress = json.loads(path.read_text())
        old = dress.get("trees", [])
        new = [t for t in old if len(t) < 5 or t[4] != TREE_MARK] + rows.pop((i, j), [])
        if new != old:
            dress["trees"] = new
            path.write_text(json.dumps(dress, separators=(",", ":")))


# ------------------------------------------------------------ inside the memorial arch
PAVE = (196, 188, 174)
LAWN = (78, 118, 52)
HEDGE = (44, 84, 38)
PINE = (34, 70, 40)
PURE = (248, 247, 242)
AXIS_X = -6.6  # the Anna platform sits this far left of the arch's centre line
KAL = (-17.0, -234.0)


def dome(m: LM, cx: float, cz: float, r: float, y: float, col=PURE) -> None:
    m.lathe([(r, 0.0), (r * 0.96, r * 0.22), (r * 0.74, r * 0.52), (r * 0.4, r * 0.72), (0.0, r * 0.8)], 10, col, cx=cx, cz=cz, y=y)
    m.prism(6, 0.14, 0.0, y + r * 0.8, y + r * 0.8 + 0.8, GOLD, cx=cx, cz=cz)


def chhatri(m: LM, cx: float, cz: float, r: float = 3.2) -> None:
    """An open white pavilion: plinth, eight columns, ring beam and ribbed dome."""
    m.prism(8, r + 0.5, r + 0.5, 0.0, 0.5, CREAM, cx=cx, cz=cz)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        x, z = cx + math.cos(a) * (r - 0.4), cz + math.sin(a) * (r - 0.4)
        m.prism(6, 0.2, 0.16, 0.5, 3.9, PURE, cx=x, cz=z)
    m.prism(8, r + 0.35, r + 0.35, 3.9, 4.5, PURE, bottom=True, cx=cx, cz=cz)
    dome(m, cx, cz, r * 0.92, 4.5)
    m.collider((cx, 0.8, cz), (r * 1.8, 1.6, r * 1.8))


def elephant(m: LM, cx: float, cz: float, face: float) -> None:
    m.push((cx, 0, cz), face)
    m.cbox((0, 0.35, 0), (2.3, 0.7, 1.4), STONE)
    for x in (-0.55, 0.55):
        for z in (-0.3, 0.3):
            m.prism(6, 0.2, 0.2, 0.7, 1.5, PURE, cx=x, cz=z)
    m.cbox((0, 2.0, 0), (1.7, 1.05, 1.0), PURE)
    m.cbox((1.05, 2.3, 0), (0.7, 0.85, 0.75), PURE)
    for z in (-0.5, 0.5):
        m.cbox((0.85, 2.35, z), (0.12, 0.85, 0.5), CREAM)
    m.bar((1.38, 2.15, 0), (1.6, 1.0, 0), 0.16, PURE, 5)
    m.pop()


def blade(m: LM, side: float, x0: float, z: float) -> None:
    """A tall white curved tusk rising from x0 and leaning to the middle, with its brace."""
    pts = []
    for i in range(11):
        t = i / 10
        pts.append((x0 - side * 7.6 * t * t, 0.4 + 12.5 * math.sin(t * math.pi / 2), z))
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        m.bar(a, b, 0.55 * (1.0 - i / 11) + 0.07, PURE, 7)
    m.bar((x0 - side * 0.2, 0.4, z + 1.6), pts[6], 0.18, PURE, 5)
    m.collider((x0, 1.5, z), (1.3, 3.0, 1.3))


def globe_lamp(m: LM, x: float, z: float) -> None:
    m.bar((x, 0, z), (x, 4.6, z), 0.09, PURE, 5)
    m.lathe([(0.0, 0.0), (0.36, 0.2), (0.4, 0.45), (0.0, 0.75)], 8, CREAM, cx=x, cz=z, y=4.55)


def conifer(m: LM, x: float, z: float, h: float) -> None:
    m.bar((x, 0, z), (x, 1.2, z), 0.22, STONE, 5)
    for i, (r, y0, y1) in enumerate(((1.9, 0.9, 0.55), (1.55, 0.35, 0.8), (1.1, 0.62, 1.0))):
        m.prism(8, r, 0.0, h * (0.08 + 0.26 * i), h * (0.5 + 0.25 * i), PINE, cx=x, cz=z, rot=i * 0.4)


def memorial_front() -> LM:
    """What the road sees through the arch: the forecourt, tusks, pavilions and the lawn walk."""
    m = LM()
    m.flat_y(-22, 22, -34, -2.6, 0.06, PAVE)
    for s in (-1.0, 1.0):
        blade(m, s, s * 6.2, -24.0)
        elephant(m, s * 5.0, -19.0, math.pi / 2)
        chhatri(m, s * 15.0, -22.0)
        conifer(m, s * 9.4, -31.0, 11.0)
        conifer(m, s * 20.5, -12.0, 9.0)
        for z in (-8.0, -34.0):
            globe_lamp(m, s * 12.0, z)
        # Low white railing round the forecourt, open on the walk.
        for x in np.arange(3.5, 21.6, 1.5):
            m.cbox((s * float(x), 0.55, -28.5), (0.12, 1.1, 0.12), PURE)
        m.cbox((s * 12.5, 1.08, -28.5), (18.2, 0.1, 0.14), PURE)
        m.collider((s * 12.5, 0.55, -28.5), (18.2, 1.1, 0.2))
    return m


def memorial_walk() -> LM:
    """The long lawn walk and the round Anna memorial platform."""
    m = LM()
    m.flat_y(AXIS_X - 24, AXIS_X + 24, -158, -34, 0.04, PAVE)
    m.flat_y(AXIS_X - 9, AXIS_X + 9, -150, -40, 0.07, LAWN)
    for s in (-1.0, 1.0):
        m.cbox((AXIS_X + s * 9.4, 0.4, -95), (0.8, 0.8, 110), HEDGE)
        for z in (-48.0, -74.0, -100.0, -126.0, -150.0):
            globe_lamp(m, AXIS_X + s * 11.5, z)
        for z in (-62.0, -128.0):
            chhatri(m, AXIS_X + s * 17.0, z, 2.6)
    for z in np.arange(-52.0, -146.0, -15.5):
        m.lathe([(1.3, 0.0), (1.1, 0.7), (0.0, 1.1)], 8, HEDGE, cx=AXIS_X, cz=float(z), y=0.06)
    # The Anna platform: two round steps, a colonnade ring at the back and the red column.
    cz = -176.0
    m.prism(20, 19.0, 19.0, 0.0, 0.35, PAVE, cx=AXIS_X, cz=cz)
    m.prism(20, 14.0, 14.0, 0.35, 0.7, PURE, cx=AXIS_X, cz=cz)
    m.cbox((AXIS_X, 1.1, cz), (3.4, 0.8, 5.0), IRON)
    m.prism(8, 0.55, 0.35, 0.7, 12.0, MAROON, cx=AXIS_X + 5.0, cz=cz)
    m.prism(8, 0.6, 0.0, 12.0, 13.2, GOLD, cx=AXIS_X + 5.0, cz=cz)
    for i in range(9):
        a = math.pi * (1.1 + 0.8 * i / 8)
        x, z = AXIS_X + math.cos(a) * 12.0, cz + math.sin(a) * 12.0
        m.prism(6, 0.3, 0.25, 0.7, 4.8, PURE, cx=x, cz=z)
        if i:
            m.bar(prev, (x, 5.0, z), 0.35, PURE, 4)
        prev = (x, 5.0, z)
    return m


def memorial_kalaignar() -> LM:
    """The Kalaignar memorial: a round court, two arcs of curved white ribs and the fan canopy."""
    m = LM()
    kx, kz = KAL
    m.prism(24, 30.0, 30.0, 0.0, 0.08, PAVE, cx=kx, cz=kz)
    m.prism(20, 12.0, 12.0, 0.08, 0.8, PURE, cx=kx, cz=kz)
    m.cbox((kx, 1.15, kz), (3.6, 0.7, 5.6), IRON)
    m.prism(6, 0.5, 0.7, 0.8, 2.2, GOLD, cx=kx, cz=kz + 5.0)
    m.prism(6, 0.35, 0.0, 2.2, 3.4, ORANGE, cx=kx, cz=kz + 5.0)
    # The two arcs of ribs (north and south), each rib a white hoop leaning inwards.
    for middle in (0.0, math.pi):
        for i in range(13):
            a = middle + math.radians(-58 + 116 * i / 12)
            c, s = math.cos(a), math.sin(a)
            foot = (kx + c * 27.0, 0.0, kz + s * 27.0)
            knee = (kx + c * 25.5, 4.8, kz + s * 25.5)
            tip = (kx + c * 19.5, 6.6, kz + s * 19.5)
            m.bar(foot, knee, 0.32, PURE, 5)
            m.bar(knee, tip, 0.24, PURE, 5)
    # The fan behind the tomb, like a sun rising to the sea.
    for i in range(11):
        a = math.radians(18 + 144 * i / 10)
        tip = (kx + math.cos(a) * 11.0, 1.0 + math.sin(a) * 11.0, kz - 10.5)
        m.bar((kx, 1.0, kz - 9.0), tip, 0.42, PURE, 5)
        m.prism(6, 0.5, 0.0, tip[1], tip[1] + 0.9, GOLD, cx=tip[0], cz=tip[2])
    m.collider((kx, 1.0, kz), (8.0, 2.0, 8.0))
    return m


def main() -> None:
    # The Anna / Kalaignar memorial arch (sea side).
    x, z, yaw = spot("sea", -1861.0, 7.5)
    code("marina_anna_arch", anna_arch(), x, z, yaw, clear=rect(x, z, yaw, -16, 16, -12, 7),
         clear_fill=strip("sea", -2040.0, 290.0, 45.0),
         labels=[label(0, 12.55, 0.2, "அண்ணா - கலைஞர் நினைவிடம்\nANNA - KALAIGNAR MEMORIAL", 0.66)])
    for ident, mesh in (("front", memorial_front()), ("walk", memorial_walk()), ("kalaignar", memorial_kalaignar())):
        extra = {"clear": rect(x, z, yaw, -33, 33, -160 if ident == "walk" else -36, -34)} if ident == "walk" else {}
        if ident == "front":
            extra = {"clear": rect(x, z, yaw, -24, 24, -36, -6),
                     "labels": [label(-9.9, 3.3, 0.62, "பேரறிஞர் அண்ணா\nநினைவிடம்", 0.24), label(9.9, 3.3, 0.62, "ANNA\nMEMORIAL", 0.28)]}
        if ident == "kalaignar":
            extra = {"clear": rect(x, z, yaw, -50, 20, -268, -160)}
        code(f"marina_memorial_{ident}", mesh, x, z, yaw, view=420.0, **extra)
    # The MGR / Jayalalithaa columns and the winged horse.
    x, z, yaw = spot("sea", -1751.0, 8.0)
    code("marina_columns", column_memorial(), x, z, yaw, clear=rect(x, z, yaw, -10, 16, -10, 7.5),
         labels=[label(0, 1.25, 1.48, "எம்.ஜி.ஆர் - ஜெயலலிதா நினைவிடம்\nMGR - JAYALALITHAA MEMORIAL", 0.42)])
    tris = tripo("winged_horse", (None, 5.2, None), 512, lift=3.2, turn=math.radians(50))
    c, s = math.cos(yaw), math.sin(yaw)
    place("marina_winged_horse", "marina_winged_horse", x + 12.0 * c, z - 12.0 * s, yaw, tris, [[0.0, 5.0, 0.0, 2.4, 3.6, 2.4, 0.0]], textured=True)
    # Triumph of Labour.
    x, z, yaw = 2458.0, -359.4, spot("sea", -359.4, 8.0)[2]
    code("marina_labour_plinth", labour_plinth(), x, z, yaw, clear=rect(x, z, yaw, -9, 9, -7, 7),
         labels=[label(0, 1.05, 2.18, "உழைப்பாளர் சிலை\nTRIUMPH OF LABOUR", 0.36)])
    tris = tripo("triumph_of_labour", (7.4, 4.4, 3.1), 1024, lift=1.8, gamma=0.55)
    place("marina_triumph_of_labour", "marina_triumph_of_labour", x, z, yaw, tris,
          [[0.0, 3.6, 0.0, 7.0, 3.6, 2.8, 0.0]], textured=True)
    # The white arch across the road.
    w, e = kerbs(-1219.0)
    nx, nz = normal(-1219.0)
    half = (e - w) / 2 * nx
    ax, ayaw = (w + e) / 2, math.atan2(-nz, nx)
    code("marina_road_arch", road_arch(half), ax, -1219.0, ayaw,
         clear=rect(ax, -1219.0, ayaw, -half - 5, half + 5, -3, 3),
         labels=[label(0, 8.75, 0.9, "வெற்றி வளைவு\nVICTORY ARCH", 0.54),
                 label(0, 8.75, -0.9, "வெற்றி வளைவு\nVICTORY ARCH", 0.54, yaw=math.pi)])
    # Presidency College: fence, gate and the clock tower behind them.
    x, z, yaw = spot("land", -1190.0, 3.2)
    code("marina_presidency_fence", fence(x, z, yaw, -1276.0, -1108.0, -1190.0), x, z, yaw,
         clear_fill=strip("land", -1280.0, -1104.0, 42.0), view=300.0,
         labels=[label(0, 4.75, 0.2, "மாநிலக் கல்லூரி\nPRESIDENCY COLLEGE", 0.48)])
    # The main building about 24 m behind the fence, the clock tower rising from its middle.
    bx, bz, byaw = spot("land", -1190.0, 32.5)
    tris = tripo("presidency_college", (60.0, 21.0, 17.0), 1024)
    place("marina_presidency_college", "marina_presidency_college", bx, bz, byaw, tris,
          [[0.0, 5.0, -1.0, 58.0, 10.0, 14.0, 0.0]], textured=True, view=380.0,
          clear=rect(bx, bz, byaw, -55, 55, -40, 12))  # takes the old cream block with it
    tx, tz, tyaw = spot("land", -1190.0, 36.0)
    tris = tripo("presidency_clock_tower", (8.0, 32.0, 8.0), 1024)
    place("marina_presidency_clock_tower", "marina_presidency_clock_tower", tx, tz, tyaw, tris,
          [[0.0, 3.0, 0.0, 7.0, 6.0, 7.0, 0.0]], textured=True, view=380.0)
    # Public Works: white compound wall.
    x, z, yaw = spot("land", -1497.0, 3.2)
    code("marina_pwd_wall", fence(x, z, yaw, -1542.0, -1452.0, None, wall=True), x, z, yaw,
         clear_fill=strip("land", -1546.0, -1448.0, 16.0), view=260.0,
         labels=[label(0, 1.25, 0.2, "பொதுப்பணித்துறை\nPUBLIC WORKS DEPARTMENT", 0.4, "602022")])
    # Queen Mary's College.
    x, z, yaw = spot("land", 210.0, 3.2)
    code("marina_qmc_fence", fence(x, z, yaw, 150.0, 270.0, 210.0), x, z, yaw,
         clear_fill=strip("land", 146.0, 274.0, 24.0), view=300.0,
         labels=[label(0, 4.75, 0.2, "ராணி மேரி கல்லூரி\nQUEEN MARY'S COLLEGE", 0.48)])
    # Vivekananda House, inside its existing cream compound.
    w, _ = kerbs(-7.0)
    nx, nz = normal(-7.0)
    vx, vz, vyaw = 2313.0, -7.0, math.atan2(nx, nz)
    tris = tripo("vivekananda_house", (31.0, 19.0, 19.0), 1024)
    place("marina_vivekananda_house", "marina_vivekananda_house", vx, vz, vyaw, tris,
          [[0.0, 4.5, 0.0, 29.0, 9.0, 17.0, 0.0]], textured=True, clear=rect(vx, vz, vyaw, -16, 16, -10.5, 15.0))
    # Its name board on the road side of the compound, beside the gate.
    x, z, yaw = spot("land", 2.0, 3.6)
    code("marina_vivekananda_board", name_board(), x, z, yaw, view=300.0,
         labels=[label(0, 3.4, 0.14, "விவேகானந்தர் இல்லம்\nVIVEKANANDAR ILLAM", 0.38)])
    # The swimming pool: opposite Presidency College, behind its wall about 40 m back.
    x, z, yaw = spot("sea", -1145.0, 64.0)
    code("marina_pool", pool(), x, z, yaw, clear=rect(x, z, yaw, -64, 64, -26, 30), view=320.0,
         labels=[label(38.0, 6.2, 23.56, "பெருநகர சென்னை மாநகராட்சி\nமெரினா நீச்சல் குளம்\nGREATER CHENNAI CORPORATION\nMARINA SWIMMING POOL", 0.42, "ffffff")])
    x, z, yaw = spot("sea", -1806.0, 4.6)
    code("marina_memorial_wall", memorial_wall(x, z, yaw, -1906.0, -1706.0, [(-1861.0, 13.0), (-1751.0, 6.0)]),
         x, z, yaw, view=300.0)
    # Beach-side lamps, in 200 m pieces so far ones are culled.
    busy = (-1861.0, -1751.0, -1219.0)
    posts = [float(v) for v in np.arange(-1690.0, 290.0, 30.0) if all(abs(v - b) > 22.0 for b in busy)]
    for i in range(0, len(posts), 7):
        part = posts[i:i + 7]
        x, z, yaw = spot("sea", part[len(part) // 2], 1.9)
        code(f"marina_lamps_{i // 7:02d}", lamps(x, z, yaw, part), x, z, yaw, view=260.0)

    edges()
    plant_trees()

    # The beach barricade must not run through the pool (clear_landmark_sites keeps barricades).
    polys = [m["clear"] for m in models if m["id"] == "marina_pool" or m["id"].startswith("marina_memorial_") and m.get("clear")]
    for path in sorted((WORLD / "dress").glob("*.json")):
        dress = json.loads(path.read_text())
        fence_rows = dress.get("beach_fence", [])
        kept = [p for p in fence_rows if not any(inside(p[0], p[1], poly) for poly in polys)]
        if len(kept) != len(fence_rows):
            dress["beach_fence"] = kept
            path.write_text(json.dumps(dress, separators=(",", ":")))

    data = json.loads(PLACEMENTS.read_text())
    ids = {m["id"] for m in models}
    keep = [m for m in data["models"] if m["id"] not in ids and not m["id"].startswith("marina_")]
    data["models"] = sorted(keep + models, key=lambda m: m["id"])
    PLACEMENTS.write_text(json.dumps(data, indent=1) + "\n")
    for m in models:
        print(f"{m['id']}: {m['tris']} tris at ({m['x']}, {m['z']})")
    print("total triangles", sum(m["tris"] for m in models))


if __name__ == "__main__":
    main()
