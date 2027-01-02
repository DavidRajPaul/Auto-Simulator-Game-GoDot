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
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import usman_road  # noqa: E402

WORLD = Path(__file__).resolve().parents[2] / "data" / "world"
HEIGHT_M, RAMP_M, STEP_M = 5.8, 110.0, 4.0
# Anna (Gemini) Flyover: (from, to) end points in game metres. OSM maps only the middle spans as
# bridges; the ramps are the same carriageways carried on to where they meet the ground.
ANNA = [((-1088, -193), (-901, -349)), ((-901, -349), (-718, -487)),  # south-west arm → north-east
        ((-712, -480), (-943, -282)), ((-943, -282), (-955, -255)), ((-955, -255), (-990, -104)),  # north-east → south
        ((-997, -107), (-948, -282)), ((-948, -282), (-901, -349)),  # south → north-east
        ((-955, -255), (-902, -276))]  # the loop down to the junction
FEET = [(-1088, -193), (-718, -487), (-712, -480), (-990, -104), (-997, -107), (-902, -276)]
# T. Nagar: the Usman Road flyover and its steel extension to CIT Nagar (J. Anbazhagan Flyover),
# one two-way deck from North Usman Road near Panagal Park, listed north to south.
USMAN = [((-2875, 494), (-2890, 648)), ((-2890, 648), (-2998, 1129)),
         ((-2998, 1129), (-3002, 1143)), ((-3002, 1143), (-3048, 1295)), ((-3048, 1295), (-3063, 1345)),
         ((-3063, 1345), (-3068, 1361)), ((-3111, 1576), (-3068, 1361)), ((-3052, 2212), (-3111, 1576))]
USMAN_FEET = [(-2875, 494), (-3052, 2212)]
# The Burkit Road side ramps sit on top of the main deck in the map: closed until they are built.
USMAN_CLOSED = [((-3104, 1483), (-3048, 1295)), ((-3117, 1512), (-3104, 1483)),
                ((-2998, 1129), (-3026, 1241)), ((-3026, 1241), (-3028, 1256))]
# North Usman Road to Mahalingapuram Main Road: the two mapped bridge ways and the short approaches.
MAHALINGAPURAM_FEET = [(-2705, -317), (-2628, -749)]
MAHALINGAPURAM = [((-2705, -317), (-2702, -329)), ((-2702, -329), (-2662, -473)),
                  ((-2662, -473), (-2629, -728)), ((-2629, -728), (-2628, -749))]
# Kodambakkam bridge over the suburban railway: the one mapped bridge way and its short east approach.
KODAMBAKKAM_FEET = [(-3331, -559), (-2707, -537)]
KODAMBAKKAM = [((-3331, -559), (-2710, -537)), ((-2710, -537), (-2707, -537))]
# Bazulla is a Y (all its mapped ways are one-way). From North Usman Road the two directions
# climb side by side with a fence between; the inbound arm leaves north along the railway and the
# outbound arm crosses the tracks south-west, past the edge of our map, where it ends at a barrier.
# The mapped shared section is moved 3 m north, off the Bazullah Road beside it.
EAST_RAMP = [(-2866, 160.5), (-2845, 162), (-2819, 168)]
INBOUND = [(-3139, 65), (-3139, 86), (-3132, 98), (-3104, 128), (-3089, 136), (-3069, 137), (-3005, 144),
           (-2950, 151), (-2866, 160.5)]
OUTBOUND = [(-2819, 168), (-2845, 166), (-2866, 165.5), (-2950, 156), (-3005, 149), (-3069, 142), (-3092, 141)]
OUTBOUND_END = [(-3092, 141), (-3098, 143), (-3106, 149), (-3148, 178), (-3160, 197)]
BAZULLA_FEET = [(-3132, -205), (-2819, 168)]
BAZULLA = [((-3132, -205), (-3132, -194)), ((-3132, -194), (-3133, -188)), ((-3133, -188), (-3139, 65)),
           ((-3139, 65), (-2866, 160.5)), ((-2866, 160.5), (-2845, 162)), ((-2845, 162), (-2819, 168)),
           ((-2819, 168), (-3092, 141)), ((-3092, 141), (-3160, 197))]
# The outbound arm (dead end for now), the ground slip that led onto it, and two mapped stubs
# that would run through the piers.
BAZULLA_CLOSED = [((-2819, 168), (-3092, 141)), ((-3092, 141), (-3160, 197)), ((-2849, 171), (-2868, 169)),
                  ((-3102, 133), (-3089, 134)), ((-3089, 134), (-2910, 156)), ((-2910, 156), (-2845, 162))]
# Gopathi Narayana Chetty flyover: a carriageway each way over the Dr Nair Road junction.
GOPATHI_FEET = [(-2242, 547), (-2239, 555), (-1813, 305), (-1811, 312)]
GOPATHI = [((-2242, 547), (-2237, 544)), ((-2237, 544), (-2080, 456)), ((-2080, 456), (-1984, 401)),
           ((-1984, 401), (-1822, 310)), ((-1822, 310), (-1813, 305)),
           ((-1811, 312), (-1817, 316)), ((-1817, 316), (-1981, 408)), ((-1981, 408), (-2076, 463)),
           ((-2076, 463), (-2233, 552)), ((-2233, 552), (-2239, 555))]
# Sathyam flyover on Peters Road: the one mapped bridge way, two-way, foot to foot.
SATHYAM_FEET = [(-349, -621), (130, -578)]
SATHYAM = [((-349, -621), (130, -578))]
# Royapettah flyover, the next one east on Peters Road.
ROYAPETTAH_FEET = [(299, -564), (825, -512)]
ROYAPETTAH = [((299, -564), (310, -562)), ((310, -562), (799, -515)), ((815, -513), (799, -515)), ((825, -512), (815, -513))]
# Music Academy flyover on Cathedral Road: a one-way deck each way, side by side.
MUSIC_EAST, MUSIC_WEST = ((-137, 358), (348, 443)), ((348, 453), (-138, 366))
MUSIC_FEET = [MUSIC_EAST[0], MUSIC_EAST[1], MUSIC_WEST[0], MUSIC_WEST[1]]
MUSIC = [MUSIC_EAST, MUSIC_WEST]
# G. K. Moopanar flyover: one two-way deck from Turnbulls Road up to Cenotaph Road.
MOOPANAR = [((-1456, 2324), (-1429, 1956)), ((-1429, 1956), (-1427, 1921))]
MOOPANAR_FEET = [(-1427, 1921), (-1456, 2324)]
MOOPANAR_LINE = [(-1426.6, 1921.0), (-1428.9, 1956.0), (-1436.7, 2056.9), (-1446.4, 2236.6), (-1455.9, 2324.4)]
# Alwarpet flyover: one southbound deck from TTK Road down to C. P. Ramaswamy Road.
ALWARPET = [((-69, 917), (-75, 927)), ((-75, 927), (-246, 1206)), ((-246, 1206), (-217, 1489)), ((-217, 1489), (-216, 1503))]
ALWARPET_FEET = [(-69, 917), (-216, 1503)]
# Thiru Vi Ka (Royapettah High Road) as it stands during the Metro works: the south half is up and
# ends in a broken edge short of Radhakrishnan Salai, the north half is gone. None of it is driven.
TVK_CLOSED = [((917, 604), (956, 668)), ((840, 450), (917, 604)), ((807, 298), (840, 450)), ((965, 687), (956, 668)),
              ((956, 668), (971, 683)), ((806, 271), (807, 298)), ((807, 298), (797, 275))]
TVK_LINE = [(806, 271), (807, 298), (814, 318), (824, 350), (836, 414), (840, 450), (846, 472), (856, 495),
            (866, 514), (917, 604), (956, 668), (965, 687)]  # north to south
TVK_DECK = [(965, 687), (956, 668), (917, 604), (866, 514)]  # the standing half, south foot first
TVK_WORKS = [(808, 303), (814, 318), (824, 350), (836, 414), (840, 450), (843, 462)]  # north of the junction
TVK_LAT = 7.5
# The west foot of Kodambakkam meets the service road at Varadarajapet Main Road: not in the extract.
APPROACHES = [((-3331, -559), (-3359, -560), "Arcot Road")]
FLYOVERS = [{"name": "Anna Flyover", "edges": ANNA, "feet": FEET},
            {"name": "Usman Road Flyover", "edges": USMAN, "feet": USMAN_FEET, "w": 8.5, "lamps": 2.5},
            {"name": "Mahalingapuram Flyover", "edges": MAHALINGAPURAM, "feet": MAHALINGAPURAM_FEET, "w": 7.5,
             "lamps": 2.5},
            {"name": "Kodambakkam Railway Flyover", "edges": KODAMBAKKAM, "feet": KODAMBAKKAM_FEET, "w": 8.4, "footpaths": 3.2,
             "lamps": 2.5},
            {"name": "Bazulla Flyover", "edges": BAZULLA, "feet": BAZULLA_FEET, "w": 5.0, "lamps": 2.5},
            {"name": "Gopathi Narayana Flyover", "edges": GOPATHI, "feet": GOPATHI_FEET, "w": 7.0, "lamps": 2.5},
            {"name": "Sathyam Flyover", "edges": SATHYAM, "feet": SATHYAM_FEET, "w": 7.5, "lamps": 2.5},
            {"name": "Royapettah Flyover", "edges": ROYAPETTAH, "feet": ROYAPETTAH_FEET, "w": 7.5, "lamps": 2.5},
            {"name": "Music Academy Flyover", "edges": MUSIC, "feet": MUSIC_FEET, "w": 7.0, "lamps": 2.5},
            {"name": "Alwarpet Flyover", "edges": ALWARPET, "feet": ALWARPET_FEET, "w": 7.5, "lamps": 2.5},
            {"name": "G.K. Moopanar Flyover", "edges": MOOPANAR, "feet": MOOPANAR_FEET, "w": 7.5, "lamps": 2.5}]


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


def clear_dressing(decks: list, lamp_margin: float = 4.5) -> dict:
    """Take out the trees, poles, lamps, barricades and ramp-height parking that would stick through a deck."""
    rules = {"trees": (3.5, 0.3, 99.0), "poles": (0.9, 0.3, 99.0), "lamps": (lamp_margin, 0.3, 99.0),
             "parking": (0.9, 0.1, 3.5), "barricades": (0.6, 0.05, 6.0), "kolams": (0.3, 0.05, 2.0), "shop_people": (0.6, 0.3, 3.0)}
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
        # Wires and flag strings hang at deck height: none may cross one, whatever its ends do.
        for key in ("wires", "bunting"):
            rows = data.get(key, [])
            keep = [w for w in rows if not any(beside(w[0] + (w[2] - w[0]) * k / 12, w[1] + (w[3] - w[1]) * k / 12,
                                                      decks, 0.9, 0.3, 8.5) for k in range(13))]
            if len(keep) != len(rows):
                data[key] = keep
                changed = True
        if changed:
            path.write_text(json.dumps(data, separators=(",", ":")))
    signs = WORLD / "street_signs.json"  # street-name boards would stand in the deck
    rows = json.loads(signs.read_text())
    keep = [r for r in rows if not beside(r[0], r[1], decks, 0.6, 0.05, 7.0)]
    count["signs"] = len(rows) - len(keep)
    if count["signs"]:
        signs.write_text(json.dumps(keep, ensure_ascii=False, separators=(",", ":")))
    return count


# The junction's two landmark buildings (features from the owner's notes, our own design): the
# beige arched block on the north-west corner and the white tower with a sloped crown beyond it.
ARCHED_AT, CROWN_AT = (-949.0, -393.0), (-871.0, -473.0)
PARK_AT = (-835.0, -183.0)  # Semmozhi Poonga, beside the junction
MAST_NEAR = ((-858.0, -345.0), (-760.0, -455.0), (-975.0, -215.0))
TREE_MARK = 4177


def seg_gap(x: float, z: float, ax: float, az: float, bx: float, bz: float) -> float:
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz or 1.0)))
    return math.hypot(x - ax - t * dx, z - az - t * dz)


def road_gap(graph: dict, x: float, z: float) -> float:
    """Metres from (x, z) to the nearest road edge (negative on the road)."""
    best = 99.0
    for e in graph["edges"]:
        for a, b in zip(e["pts"], e["pts"][1:]):
            if abs(a[0] - x) < 120 and abs(a[1] - z) < 120:
                best = min(best, seg_gap(x, z, a[0], a[1], b[0], b[1]) - e["w"] / 2)
    return best


def centre(b: dict) -> tuple:
    p = b["p"]
    return sum(p[0::2]) / (len(p) / 2), sum(p[1::2]) / (len(p) / 2)


def scenery(graph: dict, decks: list) -> dict:
    """Masts, rooftop hoardings, the two landmark blocks and the park's trees."""
    from build_roundabouts import inside
    rng = random.Random(TREE_MARK)
    old = json.loads((WORLD / "flyovers.json").read_text()) if (WORLD / "flyovers.json").exists() else {}
    out: dict = {"arched": old.get("arched"), "crown": old.get("crown"), "masts": [], "hoardings": []}
    chunks = {p: json.loads(p.read_text()) for p in (WORLD / "chunks").glob("c_-*_-*.json")}
    # The loop ramp wraps a lawn (owner's photos): nothing is built or left inside it.
    loop = [(p[0], p[2]) for p in decks[-1]["pts"]]
    for path, data in chunks.items():
        keep = [b for b in data.get("blds", []) if not inside(*centre(b), loop)]
        if len(keep) != len(data.get("blds", [])):
            data["blds"] = keep
            path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False))
    for path in (WORLD / "dress").glob("c_-*_-*.json"):
        data = json.loads(path.read_text())
        changed = False
        for key in ("shop_people", "booths", "stalls", "carts", "parking", "trees", "poles", "lamps", "kolams"):
            rows = data.get(key, [])
            keep = [r for r in rows if not (isinstance(r[0], (int, float)) and inside(r[0], r[1], loop))]
            if len(keep) != len(rows):
                data[key] = keep
                changed = True
        if changed:
            path.write_text(json.dumps(data, separators=(",", ":")))
    for path, data in chunks.items():
        for b in list(data.get("blds", [])):
            if math.dist(centre(b), ARCHED_AT) < 3.0:  # drawn by Flyover.gd instead
                out["arched"] = {"p": b["p"], "h": 30.0}
                data["blds"].remove(b)
                path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False))
            elif math.dist(centre(b), CROWN_AT) < 3.0:
                out["crown"] = {"p": b["p"], "h": b["h"]}
    for target in MAST_NEAR:
        spots = [(target[0] + dx, target[1] + dz) for dx in range(-30, 31, 3) for dz in range(-30, 31, 3)]
        spots.sort(key=lambda p: math.dist(p, target))
        for x, z in spots:
            if road_gap(graph, x, z) > 1.5 and not beside(x, z, decks, 2.0, -1.0):
                out["masts"].append([round(x, 1), round(z, 1)])
                break
    # Hoardings on rooftops that look at the decks.
    roofs = []
    for data in chunks.values():
        for b in data.get("blds", []):
            x, z = centre(b)
            if abs(x + 880) > 320 or abs(z + 330) > 260 or not 6.0 <= b["h"] <= 22.0:
                continue
            near = min(((math.dist((x, z), (q[0], q[2])), q) for d in decks for q in d["pts"] if q[1] > 2.0))
            if 11.0 < near[0] < 42.0:
                roofs.append((near[0], x, z, b["h"], near[1]))
    for _, x, z, h, q in sorted(roofs, key=lambda r: r[0]):
        if len(out["hoardings"]) >= 16 or any(math.dist((x, z), (o[0], o[2])) < 34 for o in out["hoardings"]):
            continue
        yaw = round(math.atan2(q[0] - x, q[2] - z), 3)
        out["hoardings"].append([round(x, 1), round(max(h + 1.6, 9.0), 2), round(z, 1), yaw, 12.0, 3.0, rng.randrange(8), h])
    # A thick canopy in the park, clear of roads, water and decks.
    areas = json.loads((WORLD / "areas.json").read_text())
    park = next(p for p in areas["park"] if inside(PARK_AT[0], PARK_AT[1], p))
    xs, zs = [p[0] for p in park], [p[1] for p in park]
    trees: dict = {}
    z = min(zs)
    while z < max(zs):
        x = min(xs)
        while x < max(xs):
            tx, tz = x + rng.uniform(-2.5, 2.5), z + rng.uniform(-2.5, 2.5)
            x += 9.0
            if not inside(tx, tz, park) or any(inside(tx, tz, w) for w in areas["water"]) \
                    or road_gap(graph, tx, tz) < 2.0 or beside(tx, tz, decks, 4.0, -1.0):
                continue
            kind = 1 if rng.random() < 0.12 else rng.choice((0, 0, 2, 3, 4))
            key = f"c_{math.floor(tx / 250)}_{math.floor(tz / 250)}"
            trees.setdefault(key, []).append([round(tx, 2), round(tz, 2), kind, round(rng.uniform(0.9, 1.3), 2), TREE_MARK])
        z += 9.0
    # The loop's lawn, planted with the same models: full trees apart, small ones as shrubs.
    taken: list = []
    lx, lz = [p[0] for p in loop], [p[1] for p in loop]
    for count, gap, clear, sizes in ((14, 9.0, 6.0, (0.65, 0.95)), (40, 3.0, 2.0, (0.18, 0.3))):
        placed = 0
        for _ in range(3000):
            tx, tz = rng.uniform(min(lx), max(lx)), rng.uniform(min(lz), max(lz))
            if placed >= count or not inside(tx, tz, loop) or road_gap(graph, tx, tz) < clear \
                    or beside(tx, tz, decks, clear, -1.0) or any(math.dist((tx, tz), t) < gap for t in taken):
                continue
            placed += 1
            taken.append((tx, tz))
            key = f"c_{math.floor(tx / 250)}_{math.floor(tz / 250)}"
            trees.setdefault(key, []).append([round(tx, 2), round(tz, 2), rng.choice((0, 2, 3, 4)),
                                              round(rng.uniform(*sizes), 2), TREE_MARK])
    for key, rows in trees.items():
        path = WORLD / "dress" / f"{key}.json"
        data = json.loads(path.read_text())
        data["trees"] = [t for t in data.get("trees", []) if t[4] != TREE_MARK] + rows
        path.write_text(json.dumps(data, separators=(",", ":")))
    print(f"scenery: {len(out['masts'])} masts, {len(out['hoardings'])} hoardings, "
          f"{sum(map(len, trees.values()))} park trees, arched {bool(out['arched'])}, crown {bool(out['crown'])}")
    return out


def reshape_bazulla(graph) -> None:
    """Sets the two arms side by side and one-way; edge numbers do not move."""
    nodes, edges = graph["nodes"], graph["edges"]

    def node(x, z):
        return min(range(len(nodes)), key=lambda i: math.dist(nodes[i], (x, z)))

    def edge(p, q):
        return next((e for e in edges if near(e["pts"][0], p) and near(e["pts"][-1], q)), None)

    inbound = edge((-3139, 65), (-2866, 165))
    if inbound is None:
        return  # already reshaped
    ramp = [inbound, edge((-2866, 165), (-2845, 166)), edge((-2845, 166), (-2819, 168))]
    out, tail = edge((-2868, 169), (-3092, 144)), edge((-3092, 144), (-3160, 200))
    stub = edge((-2910, 156), (-2845, 166))
    ends = {node(-2866, 165): [-2866, 160.5], node(-2845, 166): [-2845, 162], node(-3092, 144): [-3092, 141],
            node(-3160, 200): [-3160, 197]}
    out["a"] = node(-2819, 168)
    for i, at in ends.items():
        nodes[i] = at
    inbound["pts"] = [list(p) for p in INBOUND]
    ramp[1]["pts"] = [list(EAST_RAMP[0]), list(EAST_RAMP[1])]
    ramp[2]["pts"] = [list(EAST_RAMP[1]), list(EAST_RAMP[2])]
    out["pts"] = [list(p) for p in OUTBOUND]
    tail["pts"] = [list(p) for p in OUTBOUND_END]
    stub["pts"][-1] = [-2845, 162]
    for a, b in BAZULLA[:6] + BAZULLA[6:]:
        e = edge(a, b)
        e["lf"], e["lb"] = 1, 0
    (WORLD / "road_graph.json").write_text(json.dumps(graph, separators=(",", ":"), ensure_ascii=False))


def join(graph) -> None:
    """Adds the short roads the extract is missing, at the end so edge numbers do not move."""
    for p, q, name in APPROACHES:
        a, b = (min(range(len(graph["nodes"])), key=lambda i: math.dist(graph["nodes"][i], t)) for t in (p, q))
        if any({e["a"], e["b"]} == {a, b} for e in graph["edges"]):
            continue
        graph["edges"].append({"a": a, "b": b, "pts": [graph["nodes"][a], graph["nodes"][b]], "w": 8.4,
                               "lf": 1, "lb": 1, "c": "primary", "n": name})
        (WORLD / "road_graph.json").write_text(json.dumps(graph, separators=(",", ":"), ensure_ascii=False))


ROOM_LAT, ROOM_W = 6.4, 5.0  # service road centre from the deck's centre line, and its width


def ramp_room(graph, feet, key) -> list:
    """Peters Road's service roads are mapped too close to the flyover ramps: moves them out (and
    narrows them). Returns the quads of extra asphalt along their outer edges."""
    (ax, az), (bx, bz) = feet
    length = math.dist((ax, az), (bx, bz))
    ux, uz = (bx - ax) / length, (bz - az) / length

    def frame(p):
        return (p[0] - ax) * ux + (p[1] - az) * uz, (p[0] - ax) * uz - (p[1] - az) * ux

    def moved(p):
        s, lat = frame(p)
        if not (-20 <= s <= length + 20 and 2.0 < abs(lat) < ROOM_LAT - 0.05):
            return None
        push = math.copysign(ROOM_LAT, lat) - lat
        return [round(p[0] + uz * push, 2), round(p[1] - ux * push, 2)]

    quads, changed = [], False
    for e in graph["edges"]:
        old = [list(p) for p in e["pts"]]
        new = [moved(p) or p for p in old]
        if new == old:
            continue
        changed = True
        for (a, b), (c, d) in zip(zip(old, old[1:]), zip(new, new[1:])):
            (sa, la), (sb, lb), (_, lc), (_, ld) = frame(a), frame(b), frame(c), frame(d)
            if abs(sb - sa) < 2.0 or min(abs(la), abs(lb)) < 2.0 or max(abs(la), abs(lb)) > 12.0:
                continue
            side = math.copysign(1.0, la)
            ring = []
            for p, s, now, new_lat in ((a, sa, la, lc), (b, sb, lb, ld)):
                for lat in (abs(now) + e["w"] / 2 - 0.1, max(abs(new_lat) + ROOM_W / 2, abs(now) + e["w"] / 2)):
                    ring.append([ax + ux * s + uz * side * lat, az + uz * s - ux * side * lat])
            quads.append([round(v, 2) for p in (ring[0], ring[1], ring[3], ring[2]) for v in p])
        e["pts"] = new
        e["w"] = min(e["w"], ROOM_W)
    for i, node in enumerate(graph["nodes"]):
        to = moved(node)
        if to:
            graph["nodes"][i] = to
    if changed:
        (WORLD / "road_graph.json").write_text(json.dumps(graph, separators=(",", ":"), ensure_ascii=False))
        return quads
    old_data = json.loads((WORLD / "flyovers.json").read_text())
    return old_data.get(key, {}).get("verge", [])


TWIN_LAT = 10.0  # service road centre from the middle of a pair of decks
ALWARPET_LAT = 7.0
MOOPANAR_LAT = 7.5


def twin_room(graph) -> list:
    """Cathedral Road's ground carriageways run closer than the twin decks and their walls need:
    moves them out to TWIN_LAT and narrows them. Returns the quads of extra asphalt."""
    def edge(ends):
        return next(i for i, e in enumerate(graph["edges"]) if near(e["pts"][0], ends[0]) and near(e["pts"][-1], ends[1]))

    main_ids = {edge(MUSIC_EAST), edge(MUSIC_WEST)}
    east = resample(graph["edges"][edge(MUSIC_EAST)]["pts"])
    west = resample(graph["edges"][edge(MUSIC_WEST)]["pts"])
    line = []
    for p in east:
        q = min(west, key=lambda q: math.dist(p, q))
        line.append(((p[0] + q[0]) / 2, (p[1] + q[1]) / 2))
    ids = [i for i, e in enumerate(graph["edges"]) if e.get("n") == "Music Academy Flyover" and i not in main_ids and e["w"] >= 6.0]
    return push_out(graph, line, ids, TWIN_LAT, "music")


def alwarpet_room(graph) -> list:
    """The ground roads beside the Alwarpet deck are mapped within a few metres of it: moves them
    out to ALWARPET_LAT and narrows them. Returns the quads of extra asphalt."""
    deck = [next(i for i, e in enumerate(graph["edges"]) if near(e["pts"][0], a) and near(e["pts"][-1], b)) for a, b in ALWARPET]
    line = [p for i in deck for p in graph["edges"][i]["pts"]]
    names = ("Alwarpet Flyover", "TTK Road", "Mowbrays Road", "CP Ramaswamy Road", "")
    ids = [i for i, e in enumerate(graph["edges"]) if i not in deck and e.get("n", "") in names and 6.0 <= e["w"] <= 6.6]
    return push_out(graph, line, ids, ALWARPET_LAT, "alwarpet")


def moopanar_room(graph) -> list:
    """Moves Cenotaph Road and Turnbulls Road out from under the G. K. Moopanar ramps."""
    ids = [i for i, e in enumerate(graph["edges"]) if e.get("n") in ("Cenotaph Road", "Turnbulls Road") and e["w"] <= 6.6]
    return push_out(graph, MOOPANAR_LINE, ids, MOOPANAR_LAT, "moopanar")


def thiruvika_room(graph) -> list:
    """Makes room down the middle of Royapettah High Road for the standing deck and the works."""
    ids = [i for i, e in enumerate(graph["edges"]) if e.get("n") == "Thiru Vi Ka Sundaram High Road" and e["w"] <= 6.6]
    return push_out(graph, TVK_LINE, ids, TVK_LAT, "thiruvika")


def thiruvika(graph) -> dict:
    """The standing half with its heights, the works strip and the buildings along both sides."""
    ids = [next(i for i, e in enumerate(graph["edges"]) if near(e["pts"][0], a) and near(e["pts"][-1], b)) for a, b in TVK_CLOSED]
    s, deck = 0.0, []
    for k, p in enumerate(resample(TVK_DECK)):
        if k:
            s += math.dist((deck[-1][0], deck[-1][2]), p)
        deck.append((round(p[0], 2), round(HEIGHT_M * smooth(s / RAMP_M), 3), round(p[1], 2)))
    body = [{"pts": deck, "w": 8.0, "edge": ids[0]}]
    works = [(round(x, 2), 1.0, round(z, 2)) for x, z in resample(TVK_WORKS)]
    strip = [{"pts": works, "w": 9.6, "edge": ids[2]}]
    print(f"thiruvika: {usman_road.clear_under(body + strip)} buildings removed from the middle")
    print(f"thiruvika: {usman_road.mark_bridged(body)} road triangles filed under the deck")
    print("cleared from Thiru Vi Ka:", clear_dressing(body + strip, 2.5))
    drop_booths(graph, set(ids))
    line = [(x, 0.0, z) for x, z in resample(TVK_LINE)]
    # Every old edge counts as part of the middle, so frontages are kept off the line, not off them.
    whole = [{"pts": line, "w": 8.0, "edge": i} for i in ids[:1]] + [{"pts": [], "w": 0.0, "edge": i} for i in ids[1:]]
    out = usman_road.thiruvika(graph, whole, line)
    usman_road.under_deck(graph, body + [{"pts": [], "w": 0.0, "edge": i} for i in ids[1:]])  # parks the bikes
    out["deck"] = [list(p) for p in deck]
    out["works"] = [[p[0], p[2]] for p in works]
    return out


def drop_booths(graph, shut: set) -> None:
    """A police booth at a junction that only served closed roads goes, from both files."""
    def arms(node: int) -> int:
        return sum(1 for i, e in enumerate(graph["edges"]) if i not in shut and node in (e["a"], e["b"]))

    touched = {graph["edges"][i][end] for i in shut for end in ("a", "b")}
    path = WORLD / "police_booths.json"
    data = json.loads(path.read_text())
    gone = [b for b in data["booths"] if b[4] in touched and arms(b[4]) < 3]
    if not gone:
        return
    data["booths"] = [b for b in data["booths"] if b not in gone]
    path.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False))
    for dress in (WORLD / "dress").glob("c_*.json"):
        rows = json.loads(dress.read_text())
        keep = [r for r in rows.get("booths", []) if not any(math.dist((r[0], r[1]), (b[0], b[1])) < 0.5 for b in gone)]
        if len(keep) != len(rows.get("booths", [])):
            rows["booths"] = keep
            dress.write_text(json.dumps(rows, separators=(",", ":")))
    print(f"thiruvika: {len(gone)} police booths removed")


def push_out(graph, line, ids, clear_lat, key) -> list:
    """Moves the edges `ids` to at least `clear_lat` from `line`."""
    total = sum(math.dist(a, b) for a, b in zip(line, line[1:]))

    def frame(p):
        best, s0 = None, 0.0
        for a, b in zip(line, line[1:]):
            dx, dz = b[0] - a[0], b[1] - a[1]
            length = math.hypot(dx, dz)
            if length == 0.0:
                continue
            t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (length * length)))
            d = math.dist(p, (a[0] + t * dx, a[1] + t * dz))
            if best is None or d < best[0]:
                best = (d, s0 + t * length, ((p[1] - a[1]) * dx - (p[0] - a[0]) * dz) / length, -dz / length, dx / length)
            s0 += length
        return best

    def moved(p):
        d, s, lat, nx, nz = frame(p)
        if not (5.0 < s < total - 5.0 and 2.0 < abs(lat) < clear_lat - 0.05 and d < clear_lat + 1.0):
            return None
        push = math.copysign(clear_lat, lat) - lat
        return [round(p[0] + nx * push, 2), round(p[1] + nz * push, 2)]

    quads, changed = [], False
    for i in ids:
        e = graph["edges"][i]
        old = [list(p) for p in e["pts"]]
        new = [moved(p) or p for p in old]
        if new == old:
            continue
        changed = True
        for (a, b), (c, d) in zip(zip(old, old[1:]), zip(new, new[1:])):
            if math.dist(a, b) < 2.0:
                continue
            ring = []
            for p, q in ((a, c), (b, d)):
                _d, _s, lat, nx, nz = frame(p)
                out = math.copysign(1.0, lat)
                _d2, _s2, new_lat, _x, _z = frame(q)
                for reach in (abs(lat) + e["w"] / 2 - 0.1, max(abs(new_lat) + ROOM_W / 2, abs(lat) + e["w"] / 2)):
                    ring.append([p[0] + nx * out * (reach - abs(lat)), p[1] + nz * out * (reach - abs(lat))])
            quads.append([round(v, 2) for p in (ring[0], ring[1], ring[3], ring[2]) for v in p])
        e["pts"] = new
        e["w"] = min(e["w"], ROOM_W)
    for i, node in enumerate(graph["nodes"]):
        if any(i in (graph["edges"][k]["a"], graph["edges"][k]["b"]) for k in ids):
            to = moved(node)
            if to:
                graph["nodes"][i] = to
    # Every edge ending on a moved node follows it.
    for e in graph["edges"]:
        e["pts"][0], e["pts"][-1] = graph["nodes"][e["a"]], graph["nodes"][e["b"]]
    if changed:
        (WORLD / "road_graph.json").write_text(json.dumps(graph, separators=(",", ":"), ensure_ascii=False))
        return quads
    return json.loads((WORLD / "flyovers.json").read_text()).get(key, {}).get("verge", [])


def clear_signs(edges) -> int:
    """A service road that moved can run into a street-name board: drops those."""
    path = WORLD / "street_signs.json"
    rows = json.loads(path.read_text())
    keep = [r for r in rows if not any(seg_gap(r[0], r[1], a[0], a[1], b[0], b[1]) < e["w"] / 2 + 0.3
                                       for e in edges for a, b in zip(e["pts"], e["pts"][1:]))]
    if len(keep) != len(rows):
        path.write_text(json.dumps(keep, ensure_ascii=False, separators=(",", ":")))
    return len(rows) - len(keep)


def main() -> int:
    graph = json.loads((WORLD / "road_graph.json").read_text())
    join(graph)
    reshape_bazulla(graph)
    before = [[list(p) for p in e["pts"]] for e in graph["edges"]]
    verge = ramp_room(graph, SATHYAM_FEET, "sathyam")
    roy_verge = ramp_room(graph, ROYAPETTAH_FEET, "royapettah")
    music_verge = twin_room(graph)
    alwarpet_verge = alwarpet_room(graph)
    tvk_verge = thiruvika_room(graph)
    moopanar_verge = moopanar_room(graph)
    moved = [e for e, old in zip(graph["edges"], before) if e["pts"] != old]
    print(f"{clear_signs(moved)} street boards removed from moved roads")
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
            decks.append({"flyover": fly["name"], "edge": i, "w": fly.get("w", e["w"]), "pts": rows})
    closed = []
    for a, b in USMAN_CLOSED + BAZULLA_CLOSED + TVK_CLOSED:
        found = [i for i, e in enumerate(graph["edges"]) if near(e["pts"][0], a) and near(e["pts"][-1], b)]
        if len(found) != 1:
            print(f"closed edge {a} → {b} matched {len(found)}", file=sys.stderr)
            return 1
        closed.append(found[0])
    for fly in FLYOVERS:
        mine = [d for d in decks if d["flyover"] == fly["name"]]
        wide = fly.get("footpaths", 0.0)  # dressing also clears the walkways outside the carriageway
        print(f"cleared from {fly['name']}:", clear_dressing([{**d, "w": d["w"] + wide} for d in mine], fly.get("lamps", 4.5)))
    extras = scenery(graph, [d for d in decks if d["flyover"] == "Anna Flyover"])
    usman = [d for d in decks if d["flyover"] == "Usman Road Flyover"]
    extras["usman"] = usman_road.build(graph, usman, {d["edge"] for d in usman} | set(closed))
    mahalingapuram = [d for d in decks if d["flyover"] == "Mahalingapuram Flyover"]
    extras["usman"]["under"] += usman_road.under_deck(graph, mahalingapuram)
    kodambakkam = [d for d in decks if d["flyover"] == "Kodambakkam Railway Flyover"]
    extras["rail"] = usman_road.railway(graph)
    extras["usman"]["under"] += usman_road.under_deck(graph, kodambakkam, [usman_road.RAIL_X, (-3150.0, -3122.0)])  # and a drawn junction
    extras["arcot"] = usman_road.arcot(graph, kodambakkam)
    bazulla = [d for d in decks if d["flyover"] == "Bazulla Flyover"]
    print(f"bazulla: {usman_road.clear_under(bazulla)} buildings removed from under the decks")
    extras["bazulla"] = usman_road.bazulla(graph, bazulla, set(closed))
    gopathi = [d for d in decks if d["flyover"] == "Gopathi Narayana Flyover"]
    line = usman_road.centre_line(gopathi)
    print(f"gopathi: {usman_road.clear_under(gopathi)} buildings removed from under the decks")
    print(f"gopathi: {usman_road.mark_bridged(gopathi)} road triangles filed under the bridge")
    extras["gopathi"] = usman_road.gopathi(graph, gopathi, line)
    extras["usman"]["under"] += usman_road.under_deck(graph, [{"pts": line, "w": 15.0, "edge": d["edge"]} for d in gopathi[:1]]
                                                      + [{"pts": [], "w": 0.0, "edge": d["edge"]} for d in gopathi[1:]])
    sathyam = [d for d in decks if d["flyover"] == "Sathyam Flyover"]
    print(f"sathyam: {usman_road.clear_under(sathyam)} buildings removed from under the deck")
    print(f"sathyam: {usman_road.mark_bridged(sathyam)} road triangles filed under the bridge")
    extras["sathyam"] = usman_road.sathyam(graph, sathyam)
    extras["sathyam"]["verge"] = verge
    extras["usman"]["under"] += usman_road.under_deck(graph, sathyam)
    royapettah = [d for d in decks if d["flyover"] == "Royapettah Flyover"]
    print(f"royapettah: {usman_road.clear_under(royapettah)} buildings removed from under the deck")
    print(f"royapettah: {usman_road.mark_bridged(royapettah)} road triangles filed under the bridge")
    extras["royapettah"] = usman_road.royapettah(graph, royapettah)
    extras["royapettah"]["verge"] = roy_verge
    extras["usman"]["under"] += usman_road.under_deck(graph, royapettah)
    music = [d for d in decks if d["flyover"] == "Music Academy Flyover"]
    line = usman_road.centre_line(music)
    print(f"music: {usman_road.clear_under(music)} buildings removed from under the decks")
    print(f"music: {usman_road.mark_bridged(music)} road triangles filed under the bridge")
    extras["music"] = usman_road.music(graph, music, line)
    extras["music"]["verge"] = music_verge
    extras["usman"]["under"] += usman_road.under_deck(graph, [{"pts": line, "w": 14.0, "edge": music[0]["edge"]},
                                                              {"pts": [], "w": 0.0, "edge": music[1]["edge"]}])
    ttk = [d for d in decks if d["flyover"] == "Alwarpet Flyover"]
    line = [p for d in ttk for p in d["pts"]]
    print(f"alwarpet: {usman_road.clear_under(ttk)} buildings removed from under the deck")
    print(f"alwarpet: {usman_road.mark_bridged(ttk)} road triangles filed under the bridge")
    extras["alwarpet"] = usman_road.alwarpet(graph, ttk, line)
    extras["alwarpet"]["verge"] = alwarpet_verge
    strip = usman_road.under_deck(graph, [{"pts": line, "w": 9.0, "edge": ttk[0]["edge"]}]
                                  + [{"pts": [], "w": 0.0, "edge": d["edge"]} for d in ttk[1:]])
    extras["usman"]["under"] += strip
    # Orange traffic barriers along the west side of the strip under the deck.
    extras["alwarpet"]["barriers"] = [[round(x - uz * w, 2), round(z + ux * w, 2), ux, uz] for x, z, ux, uz, _l, w in strip if w > 0]
    gkm = [d for d in decks if d["flyover"] == "G.K. Moopanar Flyover"]
    line = sorted({tuple(p) for d in gkm for p in d["pts"]}, key=lambda p: p[2])  # north to south
    print(f"moopanar: {usman_road.clear_under(gkm)} buildings removed from under the deck")
    print(f"moopanar: {usman_road.mark_bridged(gkm)} road triangles filed under the bridge")
    print("cleared from Moopanar:", clear_dressing(gkm, 2.5))
    extras["moopanar"] = usman_road.moopanar(graph, gkm, line)
    extras["moopanar"]["verge"] = moopanar_verge
    # The planted strip under the high deck, left open where Chamiers Road crosses.
    extras["moopanar"]["median"] = [[x, z] for x, z in resample([(p[0], p[2]) for p in line if p[1] > 3.0])[::2]
                                    if not 2130.0 < z < 2180.0]
    extras["moopanar"]["kiosk"] = [-1439.6, 2128.0]
    extras["moopanar"]["pillar"] = [-1431.4, 1936.0, -0.07, 1.0]
    extras["thiruvika"] = thiruvika(graph)
    extras["thiruvika"]["verge"] = tvk_verge
    extras["rail"]["walls"], extras["rail"]["masts"] = usman_road.railway_walls(graph, extras["rail"]["tracks"], decks)
    extras["closed"] = closed
    extras.update({"_note": "made by tools/osm/build_flyover.py", "decks": decks})
    (WORLD / "flyovers.json").write_text(json.dumps(extras, separators=(",", ":")) + "\n")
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
