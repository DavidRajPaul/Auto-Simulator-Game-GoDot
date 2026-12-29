#!/usr/bin/env python3
"""The owner's Tripo children (about 13): school uniform and casual dress, three variations of each.

Same rig and pipeline as add_sari_ladies.py. A variation changes the uniform colours, the skin tone,
adds one small mole, makes very small changes to the nose, eyes or mouth, and a slightly different
height and build. The HAIR is never touched.
Sources (not in git): assets_src/incoming/models/children/{school_boy,school_girl,casual_boy,casual_girl}.glb

Usage: python3 tools/assets/add_school_children.py [id prefix ...]   (no prefix = all)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import add_mouth  # noqa: E402
import add_police_people as police  # noqa: E402
from add_sari_ladies import from_hsv, to_hsv  # noqa: E402
from gltf_rig import Gltf  # noqa: E402

SRC = police.ROOT / "assets_src" / "incoming" / "models" / "children"
TRIS = 8400
BASE_HEIGHT = 1.45
# Metres on the model at BASE_HEIGHT: nose (x, y), eyes ((x, y), (x, y)), mouth (x, y).
FACE = {
    "school_boy": {"nose": (-0.009, 1.275), "eyes": ((-0.045, 1.310), (0.027, 1.310)), "mouth": (-0.009, 1.252)},
    "school_girl": {"nose": (-0.002, 1.285), "eyes": ((-0.041, 1.319), (0.033, 1.319)), "mouth": (-0.003, 1.258)},
    "casual_boy": {"nose": (-0.001, 1.270), "eyes": ((-0.040, 1.305), (0.032, 1.305)), "mouth": (-0.002, 1.242)},
    "casual_girl": {"nose": (-0.002, 1.276), "eyes": ((-0.039, 1.311), (0.036, 1.311)), "mouth": (-0.002, 1.257)},
}
# id: source, height, build (width, depth), (nose width, eye size, mouth width), skin gain, mole, cloth
# cloth: {part: (hue, saturation, value gain)}
VARIANTS = {
    "school_boy_sky": ("school_boy", 1.45, (1.0, 1.0), (0.0, 0.0, 0.0), None, None, {}),  # as made
    "school_boy_white": ("school_boy", 1.50, (0.95, 0.95), (-0.09, 0.05, 0.0), (0.82, 0.79, 0.78), (0.022, -0.035),
                         {"shirt": (210, 0.03, 1.02), "trousers": (352, 0.68, 1.05)}),
    "school_boy_cream": ("school_boy", 1.41, (1.07, 1.11), (0.11, -0.05, 0.06), (1.09, 1.08, 1.07), (-0.040, -0.050),
                         {"shirt": (42, 0.24, 1.0), "trousers": (26, 0.55, 1.35)}),
    "school_boy_yellow": ("school_boy", 1.47, (1.02, 1.0), (0.05, 0.05, -0.07), (0.91, 0.89, 0.88), (-0.022, -0.074),
                          {"shirt": (50, 0.42, 1.0), "trousers": (152, 0.75, 0.95)}),
    "school_girl_red": ("school_girl", 1.45, (1.0, 1.0), (0.0, 0.0, 0.0), None, None, {}),  # as made
    "school_girl_green": ("school_girl", 1.49, (0.95, 0.95), (-0.08, 0.05, 0.0), (0.83, 0.80, 0.79), (0.028, -0.036),
                          {"kurta": (140, 0.80, 0.90), "navy": (155, 0.85, 0.85)}),
    "school_girl_blue": ("school_girl", 1.40, (1.07, 1.11), (0.10, -0.04, 0.06), (1.09, 1.08, 1.07), (-0.034, -0.052),
                         {"kurta": (202, 0.75, 1.10), "navy": (350, 0.75, 1.0)}),
    "school_girl_mustard": ("school_girl", 1.47, (1.03, 1.02), (0.04, 0.04, -0.07), (0.92, 0.90, 0.89), (-0.018, -0.082),
                            {"kurta": (40, 0.95, 1.0), "navy": (20, 0.70, 0.95)}),
    "casual_boy_mustard": ("casual_boy", 1.45, (1.0, 1.0), (0.0, 0.0, 0.0), None, None, {}),  # as made
    "casual_boy_teal": ("casual_boy", 1.50, (0.95, 0.95), (-0.09, 0.05, 0.0), (1.14, 1.15, 1.16), (0.022, -0.035),
                        {"tee": (182, 0.95, 0.80), "shorts": (32, 1.30, 1.15)}),
    "casual_boy_red": ("casual_boy", 1.41, (1.07, 1.11), (0.11, -0.05, 0.06), (0.90, 0.89, 0.88), (-0.040, -0.050),
                       {"tee": (356, 0.95, 0.85), "shorts": (218, 1.30, 0.90)}),
    "casual_boy_blue": ("casual_boy", 1.47, (1.02, 1.0), (0.05, 0.05, -0.07), (1.07, 1.07, 1.07), (-0.022, -0.074),
                        {"tee": (212, 0.80, 1.0), "shorts": (210, 0.18, 1.05)}),
    "casual_girl_yellow": ("casual_girl", 1.45, (1.0, 1.0), (0.0, 0.0, 0.0), None, None, {}),  # as made
    "casual_girl_pink": ("casual_girl", 1.49, (0.95, 0.95), (-0.08, 0.05, 0.0), (0.84, 0.81, 0.80), (0.028, -0.036),
                         {"kurti": (338, 0.82, 0.92), "jeans": (222, 1.15, 0.65)}),
    "casual_girl_green": ("casual_girl", 1.40, (1.07, 1.11), (0.10, -0.04, 0.06), (0.92, 0.90, 0.89), (-0.034, -0.052),
                          {"kurti": (150, 0.85, 0.72)}),
    "casual_girl_sky": ("casual_girl", 1.47, (1.03, 1.02), (0.04, 0.04, -0.07), (0.75, 0.71, 0.69), (-0.018, -0.082),
                        {"kurti": (200, 0.80, 0.90), "jeans": (230, 0.35, 0.55)}),
}


def repaint(source, tex, pos, bone, skin_gain, mole, cloth):
    out = tex.copy()
    h, s, v = to_hsv(tex)
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    on = bone >= 0
    head = police.bones(bone, "Head")
    masks = {
        "shirt": on & ~head & (h >= 195) & (h < 250) & (s >= 0.10) & (s < 0.62) & (v > 105),
        "trousers": on & ~head & (h >= 215) & (h < 275) & (s >= 0.42) & (v > 30) & (v <= 150),
        # The girl's ribbons are navy too and change with the dupatta; black hair is darker than this.
        "navy": on & (h >= 222) & (h < 262) & (s >= 0.45) & (v > 45) & (v <= 150),
    }
    masks["kurta"] = on & ~head & ((h >= 262) | (h < 6) | ((h >= 222) & (h < 262) & (v > 150))) & (s >= 0.35) & (v > 45)
    body = on & ~head
    if source == "casual_boy":
        masks = {
            "tee": body & (y > 0.66) & (y < 1.22) & (h >= 27) & (h < 46) & (s >= 0.68),  # the navy stripe stays
            "shorts": body & (y > 0.40) & (y < 0.74) & (h >= 38) & (h < 105) & (s >= 0.18) & (s < 0.75),
        }
    elif source == "casual_girl":
        masks = {
            "kurti": body & (y > 0.45) & (y < 1.22) & (h >= 36) & (h < 62) & (s >= 0.22) & (v > 60),  # white dots stay
            "jeans": body & (y < 0.75) & (h >= 188) & (h < 255) & (s >= 0.15),
        }
    for name, (hue, sat, val) in cloth.items():
        m = masks[name]
        if name == "shirt":  # pale: the saturation is set, not scaled
            out[m] = np.clip(from_hsv(np.full(m.sum(), float(hue)), np.full(m.sum(), sat), np.clip(v[m] * val, 0, 250)), 0, 255)
            continue
        new_h = np.full(m.sum(), float(hue))
        if name == "kurta":  # keep the check: red and magenta threads stay two shades apart
            new_h = (hue + ((h[m] - 330.0 + 180.0) % 360.0 - 180.0) * 0.45) % 360.0
        out[m] = np.clip(from_hsv(new_h, np.clip(s[m] * sat, 0, 1), np.clip(v[m] * val, 0, 255)), 0, 255)
    if skin_gain:
        r, g, b = tex[..., 0], tex[..., 1], tex[..., 2]
        skin = on & (h > 6) & (h < 40) & (s > 0.14) & (s < 0.74) & (v > 55) & (r > g) & (g > b * 0.92)
        if source.startswith("casual_"):  # the mustard tee and yellow kurti are close to skin in hue
            for m in masks.values():
                skin &= ~m
        out[skin] = np.clip(tex[skin] * np.array(skin_gain), 0, 255)
    if mole:
        nx, ny = FACE[source]["nose"]
        d = np.hypot(x - (nx + mole[0]), y - (ny + mole[1] + 0.035))  # y offsets count from the eye line
        near = head & (z > 0.03) & (d < 0.0032)
        k = np.clip((0.0032 - d) / 0.0013, 0.0, 1.0)[near][:, None]
        out[near] = out[near] * (1 - k * 0.82) + np.array([62.0, 36.0, 26.0]) * k * 0.82
    return police.bleed(out, on)


def features(source, part, change):
    """Very small changes to the nose width, eye size and mouth width, fading out round each."""
    nose, eye, mouth = change
    face = FACE[source]
    pos = part["pos"].copy()
    main = part["J"][np.arange(len(pos)), part["W"].argmax(1)]
    front = police.bones(main, "Head") & (pos[:, 2] > 0.02)

    def fade(at, radius):
        d = np.hypot(part["pos"][:, 0] - at[0], part["pos"][:, 1] - at[1]) / radius
        return np.where(front, np.clip(1.0 - d * d, 0.0, 1.0) ** 2, 0.0)

    for at, radius, sx, sy in [(face["nose"], 0.028, nose, 0.0), (face["mouth"], 0.040, mouth, 0.0)] \
            + [(e, 0.024, eye, eye) for e in face["eyes"]]:
        k = fade(at, radius)
        pos[:, 0] += (part["pos"][:, 0] - at[0]) * sx * k
        pos[:, 1] += (part["pos"][:, 1] - at[1]) * sy * k
    return dict(part, pos=pos)


def build(part, pose_rest, height, width, depth):
    """Height and build. The body gets wider or slimmer; the head keeps its own shape."""
    k = height / BASE_HEIGHT
    head_at = pose_rest["Head"][1]
    names = police.KEEP
    on_head = (part["W"] * (part["J"] == names.index("Head"))).sum(1)[:, None]
    scale = np.array([width, 1.0, depth])
    body = part["pos"] * scale
    head = part["pos"] + head_at * (scale - 1.0)
    pos = (body * (1.0 - on_head) + head * on_head) * k
    rest = {n: (rot, at * scale * k) for n, (rot, at) in pose_rest.items()}
    return dict(part, pos=pos), rest


def main() -> int:
    donor, fallback = Gltf(police.CLIP_DONOR), Gltf(police.FALLBACK_CLIP_GLB)
    meta = json.loads(police.META.read_text())
    donor_info = meta["people"]["mixamo_ch22"]
    cache = {}
    only = tuple(sys.argv[1:])
    for pid, (source, height, (width, depth), change, skin_gain, mole, cloth) in VARIANTS.items():
        if only and not pid.startswith(only):
            continue
        if source not in cache:
            police.SRC, police.HEIGHT, police.WORK = SRC / f"{source}.glb", BASE_HEIGHT, SRC / "_work"
            _, rig, part, tex = police.load()
            pos, bone = police.texel_map(part)
            keep, police.TRIS = police.TRIS, TRIS
            small = police.simplify(part)
            police.TRIS = keep
            cache[source] = (rig.pose(rig.rest), small, np.asarray(tex, float), pos, bone)
        pose_rest, part, tex, pos, bone = cache[source]
        painted = repaint(source, tex, pos, bone, skin_gain, mole, cloth)
        shaped, rest = build(features(source, part, change), pose_rest, height, width, depth)
        base, extra = police.clips_for(rest, tuple(police.CLIPS), donor, fallback)
        for clip in ("stumble", "fallen", "get_up"):  # a child only ever steps out of the way, never goes down
            extra.pop(clip, None)
        police.pack(police.OUT / f"{pid}.glb", shaped, rest, painted, base, extra)
        info = {"walk_speed": round(float(meta["people"]["young_man"]["walk_speed"]) * height / 1.72, 3),
                "height": height,
                "credit": "Owner's Tripo character (child); colours, small marks and proportions varied"}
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
