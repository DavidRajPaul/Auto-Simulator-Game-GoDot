#!/usr/bin/env python3
"""Marina statues (David, 2 Jan 2027): every statue an auto sees from Kamarajar Salai.

The figures are Tripo models (assets_src/models/statue_*.glb) made game-sized; the pedestals,
rails and name plates are built here. Positions are the Google Maps pins, kept off the road.
A statue whose GLB is not in assets_src yet gets its pedestal only when it is added later.

Run from the repo root, after make_marina.py: python3 tools/art/make_statues.py
    && python3 tools/osm/clear_landmark_sites.py && python3 tools/osm/build_lamp_index.py
"""
from __future__ import annotations

import io
import json
import math

import numpy as np
from PIL import Image

import make_marina as mm
from landmark_geo import LM
from process_gopuram import PLACEMENTS, accessor, read, view, write

GRANITE = (104, 100, 98)
REDSTONE = (126, 60, 48)
BLACKSTONE = (38, 38, 40)
PALE = (212, 208, 198)
BEIGE = (176, 160, 136)
RAIL = (40, 42, 46)
STEP = (150, 146, 138)

# id: (lat, lon, side, metres back from that kerb or None = the pin, pedestal height, figure height,
#      pedestal colour, round drum?, Tamil, English)
STATUES = {
    "ilango_adigal": (13.0656453, 80.2841806, "sea", 6.0, 3.0, 3.0, REDSTONE, False, "இளங்கோ அடிகள்", "ILANGO ADIGAL"),
    "kambar": (13.0657463, 80.2841853, "sea", 6.0, 3.0, 3.0, REDSTONE, False, "கம்பர்", "KAMBAR"),
    "caldwell": (13.0668802, 80.2845686, "sea", 6.0, 2.8, 2.8, GRANITE, False, "ராபர்ட் கால்டுவெல்", "ROBERT CALDWELL"),
    "bharathiar": (13.0619117, 80.2831517, "sea", None, 3.2, 3.2, GRANITE, False, "மகாகவி பாரதியார்", "SUBRAMANIA BHARATHIAR"),
    "vp_singh": (13.0598404, 80.2823712, "land", 7.0, 3.4, 2.6, BLACKSTONE, False, "வி. பி. சிங்", "V. P. SINGH"),
    "uv_swaminatha_iyer": (13.0592, 80.2822, "land", 9.0, 2.6, 2.6, GRANITE, False, "உ. வே. சாமிநாத ஐயர்", "U. V. SWAMINATHA IYER"),
    "kannagi": (13.0575113, 80.2821971, "sea", None, 3.4, 3.4, REDSTONE, False, "கண்ணகி", "KANNAGI"),
    "vivekananda": (13.0572241, 80.2819858, "sea", 4.5, 3.0, 3.0, GRANITE, False, "சுவாமி விவேகானந்தர்", "SWAMI VIVEKANANDA"),
    "netaji": (13.05614, 80.28195, "sea", None, 3.0, 3.0, GRANITE, False, "நேதாஜி சுபாஷ் சந்திர போஸ்", "NETAJI SUBHAS CHANDRA BOSE"),
    "thiruvalluvar": (13.0544396, 80.281604, "sea", None, 3.4, 3.4, PALE, False, "திருவள்ளுவர்", "THIRUVALLUVAR"),
    "gu_pope": (13.0519209, 80.281149, "sea", 4.0, 2.8, 2.8, GRANITE, False, "ஜி. யு. போப்", "G. U. POPE"),
    "annie_besant": (13.050404, 80.2806727, "land", 3.6, 2.6, 2.8, GRANITE, False, "அன்னி பெசண்ட்", "ANNIE BESANT"),
    "bharathidasan": (13.0483802, 80.280674, "sea", None, 3.0, 3.0, GRANITE, False, "பாவேந்தர் பாரதிதாசன்", "BHARATHIDASAN"),
    "jayalalithaa": (13.0478, 80.2798, "land", 5.0, 2.0, 2.8, BLACKSTONE, False, "ஜெ. ஜெயலலிதா", "J. JAYALALITHAA"),
    "avvaiyar": (13.0462477, 80.2803806, "sea", None, 3.0, 3.0, PALE, False, "ஔவையார்", "AVVAIYAR"),
    "gandhi": (13.0433318, 80.2800026, "sea", 7.0, 3.2, 3.6, REDSTONE, True, "மகாத்மா காந்தி", "MAHATMA GANDHI"),
    "veeramamunivar": (13.0410674, 80.2794911, "sea", None, 3.0, 3.0, PALE, False, "வீரமாமுனிவர்", "VEERAMAMUNIVAR"),
    "kamarajar": (13.0407617, 80.2795129, "sea", None, 4.0, 3.4, BLACKSTONE, False, "பெருந்தலைவர் காமராஜர்", "K. KAMARAJAR"),
    "cow_elephant": (13.0392703, 80.2790802, "sea", None, 1.6, 2.4, BLACKSTONE, False, "பசுவும் யானையும்", "COW AND ELEPHANT"),
}
VIEW_M = 240.0


def position(name: str) -> tuple[float, float, float]:
    lat, lon, side, off = STATUES[name][:4]
    x, z = (lon - 80.259) * 108445.0, -(lat - 13.049) * 110800.0
    if off is None:  # the pin, but never closer to the kerb than the footpath needs
        w, e = mm.kerbs(z)
        off = max(4.0, x - e if side == "sea" else w - x)
    return mm.spot(side, z, off)


def figure(name: str, height: float, lift: float, src: str = "") -> int:
    """The Tripo figure, `height` tall on top of its pedestal, facing model +z (the road)."""
    doc, blob = read(mm.SRC / f"{src or 'statue_' + name}.glb")
    prim = doc["meshes"][0]["primitives"][0]
    pos = accessor(doc, blob, prim["attributes"]["POSITION"]).astype(np.float64)
    nor = accessor(doc, blob, prim["attributes"]["NORMAL"]).astype(np.float64)
    uv = accessor(doc, blob, prim["attributes"]["TEXCOORD_0"])
    idx = accessor(doc, blob, prim["indices"])
    lo, hi = pos.min(0), pos.max(0)
    pos = (pos - np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])) * (height / (hi[1] - lo[1]))
    pos += np.array([0.0, lift, 0.0])
    img = Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")
    img = img.point([round(255 * (v / 255) ** 0.7) for v in range(256)] * 3)  # bronze reads on a phone
    buf = io.BytesIO()
    img.resize((256, 256), Image.LANCZOS).save(buf, "JPEG", quality=86)
    write(mm.OUT / f"statue_{name}.glb", pos, nor, uv, idx, buf.getvalue())
    return len(idx) // 3


def pedestal(h: float, col, drum: bool, wide: float) -> LM:
    m = LM()
    m.ybox(-wide - 1.1, wide + 1.1, 0.0, 0.25, -2.1, 2.1, STEP)
    m.ybox(-wide - 0.5, wide + 0.5, 0.25, 0.55, -1.5, 1.5, PALE if col != PALE else BEIGE)
    if drum:
        m.prism(12, 1.35, 1.25, 0.55, h - 0.25, col)
        m.prism(12, 1.5, 1.5, h - 0.25, h, col)
    else:
        m.ybox(-wide, wide, 0.55, h - 0.25, -0.9, 0.9, col)
        m.ybox(-wide - 0.15, wide + 0.15, h - 0.25, h, -1.05, 1.05, col)
    front = 1.36 if drum else 0.93
    m.ybox(-wide * 0.85, wide * 0.85, h * 0.36, h * 0.72, front - 0.04, front, BLACKSTONE)  # the plate
    for x in np.arange(-wide - 1.0, wide + 1.01, (2 * wide + 2.0) / 6.0):  # a low rail on the road side
        m.ybox(float(x) - 0.04, float(x) + 0.04, 0.25, 1.05, 1.96, 2.04, RAIL)
    m.ybox(-wide - 1.04, wide + 1.04, 0.98, 1.06, 1.95, 2.05, RAIL)
    m.collider((0.0, h / 2, 0.0), (2 * wide + 2.2, h, 4.2))
    return m


def reach(pts: list, c: tuple, d: tuple) -> float:
    """Distance from c along d to the island outline (as WorldChunkStreamer._island_reach)."""
    best = math.inf
    for (ax, az), (bx, bz) in zip(pts, pts[1:] + pts[:1]):
        ex, ez = bx - ax, bz - az
        den = d[0] * ez - d[1] * ex
        if abs(den) < 1e-9:
            continue
        t = ((ax - c[0]) * ez - (az - c[1]) * ex) / den
        u = ((ax - c[0]) * d[1] - (az - c[1]) * d[0]) / den
        if t >= 0.0 and 0.0 <= u <= 1.0:
            best = min(best, t)
    return best if best < math.inf else 4.0


def gemini() -> int:
    """The horse-tamer pair at Gemini Circle, on the plinths the chunk streamer builds."""
    tris = figure("gemini_horse", 4.2, 2.02, "gemini_horse")
    n = 0
    for isl in json.loads((mm.WORLD / "roundabouts.json").read_text())["islands"]:
        if isl["kind"] != "horse":
            continue
        pts = list(zip(isl["poly"][0::2], isl["poly"][1::2]))
        d = (math.cos(isl["yaw"]), math.sin(isl["yaw"]))
        ahead = reach(pts, (isl["x"], isl["z"]), d)
        off = max(0.0, min(ahead - 4.5, ahead * 0.3))
        mm.place(f"statue_gemini_horse_{n}", "statue_gemini_horse", isl["x"] + d[0] * off, isl["z"] + d[1] * off,
                 math.atan2(d[0], d[1]), tris, [[0.0, 3.0, 0.0, 1.5, 2.0, 2.5, 0.0]], textured=True, view=320.0)
        n += 1
    return n


def main() -> None:
    mm.models.clear()
    spots = []
    for name, (_, _, _, _, ph, fh, col, drum, tamil, english) in STATUES.items():
        if not (mm.SRC / f"statue_{name}.glb").exists():
            print(f"  (no model yet: {name})")
            continue
        x, z, yaw = position(name)
        wide = 2.2 if name == "cow_elephant" else 1.35 if name == "kamarajar" else 1.1
        front = 1.37 if drum else 0.94
        size = min(0.34, 2 * wide * 1.35 / max(len(english), len(tamil) * 1.3))
        mm.code(f"statue_{name}_base", pedestal(ph, col, drum, wide), x, z, yaw, view=VIEW_M,
                clear=mm.rect(x, z, yaw, -wide - 2.5, wide + 2.5, -3.0, 2.4),
                labels=[mm.label(0, ph * 0.54, front, f"{tamil}\n{english}", size)])
        tris = figure(name, fh, ph)
        mm.place(f"statue_{name}", f"statue_{name}", x, z, yaw, tris, [[0.0, ph + 1.0, 0.0, 0.8, 2.0, 0.8, 0.0]],
                 textured=True, view=VIEW_M)
        spots.append((x, z))

    horses = gemini()
    # No tree stands in front of or through a statue.
    for path in sorted((mm.WORLD / "dress").glob("*.json")):
        dress = json.loads(path.read_text())
        trees = dress.get("trees", [])
        kept = [t for t in trees if all(math.hypot(t[0] - x, t[1] - z) > 9.0 for x, z in spots)]
        if len(kept) != len(trees):
            dress["trees"] = kept
            path.write_text(json.dumps(dress, separators=(",", ":")))

    data = json.loads(PLACEMENTS.read_text())
    keep = [m for m in data["models"] if not m["id"].startswith("statue_")]
    data["models"] = sorted(keep + mm.models, key=lambda m: m["id"])
    PLACEMENTS.write_text(json.dumps(data, indent=1) + "\n")
    for name in STATUES:
        x, z, _ = position(name)
        print(f"{name}: ({x:.0f}, {z:.0f})")
    print("statue triangles", sum(m["tris"] for m in mm.models))


if __name__ == "__main__":
    main()
