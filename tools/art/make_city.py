#!/usr/bin/env python3
"""The rest of the landmark list (David, 2 Jan 2027: "please do all the landmarks").

Road-facing frontages built in code: colours and features from Street View where imagery exists
(2 Jan), from general knowledge elsewhere. No Google imagery is used. Business names are invented;
public places keep their names. Each stands near its map position, turned to its road and kept off
every carriageway and footpath. Karaneeswarar reuses the Parthasarathy gopuram model.

Run from the repo root, after make_icons.py: python3 tools/art/make_city.py
    && python3 tools/osm/clear_landmark_sites.py && python3 tools/osm/build_lamp_index.py
"""
from __future__ import annotations

import json
import math

import make_marina as mm
from landmark_geo import LM, shade
from make_icons import grid, ground, on_ground, xz
from process_gopuram import PLACEMENTS

WHITE, CREAM, YELLOW = (226, 224, 216), (214, 196, 150), (218, 178, 96)
RED, MAROON, PINK, SAND = (150, 62, 48), (112, 42, 40), (196, 130, 112), (184, 140, 104)
GLASS, DARK, GOLD, STONE = (70, 108, 136), (46, 44, 46), (206, 164, 62), (150, 144, 132)
GREEN, BLUE, ORANGE = (52, 118, 84), (44, 84, 152), (206, 110, 40)
LAWN, PAVE, IRON = (78, 118, 52), (178, 170, 156), (40, 42, 46)
VIEW_M = 320.0


def compound(m: LM, w: float, z: float, col=WHITE, iron: bool = False) -> None:
    """Front wall (or railing) with pillars and an open gate in the middle."""
    for a, b in ((-w / 2, -3.2), (3.2, w / 2)):
        if iron:
            m.ybox(a, b, 0.0, 0.5, z - 0.2, z + 0.2, col)
            x = a + 0.2
            while x < b:
                m.cbox((x, 1.25, z), (0.08, 1.5, 0.08), IRON)
                x += 0.45
            m.ybox(a, b, 1.85, 1.95, z - 0.05, z + 0.05, IRON)
        else:
            m.ybox(a, b, 0.0, 1.9, z - 0.18, z + 0.18, col)
        m.collider(((a + b) / 2, 1.0, z), (b - a, 2.0, 0.4))
        x = a
        while x <= b + 0.01:
            m.cbox((x, 1.25, z), (0.55, 2.5, 0.55), shade(col, 1.15))
            x += max((b - a) / max(int((b - a) / 5.0), 1), 1.0)


def windows(m: LM, w: float, front: float, floors: int, fh: float, style: str, wall, trim) -> None:
    n = max(int(w / 3.4), 2)
    step = w / n
    for f in range(floors):
        y = f * fh
        for i in range(n):
            x = -w / 2 + (i + 0.5) * step
            if style == "glass":
                m.ybox(x - step * 0.47, x + step * 0.47, y + 0.25, y + fh - 0.15, front, front + 0.06, GLASS)
            elif style == "arch":
                m.ybox(x - step * 0.28, x + step * 0.28, y + 0.5, y + fh * 0.66, front, front + 0.06, DARK)
                m.prism(8, step * 0.28, 0.0, y + fh * 0.66, y + fh * 0.92, DARK, cx=x, cz=front - step * 0.2)
                m.ybox(x - step * 0.36, x - step * 0.28, y + 0.3, y + fh * 0.7, front, front + 0.18, trim)
                m.ybox(x + step * 0.28, x + step * 0.36, y + 0.3, y + fh * 0.7, front, front + 0.18, trim)
            else:
                m.ybox(x - step * 0.25, x + step * 0.25, y + 0.9, y + fh * 0.8, front, front + 0.08, DARK)
                m.ybox(x - step * 0.3, x + step * 0.3, y + fh * 0.8, y + fh * 0.87, front, front + 0.35, trim)
        m.ybox(-w / 2 - 0.15, w / 2 + 0.15, y + fh - 0.16, y + fh, front - 0.1, front + 0.3, trim)


def columns(m: LM, w: float, z: float, h: float, col) -> None:
    n = max(int(w / 3.0), 3)
    for i in range(n + 1):
        x = -w / 2 + w * i / n
        m.prism(8, 0.36, 0.3, 0.0, h, col, cx=x, cz=z)
    m.ybox(-w / 2 - 0.5, w / 2 + 0.5, h, h + 0.8, z - 0.6, z + 0.6, col)


def tower(m: LM, x: float, z: float, r: float, h: float, wall, cap) -> None:
    m.prism(8, r, r, 0.0, h, wall, cx=x, cz=z)
    m.prism(8, r + 0.3, r + 0.3, h, h + 0.4, shade(wall, 1.2), cx=x, cz=z, bottom=True)
    mm.dome(m, x, z, r * 1.1, h + 0.4, cap)


def hall(w, d, floors, wall, trim, style="square", top="parapet", fh=3.6, porch=0.0, gate=True, iron=False,
         wall_col=WHITE) -> LM:
    """A block `w` x `d`; +z looks at the road. Origin at the block's centre."""
    m = LM()
    h = floors * fh
    front = d / 2
    m.ybox(-w / 2, w / 2, 0.0, h, -d / 2, front, wall)
    m.collider((0, h / 2, 0), (w, h, d))
    windows(m, w, front, floors, fh, style, wall, trim)
    m.ybox(-w / 2 - 0.2, w / 2 + 0.2, h, h + 0.8, -d / 2 - 0.2, front + 0.2, trim)
    if porch:
        columns(m, porch, front + 2.2, min(h * 0.72, 8.0), trim)
    if top == "pediment":
        s = porch or w * 0.45
        m.extrude([(-s / 2, h + 0.8), (s / 2, h + 0.8), (0.0, h + 0.8 + s * 0.16)], front - 0.4, front + 0.5, trim, trim)
    elif top == "domes":
        for x in (-w / 2 + 2.0, w / 2 - 2.0):
            tower(m, x, front - 1.4, 2.0, h + 3.0, wall, shade(wall, 0.8))
        m.prism(8, 3.4, 3.4, h + 0.8, h + 3.0, trim, cz=0.0)
        mm.dome(m, 0.0, 0.0, 4.0, h + 3.0, shade(wall, 0.75))
    elif top == "colonnade":
        x = -w / 2 + 1.0
        while x <= w / 2 - 1.0:
            m.cbox((x, h + 2.1, front - 0.8), (0.4, 2.6, 0.4), wall)
            x += 2.4
        m.ybox(-w / 2, w / 2, h + 3.4, h + 3.9, front - 2.0, front, RED)
    elif top == "tower":
        m.ybox(-3.5, 3.5, h, h + 9.0, front - 6.0, front + 0.6, wall)
        m.prism(8, 3.2, 3.2, h + 9.0, h + 11.0, trim, cz=front - 2.6)
        mm.dome(m, 0.0, front - 2.6, 3.4, h + 11.0, shade(wall, 0.8))
    if gate:
        compound(m, w + 8.0, front + 9.0, wall_col, iron)
    return m


def church(wall=WHITE) -> LM:
    m = hall(13.0, 22.0, 1, wall, shade(wall, 0.9), "arch", fh=7.5, gate=False)
    front = 11.0
    m.extrude([(-6.7, 8.3), (6.7, 8.3), (0.0, 12.6)], front - 0.6, front + 0.3, wall, wall)
    m.ybox(-1.8, 1.8, 7.5, 15.0, front - 3.6, front, wall)
    m.prism(4, 2.5, 0.0, 15.0, 19.0, shade(wall, 0.8), cz=front - 1.8, rot=math.pi / 4)
    m.ybox(-0.08, 0.08, 19.0, 20.4, front - 1.9, front - 1.74, DARK)
    m.ybox(-0.5, 0.5, 19.7, 19.86, front - 1.9, front - 1.74, DARK)
    compound(m, 22.0, front + 9.0, wall)
    return m


def gate_arch() -> LM:
    m = hall(13.0, 20.0, 1, CREAM, WHITE, "arch", fh=7.0, gate=False, top="pediment")
    compound(m, 24.0, 19.0, CREAM)
    for x in (-3.6, 3.6):
        m.cbox((x, 2.3, 19.0), (0.9, 4.6, 0.9), CREAM)
        m.collider((x, 2.0, 19.0), (0.9, 4.0, 0.9))
    m.extrude([(-4.0, 4.6), (-3.2, 4.6), (0.0, 6.4), (3.2, 4.6), (4.0, 4.6), (0.0, 7.2)], 18.75, 19.25, CREAM, WHITE)
    return m


def mosque(wall, dome_col) -> LM:
    m = hall(15.0, 14.0, 2, wall, shade(wall, 0.85), "arch", gate=False)
    for x in (-7.8, 7.8):
        m.prism(8, 0.9, 0.75, 0.0, 14.0, wall, cx=x, cz=7.2)
        m.prism(8, 1.2, 1.2, 10.5, 11.0, shade(wall, 0.85), cx=x, cz=7.2, bottom=True)
        mm.dome(m, x, 7.2, 1.1, 14.0, dome_col)
    m.prism(8, 3.6, 3.6, 8.0, 9.4, wall)
    mm.dome(m, 0.0, 0.0, 4.2, 9.4, dome_col)
    compound(m, 20.0, 11.0, wall)
    return m


def gurudwara() -> LM:
    m = hall(18.0, 16.0, 2, WHITE, GOLD, "arch", gate=False)
    for x in (-7.6, 7.6):
        for z in (-6.6, 6.6):
            m.prism(8, 1.0, 1.0, 8.0, 9.8, WHITE, cx=x, cz=z)
            mm.dome(m, x, z, 1.3, 9.8, WHITE)
    m.prism(8, 3.4, 3.4, 8.0, 10.4, WHITE)
    mm.dome(m, 0.0, 0.0, 4.4, 10.4, GOLD)
    m.cbox((9.6, 6.0, 10.5), (0.2, 12.0, 0.2), ORANGE)
    m.cbox((10.2, 11.2, 10.5), (1.2, 0.8, 0.05), ORANGE)
    compound(m, 22.0, 12.0, WHITE, True)
    return m


def park(w: float, d: float) -> LM:
    m = LM()
    m.flat_y(-w / 2, w / 2, -d / 2, d / 2, 0.04, LAWN)
    m.flat_y(-2.0, 2.0, -d / 2, d / 2, 0.06, PAVE)
    m.flat_y(-w / 2, w / 2, -1.5, 1.5, 0.07, PAVE)
    compound(m, w, d / 2, GREEN, True)
    return m


# id: (lat, lon, builder, face (lat, lon) or None = nearest road, footprint (w, d, front extra), Tamil, English)
SITES = {
    # top list
    "connemara": (13.0626, 80.2613, lambda: hall(40, 16, 4, WHITE, CREAM, porch=14, top="pediment"), None,
                  (48, 16, 10), "கன்னிகா ஹோட்டல்", "KANNIGA HOTEL"),
    "valluvar_hall": (13.0540, 80.2416, lambda: hall(60, 20, 2, CREAM, WHITE, "arch", "colonnade", fh=4.6, wall_col=CREAM),
                      (13.0541, 80.2429), (68, 20, 10), "வள்ளுவர் கோட்டம் அரங்கம்", "VALLUVAR KOTTAM HALL"),
    "pwd": (13.0620, 80.2821, lambda: hall(50, 14, 2, RED, CREAM, "arch", "domes", fh=5.0, iron=True, wall_col=STONE),
            (13.06184, 80.28288), (58, 14, 10), "பொதுப்பணித் துறை", "PUBLIC WORKS DEPARTMENT"),
    # worship
    "luz_church": (13.0382, 80.2623, church, None, (22, 22, 10), "லஸ் தேவாலயம்", "LUZ CHURCH"),
    "christ_church": (13.0661, 80.2700, gate_arch, (13.066517, 80.269712), (24, 20, 10), "கிறிஸ்து ஆலயம்", "CHRIST CHURCH"),
    "makkah_mosque": (13.0665, 80.2676, lambda: mosque(CREAM, GREEN), None, (20, 14, 5), "மக்கா மசூதி", "MAKKAH MOSQUE"),
    "gurudwara": (13.0506, 80.2465, gurudwara, None, (23, 16, 6), "குருத்வாரா", "GURUDWARA SAHIB"),
    "ayyappan": (13.0566, 80.2318, lambda: hall(18, 14, 1, CREAM, GOLD, "square", "pediment", fh=5.0, wall_col=ORANGE), None,
                 (26, 14, 10), "ஐயப்பன் கோவில்", "AYYAPPAN TEMPLE"),
    "raghavendra": (13.0434, 80.2358, lambda: hall(14, 12, 2, CREAM, ORANGE, "arch", "pediment", wall_col=CREAM), None,
                    (22, 12, 10), "ஸ்ரீ ராகவேந்திர மடம்", "SRI RAGHAVENDRA MUTT"),
    # culture and public
    "museum": (13.0696, 80.2561, lambda: hall(38, 14, 2, PINK, CREAM, "arch", "domes", fh=5.0, iron=True, wall_col=PINK), None,
               (46, 14, 10), "அரசு அருங்காட்சியகம்", "GOVERNMENT MUSEUM"),
    "kalaivanar": (13.0662, 80.2770, lambda: hall(36, 22, 3, CREAM, WHITE, "glass", porch=24, fh=4.2, iron=True), None,
                   (44, 22, 10), "கலைவாணர் அரங்கம்", "KALAIVANAR ARANGAM"),
    "university": (13.0649, 80.2822, lambda: hall(34, 18, 2, RED, CREAM, "arch", "pediment", fh=5.0, porch=16, iron=True), (13.0649, 80.2831),
                   (42, 18, 10), "சென்னைப் பல்கலைக்கழகம்", "UNIVERSITY OF MADRAS"),
    "lalit_kala": (13.0647, 80.2547, lambda: hall(20, 14, 2, WHITE, SAND), None, (28, 14, 10), "லலித் கலா அகாடமி", "LALIT KALA AKADEMI"),
    "bharati_house": (13.0544, 80.2756, lambda: hall(9, 9, 2, YELLOW, WHITE, "arch", gate=False, fh=3.4), None,
                      (10, 9, 3), "பாரதியார் நினைவு இல்லம்", "BHARATHI MEMORIAL HOUSE"),
    "kamaraj_house": (13.0475, 80.2396, lambda: hall(12, 10, 2, WHITE, GREEN, fh=3.4), None,
                      (20, 10, 10), "காமராஜர் நினைவு இல்லம்", "KAMARAJ MEMORIAL HOUSE"),
    "warwick": (13.0673, 80.2697, lambda: hall(16, 16, 2, YELLOW, MAROON, "arch", "pediment", gate=False, fh=4.2), None,
                (17, 16, 3), "பழைய மின் திரையரங்கம்", "ELECTRIC THEATRE"),
    "ezhilagam": (13.0638, 80.2828, lambda: hall(46, 16, 3, CREAM, RED, "arch", "tower", fh=4.4, iron=True), (13.0638, 80.2836),
                  (54, 16, 10), "எழிலகம்", "EZHILAGAM"),
    "police_hq": (13.0422, 80.2789, lambda: hall(56, 14, 3, WHITE, STONE, porch=18, top="pediment"), (13.0422, 80.2797),
                  (64, 14, 10), "காவல்துறை தலைமையகம்", "DGP OFFICE"),
    "medical_college": (13.0674, 80.2750, lambda: hall(34, 16, 4, CREAM, RED, iron=True), None,
                        (42, 16, 10), "அரசு மருத்துவக் கல்லூரி", "GOVERNMENT MEDICAL COLLEGE"),
    "lighthouse_station": (13.0453, 80.2769, lambda: hall(30, 10, 2, WHITE, BLUE, "glass", gate=False, fh=4.0), None,
                           (31, 10, 3), "கலங்கரை விளக்கம் நிலையம்", "LIGHT HOUSE STATION"),
    "queen_marys": (13.0450, 80.2783, lambda: hall(36, 13, 2, SAND, CREAM, "arch", "pediment", fh=4.8, gate=False), (13.0450, 80.2797),
                    (38, 13, 3), "இராணி மேரி கல்லூரி", "QUEEN MARY'S COLLEGE"),
    # shopping and cinema (invented names)
    "express_mall": (13.0588, 80.2640, lambda: hall(44, 24, 5, WHITE, STONE, "glass", gate=False, porch=14), None,
                     (46, 24, 5), "எக்ஸ்ப்ளோர் அவென்யூ", "EXPLORE AVENUE"),
    "city_mall": (13.0430, 80.2737, lambda: hall(36, 22, 5, CREAM, BLUE, "glass", gate=False), None,
                  (37, 22, 3), "நகர மையம்", "CITY SQUARE MALL"),
    "cinema_devi": (13.0640, 80.2662, lambda: hall(26, 18, 3, CREAM, MAROON, "glass", "pediment", gate=False, porch=12), None,
                    (28, 18, 5), "தேவகி திரையரங்கம்", "DEVAKI CINEMAS"),
    "cinema_wood": (13.0535, 80.2630, lambda: hall(22, 18, 3, SAND, DARK, "square", gate=False), None,
                    (23, 18, 3), "வனமாலா திரையரங்கம்", "VANAMALA CINEMAS"),
    # open places
    "natesan_park": (13.0386, 80.2346, lambda: park(40, 36), None, (40, 36, 3), "நடேசன் பூங்கா", "NATESAN PARK"),
}
KARANEESWARAR = (13.038278, 80.27379)
# The map draws one huge plain block over the PWD campus; clear this far back so the red
# frontage replaces it (metres behind the model).
CLEAR_BACK = {"pwd": 95}
# Places the map already draws: a name board only (x, z, yaw, Tamil, English).
BOARDS = (("spencer", 197.0, -1318.5, -1.05, "ஸ்பென்ட்ரல் பிளாசா", "SPENDRAL PLAZA"),)


def spot(land, x, z, yaw, w, d, extra):
    """Nearest offset (within 60 m) where the footprint touches no road or footpath."""
    offsets = sorted(((a, b) for a in range(-60, 61, 3) for b in range(-60, 61, 3)), key=lambda o: math.hypot(*o))
    for dx, dz in offsets:
        if on_ground(grid(x + dx, z + dz, yaw, -w / 2 - 0.5, w / 2 + 0.5, -d / 2 - 0.5, d / 2 + extra), land) == 0:
            return x + dx, z + dz, math.hypot(dx, dz)
    return None


def main() -> None:
    mm.models.clear()
    data = json.loads(PLACEMENTS.read_text())
    keep = [m for m in data["models"] if not m["id"].startswith("city_")]
    taken = [m["clear"] for m in keep if m["id"].startswith("icon_") and m.get("clear")]
    left_out = []
    for name, (lat, lon, build, face, (w, d, extra), tamil, english) in SITES.items():
        x, z = xz(lat, lon)
        land = ground(x, z)
        if face is None:
            centres = land.mean(1)
            fx, fz = min(centres, key=lambda p: math.hypot(p[0] - x, p[1] - z))
        else:
            fx, fz = xz(*face)
        yaw = math.atan2(fx - x, fz - z)
        # Ground already used by another landmark counts as road.
        used = [land]
        for ring in taken:
            r = [tuple(p) for p in ring]
            used.append(__import__("numpy").array([[r[0], r[1], r[2]], [r[0], r[2], r[3]]]))
        found = spot(__import__("numpy").concatenate(used), x, z, yaw, w, d, extra)
        if found is None:
            left_out.append(name)
            continue
        x, z, moved = found
        c, s = math.cos(yaw), math.sin(yaw)
        # Bring the front up to its road, so nothing stands between them.
        busy = __import__("numpy").concatenate(used)
        for _ in range(25):
            if on_ground(grid(x + 3 * s, z + 3 * c, yaw, -w / 2 - 0.5, w / 2 + 0.5, -d / 2 - 0.5, d / 2 + extra), busy):
                break
            x, z = x + 3 * s, z + 3 * c

        def ring(x0, x1, z0, z1):
            return [[round(x + a * c + b * s, 2), round(z - a * s + b * c, 2)] for a, b in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]

        clear = ring(-w / 2 - 1, w / 2 + 1, -d / 2 - max(CLEAR_BACK.get(name, 1), 1), d / 2 + extra + 1)
        taken.append(clear)
        mesh = build()
        size = round(min(0.38, 4.4 * 1.35 / max(len(english), len(tamil) * 1.3)), 3)
        # The name board stands just inside the front line, left of the gate.
        bx, bz = min(w / 2 - 3.0, 6.5) if w > 14 else 0.0, d / 2 + extra - 0.5
        mm.code(f"city_{name}", mesh, x, z, yaw, view=VIEW_M, clear=clear,
                clear_fill=ring(-w / 2 - 6, w / 2 + 6, d / 2, d / 2 + extra + 28))
        mm.code(f"city_{name}_board", mm.name_board(), x - bx * c + bz * s, z + bx * s + bz * c, yaw, view=160.0,
                labels=[mm.label(0, 3.4, 0.13, f"{tamil}\n{english}", size)])
        print(f"{name}: ({x:.0f}, {z:.0f}) moved {moved:.0f} m")

    # Karaneeswarar Temple: the gopuram model again, smaller, on Bazaar Road.
    x, z = xz(*KARANEESWARAR)
    land = ground(x, z)
    centres = land.mean(1)
    fx, fz = min(centres, key=lambda p: math.hypot(p[0] - x, p[1] - z))
    yaw = math.atan2(fx - x, fz - z)
    found = spot(land, x, z, yaw, 12, 8, 3)
    gopuram = next(m for m in keep if m["id"].startswith("parthasarathy_gopuram"))
    if found:
        x, z, moved = found
        c, s = math.cos(yaw), math.sin(yaw)
        entry = dict(gopuram, id="city_karaneeswarar", x=round(x, 3), z=round(z, 3), yaw=round(yaw, 6), scale=0.75,
                     clear=[[round(x + a * c + b * s, 2), round(z - a * s + b * c, 2)] for a, b in ((-8, -6), (8, -6), (8, 9), (-8, 9))])
        for key in ("labels", "clear_fill", "view"):
            entry.pop(key, None)
        mm.models.append(entry)
        mm.code("city_karaneeswarar_board", mm.name_board(), x + 6.5 * s - 6.0 * c, z + 6.5 * c + 6.0 * s, yaw, view=160.0,
                labels=[mm.label(0, 3.4, 0.13, "காரணீஸ்வரர் கோவில்\nKARANEESWARAR TEMPLE", 0.24)])
        print(f"karaneeswarar: ({x:.0f}, {z:.0f}) moved {moved:.0f} m")
    for name, x, z, yaw, tamil, english in BOARDS:
        mm.code(f"city_{name}_board", mm.name_board(), x, z, yaw, view=160.0,
                labels=[mm.label(0, 3.4, 0.13, f"{tamil}\n{english}", 0.3)])
    data["models"] = sorted(keep + mm.models, key=lambda m: m["id"])
    PLACEMENTS.write_text(json.dumps(data, indent=1) + "\n")
    print("left out:", left_out)
    print("city triangles", sum(m["tris"] for m in mm.models))


if __name__ == "__main__":
    main()
