"""The elevated MRTS line through Mylapore (Dec 29 2026, owner: "the elevated track matches
exactly what is there" and it must not ram into buildings or break the map).

Reads the two OSM MRTS tracks, takes their centre line from above the Mundakakanniamman Koil
approach to past Mandaveli, stands piers only where nothing is (buildings, carriageways, poles,
trees, stalls, parked vehicles, signals) and lowers the few buildings under the deck that would
poke into it. Writes data/world/viaduct.json. Run from the repo root; safe to run again.
"""
import glob
import gzip
import json
import math

LAT0, LON0 = 13.049, 80.259
SOFFIT_M = 13.0       # underside of the deck
BUILDING_CAP_M = 10.5 # tallest a building under the deck may stand (roof tanks add ~2 m)
HALF_W = 4.7          # deck half width
STATION_HALF_W = 8.5
STATION_LEN = 130.0
TRACKS = ((549727227, 549727229, 549727231), (549727260, 549727259, 549727258))
STATIONS = [("MUNDAKAKANNIAMMAN KOIL", "முண்டகக்கண்ணியம்மன் கோயில்", 13.040459, 80.269918),
            ("THIRUMAYILAI", "திருமயிலை", 13.034587, 80.266768),
            ("MANDAVELI", "மந்தைவெளி", 13.027774, 80.260438)]


def xz(lat, lon):
    return ((lon - LON0) * 111320 * math.cos(math.radians(LAT0)), -(lat - LAT0) * 110540)


def seg_dist(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz or 1.0)))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dz)


def inside(p, poly):
    c = False
    for a, b in zip(poly, poly[1:] + poly[:1]):
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
    return c


def poly_dist(p, poly):
    if inside(p, poly):
        return 0.0
    return min(seg_dist(p, a, b) for a, b in zip(poly, poly[1:] + poly[:1]))


def resample(line, step):
    out, carry = [line[0]], 0.0
    for a, b in zip(line, line[1:]):
        length = math.dist(a, b)
        d = step - carry
        while d <= length:
            out.append((a[0] + (b[0] - a[0]) * d / length, a[1] + (b[1] - a[1]) * d / length))
            d += step
        carry = (carry + length) % step
    out.append(line[-1])
    return out


def centre_line():
    osm = json.load(gzip.open("data/osm/chennai_mvp.osm.json.gz"))
    ways = {e["id"]: [xz(q["lat"], q["lon"]) for q in e["geometry"]] for e in osm["elements"] if e.get("tags", {}).get("name") == "MRTS"}
    lines = [resample([p for n, i in enumerate(ids) for p in ways[i][0 if n == 0 else 1:]], 2.0) for ids in TRACKS]
    mid = []
    for p in resample(lines[0], 6.0):
        q = min(lines[1], key=lambda r: math.dist(p, r))
        mid.append(((p[0] + q[0]) * 0.5, (p[1] + q[1]) * 0.5))
    for _ in range(12):  # smooth: trains must not twitch
        mid = [mid[0]] + [((a[0] + 2 * b[0] + c[0]) / 4, (a[1] + 2 * b[1] + c[1]) / 4) for a, b, c in zip(mid, mid[1:], mid[2:])] + [mid[-1]]
    return mid


def main():
    path = centre_line()
    (ax, az), (bx, bz) = path[-3], path[-1]  # run on so the whole of Mandaveli station fits
    d = math.hypot(bx - ax, bz - az)
    path += [(bx + (bx - ax) / d * k, bz + (bz - az) / d * k) for k in range(6, 85, 6)]
    dense = resample(path, 2.0)
    box = (min(p[0] for p in path) - 60, min(p[1] for p in path) - 60, max(p[0] for p in path) + 60, max(p[1] for p in path) + 60)
    near = lambda p: box[0] < p[0] < box[2] and box[1] < p[1] < box[3]

    stations = []
    for name, tamil, lat, lon in STATIONS:
        p = xz(lat, lon)
        i = min(range(len(dense)), key=lambda k: math.dist(p, dense[k]))
        stations.append({"name": name, "tamil": tamil, "s": round(i * 2.0, 1)})

    buildings, lowered = [], 0
    for f in sorted(glob.glob("data/world/chunks/*.json")):
        text = open(f, encoding="utf-8").read()
        chunk = json.loads(text)
        changed = False
        for b in chunk.get("blds", []):
            poly = list(zip(b["p"][::2], b["p"][1::2]))
            if not any(near(q) for q in poly):
                continue
            buildings.append(poly)
            cx = sum(q[0] for q in poly) / len(poly)
            cz = sum(q[1] for q in poly) / len(poly)
            reach = max(math.dist((cx, cz), q) for q in poly)
            for k, p in enumerate(dense):
                half = STATION_HALF_W if any(abs(k * 2.0 - s["s"]) < STATION_LEN / 2 for s in stations) else HALF_W
                if math.dist((cx, cz), p) < reach + half and poly_dist(p, poly) < half + 0.5:
                    if b["h"] > BUILDING_CAP_M:
                        b["h"] = BUILDING_CAP_M
                        lowered += 1
                        changed = True
                    break
        if changed:
            open(f, "w", encoding="utf-8").write(json.dumps(chunk, separators=(",", ":"), ensure_ascii=False))

    graph = json.load(open("data/world/road_graph.json"))
    roads = []
    for e in graph["edges"]:
        pts = e["pts"]
        line = [(q[0], q[-1]) for q in pts] if isinstance(pts[0], list) else list(zip(pts[::3], pts[2::3]))
        if any(near(q) for q in line):
            roads.append((line, float(e["w"])))
    things = []
    for f in glob.glob("data/world/dress/*.json"):
        dress = json.load(open(f))
        for kind in ("poles", "trees", "parking", "stalls", "barricades", "lamps"):
            raw = dress.get(kind, [])
            raw = json.loads(raw) if isinstance(raw, str) else raw
            things += [(q[0], q[1]) for q in raw if near(q)]
    things += [(q[0], q[1]) for q in (lambda s: [p for v in s.values() if isinstance(v, list) for p in v if isinstance(p, list)])(json.load(open("data/world/signal_posts.json"))) if len(q) > 1 and isinstance(q[0], float) and near(q)]
    things += [(p["x"], p["z"]) for p in json.load(open("data/world/city_props.json"))["props"] if near((p["x"], p["z"]))]

    def clearance(p, in_station):
        c = min((seg_dist(p, a, b) - w / 2 - 1.2 for line, w in roads for a, b in zip(line, line[1:]) if abs(a[0] - p[0]) < 200 and abs(a[1] - p[1]) < 200), default=9.0)
        c = min(c, min((math.dist(p, q) - 1.8 for q in things), default=9.0))
        for poly in ([] if in_station else buildings):  # the station buildings stand round their piers
            if min(q[0] for q in poly) - 3 < p[0] < max(q[0] for q in poly) + 3 and min(q[1] for q in poly) - 3 < p[1] < max(q[1] for q in poly) + 3:
                c = min(c, poly_dist(p, poly) - 1.1)
        return c

    def at(s):
        i = min(int(s // 2.0), len(dense) - 2)
        a, b = dense[i], dense[i + 1]
        d = math.dist(a, b) or 1.0
        return a, ((b[0] - a[0]) / d, (b[1] - a[1]) / d)

    length = (len(dense) - 1) * 2.0
    piers, s, last, longest = [], 4.0, 4.0, 0.0
    while s < length - 2.0:
        best = None
        for step in (26, 24, 28, 22, 30, 20, 32, 34, 36, 38, 40, 18, 16, 14, 42, 44):
            p, d = at(min(s + step, length - 2.0))
            for off in (0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0):  # pier under the deck, a little aside if need be
                q = (p[0] - d[1] * off, p[1] + d[0] * off)
                if clearance(q, any(abs(min(s + step, length - 2.0) - t["s"]) < STATION_LEN / 2 for t in stations)) >= 0.0:
                    best = (step, q, d)
                    break
            if best:
                break
        if best is None:
            s += 4.0  # nothing clear here: the span runs on
            continue
        s += best[0]
        if s - last > 45.0:
            print(f"  long span {s - last:.0f} m ending at s={s:.0f} {best[1]}")
        longest, last = max(longest, s - last), s
        piers.append([round(best[1][0], 2), round(best[1][1], 2), round(math.atan2(best[2][0], best[2][1]), 3)])

    out = {"_note": "tools/osm/build_viaduct.py (OpenStreetMap, ODbL)", "soffit": SOFFIT_M, "half_w": HALF_W,
           "station_half_w": STATION_HALF_W, "station_len": STATION_LEN,
           "path": [[round(p[0], 2), round(p[1], 2)] for p in path], "piers": piers, "stations": stations}
    json.dump(out, open("data/world/viaduct.json", "w"), separators=(",", ":"), ensure_ascii=False)
    print(f"length {length:.0f} m, {len(piers)} piers, longest span {longest:.0f} m, {lowered} buildings lowered to {BUILDING_CAP_M} m")
    print("stations", [(s["name"], s["s"]) for s in stations])


if __name__ == "__main__":
    main()
