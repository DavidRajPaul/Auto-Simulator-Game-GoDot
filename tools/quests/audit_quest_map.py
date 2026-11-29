#!/usr/bin/env python3
"""Checks every side quest's places, stops and story marks against the CURRENT map.

Nov 28 device report: the Wedding Gold hall and flower stall stood inside the Kapaleeshwarar
temple compound after the landmark models went in (the map moved under the quests). Run this
after ANY map change (landmark models, compounds, frontage, infill) and after editing a quest.

Problems reported:
  * a named place (a model that stands: QuestPlaces.KINDS != "none") or a person's mark inside a
    landmark model's outline ("clear"), inside a model collider box, or inside a building;
  * a landmark compound wall between a place / mark and the road stop it faces;
  * a stop (target) inside a building or a landmark outline.

    python3 tools/quests/audit_quest_map.py        # exit 1 on any problem
"""
import glob
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CHUNK_M = 250.0
# A person may stand right at a facade; a place model's back may touch one.
BUILDING_INSET_M = 0.6


def _kinds() -> dict:
    text = (ROOT / "scripts/world/QuestPlaces.gd").read_text()
    block = text[text.index("const KINDS"):text.index("}", text.index("const KINDS"))]
    return dict(re.findall(r'"(SQ\w+)":\s*"(\w+)"', block))


def _inside(poly: list, x: float, z: float) -> bool:
    ins = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if (z1 > z) != (z2 > z) and x < x1 + (z - z1) * (x2 - x1) / (z2 - z1):
            ins = not ins
    return ins


def _edge_dist(poly: list, x: float, z: float) -> float:
    best = 1e9
    for i in range(len(poly)):
        best = min(best, _seg_dist(poly[i], poly[(i + 1) % len(poly)], (x, z)))
    return best


def _seg_dist(a, b, p) -> float:
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    t = 0.0 if dx == dz == 0 else max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - az) * dz) / (dx * dx + dz * dz)))
    return math.hypot(ax + t * dx - p[0], az + t * dz - p[1])


def _crosses(p1, p2, q1, q2) -> bool:
    def o(a, b, c):
        return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    d1, d2 = o(q1, q2, p1), o(q1, q2, p2)
    d3, d4 = o(p1, p2, q1), o(p1, p2, q2)
    return d1 * d2 < 0 and d3 * d4 < 0


class Map:
    def __init__(self) -> None:
        self._chunks: dict = {}
        lm = json.loads((ROOT / "data/world/landmark_models.json").read_text())
        lm = lm if isinstance(lm, list) else lm.get("models", [])
        self.outlines = []  # (id, polygon)
        for m in lm:
            if m.get("clear") and len(m["clear"]) > 2:
                self.outlines.append((m["id"], [tuple(p) for p in m["clear"]]))
            for b in m.get("boxes", []):
                # [cx, cy, cz, sx, sy, sz, yaw] in model space -> world rectangle
                cx, _, cz, sx, _, sz, yaw = b
                c, s = math.cos(m["yaw"]), math.sin(m["yaw"])
                wx, wz = m["x"] + cx * c + cz * s, m["z"] - cx * s + cz * c
                a = m["yaw"] + yaw
                ca, sa = math.cos(a), math.sin(a)
                pts = []
                for ux, uz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    lx, lz = ux * sx / 2, uz * sz / 2
                    pts.append((wx + lx * ca + lz * sa, wz - lx * sa + lz * ca))
                self.outlines.append((m["id"] + " (solid)", pts))
        comp = json.loads((ROOT / "data/world/landmark_compounds.json").read_text())
        self.walls = [((w[1], w[2]), (w[3], w[4])) for arr in comp["walls"].values() for w in arr]

    def buildings_near(self, x: float, z: float) -> list:
        out = []
        for i in (math.floor((x - 30) / CHUNK_M), math.floor((x + 30) / CHUNK_M)):
            for j in (math.floor((z - 30) / CHUNK_M), math.floor((z + 30) / CHUNK_M)):
                key = (i, j)
                if key not in self._chunks:
                    f = ROOT / f"data/world/chunks/c_{i}_{j}.json"
                    self._chunks[key] = json.loads(f.read_text())["blds"] if f.exists() else []
                for b in self._chunks[key]:
                    p = b["p"]
                    out.append([(p[k], p[k + 1]) for k in range(0, len(p), 2)])
        return out

    def problems_at(self, x: float, z: float, road: tuple | None, what: str) -> list:
        out = []
        for name, poly in self.outlines:
            if _inside(poly, x, z):
                out.append(f"{what} is inside landmark {name}")
        for poly in self.buildings_near(x, z):
            if _inside(poly, x, z) and _edge_dist(poly, x, z) > BUILDING_INSET_M:
                out.append(f"{what} is inside a building")
                break
        if road is not None:
            for a, b in self.walls:
                if _crosses((x, z), road, a, b):
                    out.append(f"{what} is behind a landmark compound wall (from its road stop)")
                    break
        return out


def _vec(s: str) -> tuple:
    v = [float(t) for t in s.split(",")]
    return (v[0], v[2])


def audit() -> list:
    kinds = _kinds()
    m = Map()
    problems = []
    for f in sorted(glob.glob(str(ROOT / "data/missions/side_quests/*.tres"))):
        qid = Path(f).stem
        text = Path(f).read_text()
        targets = []
        for block in re.split(r"\n\[sub_resource", text):
            t = re.search(r"\ntarget = Vector3\(([^)]*)\)", block)
            p = re.search(r"\nplace_pos = Vector3\(([^)]*)\)", block)
            k = re.search(r'\nplace_key = "(\w+)"', block)
            sid = re.search(r'\nid = "(\w+)"', block)
            tag = f"{qid}/{sid.group(1) if sid else '?'}"
            road = _vec(t.group(1)) if t else None
            if road:
                targets.append(road)
                problems += [f"{tag}: {e}" for e in m.problems_at(*road, None, "stop")]
            if p and k and kinds.get(k.group(1), "notice") != "none":
                at = _vec(p.group(1))
                problems += [f"{tag}: {e}" for e in m.problems_at(*at, road, f"place {k.group(1)}")]
        story = ROOT / f"data/missions/stories/{qid}_story.tres"
        if story.exists() and targets:
            for w in re.finditer(r'"world": Vector3\(([^)]*)\)', story.read_text()):
                at = _vec(w.group(1))
                road = min(targets, key=lambda r: math.hypot(r[0] - at[0], r[1] - at[1]))
                if math.hypot(road[0] - at[0], road[1] - at[1]) > 40.0:
                    road = None
                problems += [f"{qid}/story: {e}" for e in m.problems_at(*at, road, f"mark {at}")]
    return sorted(set(problems))


if __name__ == "__main__":
    found = audit()
    for p in found:
        print(p)
    print(f"{len(found)} problem(s)")
    sys.exit(1 if found else 0)
