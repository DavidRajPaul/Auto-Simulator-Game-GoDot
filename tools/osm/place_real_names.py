#!/usr/bin/env python3
"""Real shop names round Parthasarathy Temple and on Triplicane High Road.

Owner request, Dec 31: use the names that stand there on Google Maps. This REPLACES the
"never a real business" rule for the places listed here only; get each owner's permission before a
store release, or change "ta" / "en" below to an invented name and re-run. No logos, and no
private people's names.

Writes data/world/real_places.json (boards: x, y, z, yaw, width, height, atlas cell) and
assets/textures/street/real_signs.png. Each shop's board goes on the street-facing wall nearest its
map position. Run after anything that rewrites chunk buildings.
"""
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw
from shapely.geometry import LineString, Point

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "art"))
from make_street_front import LATIN, STYLES, TAMIL, fitted  # noqa: E402

WORLD = ROOT / "data" / "world"
ORIGIN_LAT, ORIGIN_LON = 13.049, 80.259
W, H, COLS, ROWS = 512, 128, 2, 5

# Shops: map position (lat, lon); the board snaps to the nearest front wall there.
SHOPS = [
    {"ta": "ரத்னா கஃபே", "en": "RATNA CAFE", "since": "1948", "lat": 13.05900, "lon": 80.27404, "style": 3},
    {"ta": "தென்மணி ஸ்டோர்ஸ்", "en": "THENMANI STORES", "lat": 13.054772, "lon": 80.277919, "style": 1},
    {"ta": "சரவணா காபி ஒர்க்ஸ்", "en": "SARAVANA COFFEE WORKS", "lat": 13.055396, "lon": 80.278215, "style": 0},
    {"ta": "சுதா ஸ்டோர்", "en": "SUDHAA STORE", "lat": 13.056128, "lon": 80.275218, "style": 2},
    {"ta": "பாஷா அல்வாவாலா", "en": "BASHA HALWAWALA", "lat": 13.059637, "lon": 80.271597, "style": 5},
]
# Boards on the hand-built fronts (tools/art/temple_street.py): x along that model, height, out.
BUILT = [
    {"ta": "ஸ்ரீ பார்த்தசாரதி சுவாமி ஸ்டோர்ஸ்", "en": "SRI PARTHASARATHY SWAMY STORES", "model": "triplicane_south_mada",
     "local": (15.55, 2.85, -0.14), "w": 2.7, "h": 0.7, "style": 4},
    {"ta": "ஸ்ரீமத் அத்தங்கி ஸ்வாமி திருமாளிகை", "en": "", "model": "triplicane_south_mada",
     "local": (0.0, 5.3, -0.11), "w": 5.4, "h": 0.75, "style": 6},
    {"ta": "காவல் உதவி மையம்", "en": "POLICE ASSISTANCE BOOTH", "model": "triplicane_east_end",
     "local": (19.83, 3.12, 34.0), "w": 2.6, "h": 0.7, "style": 4, "face": -math.pi / 2},
    {"ta": "கிளினிக்", "en": "CLINIC", "model": "triplicane_south_mada",
     "local": (8.0, 3.45, -0.2), "w": 2.4, "h": 0.6, "style": 4},
]
PLAIN = [((194, 212, 230), (34, 44, 120))]  # painted straight on the mutt's wall


def atlas(entries, boards) -> None:
    """Each cell is drawn at its board's own shape, then fitted to the cell, so text never squashes."""
    img = Image.new("RGB", (COLS * W, ROWS * H))
    for board in boards:
        i = board["cell"]
        p = entries[i]
        bg, fg = (STYLES + PLAIN)[p["style"]]
        cw = max(W // 2, round(H * board["w"] / board["h"]))
        cell = Image.new("RGB", (cw, H), bg)
        d = ImageDraw.Draw(cell)
        if p["style"] < len(STYLES):
            d.rectangle([5, 5, cw - 6, H - 6], outline=fg, width=3)
        en = p["en"] + ("  · since " + p["since"] if p.get("since") else "")
        d.text((cw / 2, 46 if en else 66), p["ta"], font=fitted(d, p["ta"], TAMIL, 56 if en else 84, cw - 24), fill=fg,
               anchor="mm", stroke_width=1, stroke_fill=fg)
        if en:
            d.text((cw / 2, 96), en, font=fitted(d, en, LATIN, 40, cw - 30), fill=fg, anchor="mm", stroke_width=1, stroke_fill=fg)
        img.paste(cell.resize((W, H), Image.LANCZOS), ((i % COLS) * W, (i // COLS) * H))
    img.save(ROOT / "assets" / "textures" / "street" / "real_signs.png")


def walls_near(x: float, z: float):
    """(distance, a, b, outward normal, height) of the street-facing walls round a point."""
    out = []
    for i in range(math.floor(x / 250) - 1, math.floor(x / 250) + 2):
        for j in range(math.floor(z / 250) - 1, math.floor(z / 250) + 2):
            f = WORLD / "chunks" / f"c_{i}_{j}.json"
            if not f.exists():
                continue
            for b in json.loads(f.read_text()).get("blds", []):
                pts = list(zip(b["p"][0::2], b["p"][1::2]))
                area = sum(pts[k - 1][0] * pts[k][1] - pts[k][0] * pts[k - 1][1] for k in range(len(pts)))
                for wall in b.get("fw", []):
                    k = int(wall[0])
                    a, c = pts[k - 1], pts[k]
                    length = math.dist(a, c)
                    if length < 3.0:
                        continue
                    ex, ez = (c[0] - a[0]) / length, (c[1] - a[1]) / length
                    s = 1.0 if area > 0 else -1.0
                    out.append((LineString([a, c]).distance(Point(x, z)), a, c, (ez * s, -ex * s), float(b["h"])))
    return sorted(out, key=lambda w: w[0])


def main() -> None:
    models = {m["id"]: m for m in json.loads((WORLD / "landmark_models.json").read_text())["models"]}
    entries = SHOPS + BUILT
    boards = []
    for i, p in enumerate(entries):
        if "model" in p:
            m = models[p["model"]]
            lx, y, lz = p["local"]
            c, s = math.cos(m["yaw"]), math.sin(m["yaw"])
            x, z = m["x"] + lx * c + lz * s, m["z"] - lx * s + lz * c
            yaw = m["yaw"] + p.get("face", math.pi)
            w, h = p["w"], p["h"]
        else:
            px = (p["lon"] - ORIGIN_LON) * 111320 * math.cos(math.radians(ORIGIN_LAT))
            pz = (ORIGIN_LAT - p["lat"]) * 110540
            found = walls_near(px, pz)
            if not found or found[0][0] > 30:
                print(f"  no wall near {p['en']}, skipped")
                continue
            _, a, c_, n, height = found[0]
            length = math.dist(a, c_)
            w = min(length - 0.3, 5.2)
            h = min(1.05, w * 0.25)
            # In the middle of the wall, proud of the invented board and its awning's top edge.
            x, z = (a[0] + c_[0]) / 2 + n[0] * 0.24, (a[1] + c_[1]) / 2 + n[1] * 0.24
            y = min(3.6, height - 0.6)
            yaw = math.atan2(n[0], n[1])
        boards.append({"name": p["en"] or p["ta"], "x": round(x, 2), "y": round(y, 2), "z": round(z, 2),
                       "yaw": round(yaw, 4), "w": round(w, 2), "h": round(h, 2), "cell": i})
    atlas(entries, boards)
    (WORLD / "real_places.json").write_text(json.dumps(
        {"_note": "made by tools/osm/place_real_names.py", "cols": COLS, "rows": ROWS, "boards": boards},
        indent=1, ensure_ascii=False) + "\n")
    print(f"{len(boards)} name boards")


if __name__ == "__main__":
    main()
