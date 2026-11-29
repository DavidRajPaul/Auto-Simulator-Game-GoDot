#!/usr/bin/env python3
"""Bakes the owner's hero (assets/models/hero/namma_auto_hero.glb) into a static SEATED driver.

The hero file is a 78-joint skinned character in 33 mesh parts (= 33 draw calls), standing,
~1 m tall in file units, with walk/run/jump clips and no sitting pose. For the first release the
driver never leaves the auto, so the game needs him seated at the handlebar, once, cheaply:

  1. evaluate the rig at rest, then pose it in world space: hips flexed, knees bent, feet on the
     floor board, arms forward to the handlebar, a slight forward lean;
  2. linear-blend skin all 33 parts into that pose and merge them into ONE primitive with the
     hero's own texture (one material -> one draw call);
  3. scale to SEATED_HIP_TO_HEAD real metres, put the origin at the hip joint (the seat point),
     face +Z like every glTF in the project (AutoRickshawModel turns it to -Z);
  4. weld + seam-safe simplify to TRI_BUDGET.

Output: assets/models/hero/namma_auto_hero_seated.glb (+ report). The animated original stays
for the on-foot mode planned for a later release.
Usage: python3 tools/assets/bake_seated_hero.py
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import numpy as np
import trimesh
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gltf_rig import Gltf, arc  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "models" / "hero" / "namma_auto_hero.glb"
OUT = ROOT / "assets" / "models" / "hero" / "namma_auto_hero_seated.glb"
TMP = ROOT / "assets_src" / "incoming" / "models" / "_hero_seated_tmp.glb"
STANDING_HEIGHT_M = 1.70
TRI_BUDGET = 7000

# World-space bone directions for the seated pose (character faces +Z, +X is his left).
# Each entry: bone -> (child bone that marks its tip, target direction). Applied parent-first.
POSE = [
    ("Spine01", "Spine02", np.array([0.0, 1.0, 0.12])),        # slight forward lean
    # Legs (Nov 8 fix): the old pose (thighs sloping down, shins reaching forward) put the
    # sandals 13 cm through the floor board and out of the front cowl by the front wheel. The
    # driver's floor is high (hip-to-floor ~0.45 m), so knees rise a little and the shins tuck
    # back, feet flat on the board — test: run_phase9_tests "driver's feet stay inside the auto".
    ("L_Thigh", "L_Calf", np.array([0.10, 0.20, 1.0])),        # thighs forward, knees a bit up
    ("R_Thigh", "R_Calf", np.array([-0.10, 0.20, 1.0])),
    ("L_Calf", "L_Foot", np.array([0.03, -1.0, -0.5])),        # shins tucked back to the board
    ("R_Calf", "R_Foot", np.array([-0.03, -1.0, -0.5])),
    ("L_Foot", "L_ToeBase", np.array([0.05, -0.3, 1.0])),      # feet flat, toes forward
    ("R_Foot", "R_ToeBase", np.array([-0.05, -0.3, 1.0])),
    ("L_Upperarm", "L_Forearm", np.array([0.25, -0.6, 0.75])),  # arms forward and down
    ("R_Upperarm", "R_Forearm", np.array([-0.25, -0.6, 0.75])),
    ("L_Forearm", "L_Hand", np.array([0.0, -0.05, 1.0])),      # forearms level to the grips
    ("R_Forearm", "R_Hand", np.array([0.0, -0.05, 1.0])),
]


# Hands on the handlebar (Nov 29 owner photo: "it is not holding the accelerator"). The arm
# directions above only pointed the hands forward, open-palmed, over a cockpit that has no bar.
# Now each wrist is solved onto its grip (two-bone IK, elbow down and out), the forearm is rolled
# palm-down, and the fingers and thumb curl round the grip. Grip centres are in the AUTO's frame
# (driver faces -Z, his right hand on +X: the throttle). The bar is the auto model's OWN handlebar
# (player_auto.glb, sitting a little left of centre): AutoRickshawModel.GRIP_R / GRIP_L are its
# grip axes; these targets are those minus where the curled fist's centre lands relative to the
# wrist target (run_phase9_tests checks the fists close round both grips).
# Second pass (owner, same day, with photos of Chennai drivers: "like riding a Thunderbird bike"):
# an auto's bar is LOW, just over the dash. Upper arms hang by the body, elbows near the waist, and
# the forearm runs almost level from elbow to wrist, wrist straight, fist round the grip.
GRIPS_AUTO = {"R": np.array([0.235, 0.294, -0.635]), "L": np.array([-0.265, 0.294, -0.635])}
DRIVER_HIP_AUTO = np.array([0.0, -0.745 + 0.80, -0.20])
WRIST_BEHIND_GRIP = np.array([0.0, 0.01, 0.08])  # auto frame: wrist just behind the bar, straight
ELBOW_POLE = (0.3, -0.3, -1.0)  # file frame (x outward per side): elbows back and a little out/down
CURL_DEG = {1: 55.0, 2: 75.0, 3: 55.0}


def _rotate(g: Gltf, world: list[np.ndarray], bone: int, r: np.ndarray, pivot_at: np.ndarray | None = None) -> None:
    head = world[bone][:3, 3].copy() if pivot_at is None else pivot_at
    m = np.eye(4)
    m[:3, :3] = r
    m[:3, 3] = head - r @ head
    for d in _descendants(g, bone):
        world[d] = m @ world[d]


def _axis_angle(axis: np.ndarray, deg: float) -> np.ndarray:
    a = axis / np.linalg.norm(axis)
    t = np.radians(deg)
    k = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + np.sin(t) * k + (1 - np.cos(t)) * (k @ k)


def grip_pose(g: Gltf, world: list[np.ndarray], scale: float) -> None:
    """Puts both hands round the handlebar grips (see GRIPS_AUTO). Mutates `world`."""
    by = {n.get("name"): i for i, n in enumerate(g.nodes)}
    hip = world[by["Hip"]][:3, 3]

    def to_file(p_auto: np.ndarray) -> np.ndarray:
        d = (p_auto - DRIVER_HIP_AUTO) / scale
        return hip + np.array([-d[0], d[1], -d[2]])

    def pos(name: str) -> np.ndarray:
        return world[by[name]][:3, 3].copy()

    for side in ("L", "R"):
        out_x = 1.0 if side == "L" else -1.0  # file frame: +X is his left
        up, fore, hand = by[f"{side}_Upperarm"], by[f"{side}_Forearm"], by[f"{side}_Hand"]
        wrist = to_file(GRIPS_AUTO[side] + WRIST_BEHIND_GRIP)
        s_pos = pos(f"{side}_Upperarm")
        a = np.linalg.norm(pos(f"{side}_Forearm") - s_pos)
        b = np.linalg.norm(pos(f"{side}_Hand") - pos(f"{side}_Forearm"))
        sw = wrist - s_pos
        d = min(np.linalg.norm(sw), (a + b) * 0.999)
        u = sw / np.linalg.norm(sw)
        along = (a * a - b * b + d * d) / (2 * d)
        h = np.sqrt(max(a * a - along * along, 0.0))
        pole = np.array([out_x * ELBOW_POLE[0], ELBOW_POLE[1], ELBOW_POLE[2]])
        pole = pole - u * np.dot(pole, u)
        pole /= np.linalg.norm(pole)
        elbow = s_pos + u * along + pole * h
        _rotate(g, world, up, arc(pos(f"{side}_Forearm") - s_pos, elbow - s_pos))
        _rotate(g, world, fore, arc(pos(f"{side}_Hand") - pos(f"{side}_Forearm"), s_pos + u * d - pos(f"{side}_Forearm")))
        # Roll the forearm about itself so the knuckle line (index -> pinky) runs outward: palm down.
        axis = pos(f"{side}_Hand") - pos(f"{side}_Forearm")
        axis /= np.linalg.norm(axis)
        knuckles = pos(f"{side}_Pinky1") - pos(f"{side}_Index1")
        want = np.array([out_x, 0.0, 0.0])
        k_p = knuckles - axis * np.dot(knuckles, axis)
        w_p = want - axis * np.dot(want, axis)
        ang = np.degrees(np.arctan2(np.dot(np.cross(k_p, w_p), axis), np.dot(k_p, w_p)))
        _rotate(g, world, fore, _axis_angle(axis, ang))
        # Wrist straight: the hand carries on along the forearm.
        fwd = pos(f"{side}_Hand") - pos(f"{side}_Forearm")
        _rotate(g, world, hand, arc(pos(f"{side}_Mid1") - pos(f"{side}_Hand"), fwd))
        # Curl the four fingers towards the palm, joint by joint; the thumb wraps under.
        hdir = pos(f"{side}_Mid1") - pos(f"{side}_Hand")
        knuck = pos(f"{side}_Pinky1") - pos(f"{side}_Index1")
        palm = np.cross(hdir, knuck)
        if palm[1] > 0:  # palm faces down onto the bar
            palm = -palm
        for finger in ("Index", "Mid", "Ring", "Pinky"):
            for j in (1, 2, 3):
                bi = by[f"{side}_{finger}{j}"]
                nxt = f"{side}_{finger}{j + 1}"
                fd = (pos(nxt) - pos(f"{side}_{finger}{j}")) if nxt in by else hdir
                ax = np.cross(fd, palm)
                if np.linalg.norm(ax) > 1e-6:
                    _rotate(g, world, bi, _axis_angle(ax, CURL_DEG[j]))
        # Thumb: down past the inner end of the grip, then round under it towards the fingers.
        f_n = hdir / np.linalg.norm(hdir)
        p_n = palm / np.linalg.norm(palm)
        k_n = knuck / np.linalg.norm(knuck)
        for j, want in ((1, 0.55 * f_n + 0.75 * p_n - 0.1 * k_n), (2, 0.55 * f_n + 0.35 * p_n + 0.7 * k_n)):
            a_b, b_b = f"{side}_Thumb{j}", f"{side}_Thumb{j + 1}"
            _rotate(g, world, by[a_b], arc(pos(b_b) - pos(a_b), want))


def _descendants(g: Gltf, i: int) -> list[int]:
    out = [i]
    for c in g.nodes[i].get("children", []):
        out += _descendants(g, c)
    return out


def posed_world(g: Gltf, pose: list | None = None) -> list[np.ndarray]:
    world = [m.copy() for m in g.rest_world()]
    by_name = {n.get("name"): i for i, n in enumerate(g.nodes)}
    for bone, tip, target in (POSE if pose is None else pose):
        b, t = by_name[bone], by_name[tip]
        head = world[b][:3, 3].copy()
        cur = world[t][:3, 3] - head
        r = arc(cur, target)
        rot = np.eye(4)
        rot[:3, :3] = r
        pivot = np.eye(4)
        pivot[:3, 3] = head
        unpivot = np.eye(4)
        unpivot[:3, 3] = -head
        m = pivot @ rot @ unpivot
        for d in _descendants(g, b):
            world[d] = m @ world[d]
    return world


def skin(g: Gltf, world: list[np.ndarray]) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    sk = g.j["skins"][0]
    joints = sk["joints"]
    ibm = g.accessor(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    joint_m = np.array([world[j] @ ibm[k] for k, j in enumerate(joints)])
    pos_all, nrm_all, uv_all, idx_all = [], [], [], []
    base = 0
    for node in g.nodes:
        if "mesh" not in node:
            continue
        for prim in g.j["meshes"][node["mesh"]]["primitives"]:
            a = prim["attributes"]
            p = g.accessor(a["POSITION"])
            n = g.accessor(a["NORMAL"]) if "NORMAL" in a else np.zeros_like(p)
            uv = g.accessor(a["TEXCOORD_0"])
            jt = g.accessor(a["JOINTS_0"]).astype(int)
            wt = g.accessor(a["WEIGHTS_0"])
            wt = wt / np.maximum(wt.sum(1, keepdims=True), 1e-8)
            m = np.einsum("vk,vkij->vij", wt, joint_m[jt])
            ph = np.concatenate([p, np.ones((len(p), 1))], 1)
            pos_all.append(np.einsum("vij,vj->vi", m, ph)[:, :3])
            nn = np.einsum("vij,vj->vi", m[:, :3, :3], n)
            nrm_all.append(nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-8))
            uv_all.append(uv)
            idx = g.accessor(prim["indices"]).astype(int).reshape(-1)
            idx_all.append(idx + base)
            base += len(p)
    return np.concatenate(pos_all), np.concatenate(nrm_all), np.concatenate(uv_all), np.concatenate(idx_all)


def texture(g: Gltf, mode: str = "RGB") -> Image.Image:
    img = g.j["images"][0]
    bv = g.j["bufferViews"][img["bufferView"]]
    data = g.buffer(bv["buffer"])[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
    import io
    return Image.open(io.BytesIO(data)).convert(mode)


def bake(src: Path, out_path: Path, pose: list, hip_bone: str, standing_m: float, budget: int,
         grip: bool = False) -> dict:
    """Pose `src`'s rig, skin it into one textured mesh, origin at `hip_bone`, write `out_path`."""
    g = Gltf(src)
    rest = g.rest_world()
    by_name = {n.get("name"): i for i, n in enumerate(g.nodes)}
    # Standing height from the rest skin -> metres.
    p_rest, _, _, _ = skin(g, rest)
    scale = standing_m / (p_rest[:, 1].max() - p_rest[:, 1].min())
    world = posed_world(g, pose)
    if grip:
        grip_pose(g, world, scale)
    pos, nrm, uv, idx = skin(g, world)
    hip = world[by_name[hip_bone]][:3, 3]
    pos = (pos - hip) * scale
    tex = texture(g)
    # Characters with alpha-card hair (woman_coat) keep the cutout, or the cards bake to shards.
    cutout = any(m.get("alphaMode") == "MASK" for m in g.j.get("materials", []))
    if cutout:
        tex = texture(g, "RGBA")
    # trimesh stores glTF UVs with v flipped; give it its convention so the export round-trips.
    uv_t = np.column_stack([uv[:, 0], 1.0 - uv[:, 1]])
    mat = trimesh.visual.material.PBRMaterial(baseColorTexture=tex, metallicFactor=0.0, roughnessFactor=0.8,
                                              alphaMode="MASK" if cutout else None,
                                              alphaCutoff=0.5 if cutout else None, doubleSided=cutout or None)
    mesh = trimesh.Trimesh(vertices=pos, faces=idx.reshape(-1, 3), vertex_normals=nrm, process=False,
                           visual=trimesh.visual.TextureVisuals(uv=uv_t, material=mat))
    TMP.parent.mkdir(parents=True, exist_ok=True)
    mesh.export(TMP)
    subprocess.run(["node", str(ROOT / "tools" / "assets" / "seam_safe_simplify.mjs"), str(TMP), str(out_path), str(budget)],
                   check=True)
    TMP.unlink()
    out = trimesh.util.concatenate(trimesh.load(out_path, force="scene").dump())
    lo, hi = out.bounds
    return {"file": out_path.relative_to(ROOT).as_posix(), "triangles": int(len(out.faces)),
            "bounds_min": np.round(lo, 3).tolist(), "bounds_max": np.round(hi, 3).tolist(),
            "scale_from_file": round(float(scale), 4), "feet_below_hip_m": round(float(-lo[1]), 3)}


def main() -> int:
    print(json.dumps(bake(SRC, OUT, POSE, "Hip", STANDING_HEIGHT_M, TRI_BUDGET, grip=True), indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
