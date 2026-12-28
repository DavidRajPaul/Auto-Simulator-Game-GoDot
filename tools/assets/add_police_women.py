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
        out = police.POLICE_OUT / f"{name}_woman.glb"
        police.pack(out, part, pose_rest, np.asarray(tex, float), base, extra)
        print("OK  ", out.stem, len(part["idx"]) // 3, "tris")
    add_mouth.main([])
    return 0


if __name__ == "__main__":
    sys.exit(main())
