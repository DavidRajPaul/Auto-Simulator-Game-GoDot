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
W, H, COLS, ROWS = 512, 128, 2, 9
BW, BH = 256, 512  # one side-projecting (blade) sign, drawn under the boards in the same atlas
STREET_FRONT = (1740.0, -640.0, 2080.0, -460.0)  # StreetFront.REGION: it hangs its own awnings

# Shops: map position (lat, lon); the board snaps to the nearest front wall there.
SHOPS = [
    {"ta": "ரத்னா கஃபே", "en": "RATNA CAFE", "front": [4, 0], "since": "1948", "lat": 13.05900, "lon": 80.27404, "style": 3},
    {"ta": "தென்மணி ஸ்டோர்ஸ்", "en": "THENMANI STORES", "front": [1], "lat": 13.054772, "lon": 80.277919, "style": 1},
    {"ta": "சரவணா காபி ஒர்க்ஸ்", "en": "SARAVANA COFFEE WORKS", "front": [0, 1], "lat": 13.055396, "lon": 80.278215, "style": 0},
    {"ta": "சுதா ஸ்டோர்", "en": "SUDHAA STORE", "front": [1, 12], "lat": 13.056128, "lon": 80.275218, "style": 2},
    {"ta": "பாஷா அல்வாவாலா", "en": "BASHA HALWAWALA", "front": [6], "lat": 13.059637, "lon": 80.271597, "style": 5},
]
# Mylapore's Mada Streets, from published addresses (news and shop listings, not from a map
# service). Door numbers give the street, not the spot: "t" (0 = west end) is an ESTIMATE to be
# corrected by someone who knows the street. "side": +1 = south kerb, -1 = north kerb.
# South Mada door numbers (published): Ratna Cafe 37, Vasanta Bhavan 41, Hotel Karpagam 41.
# Assumes numbering starts at the east end.
STREETS = [
    # East Mada: t counts from the south end. Cothas moved here from South Mada in March 2026.
    {"ta": "காளத்தி ரோஸ் மில்க் கடை", "en": "KALATHI ROSE MILK SHOP", "front": [9], "street": "East Mada Street", "t": 0.12, "side": 1, "style": 0},
    {"ta": "ரத்னா கஃபே", "en": "RATNA CAFE", "front": [4, 0], "street": "South Mada Street", "t": 0.66, "side": 1, "style": 3},
    {"ta": "கோத்தாஸ் காபி", "en": "COTHAS COFFEE", "front": [0, 4], "street": "East Mada Street", "t": 0.55, "side": 1, "style": 3},
    {"ta": "நியூ மயிலை ஸ்டேஷனரி", "en": "NEW MYLAI STATIONERY", "front": [7, 12], "street": "South Mada Street", "t": 0.30, "side": 1, "style": 1},
    {"ta": "டப்பா செட்டி கடை", "en": "DABBA CHETTY SHOP", "front": [1, 3], "street": "North Mada Street", "t": 0.25, "side": -1, "style": 2},
    {"ta": "செல்வி ஸ்டோர்ஸ்", "en": "SELVI STORES", "front": [1, 12], "street": "North Mada Street", "t": 0.50, "side": -1, "style": 5},
    {"ta": "ஸ்ரீ லட்சுமி நாட்டு மருந்து கடை", "en": "SRI LAKSHMI NATTU MARUNDHU KADAI", "front": [3, 1], "street": "North Mada Street", "t": 0.75, "side": -1, "style": 4},
]
# Boards on the hand-built fronts (tools/art/temple_street.py): x along that model, height, out.
BUILT = [
    {"ta": "ஹோட்டல் கற்பகம் இன்டர்நேஷனல்", "en": "HOTEL KARPAGAM INTERNATIONAL", "model": "mylapore_mada_hotels",
     "local": (-7.3, 3.75, -0.36), "w": 6.4, "h": 1.0, "style": 6},
    {"ta": "நம்ம வீடு வசந்த பவன்", "en": "NAMMA VEEDU VASANTA BHAVAN", "model": "mylapore_mada_hotels",
     "local": (4.5, 3.75, -0.36), "w": 5.8, "h": 1.0, "style": 0},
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


def blade_cell(p: dict) -> Image.Image:
    """A tall sign: one word a line, Tamil above English."""
    bg, fg = (STYLES + PLAIN)[p["style"]]
    cell = Image.new("RGB", (BW, BH), bg)
    d = ImageDraw.Draw(cell)
    d.rectangle([6, 6, BW - 7, BH - 7], outline=fg, width=4)
    lines = [(w, TAMIL, 58) for w in p["ta"].split()] + [(w, LATIN, 36) for w in p["en"].split()]
    step = min(72, (BH - 48) / len(lines))
    top = (BH - step * len(lines)) / 2
    for k, (word, face, size) in enumerate(lines):
        d.text((BW / 2, top + step * (k + 0.5)), word, font=fitted(d, word, face, min(size, int(step * 0.8)), BW - 30),
               fill=fg, anchor="mm", stroke_width=1, stroke_fill=fg)
    return cell


def atlas(entries, boards) -> float:
    """Each cell is drawn at its board's own shape, then fitted to the cell, so text never squashes."""
    blades = [b for b in boards if "blade" in b]
    per_row = COLS * W // BW
    img = Image.new("RGB", (COLS * W, ROWS * H + math.ceil(len(blades) / per_row) * BH))
    for n, b in enumerate(blades):
        x, y = (n % per_row) * BW, ROWS * H + (n // per_row) * BH
        img.paste(blade_cell(entries[b["cell"]]), (x, y))
        b["blade_uv"] = [x / img.width, y / img.height, BW / img.width, BH / img.height]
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
    return img.height / H  # "rows": one board cell's height as a fraction of the image


def walls_near(x: float, z: float):
    """(distance, a, b, outward normal, height) of the street-facing walls round a point."""
    out = []
    for i in range(math.floor(x / 250) - 1, math.floor(x / 250) + 2):
        for j in range(math.floor(z / 250) - 1, math.floor(z / 250) + 2):
            f = WORLD / "chunks" / f"c_{i}_{j}.json"
            if not f.exists():
                continue
            for b in json.loads(f.read_text()).get("blds", []):
                if b.get("sb"):
                    continue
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


def on_street(name: str, t: float, side: int):
    """(point on the centre line, unit vector to the wanted kerb) a fraction of the way east."""
    graph = json.loads((WORLD / "road_graph.json").read_text())
    segs = []
    for e in graph["edges"]:
        if e.get("n") != name:
            continue
        for a, b in zip(e["pts"], e["pts"][1:]):
            if 700 < a[0] < 1500 and 1450 < a[1] < 2000:  # Mylapore, not Triplicane's namesake
                segs.append((a, b) if a[0] <= b[0] else (b, a))
    segs.sort(key=lambda s: s[0][0] + s[1][0])
    left = t * sum(math.dist(a, b) for a, b in segs)
    for a, b in segs:
        length = math.dist(a, b)
        if left <= length:
            ux, uz = (b[0] - a[0]) / length, (b[1] - a[1]) / length
            return (a[0] + ux * left, a[1] + uz * left), (-uz * side, ux * side)
        left -= length
    raise SystemExit(f"no street {name}")


def clear_trees(a, c, n) -> int:
    """Takes out street trees standing right in front of a named wall (run again after dressing)."""
    mid = ((a[0] + c[0]) / 2, (a[1] + c[1]) / 2)
    ex, ez = n[1], -n[0]
    gone = 0
    for i in range(math.floor(mid[0] / 250) - 1, math.floor(mid[0] / 250) + 2):
        for j in range(math.floor(mid[1] / 250) - 1, math.floor(mid[1] / 250) + 2):
            f = WORLD / "dress" / f"c_{i}_{j}.json"
            if not f.exists():
                continue
            d = json.loads(f.read_text())
            keep = [t for t in d.get("trees", [])
                    if not (0 < (t[0] - mid[0]) * n[0] + (t[1] - mid[1]) * n[1] < 10
                            and abs((t[0] - mid[0]) * ex + (t[1] - mid[1]) * ez) < 5.0)]
            if len(keep) < len(d.get("trees", [])):
                gone += len(d["trees"]) - len(keep)
                d["trees"] = keep
                f.write_text(json.dumps(d, separators=(",", ":")))
    return gone


def mark_open(walls: list) -> None:
    """Writes "o" (the shop fronts that suit the trade) on the buildings behind these walls."""
    for f in sorted((WORLD / "chunks").glob("c_*.json")):
        d = json.loads(f.read_text())
        changed = False
        for b in d.get("blds", []):
            pts = set(zip(b["p"][0::2], b["p"][1::2]))
            for wall, front in walls:
                if tuple(wall[1]) in pts and tuple(wall[2]) in pts and b.get("o") != front:
                    b["o"] = front
                    changed = True
        if changed:
            f.write_text(json.dumps(d, separators=(",", ":")))


def main() -> None:
    models = {m["id"]: m for m in json.loads((WORLD / "landmark_models.json").read_text())["models"]}
    entries = SHOPS + BUILT + STREETS
    used: set = set()
    walls_of: dict = {}  # street board name -> its wall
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
            if "above" in p:
                found = [walls_of[p["above"]]]
            elif "street" in p:
                (cx, cz), (vx, vz) = on_street(p["street"], p["t"], p["side"])
                # Walls on that kerb that face the road, nearest the spot first.
                found = [f for f in walls_near(cx + vx * 8, cz + vz * 8)
                         if f[3][0] * vx + f[3][1] * vz < -0.7
                         and 2.5 < ((f[1][0] + f[2][0]) / 2 - cx) * vx + ((f[1][1] + f[2][1]) / 2 - cz) * vz < 22
                         and (f[1], f[2]) not in used]
            else:
                px = (p["lon"] - ORIGIN_LON) * 111320 * math.cos(math.radians(ORIGIN_LAT))
                pz = (ORIGIN_LAT - p["lat"]) * 110540
                found = walls_near(px, pz)
            if not found or found[0][0] > 30:
                print(f"  no wall near {p['en']}, skipped")
                continue
            _, a, c_, n, height = found[0]
            used.add((a, c_))
            walls_of[p["en"]] = found[0]
            length = math.dist(a, c_)
            w = min(length - 0.3, 5.2)
            h = min(1.05, w * 0.25)
            if "street" in p:
                clear_trees(a, c_, n)
            # In the middle of the wall, proud of the invented board and its awning's top edge.
            x, z = (a[0] + c_[0]) / 2 + n[0] * 0.24, (a[1] + c_[1]) / 2 + n[1] * 0.24
            y = min(3.6, height - 0.6)
            if "above" in p:
                y = min(y + 1.15, height - 0.3)
            yaw = math.atan2(n[0], n[1])
        boards.append({"name": p["en"] or p["ta"], "x": round(x, 2), "y": round(y, 2), "z": round(z, 2),
                       "yaw": round(yaw, 4), "w": round(w, 2), "h": round(h, 2), "cell": i})
        if "model" not in p and "above" not in p:
            out_x, out_z = math.sin(yaw), math.cos(yaw)
            mx, mz = (a[0] + c_[0]) / 2, (a[1] + c_[1]) / 2
            if height >= 6.3:  # a sign sticking out near one end of the wall
                t = 0.35 / length
                boards[-1]["blade"] = [round(a[0] + (c_[0] - a[0]) * t, 2), 5.15, round(a[1] + (c_[1] - a[1]) * t, 2)]
            if not (STREET_FRONT[0] <= mx <= STREET_FRONT[2] and STREET_FRONT[1] <= mz <= STREET_FRONT[3]):
                boards[-1]["awning"] = [round(mx, 2), round(mz, 2), round(min(length - 0.2, 7.0), 2),
                                        [round(v / 255, 3) for v in (STYLES + PLAIN)[p["style"]][0]]]
        if "street" in p and "above" not in p:
            # A plain band over the names painted into the facade, the whole width of the wall:
            # [x, y, z, width, height]. It sits behind the awnings.
            boards[-1]["band"] = [round((a[0] + c_[0]) / 2 + n[0] * 0.2, 2), 3.25,
                                  round((a[1] + c_[1]) / 2 + n[1] * 0.2, 2), round(length - 0.1, 2), 1.74]
    mark_open([(walls_of[p["en"]], p["front"]) for p in entries if "front" in p and p["en"] in walls_of])
    rows = atlas(entries, boards)
    (WORLD / "real_places.json").write_text(json.dumps(
        {"_note": "made by tools/osm/place_real_names.py", "cols": COLS, "rows": rows, "boards": boards},
        indent=1, ensure_ascii=False) + "\n")
    print(f"{len(boards)} name boards")


if __name__ == "__main__":
    main()
