#!/usr/bin/env python3
"""Pull Kamarajar Salai's two carriageways apart where they are drawn on top of each other.

OSM traces the two one-way ways only 5-9 m apart along about a kilometre of the Marina, while each
is drawn 9 m wide, so the lanes overlapped (David, 2 Jan 2027: "the lanes are not equal"). The
sea-side carriageway moves towards the beach until the centres are TARGET_M apart, taking its
surfaces, graph edges and everything standing on that side with it. The west side does not move.

Safe to re-run (nothing is left to move). Run after build_world.py, before the dressing passes'
owners in make_marina.py; then build_lamp_index.py.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

WORLD = Path(__file__).resolve().parents[2] / "data" / "world"
ROAD = "Kamarajar Salai"
TARGET_M = 11.0
Z0, Z1, STEP = -1800.0, 640.0, 5.0
HALF = 4.5
REACH_M = 90.0

graph = json.loads((WORLD / "road_graph.json").read_text())
ways = [e for e in graph["edges"] if e["n"] == ROAD]


def centres(z: float) -> list[float]:
    out = []
    for e in ways:
        for a, b in zip(e["pts"], e["pts"][1:]):
            if min(a[1], b[1]) <= z < max(a[1], b[1]):
                out.append(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]))
    return sorted(out)


def table() -> tuple[list[float], list[float], list[float]]:
    zs = [Z0 + i * STEP for i in range(int((Z1 - Z0) / STEP) + 1)]
    west, east = [], []
    for z in zs:
        c = centres(z) or [west[-1], east[-1]]  # a junction gap: carry the last reading
        west.append(c[0])
        east.append(c[-1])
    need = []
    for i, z in enumerate(zs):
        slope = (west[min(i + 4, len(zs) - 1)] - west[max(i - 4, 0)]) / (STEP * (min(i + 4, len(zs) - 1) - max(i - 4, 0)))
        across = (east[i] - west[i]) / math.hypot(1.0, slope)
        need.append(max(0.0, TARGET_M - across) * math.hypot(1.0, slope) if 1.0 < across else 0.0)
    wide = [max(need[max(0, i - 8):i + 9]) for i in range(len(need))]
    smooth = [sum(wide[max(0, i - 8):i + 9]) / len(wide[max(0, i - 8):i + 9]) for i in range(len(wide))]
    return west, east, [v if v > 0.05 else 0.0 for v in smooth]


WEST, EAST, SHIFT = table()


def at(values: list[float], z: float) -> float:
    t = min(max((z - Z0) / STEP, 0.0), len(values) - 1.001)
    i = int(t)
    return values[i] + (values[i + 1] - values[i]) * (t - i)


def shift_at(z: float) -> float:
    return at(SHIFT, z) if Z0 <= z <= Z1 else 0.0


def seaward(x: float, z: float) -> bool:
    return Z0 <= z <= Z1 and at(WEST, z) + at(EAST, z) < 2 * x and x - at(EAST, z) < REACH_M


def moved(x: float, z: float) -> float:
    return round(x + shift_at(z), 2) if seaward(x, z) else x


# ------------------------------------------------------------ surfaces
def offsets(x: float, z: float) -> tuple[float, float]:
    return abs(x - at(WEST, z)) * 0.975, abs(x - at(EAST, z)) * 0.975


def expected(kind: str, off: float) -> float:
    marks = {"road": (0.0, HALF), "lane": (1.5,), "centre": (HALF, 3.0), "walk": (HALF, HALF + 2.0)}.get(kind, (0.0, HALF))
    return min(abs(off - m) for m in marks)


def shift_part(kind: str, part: dict) -> int:
    v, tri = part["v"], part["i"]
    n = len(v) // 2
    root = list(range(n))

    def find(i: int) -> int:
        while root[i] != i:
            root[i] = root[root[i]]
            i = root[i]
        return i

    for t in range(0, len(tri), 3):
        for j in (1, 2):
            root[find(tri[t + j])] = find(tri[t])
    parts: dict[int, list[int]] = {}
    for i in range(n):
        parts.setdefault(find(i), []).append(i)
    move: set[int] = set()
    for verts in parts.values():
        pts = [(v[2 * i], v[2 * i + 1]) for i in verts]
        near = [(x, z) for x, z in pts if Z0 <= z <= Z1 and min(offsets(x, z)) < HALF + 4.0]
        if not any(shift_at(z) > 0.0 for _, z in pts) or not near:
            continue
        if kind == "junction":  # spans both carriageways: only its sea half moves
            move.update(i for i in verts if seaward(v[2 * i], v[2 * i + 1]))
            continue
        base = kind.removesuffix("_up")
        west = sum(expected(base, offsets(x, z)[0]) for x, z in near)
        east = sum(expected(base, offsets(x, z)[1]) for x, z in near)
        if east < west:
            move.update(verts)
    if not move:
        return 0
    # Split long triangle edges first, so a straight slab can follow the changing shift.
    mids: dict[tuple[int, int], int] = {}
    stack = [tri[t:t + 3] for t in range(0, len(tri), 3)]
    out: list[int] = []
    while stack:
        a, b, c = stack.pop()
        if a not in move:
            out += [a, b, c]
            continue
        edges = [(a, b, c), (b, c, a), (c, a, b)]
        p, q, r = max(edges, key=lambda e: (v[2 * e[0]] - v[2 * e[1]]) ** 2 + (v[2 * e[0] + 1] - v[2 * e[1] + 1]) ** 2)
        if math.hypot(v[2 * p] - v[2 * q], v[2 * p + 1] - v[2 * q + 1]) <= 14.0:
            out += [a, b, c]
            continue
        key = (min(p, q), max(p, q))
        if key not in mids:
            mids[key] = len(v) // 2
            v += [round((v[2 * p] + v[2 * q]) / 2, 2), round((v[2 * p + 1] + v[2 * q + 1]) / 2, 2)]
            if p in move and q in move:
                move.add(mids[key])
        stack += [[p, mids[key], r], [mids[key], q, r]]
    for i in move:
        v[2 * i] = round(v[2 * i] + shift_at(v[2 * i + 1]), 2)
    part["i"] = out
    return len(move)


# ------------------------------------------------------------ everything else
def move_points(rows: list, xi: int = 0) -> int:
    count = 0
    for row in rows:
        if isinstance(row, list) and len(row) > xi + 1 and isinstance(row[xi], (int, float)):
            x = moved(row[xi], row[xi + 1])
            if x != row[xi]:
                row[xi] = x
                count += 1
    return count


def save(path: Path, data: object, indent: int | None = None) -> None:
    path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False) if indent is None
                    else json.dumps(data, indent=indent, ensure_ascii=False) + "\n")


def main() -> None:
    if not any(SHIFT):
        print("carriageways already apart")
        return
    print(f"widest shift {max(SHIFT):.1f} m over z {min(Z0 + i * STEP for i, s in enumerate(SHIFT) if s):.0f}.."
          f"{max(Z0 + i * STEP for i, s in enumerate(SHIFT) if s):.0f}")
    surf_moved = dress_moved = 0
    for path in sorted((WORLD / "chunks").glob("*.json")):
        raw = path.read_text()
        chunk = json.loads(raw)
        n = sum(shift_part(kind, part) for kind, part in chunk.get("surf", {}).items())
        if n:
            save(path, chunk)
            surf_moved += n
    for path in sorted((WORLD / "dress").glob("*.json")):
        dress = json.loads(path.read_text())
        n = 0
        for key, rows in dress.items():
            if key == "wires":
                for row in rows:
                    n += move_points([row]) + (move_points([row], 3) if len(row) > 5 else 0)
            elif key == "medians":
                n += move_points(rows, 1)
            elif key != "islands" and isinstance(rows, list):
                n += move_points(rows)
        if n:
            save(path, dress)
            dress_moved += n
    # Graph: the sea-side carriageway and anything that joins it.
    old_nodes = [tuple(p) for p in graph["nodes"]]
    for e in graph["edges"]:
        pts = e["pts"]
        if not any(shift_at(z) > 0.0 and seaward(x, z) for x, z in _dense(pts)):
            continue
        if e["n"] == ROAD:
            pts = _dense(pts)
        e["pts"] = [[moved(x, z), z] for x, z in pts]
    graph["nodes"] = [[moved(x, z), z] for x, z in old_nodes]
    save(WORLD / "road_graph.json", graph)
    for name in ("signal_posts.json", "bus_stops.json", "police_booths.json", "building_names.json",
                 "street_signs.json", "carts.json"):
        path = WORLD / name
        data = json.loads(path.read_text())
        if _walk(data):
            save(path, data)
    print(f"moved {surf_moved} surface vertices and {dress_moved} roadside items")


def _dense(pts: list) -> list:
    out = [list(pts[0])]
    for a, b in zip(pts, pts[1:]):
        steps = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) // 20.0))
        out += [[a[0] + (b[0] - a[0]) * i / steps, round(a[1] + (b[1] - a[1]) * i / steps, 2)] for i in range(1, steps + 1)]
    return out


def _walk(data: object) -> int:
    """Move every [x, z, ...] row or {"x", "z"} record on the sea side, however deeply nested."""
    count = 0
    if isinstance(data, dict):
        if isinstance(data.get("x"), (int, float)) and isinstance(data.get("z"), (int, float)):
            x = moved(data["x"], data["z"])
            count += x != data["x"]
            data["x"] = x
        count += sum(_walk(v) for v in data.values())
    elif isinstance(data, list):
        if len(data) > 1 and all(isinstance(v, (int, float)) for v in data[:2]):
            count += move_points([data])
        else:
            count += sum(_walk(v) for v in data)
    return count


if __name__ == "__main__":
    main()
