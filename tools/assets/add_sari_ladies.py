#!/usr/bin/env python3
"""The owner's two Tripo ladies in sarees (middle-aged and elderly), and two variations of each.

Same rig and pipeline as the police (add_police_people.py): 22 bones, one 1024 px texture, matt
material, posture kept from the model itself, simplified to about 6k triangles.
Variations change only the saree / blouse colours (the printed and checked patterns stay), the
skin tone a little, and add one small mole. The face shape and the HAIR are never touched.
Sources (not in git): assets_src/incoming/models/sari_ladies/{middle,elder}.glb

Usage: python3 tools/assets/add_sari_ladies.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import add_mouth  # noqa: E402
import add_police_people as police  # noqa: E402
from gltf_rig import Gltf  # noqa: E402

SRC = police.ROOT / "assets_src" / "incoming" / "models" / "sari_ladies"
HEIGHT = {"middle": 1.58, "elder": 1.52}
TRIS = {"middle": police.TRIS, "elder": 9400}
# id: source, skin gain (r, g, b), mole (x, y) in metres or None, cloth hues {part: (hue deg, sat gain, value gain)}
VARIANTS = {
    "woman_saree_mustard": ("middle", None, None, {}),  # as made
    "woman_saree_teal": ("middle", (0.81, 0.78, 0.77), (0.024, -0.052), {"body": (182, 0.95, 0.80), "border": (38, 1.0, 1.35),
                                                                         "blouse": (222, 0.9, 1.05)}),
    "woman_saree_rose": ("middle", (1.12, 1.11, 1.10), (-0.030, -0.068), {"body": (340, 0.80, 0.95), "border": (262, 0.9, 0.95),
                                                                          "blouse": (268, 0.75, 1.0)}),
    "woman_saree_violet_check": ("elder", None, None, {}),  # as made
    "woman_saree_blue_check": ("elder", (0.83, 0.80, 0.79), (-0.027, -0.047), {"check_a": (215, 1.1, 1.05), "check_b": (190, 0.8, 1.25),
                                                                             "blouse": (348, 0.95, 0.72)}),
    "woman_saree_red_check": ("elder", (1.13, 1.12, 1.11), (0.030, -0.072), {"check_a": (355, 1.05, 1.1), "check_b": (25, 0.75, 1.05),
                                                                            "blouse": (135, 0.8, 0.70)}),
}
# Source hue ranges in degrees, minimum saturation.
CLOTH = {
    "middle": {"body": (33, 65, 0.62), "border": (335, 16, 0.45), "blouse": (75, 170, 0.30)},
    "elder": {"check_a": (262, 345, 0.22), "check_b": (110, 250, 0.15), "blouse": (22, 50, 0.80)},
}
HAND_BONES = ("LeftHand", "RightHand")


def to_hsv(rgb):
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.where(mx == r, (g - b) / d % 6.0, np.where(mx == g, (b - r) / d + 2.0, (r - g) / d + 4.0)) * 60.0
    return h, (mx - mn) / np.maximum(mx, 1e-6), mx


def from_hsv(h, s, v):
    k = (np.array([5.0, 3.0, 1.0]) + h[..., None] / 60.0) % 6.0
    return v[..., None] * (1.0 - s[..., None] * np.clip(np.minimum(k, 4.0 - k), 0.0, 1.0))


def repaint(source, tex, pos, bone, top, skin_gain, mole, cloth):
    out = tex.copy()
    h, s, v = to_hsv(tex)
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    head = police.bones(bone, "Head")
    face_y = top - 0.20
    garment = (bone >= 0) & ~head & (y < face_y)
    for name, (hue, sat_gain, val_gain) in cloth.items():
        lo, hi, min_sat = CLOTH[source][name]
        inside = (h >= lo) & (h < hi) if lo < hi else (h >= lo) | (h < hi)
        m = garment & inside & (s >= min_sat) & (v > 18)
        if name == "blouse":  # upper body only: the hem has gold and green threads of its own
            m &= y > top * 0.60
        if name in ("body", "blouse"):  # gold bangles stay gold
            m &= ~police.bones(bone, *HAND_BONES, "LeftForeArm", "RightForeArm")
        shift = (h[m] - np.median(h[m])) * 0.25 if m.any() else 0.0
        out[m] = np.clip(from_hsv((hue + shift) % 360.0, np.clip(s[m] * sat_gain, 0, 1), np.clip(v[m] * val_gain, 0, 255)), 0, 255)
    if skin_gain:
        r, g, b = tex[..., 0], tex[..., 1], tex[..., 2]
        skin = (bone >= 0) & (h > 6) & (h < 34) & (s > 0.16) & (s < 0.74) & (v > 55) & (r > g) & (g > b * 0.92)
        # Arms, neck, face, waist and feet only; never the hair (dark or grey, both outside this colour).
        out[skin] = np.clip(tex[skin] * np.array(skin_gain), 0, 255)
    if mole:
        dx, dy = mole
        eye_line = top - 0.098  # metres below the crown, the same on both heads
        near = head & (z > 0.03) & (np.hypot(x - dx, y - (eye_line + dy)) < 0.0034)
        k = np.clip((0.0034 - np.hypot(x - dx, y - (eye_line + dy))) / 0.0014, 0.0, 1.0)[near][:, None]
        out[near] = out[near] * (1 - k * 0.85) + np.array([52.0, 30.0, 22.0]) * k * 0.85
    return police.bleed(out, bone >= 0)


def main() -> int:
    donor, fallback = Gltf(police.CLIP_DONOR), Gltf(police.FALLBACK_CLIP_GLB)
    meta = json.loads(police.META.read_text())
    donor_info = meta["people"]["mixamo_ch22"]
    cache = {}
    for pid, (source, skin_gain, mole, cloth) in VARIANTS.items():
        height = HEIGHT[source]
        if source not in cache:
            police.SRC, police.HEIGHT, police.WORK = SRC / f"{source}.glb", height, SRC / "_work"
            _, rig, part, tex = police.load()
            pose_rest = rig.pose(rig.rest)
            pos, bone = police.texel_map(part)
            # The elder's saree keeps more triangles: fewer stretch its texture into yellow flecks near the hem.
            keep_tris, police.TRIS = police.TRIS, TRIS[source]
            small = police.simplify(part)
            police.TRIS = keep_tris
            base, extra = police.clips_for(pose_rest, tuple(police.CLIPS), donor, fallback)
            cache[source] = (pose_rest, small, np.asarray(tex, float), pos, bone, base, extra, part["pos"][:, 1].max())
        pose_rest, part, tex, pos, bone, base, extra, top = cache[source]
        painted = repaint(source, tex, pos, bone, top, skin_gain, mole, cloth)
        police.pack(police.OUT / f"{pid}.glb", part, pose_rest, painted, base, extra)
        info = {"walk_speed": round(float(meta["people"]["young_man"]["walk_speed"]) * height / 1.72, 3),
                "height": height,
                "credit": "Owner's Tripo character (lady in saree); colours and small marks varied"}
        for key in ("run_speed", "flee_speed", "flee_look_speed"):
            info[key] = round(donor_info[key] * height / donor_info["height"], 3)
        info["moves"] = {n: [round(float(c["move"][0]), 3), round(float(c["move"][2]), 3), round(c["duration"], 3)]
                         for n, c in extra.items() if n != "run"}
        meta["people"][pid] = info
        print("OK  ", pid, len(part["idx"]) // 3, "tris")
    police.META.write_text(json.dumps(meta, indent=1, sort_keys=True))
    add_mouth.main([])
    return 0


if __name__ == "__main__":
    sys.exit(main())
