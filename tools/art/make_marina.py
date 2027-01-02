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
BLUE = (36, 86, 150)

graph = json.loads((WORLD / "road_graph.json").read_text())
EDGES = [e for e in graph["edges"] if e["n"] == ROAD]


# ------------------------------------------------------------ the road
def kerbs(z: float) -> tuple[float, float]:
    """West and east kerb x of Kamarajar Salai (both carriageways) at world z."""
    lo, hi = math.inf, -math.inf
    for e in EDGES:
        for a, b in zip(e["pts"], e["pts"][1:]):
            if min(a[1], b[1]) <= z <= max(a[1], b[1]) and a[1] != b[1]:
                x = a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1])
                lo, hi = min(lo, x - e["w"] / 2), max(hi, x + e["w"] / 2)
    if lo > hi:
        raise ValueError(f"no {ROAD} at z={z}")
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
    m = LM()
    m.flat_y(-13, 13, -6, 6, 0.12, WATER)
    m.flat_y(-14, 14, -7, -6, 0.14, CREAM)
    m.flat_y(-14, 14, 6, 7, 0.14, CREAM)
    for x0, x1, z0, z1 in ((-14.4, 14.4, 7.0, 7.4), (-14.4, 14.4, -7.4, -7.0), (-14.4, -14.0, -7, 7), (14.0, 14.4, -7, 7)):
        m.ybox(x0, x1, 0, 1.25, z0, z1, WHITE)
        m.ybox(x0, x1, 1.25, 1.45, z0, z1, BLUE)
        m.collider(((x0 + x1) / 2, 0.75, (z0 + z1) / 2), (x1 - x0, 1.5, z1 - z0))
    for x in (-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0):  # lane ropes
        m.ybox(x - 0.05, x + 0.05, 0.14, 0.18, -5.8, 5.8, WHITE)
    m.cbox((-9.0, 1.8, -9.4), (9.0, 3.6, 3.6), WHITE)
    m.cbox((-9.0, 3.7, -9.4), (9.6, 0.25, 4.2), BLUE)
    for x in (-12.0, -9.0, -6.0):
        m.cbox((x, 1.1, -7.58), (1.1, 2.2, 0.05), IRON)
    m.collider((-9.0, 1.8, -9.4), (9.0, 3.6, 3.6))
    m.cbox((0, 2.35, 7.25), (9.6, 1.25, 0.2), BLUE)  # name board over the front wall
    for x in (-4.6, 4.6):
        m.cbox((x, 1.6, 7.25), (0.2, 1.6, 0.2), IRON)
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


def main() -> None:
    # The Anna / Kalaignar memorial arch (sea side).
    x, z, yaw = spot("sea", -1861.0, 7.5)
    code("marina_anna_arch", anna_arch(), x, z, yaw, clear=rect(x, z, yaw, -16, 16, -12, 7),
         clear_fill=strip("sea", -2040.0, 290.0, 45.0),
         labels=[label(0, 12.55, 0.2, "அண்ணா - கலைஞர் நினைவிடம்\nANNA - KALAIGNAR MEMORIAL", 0.66)])
    # The MGR / Jayalalithaa columns and the winged horse.
    x, z, yaw = spot("sea", -1751.0, 8.0)
    code("marina_columns", column_memorial(), x, z, yaw, clear=rect(x, z, yaw, -10, 16, -10, 7.5),
         labels=[label(0, 1.25, 1.48, "எம்.ஜி.ஆர் - ஜெயலலிதா நினைவிடம்\nMGR - JAYALALITHAA MEMORIAL", 0.42)])
    tris = tripo("winged_horse", (None, 5.2, None), 512, lift=3.2, turn=math.radians(50))
    c, s = math.cos(yaw), math.sin(yaw)
    place("marina_winged_horse", "marina_winged_horse", x + 12.0 * c, z - 12.0 * s, yaw, tris, [[0.0, 5.0, 0.0, 2.4, 3.6, 2.4, 0.0]], textured=True)
    # Triumph of Labour.
    x, z, yaw = spot("sea", -355.0, 8.0)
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
    tx, tz, tyaw = spot("land", -1190.0, 19.0)
    tris = tripo("presidency_clock_tower", (9.0, 27.0, 9.0), 1024)
    place("marina_presidency_clock_tower", "marina_presidency_clock_tower", tx, tz, tyaw, tris,
          [[0.0, 3.0, 0.0, 8.0, 6.0, 8.0, 0.0]], textured=True, clear=rect(tx, tz, tyaw, -9, 9, -8, 12))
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
    # The swimming pool (position approximate).
    x, z, yaw = spot("sea", -75.0, 13.0)
    code("marina_pool", pool(), x, z, yaw, clear=rect(x, z, yaw, -17, 17, -13, 10), view=300.0,
         labels=[label(0, 2.35, 7.4, "மெரினா நீச்சல் குளம்\nMARINA SWIMMING POOL", 0.42, "ffffff")])
    # Beach-side lamps, in 200 m pieces so far ones are culled.
    busy = (-1861.0, -1751.0, -1219.0, -355.0, -75.0)
    posts = [float(v) for v in np.arange(-1690.0, 290.0, 30.0) if all(abs(v - b) > 22.0 for b in busy)]
    for i in range(0, len(posts), 7):
        part = posts[i:i + 7]
        x, z, yaw = spot("sea", part[len(part) // 2], 1.9)
        code(f"marina_lamps_{i // 7:02d}", lamps(x, z, yaw, part), x, z, yaw, view=260.0)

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
