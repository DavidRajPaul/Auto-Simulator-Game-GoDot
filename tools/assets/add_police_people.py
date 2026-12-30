#!/usr/bin/env python3
"""The owner's Tripo traffic constable, and everyday men made from the same body.

The source is one rigged Tripo GLB (65 Mixamo bones, ~9.8k triangles, 2048 px textures), kept out of
git in assets_src/incoming/models/police/police_src.glb. It becomes:
  * assets/models/police/traffic_constable.glb: 22-bone rig, one 1024 px texture, idle / walk /
    wave / talk, a name plate. Used by scripts/world/TrafficPolice.gd only.
  * assets/models/people/man_*.glb: the same body with the cap turned into hair, other clothes and
    small face changes (moustache, grey hair, skin tone). The face SHAPE is never touched. These are
    ordinary pedestrians (people.json), simplified to about 6k triangles with face and hands kept.
Clips are copied from mixamo_ch22.glb. Matt material (the Tripo export looked wet).

Usage: python3 tools/assets/add_police_people.py
"""
from __future__ import annotations

import io
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import people_detail as detail  # noqa: E402
from add_mixamo_clips import add_clips, bake, write_glb, CLIPS, META  # noqa: E402
from gltf_rig import Gltf, arc, mat_to_quat, orthonormal  # noqa: E402
import add_mouth  # noqa: E402
from process_people import KEEP, OUT, Rig, bake_clip, extract_mesh, write_character  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets_src" / "incoming" / "models" / "police" / "police_src.glb"
WORK = SRC.parent / "_work"
POLICE_OUT = ROOT / "assets" / "models" / "police"
# Kept outside the shipped assets (Dec 29: neither model walks the streets any more).
CLIP_DONOR = Path(__file__).resolve().parent / "clip_donor" / "mixamo_ch22.glb"
FALLBACK_CLIP_GLB = CLIP_DONOR.with_name("young_man.glb")
DONOR_INFO = json.loads(CLIP_DONOR.with_name("donor.json").read_text())
POLICE_CLIPS = ("wave", "talk", "talk_2")
SIZE = 1024
HEIGHT = 1.74  # with the cap
NAME_ON_PLATE = "R. KUMAR"  # made up
TRIS = 6200  # civilians
BELT = (0.932, 1.002)  # height of the belt on the source body

VARIANTS = {
    # id: height m, shirt, second shirt colour (check / stripe), trousers, moustache, grey hair, skin gain
    "man_check_blue": (1.72, (66, 100, 150), (118, 148, 190), (48, 50, 58), "keep", False, 1.0),
    "man_elder_green": (1.66, (152, 184, 132), (132, 162, 114), (92, 70, 52), "grey", True, 0.93),
    "man_clean_maroon": (1.76, (132, 40, 48), (132, 40, 48), (52, 76, 112), "french", False, 1.10),
}


def load():
    g = Gltf(SRC)
    rig = Rig(g, 0, HEIGHT)
    p = extract_mesh(rig)[0]
    rig.fit(p["pos"])
    p["pos"] = np.array([rig.norm_point(v) for v in p["pos"]])
    p["nrm"] = p["nrm"] @ rig.turn.T
    soften_shoulders(p, rig.pose(rig.rest))
    tex_i = g.j["textures"][g.j["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]
    view = g.j["bufferViews"][g.j["images"][tex_i]["bufferView"]]
    start = view.get("byteOffset", 0)
    tex = Image.open(io.BytesIO(g.glb_bin[start:start + view["byteLength"]])).convert("RGB")
    return g, rig, p, tex.resize((SIZE, SIZE), Image.LANCZOS)


def soften_shoulders(p, pose_rest, radius=0.11, steps=12) -> None:
    """Averages the skin weights round each shoulder joint with the neighbouring vertices, so the
    shoulder rolls over when the arm comes down instead of leaving a corner standing up."""
    n = len(p["pos"])
    _, weld = np.unique(np.round(p["pos"], 4), axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    m = weld.max() + 1
    w = np.zeros((m, len(KEEP)))
    pos = np.zeros((m, 3))
    for v in range(n):
        pos[weld[v]] = p["pos"][v]
        row = np.zeros(len(KEEP))
        np.add.at(row, p["J"][v], p["W"][v])
        w[weld[v]] = row
    tri = weld[p["idx"].reshape(-1, 3)]
    edges = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    edges = np.concatenate([edges, edges[:, ::-1]])
    near = np.zeros(m, bool)
    for side in ("LeftArm", "RightArm"):
        near |= np.linalg.norm(pos - pose_rest[side][1], axis=1) < radius
    for _ in range(steps):
        total = np.zeros_like(w)
        count = np.zeros(m)
        np.add.at(total, edges[:, 0], w[edges[:, 1]])
        np.add.at(count, edges[:, 0], 1.0)
        w[near] = 0.5 * w[near] + 0.5 * total[near] / np.maximum(count[near], 1.0)[:, None]
    for v in range(n):
        if near[weld[v]]:
            top = np.argsort(-w[weld[v]])[:4]
            p["J"][v] = top
            p["W"][v] = w[weld[v]][top] / w[weld[v]][top].sum()


def quat_to_mat(q):
    x, y, z, w = q / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def signal_clip(pose_rest, idle, seconds=2.8):
    """A Chennai constable waving traffic on: the right arm goes out to the side and the forearm
    sweeps in towards the chest twice. Built on the first idle frame."""
    n = int(seconds * 30) + 1
    times = np.linspace(0.0, seconds, n)
    base = {b: idle["rot"][b][0].copy() for b in KEEP}
    rot = {b: [base[b].copy() for _ in range(n)] for b in KEEP}
    chain = ["Hips", "Spine", "Spine1", "Spine2", "RightShoulder"]
    parent = np.eye(3)
    for b in chain:
        parent = parent @ quat_to_mat(base[b])

    def local_dir(bone, child):
        return pose_rest[bone][0].T @ (pose_rest[child][1] - pose_rest[bone][1])

    def aim(parent_rot, bone, child, want):
        now = parent_rot @ quat_to_mat(base[bone])
        return arc(now @ local_dir(bone, child), np.array(want, float)) @ now

    upper_want = (-0.97, -0.05, 0.22)  # out to his right, a little forward
    for i, t in enumerate(times):
        lift = min(1.0, t / 0.45, max(0.0, (seconds - t) / 0.45))
        lift = lift * lift * (3.0 - 2.0 * lift)
        sweep = 0.5 - 0.5 * np.cos(np.clip((t - 0.45) / (seconds - 0.9), 0.0, 1.0) * 4.0 * np.pi)
        upper = aim(parent, "RightArm", "RightForeArm", upper_want)
        out_dir = np.array([-0.93, 0.05, 0.36])
        in_dir = np.array([0.15, 0.93, 0.34])
        fore_want = out_dir * (1.0 - sweep) + in_dir * sweep
        fore = aim(upper, "RightForeArm", "RightHand", fore_want)
        for bone, local in (("RightArm", parent.T @ upper), ("RightForeArm", upper.T @ fore)):
            q = mat_to_quat(orthonormal(local))
            r = base[bone] if np.dot(base[bone], q) >= 0 else -base[bone]
            m = r * (1.0 - lift) + q * lift
            rot[bone][i] = m / np.linalg.norm(m)
    return {"times": times, "rot": rot, "hips": np.tile(idle["hips"][0], (n, 1)), "duration": seconds}


def texel_map(p):
    """For every texture pixel: 3D position and dominant bone of the surface drawn there."""
    pos = np.full((SIZE, SIZE, 3), np.nan)
    bone = np.full((SIZE, SIZE), -1)
    uv = p["uv"] * SIZE - 0.5
    main = p["J"][np.arange(len(p["J"])), p["W"].argmax(1)]
    for tri in p["idx"].reshape(-1, 3):
        a, b, c = uv[tri]
        lo = np.floor(np.minimum(np.minimum(a, b), c) - 2).astype(int).clip(0, SIZE - 1)
        hi = np.ceil(np.maximum(np.maximum(a, b), c) + 2).astype(int).clip(0, SIZE - 1)
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9:
            continue
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        w1 = ((xs - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (ys - a[1])) / det
        w2 = ((b[0] - a[0]) * (ys - a[1]) - (xs - a[0]) * (b[1] - a[1])) / det
        w0 = 1.0 - w1 - w2
        edge = 1.5 / max(np.sqrt(abs(det)), 1.0)
        inside = (w0 >= -edge) & (w1 >= -edge) & (w2 >= -edge)
        # Padding pixels never overwrite a pixel that lies truly inside another triangle.
        strict = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
        use = inside & (strict | (bone[ys, xs] < 0))
        xyz = w0[..., None] * p["pos"][tri[0]] + w1[..., None] * p["pos"][tri[1]] + w2[..., None] * p["pos"][tri[2]]
        pos[ys[use], xs[use]] = xyz[use]
        bone[ys[use], xs[use]] = main[tri[0]]
    return pos, bone


def bones(bone, *names):
    return np.isin(bone, [KEEP.index(n) for n in names])


def name_plate(tex: np.ndarray, pos, bone) -> None:
    lum = tex.mean(2)
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    plate = bones(bone, "Spine", "Spine1", "Spine2", "RightShoulder") & (x < -0.02) & (x > -0.16) \
        & (y > 1.26) & (y < 1.42) & (z > 0.04) & (lum < 70)
    if plate.sum() < 20:
        print("     name plate not found")
        return
    x0, x1 = np.percentile(x[plate], [2, 98])
    y0, y1 = np.percentile(y[plate], [2, 98])
    img = Image.new("L", (128, 32), 0)
    d = ImageDraw.Draw(img)
    font = ImageFont.load_default(size=24)
    box = d.textbbox((0, 0), NAME_ON_PLATE, font=font)
    d.text(((128 - box[2]) / 2, (32 - box[3] - box[1]) / 2), NAME_ON_PLATE, fill=255, font=font)
    mask = np.asarray(img, float) / 255.0
    u = ((x[plate] - x0) / (x1 - x0) * 127).clip(0, 127).astype(int)
    v = ((y1 - y[plate]) / (y1 - y0) * 31).clip(0, 31).astype(int)
    k = mask[v, u][:, None]
    tex[plate] = tex[plate] * (1 - k) + np.array([235.0, 235.0, 225.0]) * k


def uncap(p):
    """Presses the peaked cap onto the skull, so the same head can wear hair instead."""
    pos, nrm = p["pos"].copy(), p["nrm"].copy()
    head = p["J"][np.arange(len(pos)), p["W"].argmax(1)] == KEEP.index("Head")
    cap = head & (pos[:, 1] > 1.603)
    centre = np.array([0.0, 1.585, 0.020])
    radii = np.array([0.090, 0.113, 0.106])
    d = (pos[cap] - centre) / radii
    n = np.linalg.norm(d, axis=1, keepdims=True)
    d = d / np.maximum(n, 1e-6)
    pos[cap] = centre + d * radii
    out = d / radii
    nrm[cap] = out / np.linalg.norm(out, axis=1, keepdims=True)
    return dict(p, pos=pos, nrm=nrm), cap


def clumps(x, y, z):
    """Short-hair grain from 3D position (no seams where the texture islands meet)."""
    out = 1.0
    for scale, amp, seed in ((260.0, 0.22, 3.0), (620.0, 0.16, 11.0), (110.0, 0.12, 5.0)):
        h = np.sin(np.floor(np.nan_to_num(x) * scale) * 12.9898 + np.floor(np.nan_to_num(y) * scale * 0.45) * 78.233
                   + np.floor(np.nan_to_num(z) * scale) * 37.719 + seed) * 43758.5453
        out = out + amp * (np.mod(h, 1.0) - 0.5) * 2.0
    return out


def french_beard(out, base, pos, head):
    """A trimmed moustache that curves down into a rounded chin beard, lips clear (lip line y = 1.515)."""
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    ax = np.abs(x)
    front = (z > 0.05) & (y > 1.44) & (y < 1.56)
    # Paint the old moustache and its pale rim out with the skin beside it, leaving the lips alone.
    lum = out.mean(2)
    near = head & (z > 0.085) & (y > 1.545) & (y < 1.556) & (ax > 0.018) & (ax < 0.038) & (lum > 60)
    skin = np.median(out[near], 0) if near.any() else base
    above = np.clip((y - 1.5180) / 0.004 + 0.5, 0.0, 1.0)
    beside = np.clip((ax - 0.0285) / 0.004 + 0.5, 0.0, 1.0) * np.clip((y - 1.502) / 0.006, 0.0, 1.0)
    w = np.maximum(above, beside) * np.clip((0.048 - ax) / 0.008, 0.0, 1.0) * np.clip((1.543 - y) / 0.006, 0.0, 1.0)
    w = (w * front)[..., None]
    grain0 = np.random.default_rng(5).normal(1.0, 0.025, x.shape)[..., None]
    out = out * (1.0 - w) + skin * grain0 * w

    rng = np.random.default_rng(11)
    wob = rng.normal(0.0, 0.0006, x.shape)

    def stroke(points, widths, feather=0.0035):
        k = np.zeros(x.shape)
        for (p, q), (w0, w1) in zip(zip(points[:-1], points[1:]), zip(widths[:-1], widths[1:])):
            d = np.array(q) - np.array(p)
            t = np.clip(((ax - p[0]) * d[0] + (y - p[1]) * d[1]) / (d @ d), 0.0, 1.0)
            dist = np.hypot(ax - p[0] - t * d[0], y - p[1] - t * d[1]) + wob
            k = np.maximum(k, np.clip((w0 + (w1 - w0) * t - dist) / feather + 0.5, 0.0, 1.0))
        return k

    tache = stroke([(0.0, 1.5262), (0.014, 1.5258), (0.027, 1.5205), (0.033, 1.5130)],
                   [0.0050, 0.0056, 0.0040, 0.0024])
    sides = stroke([(0.033, 1.5130), (0.031, 1.4990), (0.022, 1.4870), (0.010, 1.4815)],
                   [0.0022, 0.0030, 0.0048, 0.0070])
    chin = np.clip((1.0 - np.hypot(x / 0.021, (y - 1.4835) / 0.0120) + wob * 40.0) / 0.3 + 0.5, 0.0, 1.0)
    soul = stroke([(0.0, 1.5030), (0.0, 1.4930)], [0.0036, 0.0046])
    k = np.maximum.reduce([tache, sides * 0.85, chin, soul * 0.9]) * front
    grain = rng.normal(1.0, 0.2, x.shape)[..., None]
    k = (k * 0.9)[..., None]
    return out * (1.0 - k) + np.array([38.0, 27.0, 21.0]) * grain * k


def repaint(tex, pos, bone, spec):
    _, shirt, second, trousers, moustache, grey, skin_gain = spec
    out = tex.copy()
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    r, g, b = tex[..., 0], tex[..., 1], tex[..., 2]
    lum = tex.mean(2)
    spread = tex.max(2) - tex.min(2)
    rng = np.random.default_rng(7)
    noise = rng.normal(1.0, 0.07, lum.shape)[..., None]
    torso = bones(bone, "Hips", "Spine", "Spine1", "Spine2", "Neck", "LeftShoulder", "RightShoulder",
                  "LeftArm", "RightArm")
    skin_like = (r > g * 1.18) & (g >= b * 0.95) & (lum < 170)
    # Shirt: everything white above the belt, plus the whistle cord and name plate on the chest.
    # No skin shows on the front of the chest: the plate's warm dark edge texels are cloth too.
    skin_like &= ~(torso & (y > 1.05) & (y < 1.40) & (np.abs(x) < 0.17) & (z > 0.0))
    shade = np.where(lum < 135, 0.93, np.clip(lum / 235.0, 0.55, 1.08))[..., None]
    shirt_px = torso & (y > 0.995) & (y < 1.50) & ~skin_like
    check = (np.mod(x * 24.0, 1.0) < 0.14) | (np.mod(y * 24.0, 1.0) < 0.14)
    cloth = np.where(check[..., None], np.array(second, float), np.array(shirt, float))
    out[shirt_px] = (cloth * shade)[shirt_px]
    # Belt and buckle become a plain waistband.
    legs = bones(bone, "Hips", "Spine", "Spine1", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot",
                 "RightFoot")
    belt_band = (y > BELT[0]) & (y < BELT[1]) & (np.abs(x) < 0.17)
    leather = legs & (y > 0.90) & (y < 1.05) & (r > g * 1.5) & (r > 60)
    belt = (belt_band & ~skin_like) | leather
    shirt_px &= ~belt
    khaki = legs & ~belt & (y > 0.10) & (y <= BELT[0] + 0.02) & (r > b + 8) & (g > r * 0.62) & (lum > 30)
    weave = np.clip(lum / 140.0, 0.45, 1.2)[..., None]
    out[khaki] = (np.array(trousers, float) * weave * noise)[khaki]
    out[belt] = (np.array(trousers, float) * 0.55)
    # Skin tone (face, neck, arms, hands): a gentle change only.
    skin = (y > 0.75) & skin_like & ~khaki & ~belt & ~shirt_px
    out[skin] = np.clip(tex[skin] * skin_gain, 0, 255)
    head = bones(bone, "Head")
    base = np.median(tex[head & (y > 1.555) & (y < 1.575) & (z > 0.08) & skin_like], 0) * skin_gain
    tache = head & (z > 0.07) & (y > 1.508) & (y < 1.546) & (np.abs(x) < 0.050) & (lum < 82)
    if moustache == "french":
        out = french_beard(out, base, pos, head)
    elif moustache == "grey":
        out[tache] = (np.array([168.0, 164.0, 158.0]) * noise)[tache]
    # The cap area: hair on top, sides and back; forehead skin at the front.
    hair_colour = np.array([150.0, 148.0, 145.0]) if grey else np.array([30.0, 23.0, 17.0])
    strands = (1.0 + (clumps(x, y, z) - 1.0) * (0.35 if grey else 1.0))[..., None]
    hairline = 1.634 - 2.2 * x * x + 0.0015 * np.sin(x * 420.0)
    crown = head & (y > 1.595)
    skin_fill = base * 0.84 * rng.normal(1.0, 0.02, lum.shape)[..., None]
    hair = hair_colour * strands
    # Soft edge: hair thins into the forehead over 8 mm; temples stay covered.
    k = np.clip((y - hairline) / 0.010 + 0.5, 0.0, 1.0)
    k = np.where(z > 0.062, k, 1.0)[..., None]
    out[crown] = (hair * k + skin_fill * (1.0 - k))[crown]
    # The cap's painted shadow below the old brim: fade it into the new forehead (brows kept).
    under = head & (z > 0.062) & (y > 1.592) & (y <= 1.622) & (lum > 52)
    t = (np.clip((y - 1.592) / 0.030, 0.0, 1.0) * 0.6 + 0.4 * (y > 1.600))[..., None]
    out[under] = (out * (1.0 - t) + skin_fill * t)[under]
    if moustache == "french":  # bare forehead: one even skin tone, then fresh eyebrows over it
        front = head & (z > 0.062) & (y > 1.580) & (y < 1.665)
        bridge = head & (z > 0.09) & (y > 1.562) & (y < 1.576) & (np.abs(x) < 0.010) & skin_like
        tone = np.median(out[bridge], 0) if bridge.any() else base
        w = np.clip((y - 1.589) / 0.005, 0.0, 1.0) * np.clip((hairline - y) / 0.008 + 0.5, 0.0, 1.0)
        w = (w * front)[..., None]
        out = out * (1.0 - w) + tone * rng.normal(1.0, 0.025, lum.shape)[..., None] * w
        ax = np.abs(x)
        arch = 1.5895 + 0.0040 * np.sin(np.clip((ax - 0.010) / 0.038, 0.0, 1.0) * np.pi * 0.75)
        thick = 0.0034 * np.clip((0.050 - ax) / 0.020, 0.25, 1.0)
        brow = np.clip((thick - np.abs(y - arch)) / 0.0025 + 0.5, 0.0, 1.0)
        brow *= np.clip((ax - 0.009) / 0.004, 0.0, 1.0) * np.clip((0.050 - ax) / 0.004, 0.0, 1.0)
        brow = (brow * front * 0.85)[..., None]
        out = out * (1.0 - brow) + np.array([34.0, 24.0, 18.0]) * rng.normal(1.0, 0.18, lum.shape)[..., None] * brow
    if grey:
        side = head & (y > 1.515) & (lum < 62) & (z < 0.055)
        out[side] = (hair_colour * 0.9 * noise)[side]
    return bleed(np.clip(out, 0, 255), bone >= 0)


def bleed(tex, painted, steps=12):
    """Spreads the painted colours over the unused gaps, so mip-maps never show the old white."""
    tex, done = tex.copy(), painted.copy()
    for _ in range(steps):
        for axis, shift in ((0, 1), (0, -1), (1, 1), (1, -1)):
            take = ~done & np.roll(done, shift, axis)
            tex[take] = np.roll(tex, shift, axis)[take]
            done |= take
    return tex


CAPS = {"man_check_blue": "sports", "man_elder_green": "prayer", "man_clean_maroon": "hair"}  # on the head
SWATCH = 32  # rows at the bottom of the texture kept for the cap's cloth
SKULL = np.array([0.0, 1.585, 0.020])
SKULL_R = np.array([0.090, 0.113, 0.106])


def cap_mesh(style, head_pos):
    """Headwear or hair over the pressed skull: a dome shaped from the head's own vertices (plus a few
    mm). "sports" is a six-panel cap with a curved brim, top button and front badge, "prayer" a soft
    flat cap, "hair" a short side-swept cut with an uneven hairline.
    Returns (pos, nrm, uv inside the swatch 0..1, triangles)."""
    hair = style == "hair"
    seg, rings = (44, 11) if hair else (32, 8)
    front, side, back = {"sports": (1.632, 1.620, 1.606), "prayer": (1.643, 1.628, 1.614),
                         "hair": (1.656, 1.610, 1.573)}[style]
    rel = head_pos - SKULL
    reach = np.linalg.norm(rel, axis=1)
    dirs = rel / reach[:, None]

    def surface(phi, theta, lift):
        d = np.array([np.sin(phi) * np.cos(theta), np.sin(theta), np.cos(phi) * np.cos(theta)])
        r = 1.0 / np.linalg.norm(d / SKULL_R)
        close = (dirs @ d > np.cos(np.radians(11.0))) & (head_pos[:, 1] > min(back, side) - 0.004)
        if close.any():
            r = max(r, reach[close].max())
        return SKULL + d * (r + lift)

    def edge_y(phi):
        c = np.cos(phi)
        y = side + (front - side) * max(c, 0.0) ** 0.7 + (back - side) * max(-c, 0.0)
        if hair:  # a little back at the temples, small uneven tips along the edge
            y += 0.007 * np.exp(-((abs(np.angle(np.exp(1j * phi))) - 0.62) / 0.22) ** 2)
            y += 0.0024 * np.sin(phi * 31.0) + 0.0016 * np.sin(phi * 53.0)
            y += 0.014 * np.sin(phi) * max(c, 0.0) ** 2 - 0.007 * np.exp(-((np.angle(np.exp(1j * phi)) + 0.25) / 0.3) ** 2)
        return y

    pos, uv, tri = [], [], []

    def add(points, uvs, faces):
        start = len(pos)
        pos.extend(points)
        uv.extend(uvs)
        tri.extend([[start + a, start + b, start + c] for a, b, c in faces])

    grid, guv = [], []
    for j in range(rings + 1):
        for i in range(seg + 1):
            phi = 2.0 * np.pi * i / seg
            theta0 = np.arcsin(np.clip((edge_y(phi) - SKULL[1]) / 0.108, -1.0, 1.0))
            t = j / rings
            theta = theta0 + (np.pi / 2 - theta0) * t
            f = max(np.cos(phi), 0.0)
            if hair:
                # Thin at the hairline, fuller on top, swept up and to one side at the front.
                body = min(t * 3.0, 1.0)
                lift = 0.0006 + body * 0.0055 + 0.015 * f ** 1.5 * np.sin(min(t * 1.35, 1.0) * np.pi) \
                    * (1.0 + 0.35 * np.sin(phi)) + body * (1.0 - t) * 0.0022 * np.sin(phi * 17.0 + t * 9.0)
            elif style == "sports":
                # Structured front panel stands up; the back hugs the head.
                lift = 0.004 if j == 0 else 0.007 + 0.013 * f ** 2 * np.sin(min(t * 1.25, 1.0) * np.pi)
            else:
                lift = 0.004 if j == 0 else 0.006
            v = surface(phi, theta, lift)
            if style == "prayer":  # a soft flat crown
                top = SKULL[1] + 0.114
                if v[1] > top:
                    v[1] = top + (v[1] - top) * 0.25
            grid.append(v)
            guv.append((i / seg, 0.12 + 0.86 * t))
    faces = []
    for j in range(rings):
        for i in range(seg):
            a, b = j * (seg + 1) + i, j * (seg + 1) + i + 1
            c, d = a + seg + 1, b + seg + 1
            faces += [(a, b, d), (a, d, c)]
    add(grid, guv, faces)
    if style == "sports":
        apex = grid[-1]
        # Brim: long in the middle, rounded at the corners, curved down at the sides.
        span, steps, rows = np.radians(60.0), 14, 5
        top = []
        for k in range(rows + 1):
            t = k / rows
            for i in range(steps + 1):
                u = -1.0 + 2.0 * i / steps
                a = span * u
                root = surface(a, np.arcsin((edge_y(a) - SKULL[1]) / 0.108), 0.006)
                length = 0.074 * (1.0 - abs(u) ** 2.6)
                out = np.array([0.35 * u, 0.0, 1.0]) / np.linalg.norm([0.35 * u, 0.0, 1.0])
                drop = -0.017 * t - 0.022 * t * u * u
                top.append(root + out * length * t + np.array([0.0, drop * min(length / 0.05, 1.0), 0.0]))
        vf = []
        for k in range(rows):
            for i in range(steps):
                a, b = k * (steps + 1) + i, k * (steps + 1) + i + 1
                c, d = a + steps + 1, b + steps + 1
                vf += [(a, c, d), (a, d, b)]
        add(top, [(0.42, 0.6)] * len(top), vf)
        thick = np.array([0.0, 0.006, 0.0])
        add([v - thick for v in top], [(0.42, 0.02)] * len(top), [(a, c, b) for a, b, c in vf])
        # A stitched edge closes the gap between the two faces.
        rim = [rows * (steps + 1) + i for i in range(steps + 1)]
        edge = [top[i] for i in rim] + [top[i] - thick for i in rim]
        ef = []
        for i in range(steps):
            a, b, c, d = i, i + 1, i + steps + 1, i + steps + 2
            ef += [(a, c, d), (a, d, b)]
        add(edge, [(0.25, 0.02)] * len(edge), ef)
        # Button on the crown.
        n = 8
        ring = [apex + np.array([0.008 * np.sin(2 * np.pi * i / n), -0.001, 0.008 * np.cos(2 * np.pi * i / n)])
                for i in range(n)]
        add(ring + [apex + np.array([0.0, 0.006, 0.0])], [(0.42, 0.6)] * (n + 1),
            [(i, (i + 1) % n, n) for i in range(n)])
        # A plain round badge on the front panel.
        mid = 3
        centre = grid[mid * (seg + 1)]
        up = grid[(mid + 1) * (seg + 1)] - grid[(mid - 1) * (seg + 1)]
        up /= np.linalg.norm(up)
        right = np.array([1.0, 0.0, 0.0])
        normal = np.cross(right, up)
        normal /= np.linalg.norm(normal)
        disc = [centre + normal * 0.0035 + 0.012 * (np.cos(2 * np.pi * i / 10) * right + np.sin(2 * np.pi * i / 10) * up)
                for i in range(10)]
        add(disc + [centre + normal * 0.005], [(0.175, 0.02)] * 11,
            [(i, (i + 1) % 10, 10) for i in range(10)])
    pos = np.array(pos)
    tri = np.array(tri)
    nrm = np.zeros_like(pos)
    for a, b, c in tri:
        n = np.cross(pos[b] - pos[a], pos[c] - pos[a])
        nrm[[a, b, c]] += n
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-12)
    return pos, nrm, np.array(uv), tri


def add_cap(part, texture, style, mesh, k):
    """Puts the cap on a (scaled) body: cloth painted in a strip under the squeezed body texture."""
    pos, nrm, uv, tri = mesh
    body = SIZE - SWATCH
    out = np.zeros_like(texture)
    out[:body] = np.asarray(Image.fromarray(texture.astype(np.uint8)).resize((SIZE, body), Image.LANCZOS))
    u = np.arange(SIZE) / SIZE
    v = (np.arange(SWATCH) / SWATCH)[:, None]
    grain = clumps(u[None, :] * 0.6, v * 0.04, np.zeros((SWATCH, SIZE)))[..., None]
    if style == "sports":
        cloth = np.array([26.0, 27.0, 31.0]) * (1.0 + (grain - 1.0) * 0.35)
        cloth[:, (np.mod(u * 6.0, 1.0) < 0.012)] = (58.0, 60.0, 66.0)  # six panel seams
        badge = (u > 0.150) & (u < 0.200)
        stitch = (u > 0.230) & (u < 0.270)
    elif style == "hair":
        strand = clumps(u[None, :] * 3.0, v * 0.12, np.zeros((SWATCH, SIZE)))[..., None]
        flow = u[None, :] + 0.16 * v[:, :1] if v.ndim == 2 else u[None, :] + 0.16 * np.linspace(0, 1, SWATCH)[:, None]
        lock = 1.0 + (0.20 * np.sin(flow * 420.0) * np.sin(flow * 137.0 + 1.3) + 0.10 * np.sin(flow * 71.0))[..., None]
        cloth = np.array([33.0, 24.0, 18.0]) * (1.0 + (strand - 1.0) * 0.9) * lock
        cloth = np.repeat(cloth, 1, axis=0) if cloth.shape[0] == SWATCH else np.repeat(cloth, SWATCH, axis=0)
    else:
        cloth = np.array([232.0, 229.0, 218.0]) * (1.0 + (grain - 1.0) * 0.12)
        holes = (np.mod(u * 48.0, 1.0) < 0.35)[None, :] & (np.mod(v * 7.0, 1.0) < 0.3)
        cloth[holes] = (188.0, 184.0, 170.0)  # the crochet pattern
    if style != "hair":
        cloth[:4] *= 0.7
    if style == "sports":
        cloth[:4, badge] = (196.0, 160.0, 72.0)
        cloth[:4, stitch] = (62.0, 64.0, 70.0)  # brim edge
    out[body:] = np.clip(cloth, 0, 255)
    body_uv = part["uv"] * [1.0, body / SIZE]
    cap_uv = np.stack([0.002 + uv[:, 0] * 0.996, (body + 1 + uv[:, 1] * (SWATCH - 2)) / SIZE], 1)
    n = len(pos)
    J = np.zeros((n, 4), part["J"].dtype)
    J[:, 0] = KEEP.index("Head")
    W = np.zeros((n, 4), part["W"].dtype)
    W[:, 0] = 1.0
    merged = dict(part,
                  pos=np.concatenate([part["pos"], pos * k]), nrm=np.concatenate([part["nrm"], nrm]),
                  uv=np.concatenate([body_uv, cap_uv]), J=np.concatenate([part["J"], J]),
                  W=np.concatenate([part["W"], W]),
                  idx=np.concatenate([part["idx"].reshape(-1), tri.reshape(-1) + len(part["pos"])])
                  .astype(part["idx"].dtype).reshape((-1, *part["idx"].shape[1:])))
    return merged, out


def clips_for(pose_rest, names, donor: Gltf, fallback: Gltf):
    base_rig = Rig(fallback, 0, None)
    base_rig.fit_skeleton_only()
    order = [a.get("name", "") for a in fallback.j["animations"]]
    out = {n: bake_clip(pose_rest, base_rig, order.index(n), False) for n in ("walk", "idle")}
    donor_rig = Rig(donor, 0, None)
    extra = {}
    for i, a in enumerate(donor.j.get("animations", [])):
        n = a.get("name", "")
        if n in CLIPS and n in names:
            fps = CLIPS[n][2] if len(CLIPS[n]) > 2 else 30
            extra[n] = bake(pose_rest, donor_rig, CLIPS[n][1], fps, i)
    keep_posture(out | extra, pose_rest, {"rot": {b: [q.copy() for q in out["idle"]["rot"][b]] for b, _ in TORSO}})
    return out, extra


def quat_mul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return np.array([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz])


# Bones whose standing posture must stay the model's own.
TORSO = (("Hips", None), ("Spine", "Hips"), ("Spine1", "Spine"), ("Spine2", "Spine1"), ("Neck", "Spine2"), ("Head", "Neck"),
         ("LeftShoulder", "Spine2"), ("RightShoulder", "Spine2"))


def keep_posture(clips, pose_rest, idle, damp=0.5) -> None:
    """Keeps this body's own spine, neck and collar posture and takes only the movement from the
    borrowed clips. Turning these bones to point where the donor skeleton's bones point (what the
    retarget does) arched the constable's back: chest pushed out, a hollow under the neck."""
    def mean(q):
        q = np.array([x if np.dot(x, q[0]) >= 0 else -x for x in q])
        m = q.mean(0)
        return m / np.linalg.norm(m)

    reference = {b: mean(idle["rot"][b]) for b, _ in TORSO}
    standing = {n for n in clips if n == "idle" or n == "walk" or n.startswith(("talk", "wave", "drink"))}
    for name, clip in clips.items():
        frames = len(clip["times"])

        def collar_world(side, i):
            m = np.eye(3)
            for b in ("Hips", "Spine", "Spine1", "Spine2", side + "Shoulder"):
                m = m @ quat_to_mat(clip["rot"][b][i])
            return m

        # Where the upper arms point in the world, noted before the torso changes under them.
        arms = {s: [collar_world(s, i) @ quat_to_mat(clip["rot"][s + "Arm"][i]) for i in range(frames)]
                for s in ("Left", "Right")}
        legs = {s: [quat_to_mat(clip["rot"]["Hips"][i]) @ quat_to_mat(clip["rot"][s + "UpLeg"][i]) for i in range(frames)]
                for s in ("Left", "Right")}
        for b, parent in TORSO:
            # Falls, runs and dodges keep their own hips: a correction there would tip a lying body.
            if b == "Hips" and name not in standing:
                continue
            rest = mat_to_quat(pose_rest[parent][0].T @ pose_rest[b][0] if parent else pose_rest[b][0])
            # Standing clips: movement about their own average. Others keep their lean on top of it.
            ref = mean(clip["rot"][b]) if name in standing else reference[b]
            fix = quat_mul(rest, ref * np.array([-1.0, -1.0, -1.0, 1.0]))
            prev = None
            for i, q in enumerate(clip["rot"][b]):
                m = quat_mul(fix, q)
                if damp and b in ("Neck", "Head"):
                    m = (1.0 - damp) * m + damp * (rest if np.dot(m, rest) >= 0 else -rest)
                m /= np.linalg.norm(m)
                if prev is not None and np.dot(m, prev) < 0:
                    m = -m
                clip["rot"][b][i] = prev = m
        for side, worlds in arms.items():
            prev = None
            for i, w in enumerate(worlds):
                q = mat_to_quat(orthonormal(collar_world(side, i).T @ w))
                if prev is not None and np.dot(q, prev) < 0:
                    q = -q
                clip["rot"][side + "Arm"][i] = prev = q
        for side, worlds in legs.items():
            prev = None
            for i, w in enumerate(worlds):
                q = mat_to_quat(orthonormal(quat_to_mat(clip["rot"]["Hips"][i]).T @ w))
                if prev is not None and np.dot(q, prev) < 0:
                    q = -q
                clip["rot"][side + "UpLeg"][i] = prev = q


def pack(path: Path, part, pose_rest, texture: np.ndarray, base_clips, extra) -> None:
    """One GLB: mesh, rig, embedded texture, clips."""
    WORK.mkdir(parents=True, exist_ok=True)
    raw = WORK / (path.stem + ".gltf")
    write_character(raw, [part], WORK / (path.stem + ".jpg"), False, pose_rest, base_clips)
    doc = json.loads(raw.read_text())
    binary = bytearray(raw.with_suffix(".bin").read_bytes())
    data = io.BytesIO()
    Image.fromarray(texture.astype(np.uint8)).save(data, "JPEG", quality=90)
    while len(binary) % 4:
        binary.append(0)
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(data.getvalue())})
    binary += data.getvalue()
    doc["images"] = [{"bufferView": len(doc["bufferViews"]) - 1, "mimeType": "image/jpeg", "name": "0"}]
    doc["buffers"] = [{"byteLength": len(binary)}]
    path.parent.mkdir(parents=True, exist_ok=True)
    write_glb(path, doc, bytes(binary))
    add_clips(path, extra)


def simplify(p):
    """About TRIS triangles, taken mostly from the body so faces and fingers keep their shape."""
    region = detail.vertex_regions(p, KEEP)
    pos, nrm, uv, J, W, region, idx = detail.weld(p["pos"], p["nrm"], p["uv"], p["J"], p["W"], region,
                                                  p["idx"])[:7]
    res = detail.simplify_by_region(pos, nrm, uv, J, W, region, idx, TRIS - 2200, 1500, 800)
    return dict(p, pos=res[0], nrm=res[1], uv=res[2], J=res[3], W=res[4], idx=res[6])


def main() -> int:
    g, rig, part, tex = load()
    tex = np.asarray(tex, float)
    pose_rest = rig.pose(rig.rest)
    donor, fallback = Gltf(CLIP_DONOR), Gltf(FALLBACK_CLIP_GLB)
    meta = json.loads(META.read_text())
    donor_info = DONOR_INFO

    pos, bone = texel_map(part)
    police_tex = tex.copy()
    name_plate(police_tex, pos, bone)
    base, extra = clips_for(pose_rest, POLICE_CLIPS, donor, fallback)
    base["signal"] = signal_clip(pose_rest, base["idle"])
    extra.pop("wave", None)
    pack(POLICE_OUT / "traffic_constable.glb", part, pose_rest, police_tex, base, extra)
    print("OK   traffic_constable:", len(part["idx"]) // 3, "tris")

    bare, _ = uncap(part)
    pos, bone = texel_map(bare)
    np.savez_compressed(WORK / "texels.npz", pos=pos, bone=bone)
    for pid, spec in VARIANTS.items():
        height = spec[0]
        # The bare head is shorter than the cap: scale so the man, not the cap, has this height.
        k = height / bare["pos"][:, 1].max()
        sized = dict(bare, pos=bare["pos"] * k)
        rest = {n: (rot, at * k) for n, (rot, at) in pose_rest.items()}
        sized = simplify(sized)
        base, extra = clips_for(rest, tuple(CLIPS), donor, fallback)
        painted = repaint(tex, pos, bone, spec)
        if pid in CAPS:
            head = bare["pos"][bare["J"][np.arange(len(bare["pos"])), bare["W"].argmax(1)] == KEEP.index("Head")]
            sized, painted = add_cap(sized, painted, CAPS[pid], cap_mesh(CAPS[pid], head), k)
        pack(OUT / f"{pid}.glb", sized, rest, painted, base, extra)
        info = {"walk_speed": round(DONOR_INFO["walk_speed_172"] * height / 1.72, 3),
                "height": height,
                "credit": "Owner's Tripo character (traffic constable body), clothes and hair repainted"}
        for key in ("run_speed", "flee_speed", "flee_look_speed"):
            if key in donor_info:
                info[key] = round(donor_info[key] * height / donor_info["height"], 3)
        info["moves"] = {n: [round(float(c["move"][0]), 3), round(float(c["move"][2]), 3), round(c["duration"], 3)]
                         for n, c in extra.items() if n != "run"}
        meta["people"][pid] = info
        print("OK  ", pid, len(sized["idx"]) // 3, "tris")
    META.write_text(json.dumps(meta, indent=1, sort_keys=True))
    add_mouth.main([])
    return 0


if __name__ == "__main__":
    sys.exit(main())
