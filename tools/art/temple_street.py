"""Real buildings at the empty spots round Parthasarathy Temple (Dec 31 owner request).

Seen in Street View for reference only (nothing traced or copied into the game): the Athangi
Swami Thirumaligai and its neighbours on South Mada Street, and at the east end the 16-pillared
mandapam, the temple car (ther) with its tall sheet shed, the red-brick police outpost, the yellow
crowd railings and the bamboo arch over Car Street. Road-facing fronts only get detail. Name
boards are separate (tools/osm/place_real_names.py), so a name can be changed without touching
the models.

South Mada block: local +x = east along the street, the fronts at z = 0 facing -z (the road),
+z back into the plot. East corner: local = world minus its origin.
"""
from __future__ import annotations

import math

from landmark_geo import LM, arch, circle

SOUTH_ORIGIN = (1964.0, -515.7)
SOUTH_AXIS_DEG = 2.794  # South Mada Street's bearing below east here
EAST_ORIGIN = (1985.0, -545.0)
DEPTH = 7.2

GLASS = (46, 56, 66)
DARK = (34, 28, 26)
WOOD = (112, 72, 44)
GRANITE = (132, 127, 118)
STEEL = (86, 90, 96)
WHITE = (232, 230, 222)


def _block(m: LM, x0: float, x1: float, h: float, col, z0: float = 0.0, parapet=None) -> None:
    """One house: walls, roof slab, parapet, one collider."""
    m.ybox(x0, x1, 0.0, h, z0, DEPTH, col, skip="-y")
    if parapet is not None:
        m.ybox(x0, x1, h, h + 0.55, z0 - 0.06, z0 + 0.14, parapet)
        m.ybox(x0, x1, h, h + 0.55, DEPTH - 0.14, DEPTH, parapet)
    m.collider(((x0 + x1) / 2, h / 2, (z0 + DEPTH) / 2), (x1 - x0, h, DEPTH - z0))


def _window(m: LM, x: float, y0: float, w: float, h: float, frame, z: float = 0.0, bars: int = 3) -> None:
    m.ybox(x - w / 2 - 0.08, x + w / 2 + 0.08, y0 - 0.08, y0 + h + 0.08, z - 0.05, z, frame)
    m.ybox(x - w / 2, x + w / 2, y0, y0 + h, z - 0.07, z - 0.05, GLASS)
    for k in range(1, bars + 1):
        bx = x - w / 2 + w * k / (bars + 1)
        m.ybox(bx - 0.02, bx + 0.02, y0, y0 + h, z - 0.09, z - 0.07, STEEL)


def _shutter(m: LM, x0: float, x1: float, y1: float, col, z: float = 0.0) -> None:
    m.ybox(x0, x1, 0.2, y1, z - 0.06, z, col)
    y = 0.38
    while y < y1 - 0.1:
        m.ybox(x0, x1, y, y + 0.04, z - 0.085, z - 0.06, tuple(int(c * 0.72) for c in col))
        y += 0.2


def _shop_bay(m: LM, x0: float, x1: float, frame, z: float = 0.0) -> None:
    """An open shop: dark recess, shelves of packets, a counter."""
    m.ybox(x0, x1, 0.2, 2.45, z - 0.04, z, DARK)
    goods = [(214, 160, 40), (170, 48, 40), (52, 112, 70), (60, 98, 160), (222, 218, 204), (190, 90, 40)]
    for row, y in enumerate((1.05, 1.5, 1.95)):
        m.ybox(x0 + 0.1, x1 - 0.1, y, y + 0.04, z - 0.16, z - 0.04, WOOD)
        n = int((x1 - x0 - 0.3) / 0.24)
        for k in range(n):
            gx = x0 + 0.18 + k * 0.24
            m.ybox(gx, gx + 0.17, y + 0.04, y + 0.3 + 0.05 * ((k + row) % 3), z - 0.14, z - 0.05, goods[(k * 5 + row) % len(goods)])
    m.ybox(x0 + 0.15, x1 - 0.15, 0.2, 0.95, z - 0.45, z - 0.18, frame)
    for x in (x0, x1):
        m.ybox(x - 0.07, x + 0.07, 0.0, 2.55, z - 0.12, z, frame)


def _awning(m: LM, x0: float, x1: float, y: float, reach: float, col) -> None:
    m.quad((x0, y, 0.0), (x1, y, 0.0), (x1, y - 0.42, -reach), (x0, y - 0.42, -reach), col, (0, 1, 0))
    m.quad((x0, y - 0.03, 0.0), (x1, y - 0.03, 0.0), (x1, y - 0.45, -reach), (x0, y - 0.45, -reach), col, (0, -1, 0))
    k = x0
    while k < x1:
        m.bar((k, y + 0.02, 0.0), (k, y - 0.4, -reach), 0.025, tuple(int(c * 0.7) for c in col))
        k += 0.45


def _orange_house(m: LM) -> None:
    orange, green, stone = (208, 96, 68), (44, 124, 86), (138, 130, 116)
    _block(m, -16.0, -6.05, 7.6, orange, parapet=green)
    m.ybox(-16.0, -6.05, 0.0, 3.0, -0.06, 0.0, stone)  # stone-faced ground floor
    for k in range(1, 6):
        m.ybox(-16.0, -6.05, k * 0.5 - 0.01, k * 0.5 + 0.01, -0.075, -0.06, (108, 100, 90))
    for y in (3.05, 6.9):
        m.ybox(-16.1, -5.95, y, y + 0.22, -0.28, 0.0, green)
    for x in (-14.2, -11.0, -7.8):  # round-arched windows upstairs
        outline = arch(1.35, 4.0, 5.5, "round", n=8)
        m.push((x, 0.0, -0.05), yaw=math.pi)
        m.flat(outline, 0.02, GLASS)
        m.pop()
        for i in range(len(outline)):
            (ax, ay), (bx, by) = outline[i], outline[(i + 1) % len(outline)]
            m.bar((x - ax, ay, -0.1), (x - bx, by, -0.1), 0.09, green)
        for dx in (-0.22, 0.22):
            m.ybox(x + dx - 0.025, x + dx + 0.025, 4.0, 5.9, -0.11, -0.08, WHITE)
    for x in (-13.6, -8.4):
        _window(m, x, 1.0, 1.0, 1.4, WHITE, z=-0.06)
    m.ybox(-11.6, -10.4, 0.2, 2.5, -0.1, -0.06, WOOD)  # door and its blue plate
    m.ybox(-11.35, -10.65, 2.65, 3.0, -0.11, -0.06, (38, 66, 150))


def _mutt(m: LM) -> None:
    """Athangi Swami Thirumaligai: pale blue front, red-bordered green openwork parapet."""
    pale, red, green, gold = (194, 212, 230), (146, 42, 46), (52, 138, 88), (214, 170, 62)
    _block(m, -6.0, 6.0, 5.9, pale)
    m.ybox(-6.0, 6.0, 5.9, 6.08, -0.18, 0.1, red)

    def panel(x0: float, x1: float, y0: float, y1: float) -> None:
        m.ybox(x0, x1, y0, y0 + 0.14, -0.1, 0.1, red)
        m.ybox(x0, x1, y1 - 0.14, y1, -0.1, 0.1, red)
        for x in (x0, x1 - 0.14):
            m.ybox(x, x + 0.14, y0, y1, -0.11, 0.11, red)
        cx = x0 + 0.5
        while cx < x1 - 0.4:  # leaf-scroll openwork: rings and tendrils
            ring = circle(0.3, cx, (y0 + y1) / 2, 10)
            for i in range(10):
                m.bar((ring[i][0], ring[i][1], 0.0), (ring[(i + 1) % 10][0], ring[(i + 1) % 10][1], 0.0), 0.06, green)
            m.bar((cx - 0.34, y0 + 0.2, 0.0), (cx + 0.34, y1 - 0.2, 0.0), 0.045, green)
            m.prism(6, 0.09, 0.09, (y0 + y1) / 2 - 0.09, (y0 + y1) / 2 + 0.09, gold, cx=cx, cz=-0.03)
            cx += 0.72

    panel(-5.9, -2.0, 6.08, 7.2)
    panel(2.0, 5.9, 6.08, 7.2)
    # Raised centre: conch, the namam and the discus.
    m.ybox(-1.95, 1.95, 6.08, 7.75, -0.04, 0.18, pale)
    for x0, x1, y0, y1 in ((-2.05, 2.05, 7.75, 7.92), (-2.05, -1.85, 6.08, 7.75), (1.85, 2.05, 6.08, 7.75)):
        m.ybox(x0, x1, y0, y1, -0.16, 0.2, red)
    for x, col in ((-1.05, gold), (1.05, (236, 226, 196))):
        disc = circle(0.42, x, 6.85, 12)
        m.push((0.0, 0.0, -0.06), yaw=0.0)
        m.extrude(disc, -0.04, 0.02, col)
        m.pop()
        m.prism(8, 0.14, 0.14, 6.72, 6.98, red, cx=x, cz=-0.1)
    for x in (-0.24, 0.24):
        m.ybox(x - 0.07, x + 0.07, 6.45, 7.4, -0.09, -0.04, WHITE)
    m.ybox(-0.31, 0.31, 6.45, 6.6, -0.095, -0.04, WHITE)
    m.ybox(-0.05, 0.05, 6.6, 7.3, -0.1, -0.04, (196, 30, 36))
    # Two red shutters, the grilled middle door and the Lakshmi panel over it.
    _shutter(m, -5.4, -1.9, 3.3, (136, 44, 46))
    _shutter(m, 1.9, 5.4, 3.3, (136, 44, 46))
    m.ybox(-0.9, 0.9, 0.2, 2.6, -0.04, 0.0, DARK)
    k = -0.84
    while k < 0.9:
        m.ybox(k - 0.018, k + 0.018, 0.2, 2.6, -0.09, -0.05, (120, 36, 34))
        k += 0.17
    m.ybox(-1.05, 1.05, 2.65, 3.75, -0.08, 0.0, (40, 80, 150))
    m.ybox(-0.95, 0.95, 2.75, 3.65, -0.1, -0.08, green)
    m.prism(8, 0.2, 0.12, 2.85, 3.3, (196, 40, 60), cx=0.0, cz=-0.12)
    m.prism(8, 0.11, 0.11, 3.3, 3.5, gold, cx=0.0, cz=-0.12)
    m.ybox(-1.1, 1.1, 4.0, 4.1, -0.3, 0.0, (80, 56, 40))
    for x in (-2.0, 1.86):
        m.ybox(x, x + 0.14, 0.0, 5.9, -0.08, 0.0, tuple(int(c * 0.92) for c in pale))
    m.ybox(-6.0, 6.0, 0.0, 0.2, -0.35, 0.0, GRANITE)
    for k in range(5):  # solar panels on the roof
        x = -3.6 + k * 1.45
        m.quad((x, 6.3, 1.6), (x + 1.35, 6.3, 1.6), (x + 1.35, 7.5, 3.4), (x, 7.5, 3.4), (28, 40, 72), (0, 1, -0.6))
        m.bar((x + 0.67, 5.9, 3.2), (x + 0.67, 7.35, 3.2), 0.05, STEEL)


def _old_shops(m: LM) -> None:
    """Single-storey row with a weathered parapet: a clinic and a shop under a blue awning."""
    lime, soot = (176, 164, 146), (92, 84, 76)
    _block(m, 6.05, 13.9, 4.3, lime)
    m.ybox(6.0, 14.0, 4.3, 5.05, -0.16, 0.2, soot)
    for k in range(9):
        m.ybox(6.3 + k * 0.85, 6.6 + k * 0.85, 4.45, 4.85, -0.2, -0.16, (54, 48, 44))
    m.ybox(6.0, 14.0, 3.95, 4.12, -0.3, 0.0, soot)
    m.ybox(6.5, 7.4, 0.2, 2.3, -0.04, 0.0, DARK)  # clinic door and barred window
    _window(m, 8.6, 1.0, 1.1, 1.2, WOOD)
    m.ybox(6.1, 9.8, 2.55, 2.66, -0.6, 0.0, (214, 214, 206))
    _shop_bay(m, 10.2, 13.6, (52, 84, 152))
    _awning(m, 10.0, 13.8, 3.0, 1.1, (48, 104, 196))


def _cream_house(m: LM) -> None:
    cream, trim = (230, 212, 152), (244, 238, 214)
    _block(m, 13.95, 20.0, 8.6, cream, parapet=trim)
    _shop_bay(m, 14.3, 16.8, (70, 140, 66))  # the pooja and general stores
    m.ybox(17.4, 19.6, 0.2, 2.6, -0.05, 0.0, (116, 52, 46))
    for y in (3.15, 5.95):
        for k, reach in enumerate((0.45, 0.72, 0.45)):  # stepped, rounded balconies
            x0 = 14.3 + k * 1.8
            m.ybox(x0, x0 + 1.8, y, y + 0.16, -reach, 0.0, trim)
            m.ybox(x0, x0 + 1.8, y + 0.16, y + 1.0, -reach, -reach + 0.1, cream)
            for j in range(4):
                m.ybox(x0 + 0.25 + j * 0.38, x0 + 0.37 + j * 0.38, y + 0.3, y + 0.86, -reach - 0.02, -reach, DARK)
        for x in (15.2, 18.8):
            _window(m, x, y + 0.5, 0.9, 1.6, WOOD)
    for x in (15.4, 18.6):
        disc = circle(0.4, x, 9.0, 12)
        m.extrude(disc, -0.12, -0.04, trim)


def _apartment(m: LM) -> None:
    body, band, white, gate = (222, 212, 172), (170, 150, 72), (236, 234, 226), (152, 66, 58)
    _block(m, 20.05, 26.3, 10.4, body, z0=0.9, parapet=band)
    m.ybox(20.05, 26.3, 0.0, 2.1, -0.04, 0.08, gate)  # compound gates on the street line
    x = 20.25
    while x < 26.2:
        m.ybox(x, x + 0.04, 0.15, 1.95, -0.07, -0.04, (196, 108, 92))
        x += 0.26
    for x in (20.1, 22.1, 24.1, 26.15):
        m.ybox(x, x + 0.15, 0.0, 2.3, -0.12, 0.12, gate)
    m.collider((23.17, 1.05, 0.02), (6.25, 2.1, 0.12))
    for y in (3.2, 5.6, 8.0):
        m.ybox(20.1, 24.3, y, y + 0.14, 0.05, 0.9, white)
        m.ybox(20.1, 24.3, y + 0.14, y + 1.05, 0.05, 0.09, (150, 176, 186))
        m.ybox(20.1, 24.3, y + 1.05, y + 1.11, 0.03, 0.11, STEEL)
        _window(m, 21.2, y + 0.2, 1.2, 1.9, white, z=0.9)
        _window(m, 23.3, y + 0.2, 1.2, 1.9, white, z=0.9)
        for k in range(6):  # the concrete louvre column
            m.ybox(24.7, 25.9, y + 0.1 + k * 0.33, y + 0.26 + k * 0.33, 0.72, 0.9, white)
    m.ybox(20.05, 26.3, 3.02, 3.2, 0.05, 0.92, band)


def _west_house(m: LM) -> None:
    pink, trim = (206, 158, 142), (232, 222, 208)
    _block(m, -26.2, -16.05, 7.9, pink, parapet=trim)
    for x in (-24.6, -21.2, -17.8):
        _window(m, x, 4.1, 1.5, 1.6, trim)
    m.ybox(-26.2, -16.05, 3.05, 3.2, -0.6, 0.0, trim)
    m.ybox(-26.2, -16.05, 3.2, 3.95, -0.6, -0.55, (120, 60, 52))
    _shutter(m, -25.6, -22.9, 2.7, (92, 100, 110))
    m.ybox(-22.0, -20.6, 0.2, 2.5, -0.05, 0.0, WOOD)
    _window(m, -18.4, 1.0, 1.6, 1.3, trim)


def south_mada() -> LM:
    m = LM()
    _west_house(m)
    _orange_house(m)
    _mutt(m)
    _old_shops(m)
    _cream_house(m)
    _apartment(m)
    return m


# ---------------------------------------------------------------- east end, by the tank

def _mandapam16(m: LM, cx: float, cz: float) -> None:
    stone, dark = (146, 138, 124), (112, 106, 96)
    m.ybox(cx - 5.0, cx + 5.0, 0.0, 0.6, cz - 4.0, cz + 4.0, dark, skip="-y")
    for i in range(4):
        for j in range(4):
            x, z = cx - 4.3 + i * 8.6 / 3, cz - 3.3 + j * 6.6 / 3
            m.ybox(x - 0.24, x + 0.24, 0.6, 1.1, z - 0.24, z + 0.24, stone)
            m.prism(8, 0.19, 0.19, 1.1, 3.3, stone, cx=x, cz=z, top=False)
            m.ybox(x - 0.34, x + 0.34, 3.3, 3.55, z - 0.34, z + 0.34, stone)
    m.ybox(cx - 5.0, cx + 5.0, 3.55, 4.0, cz - 4.0, cz + 4.0, stone)
    m.ybox(cx - 5.3, cx + 5.3, 4.0, 4.18, cz - 4.3, cz + 4.3, dark)
    k = cx - 4.6
    while k < cx + 4.7:  # parapet figures
        for z in (cz - 3.9, cz + 3.9):
            m.prism(6, 0.22, 0.08, 4.18, 4.8, (214, 206, 188), cx=k, cz=z)
        k += 1.15
    m.collider((cx, 2.0, cz), (10.0, 4.0, 8.0))


def _car_shed(m: LM, cx: float, cz: float) -> None:
    sheet, rib = (72, 128, 104), (54, 100, 82)
    m.ybox(cx - 3.3, cx + 3.3, 0.0, 12.0, cz - 3.3, cz + 3.3, sheet, skip="-y")
    k = -3.0
    while k <= 3.0:
        for z in (cz - 3.34, cz + 3.34):
            m.ybox(cx + k - 0.05, cx + k + 0.05, 0.0, 12.0, z - 0.02, z + 0.02, rib)
        for x in (cx - 3.34, cx + 3.34):
            m.ybox(x - 0.02, x + 0.02, 0.0, 12.0, cz + k - 0.05, cz + k + 0.05, rib)
        k += 0.6
    m.rfrustum(7.0, 7.0, 1.0, 7.0, 12.0, 13.2, rib, cx=cx, cz=cz)
    m.collider((cx, 6.0, cz), (6.6, 12.0, 6.6))


def _temple_car(m: LM, cx: float, cz: float) -> None:
    """The wooden ther: four big wheels, carved body, painted tiers, cloth crown and kalasam."""
    wood, carve, gold = (96, 62, 40), (132, 90, 54), (212, 168, 60)
    reds = [(182, 40, 44), (236, 196, 60), (40, 112, 96), (214, 92, 40)]
    for dx in (-1.75, 1.75):
        for dz in (-1.25, 1.25):
            wheel = circle(0.95, dz, 0.95, 14)
            m.push((cx + dx, 0.0, cz), yaw=math.pi / 2)
            m.extrude(wheel, -0.14, 0.14, (60, 42, 30))
            m.pop()
    m.ybox(cx - 1.6, cx + 1.6, 0.9, 2.3, cz - 1.6, cz + 1.6, wood)
    m.rfrustum(3.2, 3.2, 4.2, 4.2, 2.3, 3.2, carve, cx=cx, cz=cz)
    for k in range(12):
        x = cx - 1.9 + k * 0.345
        for z in (cz - 2.02, cz + 2.02):
            m.prism(6, 0.12, 0.05, 3.2, 3.75, reds[k % 4], cx=x, cz=z)
    for dx in (-1.5, 1.5):
        for dz in (-1.5, 1.5):
            m.prism(8, 0.12, 0.12, 3.2, 5.1, gold, cx=cx + dx, cz=cz + dz)
    m.ybox(cx - 1.0, cx + 1.0, 3.2, 4.6, cz - 1.0, cz + 1.0, (150, 36, 40))
    y, w = 5.1, 3.6
    for tier in range(4):
        m.ybox(cx - w / 2, cx + w / 2, y, y + 0.28, cz - w / 2, cz + w / 2, reds[tier % 4])
        m.rfrustum(w * 0.9, w * 0.9, w * 0.68, w * 0.68, y + 0.28, y + 0.85, reds[(tier + 1) % 4], cx=cx, cz=cz)
        y, w = y + 0.85, w * 0.74
    m.lathe([(0.75, 0.0), (0.95, 0.4), (0.5, 0.95), (0.0, 1.15)], 10, (186, 44, 50), cx=cx, cz=cz, y=y)
    m.prism(8, 0.16, 0.0, y + 1.1, y + 1.8, gold, cx=cx, cz=cz)
    m.collider((cx, 2.0, cz), (4.0, 4.0, 3.8))


def _railing(m: LM, a, b) -> None:
    """Yellow crowd railing between two points (x, z)."""
    yellow = (226, 184, 38)
    length = math.dist(a, b)
    n = max(1, int(length / 0.28))
    for y in (0.35, 1.1):
        m.bar((a[0], y, a[1]), (b[0], y, b[1]), 0.035, yellow)
    for k in range(n + 1):
        x, z = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
        big = k % 8 == 0
        m.ybox(x - (0.04 if big else 0.016), x + (0.04 if big else 0.016), 0.0, 1.3 if big else 1.1,
               z - (0.04 if big else 0.016), z + (0.04 if big else 0.016), yellow)
    yaw = math.atan2(-(b[1] - a[1]), b[0] - a[0])
    m.push(((a[0] + b[0]) / 2, 0.0, (a[1] + b[1]) / 2), yaw=yaw)
    m.collider((0.0, 0.6, 0.0), (length, 1.2, 0.1))
    m.pop()


def _police_booth(m: LM, cx: float, cz: float) -> None:
    brick, mortar, mint = (176, 56, 44), (226, 214, 200), (108, 156, 134)
    m.ybox(cx - 1.3, cx + 1.3, 0.0, 2.7, cz - 1.3, cz + 1.3, brick, skip="-y")
    for k in range(1, 12):
        y = k * 0.22
        m.ybox(cx - 1.31, cx + 1.31, y, y + 0.02, cz - 1.31, cz + 1.31, mortar)
    for dz in (-0.65, 0.65):  # windows and door face the street (-x)
        m.ybox(cx - 1.35, cx - 1.3, 1.0, 2.2, cz + dz - 0.4, cz + dz + 0.4, mint)
        for j in range(5):
            z = cz + dz - 0.32 + j * 0.16
            m.ybox(cx - 1.37, cx - 1.35, 1.0, 2.2, z - 0.012, z + 0.012, WHITE)
    m.ybox(cx - 1.55, cx + 1.45, 2.7, 3.55, cz - 1.55, cz + 1.55, WHITE)
    m.ybox(cx - 1.58, cx + 1.48, 3.55, 3.66, cz - 1.58, cz + 1.58, (180, 44, 40))
    m.prism(8, 0.34, 0.08, 1.9, 2.3, STEEL, cx=cx - 1.3, cz=cz - 1.45)  # loudspeaker
    m.collider((cx, 1.35, cz), (2.6, 2.7, 2.6))


def _bamboo_arch(m: LM, x0: float, x1: float, z: float) -> None:
    """Festival bamboo frame over the street; the poles stand off the carriageway."""
    bamboo, old = (176, 142, 78), (142, 110, 62)
    for dz in (-1.4, 1.4):
        for x in (x0, x1):
            m.bar((x, 0.0, z + dz), (x, 7.0, z + dz), 0.09, bamboo, 5)
            m.bar((x, 4.0, z + dz), (x + (1.0 if x == x0 else -1.0), 5.6, z + dz), 0.05, old)
        for y in (5.6, 6.7):
            m.bar((x0 - 0.3, y, z + dz), (x1 + 0.3, y, z + dz), 0.065, bamboo)
        k = x0 + 0.5
        while k < x1:
            m.bar((k, 5.6, z + dz), (k + 0.35, 6.7, z + dz), 0.035, old)
            k += 0.7
    k = x0
    while k <= x1:
        m.bar((k, 6.72, z - 1.7), (k, 6.72, z + 1.7), 0.045, old)
        k += 0.75


def east_end() -> LM:
    ox, oz = EAST_ORIGIN
    m = LM()

    def at(x: float, z: float):
        return (x - ox, z - oz)

    _mandapam16(m, *at(1976.0, -546.5))
    _car_shed(m, *at(1991.5, -548.8))
    _temple_car(m, *at(1990.0, -536.0))
    # Crowd railings along the forecourt's South Mada edge and its Car Street edge, with gaps.
    for a, b in (((1969.0, -524.6), (1981.0, -524.0)), ((1984.0, -523.85), (1996.0, -523.25)),
                 ((1998.3, -525.0), (1999.6, -531.5)), ((2000.6, -536.5), (2002.0, -543.5))):
        _railing(m, at(*a), at(*b))
    _police_booth(m, *at(2006.4, -511.0))
    bx0, z = at(2000.9, -530.0)
    bx1, _ = at(2008.7, -530.0)
    _bamboo_arch(m, bx0, bx1, z)
    return m


def east_clear():
    """The forecourt ground the mandapam, shed, temple car and railings take."""
    return [(1969.0, -555.0), (1997.0, -555.0), (2000.0, -543.0), (1998.5, -524.5), (1969.0, -524.5)]


def south_clear():
    """World-space ground of the South Mada block and its door steps."""
    ox, oz = SOUTH_ORIGIN
    c, s = math.cos(math.radians(SOUTH_AXIS_DEG)), math.sin(math.radians(SOUTH_AXIS_DEG))
    return [(ox + x * c - z * s, oz + x * s + z * c) for x, z in ((-26.2, -1.4), (26.3, -1.4), (26.3, DEPTH), (-26.2, DEPTH))]
