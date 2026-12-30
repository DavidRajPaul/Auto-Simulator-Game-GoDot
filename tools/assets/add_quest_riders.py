#!/usr/bin/env python3
"""Turns the owner's Tripo exports (Mixamo rig preset, "sit" and "walk" clips) into the side-quest
riders in assets/models/people/quest/: bone names lose the "mixamorig:" prefix (so props and poses
find Head, LeftHand ...), only the colour texture stays (1024 px; Tripo's metal map renders near
black on a phone), then add_mouth.py gives them lip sync.

Sources (gitignored): assets_src/incoming/models/quest_v2/{musician,student,job_seeker}.glb
"""
from __future__ import annotations

import io
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import add_mouth  # noqa: E402
from add_mixamo_clips import write_glb  # noqa: E402
from gltf_rig import Gltf  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
RIDERS = ["musician", "student", "job_seeker"]


def bleed(g: Gltf, picture: Image.Image) -> Image.Image:
    """Spreads the painted colour into the gaps between UV islands, so seams never show as specks."""
    doc = g.j
    prim = next(doc["meshes"][n["mesh"]] for n in doc["nodes"] if "mesh" in n)["primitives"][0]
    uv = g.accessor(prim["attributes"]["TEXCOORD_0"])
    faces = g.accessor(prim["indices"])[:, 0].astype(int).reshape(-1, 3)
    pixels = np.array(picture)
    h, w = pixels.shape[:2]
    mask = np.zeros((h, w), np.uint8)
    for face in faces:
        cv2.fillConvexPoly(mask, (uv[face] * (w, h)).astype(np.int32), 255)
    done = cv2.erode(mask, np.ones((3, 3), np.uint8)) > 0
    pixels[~done] = 0
    for _ in range(16):
        total = cv2.blur(np.where(done[..., None], pixels, 0).astype(np.float32), (3, 3))
        count = cv2.blur(done.astype(np.float32), (3, 3))
        grow = ~done & (count > 0.01)
        pixels[grow] = (total[grow] / count[grow, None]).astype(np.uint8)
        done |= grow
    return Image.fromarray(pixels)


def build(name: str) -> None:
    g = Gltf(ROOT / f"assets_src/incoming/models/quest_v2/{name}.glb")
    doc, old = g.j, g.glb_bin
    for node in doc["nodes"]:
        node["name"] = node.get("name", "").removeprefix("mixamorig:")

    material = doc["materials"][0]
    pbr = material["pbrMetallicRoughness"]
    image = doc["images"][doc["textures"][pbr["baseColorTexture"]["index"]]["source"]]
    view = doc["bufferViews"][image["bufferView"]]
    start = view.get("byteOffset", 0)
    picture = Image.open(io.BytesIO(old[start:start + view["byteLength"]])).convert("RGB")
    small = io.BytesIO()
    bleed(g, picture).resize((1024, 1024), Image.LANCZOS).save(small, "JPEG", quality=90)

    doc["materials"] = [{"name": name, "doubleSided": True, "pbrMetallicRoughness": {
        "baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.9}}]
    doc["textures"] = [{"source": 0}]
    doc.pop("samplers", None)

    binary = bytearray()
    views = []

    def put(data: bytes, keep: dict) -> int:
        while len(binary) % 4:
            binary.append(0)
        views.append(dict(keep, buffer=0, byteOffset=len(binary), byteLength=len(data)))
        binary.extend(data)
        return len(views) - 1

    moved: dict[int, int] = {}
    for accessor in doc["accessors"]:
        i = accessor["bufferView"]
        if i not in moved:
            v = doc["bufferViews"][i]
            at = v.get("byteOffset", 0)
            moved[i] = put(old[at:at + v["byteLength"]], {k: v[k] for k in ("byteStride", "target") if k in v})
        accessor["bufferView"] = moved[i]
    doc["images"] = [{"mimeType": "image/jpeg", "bufferView": put(small.getvalue(), {})}]
    doc["bufferViews"] = views
    doc["buffers"] = [{"byteLength": len(binary)}]
    write_glb(ROOT / f"assets/models/people/quest/{name}.glb", doc, bytes(binary))
    print("OK  ", name)


if __name__ == "__main__":
    for rider in sys.argv[1:] or RIDERS:
        build(rider)
    add_mouth.main([])
