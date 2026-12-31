#!/usr/bin/env python3
"""Raised flyover decks: heights for the road graph edges that run on them.

Writes data/world/flyovers.json: each deck edge of road_graph.json, resampled every STEP_M with a
height. RoadGraph lays these over the flat edges and Flyover.gd builds the deck from them.
The height is 0 at each ramp foot and HEIGHT_M once RAMP_M (along the deck) from every foot.
Edges are picked by their end points, so a rebuild that renumbers edges still finds them.
"""
import heapq
import json
import math
import sys
from pathlib import Path

WORLD = Path(__file__).resolve().parents[2] / "data" / "world"
HEIGHT_M, RAMP_M, STEP_M = 5.8, 110.0, 4.0
# Anna (Gemini) Flyover: (from, to) end points in game metres. OSM maps only the middle spans as
# bridges; the ramps are the same carriageways carried on to where they meet the ground.
ANNA = [((-1088, -193), (-901, -349)), ((-901, -349), (-718, -487)),  # south-west arm → north-east
        ((-712, -480), (-943, -282)), ((-943, -282), (-955, -255)), ((-955, -255), (-990, -104)),  # north-east → south
        ((-997, -107), (-948, -282)), ((-948, -282), (-901, -349)),  # south → north-east
        ((-955, -255), (-902, -276))]  # the loop down to the junction
FEET = [(-1088, -193), (-718, -487), (-712, -480), (-990, -104), (-997, -107), (-902, -276)]
FLYOVERS = [{"name": "Anna Flyover", "edges": ANNA, "feet": FEET}]


def near(p, q) -> bool:
    return math.dist(p, q) < 1.5


def smooth(t: float) -> float:
    t = max(0.0, min(1.0, t))
    # Eased over the first and last fifth, straight in between, so the gradient stays gentle.
    e = 0.2
    slope = 1.0 / (1.0 - e)
    if t < e:
        return slope * t * t / (2 * e)
    if t > 1 - e:
        return 1.0 - slope * (1 - t) ** 2 / (2 * e)
    return slope * (t - e / 2)


def resample(pts):
    out = [tuple(pts[0])]
    for a, b in zip(pts, pts[1:]):
        n = max(1, math.ceil(math.dist(a, b) / STEP_M))
        out += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(1, n + 1)]
    return out


def beside(x: float, z: float, decks: list, margin: float, low: float, high: float = 99.0) -> bool:
    """Is (x, z) within `margin` of a deck's edge where the deck is between `low` and `high` up?"""
    for d in decks:
        for a, b in zip(d["pts"], d["pts"][1:]):
            ax, az, bx, bz = a[0], a[2], b[0], b[2]
            if abs(ax - x) > 30 or abs(az - z) > 30 or not low < max(a[1], b[1]) < high:
                continue
            dx, dz = bx - ax, bz - az
            t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz or 1.0)))
            if math.hypot(x - ax - t * dx, z - az - t * dz) < d["w"] / 2 + margin:
                return True
    return False


def clear_dressing(decks: list) -> dict:
    """Take out the trees, poles, lamps and ramp-height parking that would stick through a deck."""
    rules = {"trees": (3.5, 0.3, 99.0), "poles": (0.9, 0.3, 99.0), "lamps": (0.9, 0.3, 99.0),
             "parking": (0.9, 0.1, 3.5), "kolams": (0.3, 0.05, 2.0), "shop_people": (0.6, 0.3, 3.0)}
    count = {k: 0 for k in rules}
    for path in sorted((WORLD / "dress").glob("*.json")):
        data = json.loads(path.read_text())
        changed = False
        for key, (margin, low, high) in rules.items():
            rows = data.get(key, [])
            keep = [r for r in rows if not beside(r[0], r[1], decks, margin, low, high)]
            if len(keep) != len(rows):
                count[key] += len(rows) - len(keep)
                data[key] = keep
                changed = True
        if changed:
            wires = data.get("wires", [])
            data["wires"] = [w for w in wires if not (beside(w[0], w[1], decks, 0.9, 0.3) or beside(w[2], w[3], decks, 0.9, 0.3))]
            path.write_text(json.dumps(data, separators=(",", ":")))
    return count


def main() -> int:
    graph = json.loads((WORLD / "road_graph.json").read_text())
    decks = []
    for fly in FLYOVERS:
        picked = []
        for a, b in fly["edges"]:
            found = [i for i, e in enumerate(graph["edges"]) if near(e["pts"][0], a) and near(e["pts"][-1], b)]
            if len(found) != 1:
                print(f"{fly['name']}: edge {a} → {b} matched {len(found)}", file=sys.stderr)
                return 1
            picked.append(found[0])
        # Distance from the nearest ramp foot to every node, walking the deck only.
        adj: dict = {}
        for i in picked:
            e = graph["edges"][i]
            length = sum(math.dist(p, q) for p, q in zip(e["pts"], e["pts"][1:]))
            adj.setdefault(e["a"], []).append((e["b"], length))
            adj.setdefault(e["b"], []).append((e["a"], length))
        dist = {n: 0.0 for n in adj if any(near(graph["nodes"][n], f) for f in fly["feet"])}
        heap = [(0.0, n) for n in dist]
        heapq.heapify(heap)
        while heap:
            d, n = heapq.heappop(heap)
            for m, length in adj[n]:
                if d + length < dist.get(m, 1e18):
                    dist[m] = d + length
                    heapq.heappush(heap, (d + length, m))
        for i in picked:
            e = graph["edges"][i]
            pts = resample(e["pts"])
            total = sum(math.dist(p, q) for p, q in zip(pts, pts[1:]))
            s, rows = 0.0, []
            for k, p in enumerate(pts):
                if k:
                    s += math.dist(pts[k - 1], p)
                d = min(dist[e["a"]] + s, dist[e["b"]] + total - s)
                rows.append([round(p[0], 2), round(HEIGHT_M * smooth(d / RAMP_M), 3), round(p[1], 2)])
            decks.append({"flyover": fly["name"], "edge": i, "w": e["w"], "pts": rows})
    (WORLD / "flyovers.json").write_text(json.dumps({"_note": "made by tools/osm/build_flyover.py", "decks": decks}, separators=(",", ":")) + "\n")
    print("cleared from the decks:", clear_dressing(decks))
    # Report ground roads that pass under a deck where there is no room for them.
    deck_ids = {d["edge"] for d in decks}
    bad = set()
    for i, e in enumerate(graph["edges"]):
        if i in deck_ids:
            continue
        for p in resample(e["pts"]):
            for d in decks:
                for x, y, z in d["pts"]:
                    if 0.6 < y < 4.6 and math.dist(p, (x, z)) < (d["w"] + e["w"]) / 2 - 0.5:
                        bad.add((i, e.get("n", ""), round(p[0]), round(p[1]), d["edge"], y))
                        break
    seen = {}
    for b in sorted(bad):
        seen.setdefault((b[0], b[4]), b)
    print(f"{len(decks)} deck edges; ground roads squeezed under a ramp: {list(seen.values())}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
