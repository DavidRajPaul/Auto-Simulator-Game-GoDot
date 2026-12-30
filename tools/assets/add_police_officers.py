#!/usr/bin/env python3
"""The owner's two Tripo male police officers (Dec 30): one in the peaked cap, one bareheaded with
his own hair, three of each. They replace the downloaded Sketchfab officer.

Variations change skin tone, one small mole, the LOWER face, nose, eyes and mouth a little, and
height and build. The uniform stays as it is and the hair, moustache and cap are never touched.
Same rig and pipeline as the other officers (add_police_people.py / add_street_people.py).
Sources (not in git): assets_src/incoming/models/police_officer/{cap,bare}.glb
Used by scripts/world/TrafficPolice.gd and quest sq_016 (Constable Pandian).

Usage: python3 tools/assets/add_police_officers.py
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import add_mouth  # noqa: E402
import add_police_people as police  # noqa: E402
import add_street_people as street  # noqa: E402
from gltf_rig import Gltf  # noqa: E402

SRC = police.ROOT / "assets_src" / "incoming" / "models" / "police_officer"
# height (cap included), nose (x, y), eyes, mouth, pottu; metres on the model at that height.
SOURCES = {
    "cap": (1.76, (-0.005, 1.568), ((-0.039, 1.602), (0.028, 1.602)), (-0.005, 1.538), None),
    "bare": (1.73, (-0.008, 1.546), ((-0.035, 1.586), (0.030, 1.586)), (-0.006, 1.520), None),
}
# Skin is only looked for below this height on the head (the cap's cloth is near skin colour).
SKIN_TOP = {"cap": 1.622, "bare": 9.0}
CAP_BADGE = (-0.004, 1.708)
# suffix: height factor, (width, depth), lower-face fullness, (nose, eye, mouth), skin gain, mole
VARIANTS = {
    "": (1.0, *street.AS_MADE[:5]),
    "_2": (0.97, *street.FULL),
    "_3": (1.03, *street.SLIM),
}


def plain_badge(tex: np.ndarray, pos, bone) -> None:
    """A plain silver disc over the cap badge: no emblem that could pass for an official one."""
    r = np.hypot(pos[..., 0] - CAP_BADGE[0], pos[..., 1] - CAP_BADGE[1])
    front = (bone >= 0) & (pos[..., 2] > 0.05)
    tex[front & (r < 0.027)] = (150.0, 154.0, 160.0)
    tex[front & (r < 0.020)] = (196.0, 200.0, 206.0)


def repaint(source: str, tex, pos, bone, skin_gain, mole):
    out = tex.copy()
    h, s, v = street.to_hsv(tex)
    r, g, b = tex[..., 0], tex[..., 1], tex[..., 2]
    y = pos[..., 1]
    mouth_y = SOURCES[source][3][1]
    face = police.bones(bone, "Head", "Neck") & (y > mouth_y - 0.06) & (y < SKIN_TOP[source])
    arms = police.bones(bone, "LeftForeArm", "RightForeArm", "LeftHand", "RightHand")
    skin = (face | arms) & (h > 4) & (h < 30) & (s > 0.14) & (s < 0.80) & (v > 50) & (r > g) & (g > b * 0.92)
    if skin_gain:
        out[skin] = np.clip(out[skin] * np.array(skin_gain), 0, 255)
    if mole:  # y offsets count down from the nose
        nose = SOURCES[source][1]
        d = np.hypot(pos[..., 0] - (nose[0] + mole[0]), y - (nose[1] + mole[1]))
        near = skin & (pos[..., 2] > 0.02) & (d < 0.0032)
        k = np.clip((0.0032 - d) / 0.0013, 0.0, 1.0)[near][:, None]
        out[near] = out[near] * (1 - k * 0.82) + np.array([62.0, 36.0, 26.0]) * k * 0.82
    if source == "cap":
        plain_badge(out, pos, bone)
    return police.bleed(out, bone >= 0)


def main() -> int:
    donor, fallback = Gltf(police.CLIP_DONOR), Gltf(police.FALLBACK_CLIP_GLB)
    street.SOURCES.update(SOURCES)
    for source, (base_height, nose, _eyes, mouth, _dot) in SOURCES.items():
        police.SRC, police.HEIGHT, police.WORK = SRC / f"{source}.glb", base_height, SRC / "_work"
        _, rig, part, tex = police.load()
        pos, bone = police.texel_map(part)
        keep, police.TRIS = police.TRIS, street.TRIS
        small = police.simplify(part)
        police.TRIS = keep
        pose_rest, tex = rig.pose(rig.rest), np.asarray(tex, float)
        for suffix, (tall, (width, depth), jaw, change, skin_gain, mole) in VARIANTS.items():
            painted = repaint(source, tex, pos, bone, skin_gain, mole)
            shaped, rest = street.build(street.features(source, small, jaw, change), pose_rest, tall, width, depth)
            base, extra = police.clips_for(rest, police.POLICE_CLIPS, donor, fallback)
            base["signal"] = police.signal_clip(rest, base["idle"])
            extra.pop("wave", None)
            out = police.POLICE_OUT / f"officer_{source}{suffix}.glb"
            police.pack(out, shaped, rest, painted, base, extra)
            print("OK  ", out.stem, len(shaped["idx"]) // 3, "tris")
    add_mouth.main([])
    return 0


if __name__ == "__main__":
    sys.exit(main())
