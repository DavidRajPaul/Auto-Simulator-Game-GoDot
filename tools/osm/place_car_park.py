#!/usr/bin/env python3
"""A car park on the open land south of Kapaleeshwarar temple (owner request, 31 Dec 2026).

Paves the plot and its way in from the lane below (data/world/plots), stands two rows of cars in
it with a clear aisle between (data/world/dress), takes out whatever else stood there and puts a
Tamil / English sign at the entrance. Running it again replaces its own rows.
"""
import json
import math
import random
from pathlib import Path

WORLD = Path(__file__).resolve().parents[2] / "data" / "world"
LOT = (1143.0, 1767.0, 1190.0, 1781.6)   # x0, z0, x1, z1
WAY = (1133.5, 1767.0, 1143.0, 1803.0)   # from the lane's end north to the lot
ROWS_Z = (1769.6, 1779.0)                # car centres; 5 m aisle between the rows
CAR_X = (1146.0, 1168.0)                 # first slot, and last x before the house on the south side
SOUTH_END = 1168.0
BAY_M = 2.6
SIGN = [1134.6, 1800.5, 0.0, "Kapali Temple Car Parking", "கபாலி கோயில் கார் நிறுத்தம்"]
MARK = 1771
SIZE = 250.0


def inside(x: float, z: float, box, pad: float = 0.0) -> bool:
    return box[0] - pad < x < box[2] + pad and box[1] - pad < z < box[3] + pad


def chunk(x: float, z: float) -> str:
    return f"c_{math.floor(x / SIZE)}_{math.floor(z / SIZE)}.json"


def save(path: Path, data: dict) -> None:
    path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False))


def main() -> int:
    rng = random.Random(MARK)
    name = chunk(LOT[0], LOT[1])
    plot_path = WORLD / "plots" / name
    plot = json.loads(plot_path.read_text())
    paver = plot.setdefault("pave", {}).setdefault("paver", {"v": [], "i": []})
    for box in (LOT, WAY):
        quad = [box[0], box[1], box[2], box[1], box[2], box[3], box[0], box[3]]
        if quad[:2] in [paver["v"][i:i + 2] for i in range(0, len(paver["v"]), 2)]:
            continue  # already paved
        base = len(paver["v"]) // 2
        paver["v"] += quad
        paver["i"] += [base, base + 1, base + 2, base, base + 2, base + 3]
    plot["walls"] = [w for w in plot.get("walls", [])
                     if not any(inside((w[0] + w[2]) / 2, (w[1] + w[3]) / 2, b) for b in (LOT, WAY))]
    save(plot_path, plot)

    dress_path = WORLD / "dress" / name
    dress = json.loads(dress_path.read_text())
    for key in ("trees", "poles", "lamps", "parking", "shop_people", "kolams", "barricades", "dogs"):
        dress[key] = [r for r in dress.get(key, []) if not (inside(r[0], r[1], LOT, 0.5) or inside(r[0], r[1], WAY, 0.5))]
    cars = 0
    for row, z in enumerate(ROWS_Z):
        x = CAR_X[0]
        end = LOT[2] - 1.5 if row == 0 else SOUTH_END
        while x <= end:
            if rng.random() > 0.12:  # a few bays stand empty
                dress["parking"].append([x, z, round((0.0 if row else math.pi) + rng.uniform(-0.04, 0.04), 4), 1, MARK])
                cars += 1
            x += BAY_M
    save(dress_path, dress)

    signs_path = WORLD / "street_signs.json"
    signs = [s for s in json.loads(signs_path.read_text()) if s[3] != SIGN[3]]
    save(signs_path, signs + [SIGN])
    print(f"car park: {cars} cars")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
