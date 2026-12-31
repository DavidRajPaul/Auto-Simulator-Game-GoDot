#!/usr/bin/env python3
"""The player's driver: the owner's rigged Tripo character, seated at the handlebar (Dec 30).

Input  (not in git): assets_src/incoming/models/hero_driver/rigged.glb  (Mixamo skeleton, 65 joints)
Output: assets/models/hero/namma_auto_driver.glb
  * scaled to 1.70 m standing, one mesh, one material, one 1024 px texture;
  * KEEPS the whole skeleton, fingers included: the seated pose is written into the bones, so the
    game can move any of them later;
  * origin at the hip (AutoRickshawModel.DRIVER_HIP), fists round the auto's own handlebar grips
    (the same solver as the first hero, bake_seated_hero.grip_pose);
  * "open" / "round" mouth morphs for LipSync.gd (add_mouth.py).

Usage: python3 tools/assets/add_hero_driver.py
"""
from __future__ import annotations

import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import add_mouth  # noqa: E402
from add_mixamo_clips import write_glb  # noqa: E402
from bake_seated_hero import POSE, grip_pose, posed_world, skin  # noqa: E402
from gltf_rig import Gltf, mat_to_quat  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets_src" / "incoming" / "models" / "hero_driver" / "rigged.glb"
OUT = ROOT / "assets" / "models" / "hero" / "namma_auto_driver.glb"
STANDING_HEIGHT_M = 1.70
TEXTURE_PX = 1024
# Lip line: centre x, height, half width, corner rise (metres, standing, before posing).
MOUTH = (0.0, 1.4830, 0.025, 0.001)


def pose_names(name: str) -> str:
    """Mixamo bone name -> the names bake_seated_hero's pose and grip solver use."""
    n = name.replace("mixamorig:", "")
    plain = {"Hips": "Hip", "Spine": "Spine01", "Spine2": "Spine02"}
    if n in plain:
        return plain[n]
    side = {"Left": "L", "Right": "R"}
    for long, s in side.items():
        if n.startswith(long):
            part = n[len(long):]
            part = {"UpLeg": "Thigh", "Leg": "Calf", "Arm": "Upperarm", "ForeArm": "Forearm"}.get(part, part)
            if part.startswith("Hand") and part != "Hand":
                part = part[4:].replace("Middle", "Mid")
            return f"{s}_{part}"
    return n


def prepare(path: Path) -> None:
    """Scales the download to STANDING_HEIGHT_M and keeps only a 1024 px colour texture."""
    g = Gltf(path)
    doc = g.j
    prim = doc["meshes"][0]["primitives"][0]
    height = np.ptp(g.accessor(prim["attributes"]["POSITION"])[:, 1])
    s = STANDING_HEIGHT_M / float(height)
    data = bytearray(g.glb_bin)

    def floats(ai: int) -> tuple[np.ndarray, int]:
        a = doc["accessors"][ai]
        v = doc["bufferViews"][a["bufferView"]]
        assert a["componentType"] == 5126 and "byteStride" not in v
        width = {"VEC3": 3, "MAT4": 16}[a["type"]]
        start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(bytes(data), "<f4", a["count"] * width, start).reshape(-1, width).copy(), start

    pos, at = floats(prim["attributes"]["POSITION"])
    pos *= s
    data[at:at + pos.nbytes] = pos.tobytes()
    acc = doc["accessors"][prim["attributes"]["POSITION"]]
    acc["min"], acc["max"] = pos.min(0).tolist(), pos.max(0).tolist()
    ibm, at = floats(doc["skins"][0]["inverseBindMatrices"])
    ibm[:, 12:15] *= s  # column-major: the translation
    data[at:at + ibm.nbytes] = ibm.tobytes()
    for n in doc["nodes"]:
        if "translation" in n:
            n["translation"] = [c * s for c in n["translation"]]

    mat = doc["materials"][0]
    colour = doc["textures"][mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]
    view = doc["bufferViews"][doc["images"][colour]["bufferView"]]
    picture = Image.open(io.BytesIO(g.glb_bin[view["byteOffset"]:view["byteOffset"] + view["byteLength"]]))
    out = io.BytesIO()
    picture.convert("RGB").resize((TEXTURE_PX, TEXTURE_PX), Image.LANCZOS).save(out, "JPEG", quality=92)
    while len(data) % 4:
        data.append(0)
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": out.tell()})
    data.extend(out.getvalue())
    doc["images"] = [{"mimeType": "image/jpeg", "bufferView": len(doc["bufferViews"]) - 1}]
    doc["textures"] = [{"source": 0}]
    doc.pop("samplers", None)
    doc["materials"] = [{"name": "driver", "doubleSided": True, "pbrMetallicRoughness": {
        "baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.8}}]
    doc["buffers"] = [{"byteLength": len(data)}]
    write_glb(path, doc, bytes(data))  # add_mouth rebuilds the buffer and drops what is unused


def seat(path: Path) -> None:
    """Writes the seated, hands-on-the-grips pose into the bones; the hip becomes the origin."""
    g = Gltf(path)
    real = [n.get("name", "") for n in g.nodes]
    for n in g.nodes:
        n["name"] = pose_names(n.get("name", ""))
    by = {n["name"]: i for i, n in enumerate(g.nodes)}
    rest = g.rest_world()
    gaze = rest[by["Head"]][:3, 3] - rest[by["Neck"]][:3, 3]
    world = posed_world(g, POSE + [("Neck", "Head", gaze)])  # the lean must not tip his face down
    grip_pose(g, world, 1.0)
    hip = world[by["Hip"]][:3, 3].copy()
    moved = np.eye(4)
    moved[:3, 3] = -hip
    joints = set(g.j["skins"][0]["joints"])
    world = [moved @ m if i in joints else m for i, m in enumerate(world)]
    for i in joints:
        p = g.parent[i]
        local = world[i] if p < 0 else np.linalg.inv(world[p]) @ world[i]
        scale = np.linalg.norm(local[:3, :3], axis=0)
        node = g.nodes[i]
        node.pop("matrix", None)
        node["translation"] = local[:3, 3].tolist()
        node["rotation"] = mat_to_quat(local[:3, :3] / scale).tolist()
        node["scale"] = scale.tolist()
    for i, n in enumerate(g.nodes):
        n["name"] = real[i]
    write_glb(path, g.j, bytes(g.glb_bin))


def seated_vertices(path: Path) -> np.ndarray:
    g = Gltf(path)
    return skin(g, g.rest_world())[0]


def main() -> int:
    OUT.write_bytes(SRC.read_bytes())
    prepare(OUT)
    add_mouth.build(OUT, MOUTH)
    seat(OUT)
    v = seated_vertices(OUT)
    print("OK  ", OUT.name, f"{OUT.stat().st_size // 1024} KB, seated bounds", np.round(v.min(0), 3), np.round(v.max(0), 3))
    return 0


if __name__ == "__main__":
    sys.exit(main())
