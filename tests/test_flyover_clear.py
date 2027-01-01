"""No building may stand up through a flyover deck."""
import collections
import json
import math
import unittest
from pathlib import Path

WORLD = Path(__file__).resolve().parents[1] / "data" / "world"


def inside(x, z, p):
    n, hit = len(p) // 2, False
    for i in range(n):
        x1, z1 = p[2 * i], p[2 * i + 1]
        x2, z2 = p[2 * ((i + 1) % n)], p[2 * ((i + 1) % n) + 1]
        if (z1 > z) != (z2 > z) and x < x1 + (z - z1) / (z2 - z1) * (x2 - x1):
            hit = not hit
    return hit


class FlyoverClear(unittest.TestCase):
    def test_no_building_through_a_deck(self):
        grid = collections.defaultdict(list)
        for d in json.loads((WORLD / "flyovers.json").read_text())["decks"]:
            for a, b in zip(d["pts"], d["pts"][1:]):
                length = math.hypot(b[0] - a[0], b[2] - a[2])
                if length < 1e-6:
                    continue
                nx, nz = -(b[2] - a[2]) / length, (b[0] - a[0]) / length
                steps = int(length) + 1
                for i in range(steps):
                    x, y, z = (a[k] + (b[k] - a[k]) * i / steps for k in range(3))
                    for k in range(-4, 5):
                        px, pz = x + nx * k * d["w"] / 8, z + nz * k * d["w"] / 8
                        grid[(int(px // 50), int(pz // 50))].append((px, pz, y, d["flyover"]))
        bad = []
        for chunk in json.loads((WORLD / "manifest.json").read_text())["chunks"]:
            data = json.loads((WORLD / f"chunks/c_{chunk[0]}_{chunk[1]}.json").read_text())
            for b in data.get("blds", []):
                if b.get("x"):  # footprint markers are not drawn
                    continue
                p = b["p"]
                for gx in range(int(min(p[0::2]) // 50), int(max(p[0::2]) // 50) + 1):
                    for gz in range(int(min(p[1::2]) // 50), int(max(p[1::2]) // 50) + 1):
                        bad += [(name, round(x), round(z)) for x, z, y, name in grid.get((gx, gz), [])
                                if b.get("h", 0) > y - 1.0 and inside(x, z, p)][:1]
        self.assertEqual(bad, [])


if __name__ == "__main__":
    unittest.main()
