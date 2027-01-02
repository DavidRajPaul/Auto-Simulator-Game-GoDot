"""Vasanta Bhavan and Hotel Karpagam on South Mada Street, as two separate buildings (Dec 31 owner
request). Our own design: nothing traced or copied from map imagery or photos. Name boards are
separate (tools/osm/place_real_names.py).

Local +x = east along the street, the fronts at z = 0 facing -z (the road), +z back.
"""
from __future__ import annotations

import math

from landmark_geo import LM
from temple_street import DARK, GLASS, STEEL, WHITE, WOOD, _awning, _block, _window

ORIGIN = (1115.8, 1842.6)
AXIS_DEG = 13.98  # South Mada Street's bearing below east here
BRICK = (164, 82, 58)
TILE = (178, 86, 56)
STONE = (150, 140, 122)
CREAM = (232, 214, 176)
MAROON = (128, 40, 36)


def _karpagam(m: LM, x0: float, x1: float) -> None:
    """Four-floor lodge: cream, maroon floor bands, rows of windows, a glazed lobby door."""
    h = 13.2
    _block(m, x0, x1, h, CREAM, parapet=MAROON)
    for floor in (1, 2, 3):
        y = 3.2 * floor
        m.ybox(x0 - 0.05, x1 + 0.05, y - 0.12, y + 0.12, -0.3, 0.0, MAROON)
        for k in range(5):
            x = x0 + (x1 - x0) * (k + 0.5) / 5
            if floor > 1:
                _window(m, x, y + 0.9, 1.4, 1.4, WHITE)
            else:
                _window(m, x, y + 1.75, 1.4, 0.9, WHITE)  # short: the hotel's board sits below
    mid = (x0 + x1) / 2
    m.ybox(mid - 1.5, mid + 1.5, 0.0, 2.6, -0.08, 0.0, DARK)
    for dx in (-0.72, 0.72):
        m.ybox(mid + dx - 0.6, mid + dx + 0.6, 0.15, 2.4, -0.11, -0.08, GLASS)
    for x in (x0 + 0.25, mid - 1.75, mid + 1.75, x1 - 0.25):
        m.ybox(x - 0.22, x + 0.22, 0.0, 3.0, -0.18, 0.0, STONE)
    for a, b in ((x0 + 0.7, mid - 2.2), (mid + 2.2, x1 - 0.7)):
        _window(m, (a + b) / 2, 0.8, b - a, 1.6, MAROON, bars=4)
    _awning(m, mid - 1.9, mid + 1.9, 2.95, 1.1, MAROON)


def _vasanta(m: LM, x0: float, x1: float) -> None:
    """Three-floor restaurant: brick-banded stone pillars, wooden frames, a clay-tile eave."""
    h = 9.8
    _block(m, x0, x1, h, (222, 178, 112), parapet=BRICK)
    for k in range(4):  # pillars
        x = x0 + 0.25 + (x1 - x0 - 0.5) * k / 3
        m.ybox(x - 0.22, x + 0.22, 0.0, 2.9, -0.35, 0.0, STONE)
        for y in (0.5, 1.3, 2.1):
            m.ybox(x - 0.24, x + 0.24, y, y + 0.22, -0.37, -0.35, BRICK)
    m.ybox(x0 + 0.2, x1 - 0.2, 0.2, 2.6, -0.05, 0.0, DARK)
    m.ybox(x0 + 0.5, x1 - 0.5, 0.2, 1.05, -0.3, -0.12, WOOD)  # counter
    # Clay-tile eave over the ground floor, under the name board.
    m.quad((x0, 3.02, 0.0), (x1, 3.02, 0.0), (x1, 2.62, -0.8), (x0, 2.62, -0.8), TILE, (0, 1, 0))
    m.quad((x0, 2.97, 0.0), (x1, 2.97, 0.0), (x1, 2.57, -0.8), (x0, 2.57, -0.8), WOOD, (0, -1, 0))
    x = x0 + 0.15
    while x < x1:
        m.bar((x, 3.05, 0.0), (x, 2.65, -0.8), 0.03, BRICK)
        x += 0.3
    for floor in (1, 2):
        y = 3.2 * floor
        m.ybox(x0, x1, y + 0.02, y + 0.14, -0.22, 0.0, BRICK)
        for k in range(4):
            wx = x0 + (x1 - x0) * (k + 0.5) / 4
            _window(m, wx, y + (1.45 if floor == 1 else 0.75), 1.15, 1.2 if floor == 1 else 1.6, WOOD, bars=2)
    for x in (x0 + 0.06, x1 - 0.06):
        m.ybox(x - 0.06, x + 0.06, 3.2, h, -0.06, 0.0, STEEL)


def hotels() -> LM:
    m = LM()
    _karpagam(m, -14.2, -0.35)
    _vasanta(m, 0.0, 9.0)
    return m


def clear():
    ox, oz = ORIGIN
    c, s = math.cos(math.radians(AXIS_DEG)), math.sin(math.radians(AXIS_DEG))
    return [(ox + x * c - z * s, oz + x * s + z * c) for x, z in ((-14.4, -1.4), (9.2, -1.4), (9.2, 7.4), (-14.4, 7.4))]
