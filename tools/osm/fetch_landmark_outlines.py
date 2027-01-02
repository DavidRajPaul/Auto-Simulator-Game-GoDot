#!/usr/bin/env python3
"""Fetch the real OSM outlines of landmark sites (ways and multipolygon relations), which
fetch_osm.py does not download. Run in CI. Writes data/osm/landmark_outlines.json
(world metres, x east / z south). Data (c) OpenStreetMap contributors, ODbL."""
import json, math, sys, time, urllib.parse, urllib.request
from pathlib import Path
from config import ORIGIN

SITES = {"parthasarathy_temple": [("relation", 5492630), ("way", 1080608337)]}
MIRRORS = ["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter",
           "https://maps.mail.ru/osm/tools/overpass/api/interpreter"]


def world(lat: float, lon: float) -> list:
    x = (lon - ORIGIN[1]) * 111320.0 * math.cos(math.radians(ORIGIN[0]))
    return [round(x, 2), round(-(lat - ORIGIN[0]) * 110574.0, 2)]


def main() -> int:
    parts = "".join(f"{t}({i});" for items in SITES.values() for t, i in items)
    body = urllib.parse.urlencode({"data": f"[out:json][timeout:90];({parts});out geom;"}).encode()
    for attempt in range(6):
        try:
            req = urllib.request.Request(MIRRORS[attempt % 3], data=body, headers={"User-Agent": "NammaAuto-OSM-Pipeline/1.0"})
            with urllib.request.urlopen(req, timeout=120) as r:
                elements = json.loads(r.read())["elements"]
            break
        except Exception as e:  # noqa: BLE001
            print(f"attempt {attempt + 1} failed: {e}", flush=True)
            time.sleep(15 * (attempt + 1))
    else:
        return 1
    found = {(e["type"], e["id"]): e for e in elements}
    out = {}
    for name, items in SITES.items():
        out[name] = []
        for t, i in items:
            e = found.get((t, i))
            if e is None:
                continue
            rings = [("outline", e["geometry"])] if t == "way" else [
                (m.get("role") or "outline", m["geometry"]) for m in e.get("members", []) if m.get("geometry")]
            out[name].append({"type": t, "id": i, "tags": e.get("tags", {}),
                              "rings": [{"role": role, "pts": [world(p["lat"], p["lon"]) for p in g]} for role, g in rings]})
    path = Path(__file__).resolve().parents[2] / "data" / "osm" / "landmark_outlines.json"
    path.write_text(json.dumps(out, separators=(",", ":")) + "\n")
    print({k: len(v) for k, v in out.items()})
    return 0 if all(out.values()) else 1


if __name__ == "__main__":
    sys.exit(main())
