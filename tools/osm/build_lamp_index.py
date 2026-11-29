#!/usr/bin/env python3
"""Every street lamp in the city in one small file: data/world/lamp_index.json.

Nov 29 owner report: "in a stretch of road during the night I see lot of street lights flashing …
it is trying to load the distant street lights". The lamps used to reach StreetLights only from
STREAMED chunks (3 x 3 chunks of 250 m), so a row of lights ended where the loaded area ended,
250-500 m ahead, and a whole new row faded in every time the auto crossed a chunk border.

Open-world games keep distant lights separate from streaming (GTA V ships its "LOD lights" for the
whole map apart from the streamed models). This is ours: StreetLights loads it once, so every lamp
in the city can be drawn from the start; a chunk that streams in only corrects the ground height
under its lamps (for the near light pools).

Format: {"chunk_size": 250, "chunks": {"i,j": [[x, z, yaw, type, reach], ...]}}, the same records as
the dress files' "lamps". Run after build_street_lights.py (and after anything that rewrites dress
lamps); tests/run_streets_tests.gd fails if this file and the dress files disagree.
"""
import glob
import json
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "world")


def main() -> None:
    manifest = json.load(open(os.path.join(ROOT, "manifest.json")))
    chunks: dict = {}
    total = 0
    for path in sorted(glob.glob(os.path.join(ROOT, "dress", "c_*.json"))):
        m = re.search(r"c_(-?\d+)_(-?\d+)\.json$", path)
        lamps = json.load(open(path)).get("lamps", [])
        if not lamps:
            continue
        chunks[f"{m.group(1)},{m.group(2)}"] = [[round(float(v), 2) for v in l[:5]] for l in lamps]
        total += len(lamps)
    out = {"chunk_size": manifest["chunk_size"], "chunks": chunks}
    with open(os.path.join(ROOT, "lamp_index.json"), "w") as f:
        json.dump(out, f, separators=(",", ":"))
    print(f"lamp_index.json: {total} lamps in {len(chunks)} chunks")


if __name__ == "__main__":
    main()
