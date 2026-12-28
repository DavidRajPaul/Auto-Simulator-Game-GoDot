#!/usr/bin/env python3
"""Puts each person's own standing posture back into their animation clips (in place).

The retarget in process_people.py / add_mixamo_clips.py turns the hips, spine, neck and collar bones to
the donor skeleton's directions, which arches most bodies' backs: chest pushed out, chin up. This keeps
the model's own posture and takes only the movement (add_police_people.keep_posture). Only rotation
values change: same mesh, same clips, same lengths. Safe to run again. Run it after any re-bake.

Usage: python3 tools/assets/fix_posture.py [file.glb ...]   (no argument: every person in the game)
"""
from __future__ import annotations

import json
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from add_police_people import VARIANTS, keep_posture, quat_to_mat  # noqa: E402
from process_people import KEEP, OUT, PARENT  # noqa: E402

FILES = ("girl_churidar", "girl_pavadai", "man_casual", "mixamo_ch22", "old_man_veshti", "woman_coat",
         "woman_saree_green", "woman_saree_kanchi", "woman_saree_maroon", "woman_saree_violet", "young_man",
         "quest/meena")


def fix(path: Path) -> None:
    data = bytearray(path.read_bytes())
    n = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + n])
    base = 20 + n + 8

    def view(i):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        assert a["componentType"] == 5126 and v.get("byteStride", width * 4) == width * 4, path
        start = base + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.ndarray((a["count"], width), "<f4", data, start)

    names = [node.get("name", "") for node in doc["nodes"]]
    local = {node["name"]: quat_to_mat(np.array(node.get("rotation", [0, 0, 0, 1.0])))
             for node in doc["nodes"] if node.get("name") in KEEP}
    pose_rest = {}
    for b in KEEP:  # parents come before children in KEEP
        pose_rest[b] = (pose_rest[PARENT[b]][0] @ local[b] if b in PARENT else local[b], None)

    clips, targets = {}, []
    for anim in doc["animations"]:
        channels = {names[c["target"]["node"]]: anim["samplers"][c["sampler"]]
                    for c in anim["channels"] if c["target"]["path"] == "rotation"}
        times = view(next(iter(channels.values()))["input"])[:, 0]
        rot = {}
        for b in KEEP:
            if b in channels:
                out = view(channels[b]["output"])
                if len(out) == len(times):
                    targets.append((out, anim["name"], b))
                    rot[b] = [np.array(q, float) for q in out]
                    continue
                q = np.array(out[0], float)
            else:
                q = np.array(doc["nodes"][names.index(b)].get("rotation", [0, 0, 0, 1.0]), float)
            rot[b] = [q.copy() for _ in times]
        clips[anim["name"]] = {"times": times, "rot": rot}
    keep_posture(clips, pose_rest, {"rot": {b: [q.copy() for q in v] for b, v in clips["idle"]["rot"].items()}},
                 damp=0.0)
    for out, clip, b in targets:
        out[:] = np.array(clips[clip]["rot"][b], np.float32)
    path.write_bytes(bytes(data))
    print("OK  ", path.name, len(clips), "clips")


if __name__ == "__main__":
    for arg in sys.argv[1:] or [str(OUT / f"{f}.glb") for f in FILES if f not in VARIANTS]:
        fix(Path(arg))
