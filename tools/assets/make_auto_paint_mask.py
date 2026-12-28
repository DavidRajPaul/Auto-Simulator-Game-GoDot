#!/usr/bin/env python3
"""Bakes the paint mask for the player auto (assets/models/vehicles/player_auto.glb).

Output: assets/models/vehicles/player_auto_paint_mask.png, same UV layout as the body texture.
  R = body paint (the yellow panels: hue 0.07-0.17, saturated, bright; brown trim is darker)
shaders/auto_paint.gdshader multiplies the target colour by each texel's brightness relative to
the texture's own yellow, so shading and stickers survive. The canopy is found in mesh space.

Usage: python3 tools/assets/make_auto_paint_mask.py
"""
from __future__ import annotations

import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
GLB = ROOT / "assets" / "models" / "vehicles" / "player_auto.glb"
OUT = ROOT / "assets" / "models" / "vehicles" / "player_auto_paint_mask.png"


def body_texture() -> Image.Image:
    data = GLB.read_bytes()
    n = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + n])
    view = doc["bufferViews"][doc["images"][0]["bufferView"]]
    start = 28 + n + view.get("byteOffset", 0)
    return Image.open(io.BytesIO(data[start:start + view["byteLength"]])).convert("RGB")


def main() -> int:
    img = body_texture()
    hsv = np.asarray(img.convert("HSV"), dtype=np.float32) / 255.0
    rgb = np.asarray(img, dtype=np.float32) / 255.0
    yellow = (hsv[..., 0] > 0.07) & (hsv[..., 0] < 0.17) & (hsv[..., 1] > 0.65) & (hsv[..., 2] > 0.6)
    r = Image.fromarray((yellow * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))
    zero = Image.new("L", img.size, 0)
    Image.merge("RGB", (r, zero, zero)).save(OUT, optimize=True)
    print(f"{OUT.relative_to(ROOT)}: body {int(yellow.sum())} texels; stock body rgb",
          np.round(np.median(rgb[yellow], 0), 3).tolist())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
