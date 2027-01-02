#!/usr/bin/env python3
"""Chepauk - Triplicane landmarks (David, 2 Jan 2027): the M. A. Chidambaram Stadium, the Walajah
Big Mosque and the Amir Mahal gate. All code-built and vertex-coloured, no Tripo. Only what an auto
can see from its road is detailed; none of the three can be driven into. Layout reference: Google
Street View (looked at, nothing copied).

Run from the repo root: python3 tools/art/make_chepauk.py
    && python3 tools/osm/clear_landmark_sites.py && python3 tools/osm/build_lamp_index.py
"""
from __future__ import annotations

import json
import math

import make_marina as mm
from landmark_geo import LM, arch
from make_marina import CREAM, GOLD, GREEN, IRON, LAWN, MAROON, PAVE, PURE, STONE, WHITE, WORLD, code, label, models

TREE_MARK = 990079  # the tree seed slot; far outside real seeds
BRICK = (146, 52, 40)
SALMON = (206, 150, 122)
SHADE = (86, 84, 80)
SEAT_A = (44, 92, 168)
SEAT_B = (226, 190, 44)
SHEET = (132, 140, 146)
TURF = (70, 124, 50)
PITCH = (190, 166, 118)
GRANITE_W = (204, 202, 196)
MURALS = ((214, 86, 70), (60, 150, 170), (232, 176, 40), (110, 160, 90), (150, 100, 170))

# Road centre lines (data/world/road_graph.json).
BELLS = [(2090, -1689), (2081, -1634), (2060, -1497), (2047, -1415)]
WALLAJAH = [(2103, -1738), (2236, -1706), (2346, -1682)]
VICTORIA = [(2346, -1682), (2298, -1379)]
BHARATHI = [(1011, -1056), (1024, -1057), (1106, -1064), (1165, -1072)]
CENTRE = (2193.0, -1530.0)  # the stadium's middle


def offset_line(pts: list, off: float, toward: tuple) -> list:
    """The polyline moved `off` metres to the side `toward` lies on."""
    out = []
    for i, p in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dz)
        nx, nz = -dz / ln, dx / ln
        if nx * (toward[0] - p[0]) + nz * (toward[1] - p[1]) < 0:
            nx, nz = -nx, -nz
        out.append((p[0] + nx * off, p[1] + nz * off))
    return out


def bays(line: list, step: float):
    """(start, unit direction, length, chainage) of `step` long bays along a polyline."""
    run = 0.0
    for a, b in zip(line, line[1:]):
        dx, dz = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dz)
        n = max(1, round(ln / step))
        for i in range(n):
            yield (a[0] + dx * i / n, a[1] + dz * i / n), (dx / ln, dz / ln), ln / n, run
            run += ln / n


def faces(line: list, toward: tuple) -> tuple:
    """Line ordered so that a bay's local +z looks away from `toward` (at the road)."""
    (ax, az), (bx, bz) = line[0], line[-1]
    return line if (-(bz - az)) * (toward[0] - ax) + (bx - ax) * (toward[1] - az) < 0 else line[::-1]


def boundary(m: LM, line: list, origin: tuple, style: str, gates: tuple = ()) -> list:
    """A boundary wall along `line` (world points). Returns the gate boards as label rows."""
    rows = []
    for k, ((x, z), (ux, uz), ln, at) in enumerate(bays(line, 3.0)):
        turn = math.atan2(-uz, ux)
        m.push((x - origin[0], 0, z - origin[1]), turn)
        gate = next((g for g in gates if at <= g[0] < at + ln), None)
        if style == "mural":
            m.cbox((ln / 2, 1.3, 0), (ln, 2.6, 0.3), WHITE)
            m.cbox((ln / 2, 1.35, 0.17), (ln - 0.5, 1.7, 0.04), MURALS[(k * 3) % 5])
            m.cbox((ln / 2, 0.9, 0.2), (ln - 1.4, 0.8, 0.04), MURALS[(k * 3 + 2) % 5])
            m.cbox((0, 1.5, 0), (0.4, 3.0, 0.45), CREAM)
            if k % 6 == 3:
                m.cbox((ln / 2, 3.3, 0), (ln, 1.4, 0.1), SEAT_B)
        elif style == "sheet":
            m.cbox((ln / 2, 1.5, 0), (ln, 3.0, 0.15), (40, 96, 180) if k % 7 in (2, 3) else SHEET)
            for i in range(1, 6):
                m.cbox((i * ln / 6, 1.5, 0.1), (0.06, 3.0, 0.04), SHADE)
        elif style == "palace":
            m.cbox((ln / 2, 1.5, -0.5), (ln, 3.0, 0.45), BRICK)
            m.cbox((ln / 2, 3.08, -0.5), (ln, 0.16, 0.6), CREAM)
            for i in range(4):
                m.cbox((0.4 + i * ln / 4, 3.34, -0.5), (0.3, 0.36, 0.45), CREAM)
            m.cbox((ln / 2, 0.25, 0.4), (ln, 0.5, 0.25), STONE)  # the low green railing in front
            for y in (0.75, 1.35):
                m.cbox((ln / 2, y, 0.4), (ln, 0.07, 0.06), GREEN)
            for i in range(6):
                m.bar((i * ln / 6, 0.5, 0.4), (i * ln / 6, 1.55, 0.4), 0.03, GREEN, 3)
            m.cbox((0, 1.0, 0.4), (0.4, 2.0, 0.4), BRICK)
        else:
            m.cbox((ln / 2, 1.2, 0), (ln, 2.4, 0.3), CREAM)
            m.cbox((ln / 2, 2.48, 0), (ln, 0.16, 0.45), SALMON)
        if gate:
            m.cbox((ln / 2, 1.6, 0.24), (2.8, 3.2, 0.1), (28, 60, 120))
            m.cbox((ln / 2, 3.9, 0.2), (2.8, 1.2, 0.15), SEAT_A)
        m.collider((ln / 2, 1.4, -0.1), (ln, 2.8, 0.8))
        if gate:
            at_x, _, at_z = m.world((ln / 2, 0, 0.32))
            rows.append(label(at_x, 3.9, at_z, gate[1], 0.28, "ffffff", yaw=turn))
        m.pop()
    return rows


def sign(x: float, y: float, z: float, toward: tuple, text: str, height: float, origin: tuple, m: LM, width: float) -> list:
    """A maroon name board at world x, z turned to face `toward`, with its glowing letters."""
    yaw = math.atan2(toward[0] - x, toward[1] - z)
    m.push((x - origin[0], 0, z - origin[1]), yaw)
    m.cbox((0, y, -0.12), (width, height * 4.2, 0.14), MAROON)
    m.cbox((0, y + height * 2.2, -0.12), (width + 0.2, 0.12, 0.2), GOLD)
    for s in (-1.0, 1.0):
        m.cbox((s * (width / 2 - 0.2), y / 2, -0.22), (0.16, y, 0.16), IRON)
    at_x, _, at_z = m.world((0, 0, 0.0))
    m.pop()
    return label(at_x, y, at_z, text, height, yaw=yaw)


# ------------------------------------------------------------ the stadium
def bowl() -> LM:
    """Stands in 24 bays, white tensile peaks on masts, four floodlight towers, the green."""
    m = LM()
    m.prism(32, 68.0, 68.0, 0.0, 0.06, TURF)
    m.cbox((0, 0.09, 0), (3.2, 0.05, 20.0), PITCH)
    n, r_in, r_out = 24, 70.0, 98.0

    def at(r: float, a: float, y: float) -> tuple:
        return (math.cos(a) * r, y, math.sin(a) * r)

    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        am = (a0 + a1) / 2
        out = (math.cos(am), 0.0, math.sin(am))
        seat = SEAT_A if i % 4 < 2 else SEAT_B
        # Raked seats, then the outer wall with its salmon bands and breeze-block panels.
        m.quad(at(r_in, a0, 1.2), at(r_in, a1, 1.2), at(r_out - 2, a1, 13.0), at(r_out - 2, a0, 13.0), seat, (-out[0], 1.0, -out[2]))
        m.quad(at(r_in, a0, 0.0), at(r_in, a1, 0.0), at(r_in, a1, 1.2), at(r_in, a0, 1.2), WHITE, (-out[0], 0.0, -out[2]))
        m.quad(at(r_out, a0, 0.0), at(r_out, a1, 0.0), at(r_out, a1, 14.0), at(r_out, a0, 14.0), WHITE, out)
        m.quad(at(r_out - 2, a0, 13.0), at(r_out - 2, a1, 13.0), at(r_out, a1, 14.0), at(r_out, a0, 14.0), CREAM, (0.0, 1.0, 0.0))
        chord = 2 * r_out * math.sin(math.pi / n)
        rad = r_out * math.cos(math.pi / n)
        m.push((out[0] * rad, 0, out[2] * rad), math.atan2(out[0], out[2]))  # +z = outwards
        for y in (4.6, 9.4):
            m.cbox((0, y, 0.12), (chord, 0.6, 0.12), SALMON)
        m.cbox((-chord / 2, 7.0, 0.2), (0.9, 14.0, 0.4), SALMON)
        for x in (-6.5, 0.0, 6.5):
            for y in (2.6, 7.0, 11.8):
                m.cbox((x, y, 0.08), (4.2, 2.2, 0.08), SHADE)
                for dy in (-0.55, 0.0, 0.55):
                    m.cbox((x, y + dy, 0.14), (4.2, 0.12, 0.04), CREAM)
        m.pop()
    # The roof: one white peak over every pair of bays.
    for i in range(0, n, 2):
        a0, a1 = 2 * math.pi * i / n + 0.012, 2 * math.pi * (i + 2) / n - 0.012
        am = (a0 + a1) / 2
        apex = at(88.0, am, 25.0)
        rim = [at(74.0, a0, 17.0), at(74.0, am, 18.4), at(74.0, a1, 17.0), at(99.0, a1, 15.5), at(100.0, am, 17.6), at(99.0, a0, 15.5)]
        for k, p in enumerate(rim):
            q = rim[(k + 1) % len(rim)]
            col = PURE if k % 2 == 0 else (230, 230, 226)
            m.tri(p, q, apex, col, (0.0, 1.0, 0.0))
            m.tri(p, apex, q, (204, 204, 200), (0.0, -1.0, 0.0))  # its shaded underside
        m.bar(at(94.0, am, 13.0), at(88.0, am, 28.5), 0.28, WHITE, 5)
        for a in (a0, a1):
            m.bar(at(97.0, a, 0.0), at(97.0, a, 16.0), 0.35, WHITE, 5)
            m.bar(at(88.0, am, 28.0), at(74.0, a, 17.0), 0.07, SHEET, 3)
    for i in range(4):
        a = math.pi / 4 + math.pi / 2 * i + 0.12
        x, z = math.cos(a) * 104.0, math.sin(a) * 104.0
        m.prism(6, 1.5, 0.8, 0.0, 48.0, SHEET, cx=x, cz=z)
        m.push((x, 0, z), math.atan2(-x, -z))  # +z looks at the pitch
        m.cbox((0, 51.0, 0), (9.0, 6.0, 1.0), SHADE)
        for gx in range(6):
            for gy in range(4):
                m.cbox((-3.5 + gx * 1.4, 49.0 + gy * 1.35, 0.55), (0.9, 0.9, 0.12), (255, 250, 222))
        m.pop()
        m.collider((x, 3.0, z), (2.6, 6.0, 2.6))
    return m


def stadium() -> None:
    cx, cz = CENTRE
    ground = offset_line(BELLS, 3.6, CENTRE)
    north = offset_line(WALLAJAH, 3.6, CENTRE)
    east = offset_line(VICTORIA, 3.6, CENTRE)
    south = [(2286.0, -1378.0), (2200.0, -1420.0), (2060.0, -1420.0)]
    clear = [north[0], north[1], north[2], east[1], south[0], south[1], south[2], ground[2], ground[1], ground[0]]
    code("chepauk_stadium", bowl(), cx, cz, 0.0, view=700.0,
         clear=[[round(a, 2), round(b, 2)] for a, b in clear])

    name = "எம். ஏ. சிதம்பரம் மைதானம்\nM. A. CHIDAMBARAM STADIUM"
    # Bells Road: the painted wall with its numbered gates.
    line = faces(offset_line(BELLS[:3] + [(2051, -1440)], 5.2, CENTRE), CENTRE)
    origin = (round(line[1][0], 1), round(line[1][1], 1))
    m = LM()
    rows = boundary(m, line, origin, "mural", ((60.0, "நுழைவாயில் 15\nGATE 15"), (168.0, "நுழைவாயில் 12\nGATE 12")))
    rows.append(sign(2068.0, 4.6, -1557.0, (2040.0, -1561.0), name, 0.52, origin, m, 10.5))
    code("chepauk_wall_bells", m, origin[0], origin[1], 0.0, view=260.0, labels=rows)
    # Wallajah Road: the grey and blue sheet fence, the stadium showing over it.
    line = faces(offset_line(WALLAJAH, 5.2, CENTRE), CENTRE)
    origin = (2222.0, -1704.0)
    m = LM()
    rows = boundary(m, line, origin, "sheet")
    rows.append(sign(2190.0, 4.8, -1710.6, (2183.0, -1740.0), name, 0.52, origin, m, 10.5))
    code("chepauk_wall_wallajah", m, origin[0], origin[1], 0.0, view=300.0, labels=rows)
    # Victoria Hostel Road: a plain cream wall.
    line = faces(offset_line(VICTORIA, 5.2, CENTRE), CENTRE)
    origin = (2316.0, -1530.0)
    m = LM()
    boundary(m, line, origin, "plain")
    code("chepauk_wall_victoria", m, origin[0], origin[1], 0.0, view=240.0)


# ------------------------------------------------------------ Walajah Big Mosque
def minaret(m: LM, x: float, z: float) -> None:
    m.prism(8, 1.75, 1.75, 0.0, 9.6, GRANITE_W, cx=x, cz=z)
    m.prism(8, 1.25, 0.95, 9.6, 28.0, WHITE, cx=x, cz=z)
    for y in (9.6, 19.0, 28.0):
        m.prism(8, 2.1, 2.1, y, y + 0.35, GRANITE_W, bottom=True, cx=x, cz=z)
        m.prism(8, 1.9, 1.9, y + 0.35, y + 1.25, WHITE, top=False, cx=x, cz=z)
    m.prism(8, 0.75, 0.7, 28.35, 31.4, WHITE, cx=x, cz=z)
    m.lathe([(1.15, 31.4), (1.35, 32.4), (0.85, 33.4), (0.0, 34.0)], 10, WHITE, cx=x, cz=z)
    m.bar((x, 33.8, z), (x, 35.6, z), 0.08, GOLD, 4)


def mosque_hall() -> LM:
    """The granite prayer hall (+z faces east, down its long court) and its two slim minarets."""
    m = LM()
    holes = [arch(4.4, 0.35, 4.2, "pointed", rise=2.3) for _ in range(5)]
    wall = []
    for k, h in enumerate(holes):
        wall.append([(px + (k - 2) * 5.8, py) for px, py in h])
    m.extrude([(-15.4, 0.0), (15.4, 0.0), (15.4, 8.6), (-15.4, 8.6)], -0.9, 0.0, GRANITE_W, holes=wall)
    m.cbox((0, 4.0, -6.0), (30.0, 8.0, 0.4), SHADE)  # the dim hall seen through the arches
    for s in (-1.0, 1.0):
        m.cbox((s * 15.2, 4.3, -8.0), (0.6, 8.6, 14.5), GRANITE_W)
    m.cbox((0, 4.3, -15.4), (31.0, 8.6, 0.6), GRANITE_W)
    m.cbox((0, 8.75, -7.6), (31.4, 0.3, 16.0), STONE)
    m.cbox((0, 8.9, 0.45), (32.4, 0.25, 1.1), GRANITE_W)  # the deep cornice
    x = -15.0
    while x <= 15.0:
        m.cbox((x, 9.45, 0.1), (0.55, 0.85, 0.3), WHITE)
        m.prism(4, 0.34, 0.0, 9.87, 10.35, WHITE, top=False, cx=x, cz=0.1)
        x += 1.1
    m.cbox((0, 0.18, 0.5), (32.0, 0.36, 1.4), STONE)
    for s in (-1.0, 1.0):
        minaret(m, s * 16.8, -0.4)
        m.collider((s * 16.8, 3.0, -0.4), (3.0, 6.0, 3.0))
    m.collider((0, 2.5, -7.7), (31.0, 5.0, 16.0))
    return m


def mosque_court(length: float) -> LM:
    """The paved court, its low arched walls, lamps and the gateway on Triplicane High Road."""
    m = LM()
    m.flat_y(-12.0, 12.0, 0.6, length, 0.05, (196, 150, 132))
    m.flat_y(-3.0, 3.0, 0.6, length, 0.07, (168, 164, 160))
    for s in (-1.0, 1.0):
        m.cbox((s * 12.2, 0.7, length / 2 + 2), (0.3, 1.4, length - 4), WHITE)
        m.cbox((s * 12.2, 1.48, length / 2 + 2), (0.45, 0.14, length - 4), GRANITE_W)
        z = 5.0
        while z < length - 2:
            m.cbox((s * 12.03, 0.65, z), (0.04, 0.8, 0.8), STONE)
            z += 3.2
        for z in range(14, int(length) - 8, 22):
            m.bar((s * 6.0, 0, z), (s * 6.0, 4.2, z), 0.09, IRON, 5)
            m.prism(6, 0.3, 0.16, 4.2, 4.8, (252, 238, 200), cx=s * 6.0, cz=z)
        m.collider((s * 12.2, 0.8, length / 2 + 2), (0.5, 1.6, length - 4))
    # The gateway: one pointed arch between two turrets.
    m.push((0, 0, length))
    m.extrude([(-5.2, 0.0), (5.2, 0.0), (5.2, 8.4), (-5.2, 8.4)], -0.6, 0.6, WHITE, GRANITE_W,
              holes=[arch(5.6, 0.02, 4.4, "pointed", rise=2.5)])
    m.cbox((0, 8.6, 0), (11.2, 0.35, 1.6), GRANITE_W)
    x = -4.4
    while x <= 4.4:
        m.cbox((x, 9.1, 0), (0.5, 0.7, 0.3), WHITE)
        x += 1.1
    for s in (-1.0, 1.0):
        m.prism(8, 0.95, 0.85, 0.0, 10.2, GRANITE_W, cx=s * 6.0)
        m.prism(8, 1.2, 1.2, 10.2, 10.5, WHITE, cx=s * 6.0)
        m.lathe([(0.8, 10.5), (1.0, 11.2), (0.55, 12.0), (0.0, 12.5)], 10, (46, 110, 78), cx=s * 6.0)
        m.cbox((s * 9.3, 1.4, 0), (4.8, 2.8, 0.4), WHITE)
        m.cbox((s * 9.3, 2.9, 0), (4.8, 0.2, 0.55), GRANITE_W)
        m.collider((s * 7.6, 2.5, 0), (8.6, 5.0, 1.3))
    for i in range(-6, 7):  # shut iron gate: the court is not driven into
        m.bar((i * 0.44, 0.1, -0.2), (i * 0.44, 3.0, -0.2), 0.035, GREEN, 3)
    for y in (0.6, 2.7):
        m.cbox((0, y, -0.2), (5.6, 0.1, 0.08), GREEN)
    m.collider((0, 1.6, -0.2), (5.8, 3.2, 0.4))
    m.pop()
    return m


def mosque() -> None:
    x, z, yaw = 1500.0, -1628.0, math.pi / 2  # +z = east
    code("walajah_mosque", mosque_hall(), x, z, yaw, view=600.0, clear=mm.rect(x, z, yaw, -20, 20, -20, 2))
    name = "வாலாஜா பெரிய பள்ளிவாசல்\nWALAJAH BIG MOSQUE"
    length = 123.0
    code("walajah_mosque_court", mosque_court(length), x, z, yaw, view=300.0,
         clear=mm.rect(x, z, yaw, -14.5, 14.5, 2, length + 2.5),
         labels=[label(0, 7.75, length + 0.66, name, 0.34)])


# ------------------------------------------------------------ Amir Mahal
def gatehouse() -> LM:
    """The red gate: a tall pointed arch, a green balcony over it, two domed octagonal towers."""
    m = LM()
    m.extrude([(-6.0, 0.0), (6.0, 0.0), (6.0, 10.6), (-6.0, 10.6)], -4.5, 0.0, BRICK,
              holes=[arch(6.2, 0.02, 4.8, "pointed", rise=3.4)])
    for grow, z, col in ((6.9, 0.06, CREAM), (6.2, 0.1, BRICK)):
        outline = arch(grow, 0.0, 4.8, "pointed", rise=3.4 * grow / 6.2)
        m.flat(outline, z, col, holes=[arch(grow - 0.5, 0.01, 4.8, "pointed", rise=3.4 * (grow - 0.5) / 6.2)])
    m.cbox((0, 10.7, -2.2), (12.6, 0.3, 5.2), CREAM)
    # The green jharokha balcony.
    m.cbox((0, 11.0, 0.35), (10.0, 0.3, 1.5), CREAM)
    m.cbox((0, 12.4, 0.0), (9.4, 2.5, 0.6), GREEN)
    for i in range(-7, 8):
        m.cbox((i * 0.65, 12.4, 0.34), (0.12, 2.5, 0.08), (104, 150, 112))
    m.cbox((0, 13.8, 0.35), (10.2, 0.3, 1.6), (60, 110, 80))
    m.cbox((0, 12.0, -2.2), (10.0, 2.0, 4.4), BRICK)
    for s in (-1.0, 1.0):
        cx = s * 7.2
        m.prism(8, 2.0, 1.9, 0.0, 13.6, BRICK, cx=cx, cz=-2.2)
        for y in (6.0, 10.6, 13.6):
            m.prism(8, 2.25, 2.25, y, y + 0.28, CREAM, bottom=True, cx=cx, cz=-2.2)
        m.prism(8, 1.6, 1.6, 13.9, 15.6, BRICK, cx=cx, cz=-2.2)
        m.lathe([(1.85, 15.6), (2.05, 16.6), (1.4, 17.8), (0.0, 18.6)], 12, (172, 72, 54), cx=cx, cz=-2.2)
        m.bar((cx, 18.4, -2.2), (cx, 20.0, -2.2), 0.08, GOLD, 4)
        for y in (3.0, 8.4):
            m.flat(arch(0.9, y, y + 1.1, "pointed"), -0.25, IRON)
        m.collider((s * 6.0, 3.0, -2.2), (5.6, 6.0, 4.6))
        for i in range(0, 7):  # gate leaves, shut
            m.bar((s * (0.15 + i * 0.47), 0.1, -3.6), (s * (0.15 + i * 0.47), 3.4, -3.6), 0.04, IRON, 3)
    m.cbox((0, 3.3, -3.6), (6.2, 0.12, 0.08), IRON)
    m.collider((0, 1.7, -3.6), (6.4, 3.4, 0.4))
    return m


def palace() -> LM:
    """The palace far back in its grounds, glimpsed through the gate."""
    m = LM()
    m.cbox((0, 5.0, 0), (52.0, 10.0, 14.0), BRICK)
    m.cbox((0, 10.2, 0), (53.0, 0.4, 15.0), CREAM)
    for x in range(-24, 25, 4):
        for y in (0.4, 5.4):
            m.flat(arch(2.4, y, y + 2.6, "pointed"), 7.05, CREAM)
            m.flat(arch(1.8, y, y + 2.5, "pointed"), 7.1, SHADE)
    for s in (-1.0, 1.0):
        m.prism(8, 3.2, 3.0, 0.0, 13.0, BRICK, cx=s * 26.0, cz=5.0)
        m.lathe([(3.1, 13.0), (3.3, 14.6), (2.0, 16.4), (0.0, 17.4)], 12, (172, 72, 54), cx=s * 26.0, cz=5.0)
    m.collider((0, 3.0, 0), (52.0, 6.0, 14.0))
    return m


def amir_mahal() -> None:
    inner = (1085.0, -960.0)
    gate_x = 1095.0
    line = offset_line(BHARATHI, 11.0, inner)

    def z_at(x: float) -> float:
        for a, b in zip(line, line[1:]):
            if a[0] <= x <= b[0]:
                return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
        return line[-1][1]

    gz = round(z_at(gate_x), 2)
    yaw = math.pi  # +z = north, at the road
    clear = [(1031, z_at(1031) - 3.5), (gate_x, gz - 3.5), (1140, z_at(1140) - 3.5), (1140, -960), (1124, -858),
             (1000, -858), (993, -920), (1010, -975), (1028, -1025)]
    code("amir_mahal_gate", gatehouse(), gate_x, gz, yaw, view=600.0,
         clear=[[round(a, 2), round(b, 2)] for a, b in clear],
         labels=[label(0, 9.75, 0.2, "அமீர் மகால்\nAMIR MAHAL", 0.4)])
    origin = (gate_x, gz)
    m = LM()
    for x0, x1 in ((1031.0, gate_x - 9.0), (gate_x + 9.0, 1140.0)):
        xs = [x0] + [p[0] for p in line if x0 < p[0] < x1] + [x1]
        boundary(m, faces([(x, z_at(x)) for x in xs], inner), origin, "palace")
    code("amir_mahal_wall", m, gate_x, gz, 0.0, view=260.0)
    drive = LM()
    drive.flat_y(-4.0, 4.0, gz + 2.0 - gz, -945.0 - gz, 0.05, PAVE)
    for s in (-1.0, 1.0):
        drive.flat_y(s * 4.0 - (8.0 if s < 0 else 0.0), s * 4.0 + (8.0 if s > 0 else 0.0), 4.0, -945.0 - gz, 0.03, LAWN)
    drive.collider((0, -0.5, 2.0), (1.0, 0.4, 1.0))  # under the ground: every model carries one
    code("amir_mahal_drive", drive, gate_x, gz, 0.0, view=260.0)
    code("amir_mahal_palace", palace(), gate_x, -930.0, yaw, view=420.0)


def plant_trees() -> None:
    """The wooded palace grounds, palms by its gate and trees round the stadium."""
    size = float(json.loads((WORLD / "manifest.json").read_text())["chunk_size"])
    rows: dict[tuple[int, int], list] = {}

    def add(x: float, z: float, kind: int, scale: float) -> None:
        rows.setdefault((math.floor(x / size), math.floor(z / size)), []).append(
            [round(x, 2), round(z, 2), kind, round(scale, 2), TREE_MARK])

    amir = next(m for m in models if m["id"] == "amir_mahal_gate")
    n = 0
    for gz in range(-1040, -870, 15):
        for gx in range(1000, 1140, 13):
            n += 1
            x, z = gx + (n * 7 % 5 - 2), gz + (n * 3 % 5 - 2)
            if abs(x - 1095) > 14 and mm.inside(x, z, amir["clear"]) and mm.inside(x, z - 4.0, amir["clear"]) \
                    and not (abs(x - 1095) < 34 and -945 < z < -915):
                add(x, z, (3, 0, 3, 3, 0)[n % 5], 0.8 + (n % 6) * 0.07)
    for dx in (-12.5, -10.0, 10.5, 13.0):  # the palms beside the gate
        add(1095 + dx, amir["z"] + 2.2, 1, 1.0)
    for x, z in offset_line(BELLS, 8.5, CENTRE) + [(2075, -1600), (2068, -1545), (2054, -1465)]:
        add(x + 1.0, z, 3, 0.95)
    for k, x in enumerate(range(2130, 2330, 17)):
        add(x, -1672.0 + (x - 2130) * 0.14 + (k % 3) * 3, (3, 0, 1)[k % 3], 0.85 + (k % 4) * 0.08)
    for path in sorted((WORLD / "dress").glob("*.json")):
        i, j = (int(v) for v in path.stem.split("_")[1:])
        dress = json.loads(path.read_text())
        old = dress.get("trees", [])
        new = [t for t in old if len(t) < 5 or t[4] != TREE_MARK] + rows.pop((i, j), [])
        if new != old:
            dress["trees"] = new
            path.write_text(json.dumps(dress, separators=(",", ":")))


def main() -> None:
    models.clear()
    stadium()
    mosque()
    amir_mahal()
    plant_trees()
    data = json.loads(mm.PLACEMENTS.read_text())
    ids = {m["id"] for m in models}
    keep = [m for m in data["models"] if m["id"] not in ids]
    data["models"] = sorted(keep + models, key=lambda m: m["id"])
    mm.PLACEMENTS.write_text(json.dumps(data, indent=1) + "\n")
    for m in models:
        print(f"{m['id']}: {m['tris']} tris at ({m['x']}, {m['z']})")
    print("total triangles", sum(m["tris"] for m in models))


if __name__ == "__main__":
    main()
