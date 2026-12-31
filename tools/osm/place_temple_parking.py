#!/usr/bin/env python3
"""Two-wheelers parked along Parthasarathy Temple's north and south walls, as on the real streets.

Writes "parking" records (kind 0) into data/world/dress; idempotent (the rows are removed first).
"""
import json
import math
import random
from pathlib import Path

WORLD = Path(__file__).resolve().parents[2] / "data" / "world"
# Wall runs (from the OSM outline), inset from the corners and gates; the side faces the street.
RUNS = (((1830.0, -531.6), (1940.0, -527.3), 1.0), ((1830.0, -574.4), (1938.0, -566.5), -1.0))
OUT_M = 1.05
SIZE = 250.0


def main() -> int:
    rng = random.Random(1231)
    spots = []
    for (ax, az), (bx, bz), side in RUNS:
        ln = math.hypot(bx - ax, bz - az)
        ux, uz = (bx - ax) / ln, (bz - az) / ln
        nx, nz = -uz * side, ux * side
        d = 0.0
        while d < ln:
            d += rng.choice((0.8, 0.85, 0.9, 1.0, 3.2))
            x, z = ax + ux * d + nx * OUT_M, az + uz * d + nz * OUT_M
            yaw = math.atan2(-nx, -nz) + rng.uniform(0.25, 0.55)  # nose to the wall, at a slant
            spots.append((round(x, 2), round(z, 2), round(yaw, 4)))

    def in_row(p) -> bool:
        return any(math.hypot(p[0] - s[0], p[1] - s[1]) < 0.05 for s in spots)

    by_chunk: dict = {}
    for x, z, yaw in spots:
        by_chunk.setdefault((math.floor(x / SIZE), math.floor(z / SIZE)), []).append((x, z, yaw))
    total = 0
    for (i, j), mine in by_chunk.items():
        f = WORLD / "dress" / f"c_{i}_{j}.json"
        d = json.loads(f.read_text())
        keep = [p for p in d.get("parking", []) if not in_row(p)]
        busy = [(t[0], t[1]) for key in ("trees", "poles", "lamps") for t in d.get(key, [])]
        new = [[x, z, yaw, 0] for x, z, yaw in mine if all(math.hypot(x - a, z - b) > 0.8 for a, b in busy)]
        d["parking"] = keep + new
        total += len(new)
        f.write_text(json.dumps(d, separators=(",", ":")))
    print(f"temple parking: {total} two-wheelers")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
