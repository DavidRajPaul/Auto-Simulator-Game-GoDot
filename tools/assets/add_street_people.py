#!/usr/bin/env python3
"""The owner's seven Tripo street people (Dec 29): old man, young man, middle-aged man, lungi man,
churidar woman, office woman and a girl in pattu pavadai, three variations of each.

They replace the downloaded Sketchfab / Mixamo pedestrians. Six keep the old id of the person they
replace (old_man_veshti, young_man, man_casual, girl_churidar, woman_coat, girl_pavadai), so quests,
scooter riders, shop people and waiting figures pick them up; man_lungi is new.
A variation changes clothes colour, skin tone, one small mole, the pottu, the fullness of the LOWER
face, the nose, eyes and mouth a little, and height and build. The HAIR is never touched.
Also writes quest/meena.glb (the churidar woman in rose pink, sq_004).
Sources (not in git): assets_src/incoming/models/street/*.glb

Usage: python3 tools/assets/add_street_people.py [id prefix ...]   (no prefix = all)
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

SRC = police.ROOT / "assets_src" / "incoming" / "models" / "street"
TRIS = 9400
# source: height, nose (x, y), eyes, mouth, pottu; metres on the model at that height.
SOURCES = {
    "old_man": (1.65, (-0.004, 1.494), ((-0.038, 1.527), (0.029, 1.527)), (-0.004, 1.466), None),
    "young_man": (1.72, (-0.008, 1.532), ((-0.040, 1.575), (0.025, 1.575)), (-0.008, 1.507), None),
    "middle_man": (1.70, (-0.012, 1.516), ((-0.046, 1.554), (0.024, 1.554)), (-0.012, 1.483), None),
    "lungi_man": (1.70, (-0.003, 1.512), ((-0.036, 1.552), (0.029, 1.552)), (-0.004, 1.483), None),
    "churidar_woman": (1.60, (-0.008, 1.404), ((-0.049, 1.445), (0.033, 1.445)), (-0.008, 1.383), (-0.007, 1.472)),
    "office_woman": (1.60, (-0.003, 1.424), ((-0.038, 1.461), (0.032, 1.461)), (-0.004, 1.400), (-0.003, 1.489)),
    "pavadai_girl": (1.32, (-0.004, 1.104), ((-0.052, 1.143), (0.048, 1.143)), (-0.004, 1.078), (-0.002, 1.177)),
}
CHILDREN = ("pavadai_girl",)
# id: source, height, (width, depth), lower-face fullness, (nose width, eye size, mouth width),
#     skin gain, mole (x, y from the nose), pottu (None keep / "off" / "red"), cloth {part: (hue, sat, val)}
AS_MADE = ((1.0, 1.0), 0.0, (0.0, 0.0, 0.0), None, None, None, {})
FULL = ((1.09, 1.13), 0.075, (0.11, -0.05, 0.06), (0.86, 0.83, 0.82), (-0.028, -0.014))
SLIM = ((0.93, 0.94), -0.045, (-0.09, 0.05, -0.06), (1.10, 1.09, 1.08), (0.030, -0.006))
VARIANTS = {
    "old_man_veshti": ("old_man", 1.65, *AS_MADE),
    "old_man_veshti_2": ("old_man", 1.60, *FULL, None, {"shirt": (42, 0.26, 0.97)}),
    "old_man_veshti_3": ("old_man", 1.69, *SLIM, None, {"shirt": (208, 0.24, 0.96)}),
    "young_man": ("young_man", 1.72, *AS_MADE),
    "young_man_2": ("young_man", 1.67, *FULL, None, {"shirt": (8, 1.15, 0.80), "jeans": (0, 0.20, 0.70)}),
    "young_man_3": ("young_man", 1.78, *SLIM, None, {"shirt": (145, 0.90, 0.72)}),
    "man_casual": ("middle_man", 1.70, *AS_MADE),
    "man_casual_2": ("middle_man", 1.65, *FULL, None, {"shirt": (212, 1.0, 1.0)}),
    "man_casual_3": ("middle_man", 1.75, *SLIM, None, {"shirt": (18, 1.05, 1.0), "trousers": (30, 0.35, 0.75)}),
    "man_lungi": ("lungi_man", 1.70, *AS_MADE),
    "man_lungi_2": ("lungi_man", 1.66, *FULL, None, {"shirt": (215, 0.90, 0.95), "lungi": (140, 0.85, 0.80)}),
    "man_lungi_3": ("lungi_man", 1.74, *SLIM, None, {"shirt": (130, 0.80, 0.90), "lungi": (355, 0.90, 0.80)}),
    "girl_churidar": ("churidar_woman", 1.60, *AS_MADE),
    "girl_churidar_2": ("churidar_woman", 1.55, *FULL, "off", {"kurta": (352, 1.0, 1.05), "salwar": (42, 0.20, 1.20)}),
    "girl_churidar_3": ("churidar_woman", 1.64, *SLIM, "red", {"kurta": (225, 0.95, 1.0), "salwar": (340, 0.80, 0.95)}),
    "woman_coat": ("office_woman", 1.60, *AS_MADE),
    "woman_coat_2": ("office_woman", 1.55, *FULL, "off", {"kurti": (170, 1.45, 0.82)}),
    "woman_coat_3": ("office_woman", 1.64, *SLIM, "red", {"kurti": (16, 1.45, 1.0)}),
    "girl_pavadai": ("pavadai_girl", 1.32, *AS_MADE),
    "girl_pavadai_2": ("pavadai_girl", 1.28, *FULL, "off", {"silk": (338, 1.0, 1.20)}),
    "girl_pavadai_3": ("pavadai_girl", 1.37, *SLIM, "red", {"silk": (225, 0.95, 1.15)}),
}
# Rose-pink churidar, nobody else in the city wears it (quest actor, not a pedestrian).
MEENA = ("churidar_woman", 1.60, (1.0, 1.0), 0.0, (0.0, 0.0, 0.0), None, None, None,
         {"kurta": (335, 0.80, 1.45), "salwar": (335, 0.25, 1.35)})


def cloth_masks(source, h, s, v, y, body):
    """part -> (texel mask, the source hue the new one replaces)."""
    hue = lambda a, b: (h >= a) & (h < b) if a < b else (h >= a) | (h < b)
    if source == "old_man":  # white shirt above the hem; the veshti stays white
        return {"shirt": (body & (y > 0.812) & (y < 1.46) & (s < 0.16) & (v > 140), None)}
    if source == "young_man":
        return {"shirt": (body & (y > 0.835) & hue(180, 225) & (s > 0.25) & (v > 90), 200),
                "jeans": (body & (y < 0.868) & hue(195, 250) & (s > 0.25) & (v > 25), 215)}
    if source == "middle_man":
        return {"shirt": (body & (y > 0.90) & (y < 1.47) & hue(36, 110) & (s > 0.10) & (v > 30), 60),
                "trousers": (body & (y < 0.97) & (y > 0.12) & (s < 0.14) & (v > 55) & (v < 180), None)}
    if source == "lungi_man":  # the towel stays
        return {"shirt": (body & (y > 0.835) & (y < 1.47) & hue(315, 8) & (s > 0.35) & (v > 30), 345),
                "lungi": (body & (y < 0.868) & (y > 0.14) & hue(195, 250) & (s > 0.30) & (v > 40), 218)}
    if source == "churidar_woman":  # the gold trim stays
        return {"kurta": (body & (y > 0.55) & (y < 1.35) & hue(140, 215) & (s > 0.20) & (v > 20), 178),
                "salwar": (body & (y > 0.08) & (y < 0.56) & hue(30, 56) & (s > 0.55) & (v > 45), 42)}
    if source == "office_woman":  # lanyard, card and trousers stay
        return {"kurti": (body & (y > 0.45) & (y < 1.36) & hue(255, 335) & (s > 0.10) & (v > 40), 290)}
    return {"silk": (body & (y > 0.10) & (y < 1.02) & hue(110, 185) & (s > 0.35) & (v > 15), 145)}


def repaint(source, tex, pos, bone, skin_gain, mole, pottu, cloth):
    out = tex.copy()
    h, s, v = to_hsv(tex)
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    on = bone >= 0
    head = police.bones(bone, "Head")
    height, nose, eyes, _mouth, dot = SOURCES[source]
    masks = cloth_masks(source, h, s, v, y, on & ~head)
    for name, (new, sat, val) in cloth.items():
        m, old = masks[name]
        if old is None:  # white or grey cloth: the colour is set, not turned
            hues, sats = np.full(m.sum(), float(new)), np.full(m.sum(), float(sat))
        else:
            hues = (new + ((h[m] - old + 180.0) % 360.0 - 180.0) * 0.45) % 360.0
            sats = np.clip(s[m] * sat, 0, 1)
        out[m] = np.clip(from_hsv(hues, sats, np.clip(v[m] * val, 0, 250)), 0, 255)
    r, g, b = tex[..., 0], tex[..., 1], tex[..., 2]
    skin = on & (h > 4) & (h < 40) & (s > 0.14) & (s < 0.78) & (v > 50) & (r > g) & (g > b * 0.92)
    for m, _old in masks.values():
        skin &= ~m
    if pottu and dot:
        d = np.hypot(x - dot[0], y - dot[1])
        front = head & (z > 0.02)
        ring = front & skin & (d > 0.008) & (d < 0.015)
        fill = np.median(tex[ring], axis=0)
        near = front & (d < 0.0085)
        k = np.clip((0.0085 - d) / 0.002, 0.0, 1.0)[near][:, None]
        out[near] = out[near] * (1 - k) + fill * k
        if pottu == "red":
            near = front & (d < 0.0050)
            k = np.clip((0.0050 - d) / 0.0012, 0.0, 1.0)[near][:, None]
            out[near] = out[near] * (1 - k) + np.array([150.0, 18.0, 30.0]) * k
    if skin_gain:
        out[skin] = np.clip(out[skin] * np.array(skin_gain), 0, 255)
    if mole:  # y offsets count down from the nose
        d = np.hypot(x - (nose[0] + mole[0]), y - (nose[1] + mole[1]))
        near = head & (z > 0.02) & (d < 0.0032)
        k = np.clip((0.0032 - d) / 0.0013, 0.0, 1.0)[near][:, None]
        out[near] = out[near] * (1 - k * 0.82) + np.array([62.0, 36.0, 26.0]) * k * 0.82
    return police.bleed(out, on)


def features(source, part, jaw, change):
    """Lower-face fullness plus very small nose, eye and mouth changes. The forehead and the hair
    above the eyes do not move."""
    nose_w, eye, mouth_w = change
    _height, nose, eyes, mouth, _dot = SOURCES[source]
    old = part["pos"]
    pos = old.copy()
    main = part["J"][np.arange(len(pos)), part["W"].argmax(1)]
    head = police.bones(main, "Head")
    front = head & (old[:, 2] > 0.02)
    # Cheeks and jaw: nothing at the eyes, most at the mouth, fading out under the chin.
    eye_y = eyes[0][1] - 0.012
    low = mouth[1] - 0.055
    peak = mouth[1] + 0.004
    w = np.where(old[:, 1] > peak, (eye_y - old[:, 1]) / (eye_y - peak), (old[:, 1] - low) / (peak - low))
    w = np.clip(w, 0.0, 1.0)
    w = w * w * (3.0 - 2.0 * w) * head * (old[:, 2] > 0.0) * np.clip((0.11 - np.abs(old[:, 0] - nose[0])) / 0.03, 0.0, 1.0)
    pos[:, 0] += (old[:, 0] - nose[0]) * jaw * w

    def fade(at, radius):
        d = np.hypot(old[:, 0] - at[0], old[:, 1] - at[1]) / radius
        return np.where(front, np.clip(1.0 - d * d, 0.0, 1.0) ** 2, 0.0)

    for at, radius, sx, sy in [(nose, 0.028, nose_w, 0.0), (mouth, 0.040, mouth_w, 0.0)] \
            + [(e, 0.024, eye, eye) for e in eyes]:
        k = fade(at, radius)
        pos[:, 0] += (old[:, 0] - at[0]) * sx * k
        pos[:, 1] += (old[:, 1] - at[1]) * sy * k
    return dict(part, pos=pos)


def build(part, pose_rest, scale_height, width, depth):
    """Height and build. The body gets wider or slimmer; the head keeps its own shape."""
    head_at = pose_rest["Head"][1]
    on_head = (part["W"] * (part["J"] == police.KEEP.index("Head"))).sum(1)[:, None]
    scale = np.array([width, 1.0, depth])
    body = part["pos"] * scale
    head = part["pos"] + head_at * (scale - 1.0)
    pos = (body * (1.0 - on_head) + head * on_head) * scale_height
    rest = {n: (rot, at * scale * scale_height) for n, (rot, at) in pose_rest.items()}
    return dict(part, pos=pos), rest


def main() -> int:
    donor, fallback = Gltf(police.CLIP_DONOR), Gltf(police.FALLBACK_CLIP_GLB)
    meta = json.loads(police.META.read_text())
    info_of = police.DONOR_INFO
    cache = {}
    only = tuple(sys.argv[1:])
    todo = [(pid, spec, police.OUT / f"{pid}.glb") for pid, spec in VARIANTS.items()]
    todo.append(("meena", MEENA, police.OUT / "quest" / "meena.glb"))
    for pid, (source, height, (width, depth), jaw, change, skin_gain, mole, pottu, cloth), out in todo:
        if only and not pid.startswith(only):
            continue
        base_height = SOURCES[source][0]
        if source not in cache:
            police.SRC, police.HEIGHT, police.WORK = SRC / f"{source}.glb", base_height, SRC / "_work"
            _, rig, part, tex = police.load()
            pos, bone = police.texel_map(part)
            keep, police.TRIS = police.TRIS, TRIS
            small = police.simplify(part)
            police.TRIS = keep
            cache[source] = (rig.pose(rig.rest), small, np.asarray(tex, float), pos, bone)
        pose_rest, part, tex, pos, bone = cache[source]
        painted = repaint(source, tex, pos, bone, skin_gain, mole, pottu, cloth)
        shaped, rest = build(features(source, part, jaw, change), pose_rest, height / base_height, width, depth)
        base, extra = police.clips_for(rest, tuple(police.CLIPS), donor, fallback)
        if source in CHILDREN:  # a child only ever steps out of the way, never goes down
            for clip in ("stumble", "fallen", "get_up"):
                extra.pop(clip, None)
        police.pack(out, shaped, rest, painted, base, extra)
        print("OK  ", pid, len(part["idx"]) // 3, "tris")
        if pid == "meena":
            continue
        info = {"walk_speed": round(info_of["walk_speed_172"] * height / 1.72, 3), "height": height,
                "credit": "Owner's Tripo character; colours, small marks and proportions varied"}
        for key in ("run_speed", "flee_speed", "flee_look_speed"):
            info[key] = round(info_of[key] * height / info_of["height"], 3)
        info["moves"] = {n: [round(float(c["move"][0]), 3), round(float(c["move"][2]), 3), round(c["duration"], 3)]
                         for n, c in extra.items() if n != "run"}
        meta["people"][pid] = info
    police.META.write_text(json.dumps(meta, indent=1, sort_keys=True))
    add_mouth.main([])
    return 0


if __name__ == "__main__":
    sys.exit(main())
