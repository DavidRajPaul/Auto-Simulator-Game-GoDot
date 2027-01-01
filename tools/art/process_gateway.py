"""Gopathy Narayana Road temple gateway: the owner's Tripo model made game-sized and placed.

In:  assets_src/models/temple_gateway_gopathi_src.glb (7.5k triangles, 2K colour, width 1).
Out: assets/models/landmarks/gopathi_temple_gateway.glb (metres, 1024 colour) and one entry in
data/world/landmark_models.json, on the "temple" plot of data/world/flyovers.json (run
build_flyover.py first). The source picture was generated from a text description only.
"""
from __future__ import annotations

import io
import json
import math

import numpy as np
from PIL import Image

from process_gopuram import PLACEMENTS, ROOT, accessor, read, view, write

SRC = ROOT / "assets_src" / "models" / "temple_gateway_gopathi_src.glb"
OUT = ROOT / "assets" / "models" / "landmarks" / "gopathi_temple_gateway.glb"
WIDTH, HEIGHT, DEPTH = 11.5, 8.8, 3.0  # metres; the generated depth is squeezed to fit the plot
TEXTURE = 1024
ID = "gopathi_temple_gateway"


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

    plot = next(m for m in json.loads((ROOT / "data" / "world" / "flyovers.json").read_text())["gopathi"]["marks"]
                if m["kind"] == "temple")
    back = DEPTH / 2 + 0.1  # the front face sits just inside the plot line
    data = json.loads(PLACEMENTS.read_text())
    models = [m for m in data["models"] if m["id"] != ID]
    models.append({"x": round(plot["x"] - plot["ox"] * back, 3), "z": round(plot["z"] - plot["oz"] * back, 3),
                   "yaw": round(math.atan2(plot["ox"], plot["oz"]), 6), "textured": True, "id": ID,
                   "glb": f"res://assets/models/landmarks/{OUT.name}", "tris": len(idx) // 3,
                   "boxes": [[0.0, 2.5, 0.0, WIDTH, 5.0, DEPTH, 0.0]], "clear": []})
    data["models"] = sorted(models, key=lambda m: m["id"])
    PLACEMENTS.write_text(json.dumps(data, indent=1) + "\n")
    print(f"gateway: {len(idx) // 3} triangles, {OUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
