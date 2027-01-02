#!/usr/bin/env python3
"""Five city landmarks (David, 2 Jan 2027): Valluvar Kottam's stone chariot, the Thousand Lights
Mosque, the Ramakrishna Math temple, Rajaji Hall and St George's Cathedral.

Tripo models (assets_src/models) scaled to about their real size, fronts (model +z) turned to
their road, set on the Google Maps pin and nudged just far enough to stay off every carriageway
and footpath. A bilingual name board stands at the front. Exteriors only.

Run from the repo root: python3 tools/art/make_icons.py
    && python3 tools/osm/clear_landmark_sites.py && python3 tools/osm/build_lamp_index.py
"""
from __future__ import annotations

import io
import json
import math

import numpy as np
from PIL import Image

import make_marina as mm
from process_gopuram import PLACEMENTS, accessor, read, view, write

# id: (lat, lon, height m, road point (lat, lon) the front faces or None = nearest road, Tamil, English)
SITES = {
    "valluvar_kottam_chariot": (13.0547, 80.2417, 33.0, (13.0547, 80.2427), "வள்ளுவர் கோட்டம்", "VALLUVAR KOTTAM"),
    "thousand_lights_mosque": (13.0551235, 80.255128, 27.0, None, "ஆயிரம் விளக்கு மசூதி", "THOUSAND LIGHTS MOSQUE"),
    "ramakrishna_temple": (13.0310357, 80.2675974, 24.0, (13.0310, 80.2664), "ஸ்ரீ ராமகிருஷ்ண மடம்", "SRI RAMAKRISHNA MATH"),
    "rajaji_hall": (13.0694436, 80.274976, 16.0, None, "ராஜாஜி மண்டபம்", "RAJAJI HALL"),
    "st_george_cathedral": (13.0521396, 80.2528491, 40.0, (13.0512, 80.2515), "புனித ஜார்ஜ் பேராலயம்", "ST GEORGE'S CATHEDRAL"),
}
VIEW_M = 420.0


def xz(lat: float, lon: float) -> tuple[float, float]:
    return (lon - 80.259) * 108445.0, -(lat - 13.049) * 110800.0


def ground(cx: float, cz: float) -> np.ndarray:
    """Road, junction and footpath triangles (n, 3, 2) of the chunks around a point."""
    tris = []
    for i in range(int((cx - 200) // 250), int((cx + 200) // 250) + 1):
        for j in range(int((cz - 200) // 250), int((cz + 200) // 250) + 1):
            path = mm.WORLD / "chunks" / f"c_{i}_{j}.json"
            if not path.exists():
                continue
            surf = json.loads(path.read_text()).get("surf", {})
            for key in ("road", "junction", "walk"):
                if surf.get(key):
                    v = np.array(surf[key]["v"], float).reshape(-1, 2)
                    tris.append(v[np.array(surf[key]["i"], int).reshape(-1, 3)])
    return np.concatenate(tris)


def on_ground(points: np.ndarray, tris: np.ndarray) -> int:
    """How many of the points lie on a road or footpath triangle."""
    lo, hi = points.min(0), points.max(0)
    near = tris[((tris.max(1) >= lo) & (tris.min(1) <= hi)).all(1)]
    if not len(near):
        return 0
    hit = np.zeros(len(points), bool)
    for a, b, c in near:
        s = [(q[0] - p[0]) * (points[:, 1] - p[1]) - (q[1] - p[1]) * (points[:, 0] - p[0])
             for p, q in ((a, b), (b, c), (c, a))]
        hit |= ((s[0] >= 0) & (s[1] >= 0) & (s[2] >= 0)) | ((s[0] <= 0) & (s[1] <= 0) & (s[2] <= 0))
    return int(hit.sum())


def model(name: str, height: float) -> tuple[int, float, float]:
    doc, blob = read(mm.SRC / f"{name}.glb")
    prim = doc["meshes"][0]["primitives"][0]
    pos = accessor(doc, blob, prim["attributes"]["POSITION"]).astype(np.float64)
    nor = accessor(doc, blob, prim["attributes"]["NORMAL"]).astype(np.float64)
    uv = accessor(doc, blob, prim["attributes"]["TEXCOORD_0"])
    idx = accessor(doc, blob, prim["indices"])
    lo, hi = pos.min(0), pos.max(0)
    scale = height / (hi[1] - lo[1])
    pos = (pos - np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])) * scale
    img = Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")
    buf = io.BytesIO()
    img.resize((512, 512), Image.LANCZOS).save(buf, "JPEG", quality=86)
    write(mm.OUT / f"icon_{name}.glb", pos, nor, uv, idx, buf.getvalue())
    return len(idx) // 3, float((hi[0] - lo[0]) * scale), float((hi[2] - lo[2]) * scale)


def grid(x: float, z: float, yaw: float, x0: float, x1: float, z0: float, z1: float) -> np.ndarray:
    gx, gz = np.meshgrid(np.linspace(x0, x1, int((x1 - x0) / 1.2) + 2), np.linspace(z0, z1, int((z1 - z0) / 1.2) + 2))
    gx, gz = gx.ravel(), gz.ravel()
    c, s = math.cos(yaw), math.sin(yaw)
    return np.stack([x + gx * c + gz * s, z - gx * s + gz * c], 1)


def forecourt(w: float, length: float) -> mm.LM:
    """Two hedged lawns and a paved walk from the gate strip to the steps; origin at the front, +z out."""
    m = mm.LM()
    half = w / 2 + 5.0
    m.ybox(-2.5, 2.5, 0.0, 0.05, 0.0, length, mm.PAVE)
    for s in (-1.0, 1.0):
        x0, x1 = sorted((s * 2.5, s * half))
        m.ybox(x0, x1, 0.0, 0.04, 0.0, length, mm.LAWN)
        x0, x1 = sorted((s * (half - 0.35), s * (half + 0.35)))
        m.ybox(x0, x1, 0.0, 0.7, 0.0, length, mm.HEDGE)
        m.collider(((x0 + x1) / 2, 0.35, length / 2), (0.7, 0.7, length))
    return m


def namma_chennai() -> None:
    """The "நம்ம Chennai" selfie letters on the Marina sand (about 8.5 x 3 m), facing the road."""
    z = xz(13.0536368, 80.2818749)[1]
    x, z, yaw = mm.spot("sea", z, 5.0)
    m = mm.LM()
    m.ybox(-4.6, 4.6, 0.0, 0.25, -0.7, 0.7, mm.STONE)
    m.ybox(-4.3, 4.3, 0.25, 0.45, -0.35, 0.35, mm.WHITE)
    m.collider((0.0, 1.0, 0.0), (9.2, 2.0, 1.4))
    c, s = math.cos(yaw), math.sin(yaw)
    clear = [[round(x + a * c + b * s, 2), round(z - a * s + b * c, 2)] for a, b in ((-6, -2), (6, -2), (6, 4), (-6, 4))]
    mm.code("icon_namma_chennai", m, x, z, yaw, clear=clear,
            labels=[mm.label(-0.6, 2.55, 0.1, "நம்ம", 1.5, "ff4438"), mm.label(0.0, 1.2, 0.2, "Chennai", 1.65, "ffffff")])
    print(f"namma_chennai: ({x:.0f}, {z:.0f})")


def main() -> None:
    mm.models.clear()
    for name, (lat, lon, height, face, tamil, english) in SITES.items():
        tris, w, d = model(name, height)
        x, z = xz(lat, lon)
        land = ground(x, z)
        if face is None:
            centres = land.mean(1)
            fx, fz = centres[np.argmin(np.hypot(*(centres - (x, z)).T))]
        else:
            fx, fz = xz(*face)
        yaw = math.atan2(fx - x, fz - z)
        # Footprint plus the board strip in front; nearest spot that touches no road or footpath.
        spots = sorted(((dx, dz) for dx in range(-40, 41, 2) for dz in range(-40, 41, 2)), key=lambda o: math.hypot(*o))
        for dx, dz in spots:
            if on_ground(grid(x + dx, z + dz, yaw, -w / 2 - 1, w / 2 + 1, -d / 2 - 1, d / 2 + 3.0), land) == 0:
                break
        else:
            print(f"{name}: no clear spot near the pin, left out")
            continue
        x, z = x + dx, z + dz
        ring = [[-w / 2 - 2, -d / 2 - 2], [w / 2 + 2, -d / 2 - 2], [w / 2 + 2, d / 2 + 4], [-w / 2 - 2, d / 2 + 4]]
        c, s = math.cos(yaw), math.sin(yaw)
        clear = [[round(x + a * c + b * s, 2), round(z - a * s + b * c, 2)] for a, b in ring]
        # Only made-up infill goes from the ground in front, so the road can see it; real buildings stay.
        view_ground = [[-w / 2 - 8, -d / 2 - 6], [w / 2 + 8, -d / 2 - 6], [w / 2 + 16, d / 2 + 60], [-w / 2 - 16, d / 2 + 60]]
        fill = [[round(x + a * c + b * s, 2), round(z - a * s + b * c, 2)] for a, b in view_ground]
        mm.place(f"icon_{name}", f"icon_{name}", x, z, yaw, tris, [[0.0, 2.0, 0.0, round(w, 2), 4.0, round(d, 2), 0.0]],
                 textured=True, view=VIEW_M, clear=clear, clear_fill=fill)
        bx, bz = x + (d / 2 + 2.0) * s, z + (d / 2 + 2.0) * c
        length = 0.0
        while length < 30.0 and not on_ground(grid(x, z, yaw, -w / 2 - 6, w / 2 + 6, d / 2 + 3.0 + length,
                                                   d / 2 + 5.0 + length), land):
            length += 2.0
        if length >= 6.0:
            mm.code(f"icon_{name}_garden", forecourt(w, length), x + (d / 2 + 3.0) * s, z + (d / 2 + 3.0) * c, yaw)
        size = round(min(0.38, 4.4 * 1.35 / max(len(english), len(tamil) * 1.3)), 3)
        mm.code(f"icon_{name}_board", mm.name_board(), bx, bz, yaw,
                labels=[mm.label(0, 3.4, 0.13, f"{tamil}\n{english}", size)])
        print(f"{name}: ({x:.0f}, {z:.0f}) moved {math.hypot(dx, dz):.0f} m, {w:.0f} x {d:.0f} m, faces {math.degrees(yaw):.0f}")

    namma_chennai()
    data = json.loads(PLACEMENTS.read_text())
    keep = [m for m in data["models"] if not m["id"].startswith("icon_")]
    data["models"] = sorted(keep + mm.models, key=lambda m: m["id"])
    PLACEMENTS.write_text(json.dumps(data, indent=1) + "\n")
    print("icon triangles", sum(m["tris"] for m in mm.models))


if __name__ == "__main__":
    main()
