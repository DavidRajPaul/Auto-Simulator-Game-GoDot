#!/usr/bin/env python3
"""Gives the Tripo characters a mouth that opens, for lip sync (owner, Dec 28).

The Tripo meshes have closed, painted lips and no jaw bone. This cuts each mesh along the lip line,
puts a dark mouth and a row of upper teeth just behind it, and writes two morph targets:
"open" (lower lip and chin drop) and "round" (corners pull in). `LipSync.gd` drives them.

Rest pose is unchanged: with both weights at 0 the lips meet exactly and the inside is hidden.
The mouth and teeth borrow a dark and a light texel from the model's own texture, so there is no
new texture, material or draw call.

    python3 tools/assets/add_mouth.py              # every model in MOUTHS
    python3 tools/assets/add_mouth.py <glb> ...    # only these

Safe to re-run: a model that already has the morph targets is skipped. For a new character add one
MOUTHS row: lip line centre (x, y) and half width in mesh units, plus how far the corners rise.
"""
from __future__ import annotations

import io
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from add_mixamo_clips import write_glb  # noqa: E402
from gltf_rig import Gltf  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
P = "assets/models/people/"
# path: (centre x, lip line y, half width, corner rise)
MOUTHS = {
    "assets/models/police/traffic_constable.glb": (-0.0026, 1.5147, 0.028, 0.0),
    "assets/models/police/traffic_woman.glb": (-0.0040, 1.4310, 0.0265, 0.0016),
    "assets/models/police/khaki_woman.glb": (-0.0050, 1.4162, 0.0250, 0.0010),
    "assets/models/police/singappen_woman.glb": (-0.0040, 1.4685, 0.0275, 0.0016),
    P + "man_check_blue.glb": (-0.0014, 1.5351, 0.028, 0.0),
    P + "man_elder_green.glb": (-0.0014, 1.4740, 0.027, 0.0),
    P + "man_clean_maroon.glb": (-0.0019, 1.5619, 0.0285, 0.0),
    P + "quest/paati.glb": (0.0174, 0.8749, 0.0175, 0.0),
    P + "quest/musician.glb": (0.0000, 0.8627, 0.0155, 0.0010),
    P + "quest/student.glb": (0.0150, 0.8644, 0.0150, 0.0012),
    P + "quest/job_seeker.glb": (-0.0005, 0.8620, 0.0155, 0.0012),
    P + "woman_saree_mustard.glb": (-0.0077, 1.3903, 0.0240, 0.0004),
    P + "woman_saree_teal.glb": (-0.0077, 1.3903, 0.0240, 0.0004),
    P + "woman_saree_rose.glb": (-0.0077, 1.3903, 0.0240, 0.0004),
    P + "woman_saree_violet_check.glb": (-0.0078, 1.3220, 0.0270, 0.0012),
    P + "woman_saree_blue_check.glb": (-0.0078, 1.3220, 0.0270, 0.0012),
    P + "woman_saree_red_check.glb": (-0.0078, 1.3220, 0.0270, 0.0012),
}

# School children (add_school_children.py): one mouth per source, scaled to each variation's height.
for _id, _h, _w in (("sky", 1.45, 1.0), ("white", 1.50, 1.0), ("cream", 1.41, 1.06), ("yellow", 1.47, 0.93)):
    MOUTHS[P + f"school_boy_{_id}.glb"] = (-0.009 * _h / 1.45, 1.253 * _h / 1.45, 0.027 * _w, 0.004)
for _id, _h, _w in (("red", 1.45, 1.0), ("green", 1.49, 1.0), ("blue", 1.40, 1.06), ("mustard", 1.47, 0.93)):
    MOUTHS[P + f"school_girl_{_id}.glb"] = (-0.003 * _h / 1.45, 1.257 * _h / 1.45, 0.029 * _w, 0.004)
for _id, _h, _w in (("mustard", 1.45, 1.0), ("teal", 1.50, 1.0), ("red", 1.41, 1.06), ("blue", 1.47, 0.93)):
    MOUTHS[P + f"casual_boy_{_id}.glb"] = (-0.002 * _h / 1.45, 1.243 * _h / 1.45, 0.028 * _w, 0.004)
for _id, _h, _w in (("yellow", 1.45, 1.0), ("pink", 1.49, 1.0), ("green", 1.40, 1.06), ("sky", 1.47, 0.93)):
    MOUTHS[P + f"casual_girl_{_id}.glb"] = (-0.002 * _h / 1.45, 1.257 * _h / 1.45, 0.027 * _w, 0.004)
# Street people (add_street_people.py): one mouth per source, scaled to each variation.
for _ids, _x, _y, _src, _half, _hs, _ws in (
        ("old_man_veshti", -0.004, 1.465, 1.65, 0.028, (1.65, 1.60, 1.69), (1.0, 1.06, 0.94)),
        ("young_man", -0.008, 1.507, 1.72, 0.028, (1.72, 1.67, 1.78), (1.0, 1.06, 0.94)),
        ("man_casual", -0.012, 1.483, 1.70, 0.030, (1.70, 1.65, 1.75), (1.0, 1.06, 0.94)),
        ("man_lungi", -0.004, 1.482, 1.70, 0.030, (1.70, 1.66, 1.74), (1.0, 1.06, 0.94)),
        ("girl_churidar", -0.008, 1.383, 1.60, 0.026, (1.60, 1.55, 1.64), (1.0, 1.06, 0.94)),
        ("woman_coat", -0.004, 1.400, 1.60, 0.022, (1.60, 1.55, 1.64), (1.0, 1.06, 0.94)),
        ("girl_pavadai", -0.004, 1.078, 1.32, 0.025, (1.32, 1.28, 1.37), (1.0, 1.06, 0.94))):
    for _n, (_h, _w) in enumerate(zip(_hs, _ws)):
        _id = _ids if _n == 0 else f"{_ids}_{_n + 1}"
        MOUTHS[P + _id + ".glb"] = (_x * _h / _src, _y * _h / _src, _half * _w, 0.001)
MOUTHS[P + "quest/meena.glb"] = (-0.008, 1.383, 0.026, 0.001)
# Male police officers (add_police_officers.py): one mouth per source, scaled to each variation.
for _src, _x, _y in (("cap", -0.005, 1.538), ("bare", -0.006, 1.520)):
    for _sfx, _h, _w in (("", 1.0, 1.0), ("_2", 0.97, 1.06), ("_3", 1.03, 0.94)):
        MOUTHS[f"assets/models/police/officer_{_src}{_sfx}.glb"] = (_x * _h, _y * _h, 0.025 * _w, 0.001)
TARGETS = ["open", "round"]
DTYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read(g: Gltf, i: int) -> np.ndarray:
    """An accessor in its stored type (Gltf.accessor converts; here the types must survive)."""
    a = g.j["accessors"][i]
    v = g.j["bufferViews"][a["bufferView"]]
    dt, n = DTYPES[a["componentType"]], WIDTHS[a["type"]]
    start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = v.get("byteStride", dt().itemsize * n)
    if stride == dt().itemsize * n:
        return np.frombuffer(g.glb_bin, dt, a["count"] * n, start).reshape(a["count"], n).copy()
    return np.array([np.frombuffer(g.glb_bin, dt, n, start + k * stride) for k in range(a["count"])])


class Mesh:
    """Vertex attributes as growable lists, so cuts can add vertices."""

    def __init__(self, attrs: dict):
        self.attrs = {k: list(v) for k, v in attrs.items()}
        self.side = [0] * len(self.attrs["POSITION"])  # +1 upper lip, -1 lower lip, 0 by height
        self.parent = {}  # new vertex -> (end, end, t) of the edge it sits on
        self.pinned = set()  # new vertices on an edge a neighbour did not split: they must stay on it

    def pos(self, i):
        return self.attrs["POSITION"][i]

    def mix(self, a: int, b: int, t: float, side: int = 0) -> int:
        for k, values in self.attrs.items():
            if k in ("JOINTS_0", "WEIGHTS_0"):
                values.append(values[a if t < 0.5 else b].copy())
                continue
            v = values[a] * (1.0 - t) + values[b] * t
            if k == "NORMAL":
                v = v / max(np.linalg.norm(v), 1e-9)
            values.append(v.astype(values[a].dtype))
        self.side.append(side)
        self.parent[len(self.side) - 1] = (a, b, t)
        return len(self.side) - 1

    def pin(self, made: dict, whole: list) -> None:
        edges = {(min(a, b), max(a, b)) for t in whole for a, b in zip(t, t[1:] + t[:1])}
        self.pinned.update(i for key, i in made.items() if key[:2] in edges)

    def add(self, like: int, pos, uv, nrm=(0.0, 0.0, 1.0)) -> int:
        i = self.mix(like, like, 0.0)
        self.attrs["POSITION"][i] = np.array(pos, np.float32)
        self.attrs["NORMAL"][i] = np.array(nrm, np.float32)
        self.attrs["TEXCOORD_0"][i] = np.array(uv, np.float32)
        return i


def subdivide(mesh: Mesh, tris: list, inside, times: int = 2) -> list:
    """Splits the triangles round the mouth into four. New points on the border stay on the old edge
    and never move, so no gap can open there."""
    for _ in range(times):
        out, cache, whole = [], {}, []

        def mid(a, b):
            key = (min(a, b), max(a, b))
            if key not in cache:
                cache[key] = mesh.mix(key[0], key[1], 0.5)
            return cache[key]

        for t in tris:
            if not inside(t):
                out.append(t)
                whole.append(t)
                continue
            a, b, c = t
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            out += [(a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)]
        mesh.pin(cache, whole)
        tris = out
    return tris


def cut(mesh: Mesh, tris: list, level, near) -> list:
    """Cuts along the lip line. Points on the line are doubled: one for each lip."""
    out, cache, whole = [], {}, []

    def on_line(a, b, side):
        key = (min(a, b), max(a, b), side)
        if key not in cache:
            a0, b0 = key[0], key[1]
            la, lb = level(mesh.pos(a0)), level(mesh.pos(b0))
            cache[key] = mesh.mix(a0, b0, la / (la - lb), side)
        return cache[key]

    for t in tris:
        lv = [level(mesh.pos(i)) for i in t]
        if not near(t) or all(v >= 0 for v in lv) or all(v < 0 for v in lv):
            out.append(t)
            whole.append(t)
            continue
        # Turn the triangle so that corner 0 is alone on its side.
        ups = [v >= 0 for v in lv]
        lone = ups.index(True) if sum(ups) == 1 else ups.index(False)
        a, b, c = t[lone], t[(lone + 1) % 3], t[(lone + 2) % 3]
        s = 1 if ups[lone] else -1
        out.append((a, on_line(a, b, s), on_line(a, c, s)))
        ab, ac = on_line(a, b, -s), on_line(a, c, -s)
        out += [(ab, b, c), (ab, c, ac)]
    mesh.pin(cache, whole)
    return out


def smooth(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def swatches(picture: Image.Image, uvs: np.ndarray, faces: np.ndarray) -> tuple:
    """Paints a dark square and a tooth-coloured square into unused parts of the texture and returns
    their UVs, so the mouth looks the same on every character whatever its clothes."""
    picture = picture.convert("RGB")
    w, h = picture.size
    used = Image.new("1", (w, h), 0)
    draw = ImageDraw.Draw(used)
    for tri in faces:
        draw.polygon([(float(uvs[i][0]) * w, float(uvs[i][1]) * h) for i in tri], fill=1, outline=1)
    taken = np.array(used, bool)
    at = []
    for colour in ((34, 12, 14), (214, 205, 188)):
        found = None
        for size in (32, 24, 16, 12, 8):
            for y in range(h - size, -1, -size):
                for x in range(w - size, -1, -size):
                    if not taken[y:y + size, x:x + size].any():
                        found = (x, y, size)
                        break
                if found:
                    break
            if found:
                break
        if not found:
            raise SystemExit("no free corner in the texture for the mouth colours")
        x, y, size = found
        picture.paste(colour, (x, y, x + size, y + size))
        taken[y:y + size, x:x + size] = True
        at.append(((x + size / 2) / w, (y + size / 2) / h))
    return picture, at[0], at[1]


def build(path: Path, spec) -> bool:
    cx, cy, hw, rise = spec
    g = Gltf(path)
    doc = g.j
    node = next(n for n in doc["nodes"] if "mesh" in n)
    gmesh = doc["meshes"][node["mesh"]]
    if "open" in gmesh.get("extras", {}).get("targetNames", []):
        return False
    prim = gmesh["primitives"][0]
    names = dict(prim["attributes"])
    mesh = Mesh({k: read(g, i) for k, i in names.items()})
    tris = [tuple(int(i) for i in t) for t in read(g, prim["indices"]).reshape(-1, 3)]

    def line_y(x):
        return cy + rise * min(((x - cx) / hw) ** 2, 1.0)

    # The face's surface height (z) across the mouth, to keep the inside just behind it.
    pos0 = np.array(mesh.attrs["POSITION"], float)
    face = np.array(tris)

    def surface(x, y):
        a, b, c = pos0[face[:, 0]], pos0[face[:, 1]], pos0[face[:, 2]]
        den = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1])
        ok = np.abs(den) > 1e-12
        den = np.where(ok, den, 1.0)
        l1 = ((b[:, 1] - c[:, 1]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (y - c[:, 1])) / den
        l2 = ((c[:, 1] - a[:, 1]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (y - c[:, 1])) / den
        l3 = 1.0 - l1 - l2
        hit = ok & (l1 >= -1e-6) & (l2 >= -1e-6) & (l3 >= -1e-6)
        if not hit.any():
            raise SystemExit(f"{path.name}: no face at the mouth ({x:.3f}, {y:.3f}); check its MOUTHS row")
        return float((l1 * a[:, 2] + l2 * b[:, 2] + l3 * c[:, 2])[hit].max())

    front = surface(cx, line_y(cx))
    depth = front - hw * 1.3  # nothing behind this (neck, hair) ever moves
    chin = hw * 1.6

    def within(t, wide, up, down):
        p = np.array([mesh.pos(i) for i in t], float)
        return (p[:, 2].max() > depth and p[:, 0].max() > cx - hw * wide and p[:, 0].min() < cx + hw * wide
                and p[:, 1].max() > cy - hw * down and p[:, 1].min() < cy + rise + hw * up)

    def coarse(t):
        p = np.array([mesh.pos(i) for i in t], float)
        return max(np.linalg.norm(p[i] - p[i - 1]) for i in range(3)) > hw * 0.3

    # Only triangles too big to bend smoothly are split: the dense Tripo faces barely grow.
    tris = subdivide(mesh, tris, lambda t: within(t, 1.3, 0.5, 0.9) and coarse(t))
    tris = cut(mesh, tris, lambda p: float(p[1]) - line_y(float(p[0])),
               lambda t: within(t, 1.05, 0.5, 0.5) and all(mesh.pos(i)[2] > depth for i in t))

    # Dark mouth and upper teeth, tucked behind the lips.
    pos_now = np.array(mesh.attrs["POSITION"], float)
    near = np.argmin(((pos_now - (cx, line_y(cx), front)) ** 2).sum(1))
    image_i = doc["textures"][doc["materials"][prim["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
    image = doc["images"][image_i["source"]]
    if "uri" in image:
        picture = Image.open(path.parent / image["uri"])
    else:
        view = doc["bufferViews"][image["bufferView"]]
        start = view.get("byteOffset", 0)
        picture = Image.open(io.BytesIO(g.glb_bin[start:start + view["byteLength"]]))
    kind = picture.format or "PNG"
    picture, dark, light = swatches(picture, np.array(mesh.attrs["TEXCOORD_0"], float), np.array(tris))
    painted = io.BytesIO()
    picture.save(painted, kind, **({"quality": 92} if kind == "JPEG" else {}))
    cols = 9

    def strip(x_half, top, bottom, back, uv):
        rows = []
        for k in range(cols):
            x = cx + hw * x_half * (k / (cols - 1) * 2.0 - 1.0)
            y = line_y(x)
            z = surface(x, y) - hw * back
            fall = max(0.0, 1.0 - ((x - cx) / (hw * x_half)) ** 2) ** 0.5
            low = y - hw * bottom * fall
            # A receding chin (small faces) must not let the dark inside poke out below the lips.
            rows.append((mesh.add(near, (x, y + hw * top * fall, z), uv),
                         mesh.add(near, (x, low, min(z, surface(x, low) - hw * 0.12)), uv)))
        for (a, b), (c, d) in zip(rows, rows[1:]):
            tris.extend([(a, b, d), (a, d, c)])
        return [i for pair in rows for i in pair]

    inside = set(strip(0.96, 0.06, 0.55, 0.34, dark))
    inside |= set(strip(0.62, 0.05, 0.13, 0.22, light))

    # Morph targets.
    pos = np.array(mesh.attrs["POSITION"], np.float32)
    opened = np.zeros_like(pos)
    rounded = np.zeros_like(pos)
    amp = hw * 0.34
    for i, p in enumerate(pos):
        x, y, z = (float(v) for v in p)
        if i in inside or z <= depth:
            continue
        dx = (x - cx) / hw
        below = line_y(x) - y
        lower = mesh.side[i] < 0 or (mesh.side[i] == 0 and below > 0.0)
        fx = max(0.0, 1.0 - dx * dx) ** 0.75
        fz = float(smooth((z - depth) / (hw * 0.5)))
        if lower and fx > 0.0:
            fy = 1.0 - float(smooth((below - hw * 0.45) / (chin - hw * 0.45)))
            opened[i] = (0.0, -amp * fx * fy * fz, -amp * 0.15 * fx * fy * fz)
        elif not lower and fx > 0.0:
            fy = 1.0 - float(smooth(-below / (hw * 0.45)))
            opened[i] = (0.0, amp * 0.12 * fx * fy * fz, 0.0)
        side = max(0.0, 1.0 - (below / (hw * 0.7)) ** 2) * max(0.0, 1.0 - (dx / 1.5) ** 2) * fz
        rounded[i] = (-(x - cx) * 0.28 * side, 0.0, amp * 0.18 * side * max(0.0, 1.0 - dx * dx))

    for i in sorted(mesh.pinned):
        a, b, t = mesh.parent[i]
        for d in (opened, rounded):
            d[i] = d[a] * (1.0 - t) + d[b] * t

    # Rebuild the buffer from only what is still used.
    binary = bytearray()
    views, accessors, moved, view_moved = [], [], {}, {}

    def put(data: bytes, target=None) -> int:
        while len(binary) % 4:
            binary.append(0)
        v = {"buffer": 0, "byteOffset": len(binary), "byteLength": len(data)}
        if target:
            v["target"] = target
        binary.extend(data)
        views.append(v)
        return len(views) - 1

    def add(arr: np.ndarray, ctype: int, typ: str, target=None, minmax=False, normalized=False) -> int:
        arr = np.ascontiguousarray(arr, DTYPES[ctype])
        acc = {"bufferView": put(arr.tobytes(), target), "componentType": ctype, "count": len(arr), "type": typ}
        if minmax:
            flat = arr.reshape(len(arr), -1)
            acc["min"], acc["max"] = flat.min(0).tolist(), flat.max(0).tolist()
        if normalized:
            acc["normalized"] = True
        accessors.append(acc)
        return len(accessors) - 1

    def keep(i: int) -> int:
        if i not in moved:
            old = doc["accessors"][i]
            moved[i] = add(read(g, i), old["componentType"], old["type"], None, "min" in old,
                           old.get("normalized", False))
        return moved[i]

    attrs = {}
    for k, i in names.items():
        old = doc["accessors"][i]
        attrs[k] = add(np.array(mesh.attrs[k]), old["componentType"], old["type"], 34962, k == "POSITION",
                       old.get("normalized", False))
    indices = add(np.array(tris, np.uint32).reshape(-1, 1), 5125, "SCALAR", 34963)
    targets = [{"POSITION": add(d, 5126, "VEC3", 34962, True)} for d in (opened, rounded)]
    for skin in doc.get("skins", []):
        if "inverseBindMatrices" in skin:
            skin["inverseBindMatrices"] = keep(skin["inverseBindMatrices"])
    for anim in doc.get("animations", []):
        for s in anim["samplers"]:
            s["input"], s["output"] = keep(s["input"]), keep(s["output"])
    for im in doc.get("images", []):
        if "bufferView" in im:
            i = im["bufferView"]
            if im is image:
                im["bufferView"] = put(painted.getvalue())
                continue
            if i not in view_moved:
                v = doc["bufferViews"][i]
                start = v.get("byteOffset", 0)
                view_moved[i] = put(g.glb_bin[start:start + v["byteLength"]])
            im["bufferView"] = view_moved[i]
    if "uri" in image:
        (path.parent / image["uri"]).write_bytes(painted.getvalue())
    prim.update({"attributes": attrs, "indices": indices, "targets": targets})
    gmesh["extras"] = dict(gmesh.get("extras", {}), targetNames=TARGETS)
    gmesh["weights"] = [0.0, 0.0]
    doc["bufferViews"], doc["accessors"] = views, accessors
    doc["buffers"] = [{"byteLength": len(binary)}]
    write_glb(path, doc, bytes(binary))
    print(f"OK   {path.name}: {len(tris)} tris, mouth {hw * 2:.3f} wide")
    return True


def main(args: list) -> int:
    for rel, spec in MOUTHS.items():
        path = ROOT / rel
        if args and not any(Path(a).resolve() == path for a in args):
            continue
        if not path.exists():
            print("skip", rel, "(missing)")
        elif not build(path, spec):
            print("kept", path.name, "(already has a mouth)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
