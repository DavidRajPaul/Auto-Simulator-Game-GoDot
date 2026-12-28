#!/usr/bin/env python3
"""The owner's three Tripo women police officers (traffic, khaki, Singappen navy).

Same rig and pipeline as the traffic constable (add_police_people.py): 22 bones, one 1024 px
texture, matt material, idle / walk / signal / talk, posture kept from the model itself.
Sources (not in git): assets_src/incoming/models/police_women/{traffic,khaki,singappen}.glb
Used by scripts/world/TrafficPolice.gd.

Usage: python3 tools/assets/add_police_women.py
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import add_mouth  # noqa: E402
import add_police_people as police  # noqa: E402
from gltf_rig import Gltf  # noqa: E402

SRC = police.ROOT / "assets_src" / "incoming" / "models" / "police_women"
# name: height in metres, cap included
WOMEN = {"traffic": 1.66, "khaki": 1.64, "singappen": 1.68}


def plain_badge(tex: np.ndarray, part) -> None:
    """A plain silver disc over the cap badge: no emblem that could pass for an official one."""
    pos, bone = police.texel_map(part)
    top = part["pos"][:, 1].max()
    cx = part["pos"][part["pos"][:, 1] > top - 0.12][:, 0].mean()
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    r = np.hypot(x - cx, y - (top - 0.064))
    front = (bone >= 0) & (z > 0.06)
    cap = front & (r > 0.026) & (r < 0.040) & (tex.mean(2) < 90)
    ring = front & (r < 0.028) & (tex.mean(2) > 70)
    tex[ring] = np.median(tex[cap], 0)
    tex[front & (r < 0.018)] = (150.0, 154.0, 160.0)
    tex[front & (r < 0.014)] = (196.0, 200.0, 206.0)


def main() -> int:
    donor, fallback = Gltf(police.CLIP_DONOR), Gltf(police.FALLBACK_CLIP_GLB)
    for name, height in WOMEN.items():
        police.SRC, police.HEIGHT = SRC / f"{name}.glb", height
        police.WORK = SRC / "_work"
        _, rig, part, tex = police.load()
        pose_rest = rig.pose(rig.rest)
        base, extra = police.clips_for(pose_rest, police.POLICE_CLIPS, donor, fallback)
        base["signal"] = police.signal_clip(pose_rest, base["idle"])
        extra.pop("wave", None)
        tex = np.asarray(tex, float).copy()
        if name != "khaki":  # hers is already plain
            plain_badge(tex, part)
        out = police.POLICE_OUT / f"{name}_woman.glb"
        police.pack(out, part, pose_rest, tex, base, extra)
        print("OK  ", out.stem, len(part["idx"]) // 3, "tris")
    add_mouth.main([])
    return 0


if __name__ == "__main__":
    sys.exit(main())
