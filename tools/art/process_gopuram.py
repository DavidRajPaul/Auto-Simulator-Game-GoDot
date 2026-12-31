"""Parthasarathy gopuram: the owner's Tripo model made game-sized, and its two placements.

In:  assets_src/models/gopuram_parthasarathy_src.glb (7.7k triangles, 2K colour, height 1).
Out: assets/models/landmarks/parthasarathy_gopuram.glb (metres, 1024 colour) and two entries in
data/world/landmark_models.json: the east tower and a 0.7 copy on the west (one model, one texture).
The source picture was made from Francisco Anzola's photo (CC BY 3.0): see assets/README.md.
"""
from __future__ import annotations

import io
import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets_src" / "models" / "gopuram_parthasarathy_src.glb"
OUT = ROOT / "assets" / "models" / "landmarks" / "parthasarathy_gopuram.glb"
PLACEMENTS = ROOT / "data" / "world" / "landmark_models.json"

WIDTH, HEIGHT, DEPTH = 12.5, 19.0, 8.4  # metres for the east tower
TEXTURE = 1024
# id suffix, world x, world z, uniform scale, yaw. The model's door is on +z: each one faces its street.
PLACES = (("east", 1942.0, -550.0, 1.0, math.pi / 2), ("west", 1826.0, -552.0, 0.7, -math.pi / 2))
TYPES = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}
SIZES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}


def read(path: Path):
    data = path.read_bytes()
    n = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + n]), data[20 + n + 8:]


def view(doc, blob: bytes, i: int) -> bytes:
    v = doc["bufferViews"][i]
    return blob[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]


def accessor(doc, blob: bytes, i: int) -> np.ndarray:
    a = doc["accessors"][i]
    n = SIZES[a["type"]]
    arr = np.frombuffer(view(doc, blob, a["bufferView"]), TYPES[a["componentType"]], a["count"] * n, a.get("byteOffset", 0))
    return arr.reshape(-1, n) if n > 1 else arr


def write(path: Path, pos, nor, uv, idx, jpeg: bytes) -> None:
    chunks = [pos.astype(np.float32).tobytes(), nor.astype(np.float32).tobytes(), uv.astype(np.float32).tobytes(),
              idx.astype(np.uint32).tobytes(), jpeg]
    views, blob = [], b""
    for i, c in enumerate(chunks):
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(c), **({"target": 34963 if i == 3 else 34962} if i < 4 else {})})
        blob += c + b"\0" * (-len(c) % 4)
    doc = {
        "asset": {"version": "2.0", "generator": "tools/art/process_gopuram.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "gopuram"}],
        "meshes": [{"name": "gopuram", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
        "materials": [{"name": "gopuram", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.9}}],
        "textures": [{"source": 0}], "images": [{"bufferView": 4, "mimeType": "image/jpeg", "name": "colour"}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(pos), "type": "VEC3", "min": pos.min(0).tolist(), "max": pos.max(0).tolist()},
            {"bufferView": 1, "componentType": 5126, "count": len(nor), "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": len(uv), "type": "VEC2"},
            {"bufferView": 3, "componentType": 5125, "count": len(idx), "type": "SCALAR"},
        ],
        "bufferViews": views, "buffers": [{"byteLength": len(blob)}],
    }
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob)) + struct.pack("<I4s", len(js), b"JSON") + js
                     + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def main() -> None:
    doc, blob = read(SRC)
    prim = doc["meshes"][0]["primitives"][0]
    pos = accessor(doc, blob, prim["attributes"]["POSITION"]).astype(np.float64)
    nor = accessor(doc, blob, prim["attributes"]["NORMAL"]).astype(np.float64)
    uv = accessor(doc, blob, prim["attributes"]["TEXCOORD_0"])
    idx = accessor(doc, blob, prim["indices"])
    lo, hi = pos.min(0), pos.max(0)
    scale = np.array([WIDTH, HEIGHT, DEPTH]) / (hi - lo)
    pos = (pos - np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])) * scale
    nor = nor / scale
    nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
    img = Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")
    buf = io.BytesIO()
    img.resize((TEXTURE, TEXTURE), Image.LANCZOS).save(buf, "JPEG", quality=88)
    write(OUT, pos, nor, uv, idx, buf.getvalue())

    data = json.loads(PLACEMENTS.read_text())
    models = [m for m in data["models"] if not m["id"].startswith("parthasarathy_gopuram")]
    tris = len(idx) // 3
    for name, x, z, s, yaw in PLACES:
        models.append({"x": x, "z": z, "yaw": round(yaw, 6), "scale": s, "textured": True,
                       "id": f"parthasarathy_gopuram_{name}", "glb": f"res://assets/models/landmarks/{OUT.name}",
                       "tris": tris, "boxes": [[0.0, 3.0, 0.0, WIDTH, 6.0, DEPTH, 0.0]], "clear": []})
    data["models"] = sorted(models, key=lambda m: m["id"])
    PLACEMENTS.write_text(json.dumps(data, indent=1) + "\n")
    print(f"gopuram: {tris} triangles, {OUT.stat().st_size // 1024} KB, {len(PLACES)} placements")


if __name__ == "__main__":
    main()
