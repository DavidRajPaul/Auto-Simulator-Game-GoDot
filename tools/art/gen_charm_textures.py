#!/usr/bin/env python3
"""Generates the dashboard-charm texture atlas (albedo + normal), 512x512, original to this project.

Layout: 4x4 grid of 128 px cells (the face uses 2x2). Keep CELLS in step with scripts/vehicle/AutoCharms.gd.
Run: python3 tools/art/gen_charm_textures.py   (needs numpy + Pillow)
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 512
C = 128
rng = np.random.default_rng(7)
# name: (cx, cy, w, h) in cells
CELLS = {"face": (0, 0, 2, 2), "turban": (2, 0, 1, 1), "robe": (3, 0, 1, 1), "lemon": (2, 1, 1, 1),
         "chilli": (3, 1, 1, 1), "jasmine": (0, 2, 1, 1), "thread": (1, 2, 1, 1), "rubber": (2, 2, 1, 1),
         "metal": (3, 2, 1, 1), "leaf": (0, 3, 1, 1), "brass": (1, 3, 1, 1), "bulb": (2, 3, 1, 1), "chrome": (3, 3, 1, 1)}
alb = np.zeros((S, S, 3), np.float32)
hgt = np.zeros((S, S), np.float32)


def noise(h, w, scale, seed=None):
    g = np.random.default_rng(seed if seed is not None else int(rng.integers(1 << 30)))
    n = g.random((h, w)).astype(np.float32)
    img = Image.fromarray((n * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(scale))
    a = np.asarray(img, np.float32) / 255.0
    return (a - a.min()) / (a.max() - a.min() + 1e-6)


def put(name, rgb, height):
    cx, cy, w, h = CELLS[name]
    x0, y0 = cx * C, cy * C
    alb[y0:y0 + h * C, x0:x0 + w * C] = np.clip(rgb, 0, 1)
    hgt[y0:y0 + h * C, x0:x0 + w * C] = height


def col(r, g, b):
    return np.array([r, g, b], np.float32) / 255.0


def mix(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def cell_grid(w, h):
    y, x = np.mgrid[0:h * C, 0:w * C]
    return x / (w * C), y / (h * C)


# --- lemon: yellow rind, oil-gland pores, slight green tint, mottling
x, y = cell_grid(1, 1)
m = noise(C, C, 6)
pores = (noise(C, C, 0.9) > 0.72).astype(np.float32)
pores = np.asarray(Image.fromarray((pores * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7)), np.float32) / 255
rgb = mix(col(236, 205, 38), col(250, 228, 80), m)
rgb = mix(rgb, col(170, 170, 40), (noise(C, C, 10) > 0.8) * 0.4)
rgb = rgb * (1 - 0.18 * pores[..., None])
put("lemon", rgb, 0.6 * m - 0.9 * pores)

# --- green chilli: glossy skin with long streaks
x, y = cell_grid(1, 1)
streak = noise(C, C, 1.5, 11)
streak = np.asarray(Image.fromarray((streak * 255).astype(np.uint8)).resize((C, C)).filter(ImageFilter.GaussianBlur(1)), np.float32) / 255
long_n = noise(8, C, 2, 3)  # stretched along v
long_n = np.asarray(Image.fromarray((long_n * 255).astype(np.uint8)).resize((C, C), Image.BICUBIC), np.float32) / 255
rgb = mix(col(30, 110, 28), col(88, 178, 55), long_n)
rgb = rgb * (0.85 + 0.15 * np.sin(x * np.pi * 2)[..., None] ** 2)
put("chilli", rgb, 0.3 * long_n)

# --- jasmine petal: white with cream centre and fine radial veins (u across the petal, v base->tip)
x, y = cell_grid(1, 1)
veins = 0.5 + 0.5 * np.sin(x * 2 * np.pi * 7)
fade = np.clip(1 - y * 1.1, 0, 1)
rgb = mix(col(252, 250, 244), col(240, 232, 205), fade * 0.7 + 0.1 * noise(C, C, 3))
rgb = rgb * (1 - 0.05 * veins[..., None] * (1 - y[..., None]))
rgb = mix(rgb, col(250, 236, 238), np.clip((y - 0.8) * 3, 0, 1) * 0.5)  # blush at tips
put("jasmine", rgb, 0.25 * veins * (1 - y))

# --- cotton thread: twisted cream strands
x, y = cell_grid(1, 1)
tw = 0.5 + 0.5 * np.sin((x * 6 + y * 14) * np.pi)
rgb = mix(col(205, 196, 170), col(238, 232, 210), tw) * (0.9 + 0.1 * noise(C, C, 1)[..., None])
put("thread", rgb, tw * 0.8)

# --- rubber base
n = noise(C, C, 1.2)
put("rubber", np.stack([col(28, 28, 30)[i] * (0.8 + 0.4 * n) for i in range(3)], -1), 0.3 * n)

# --- brushed metal (spring)
x, y = cell_grid(1, 1)
bn = np.asarray(Image.fromarray((noise(C, 3, 1, 5) * 255).astype(np.uint8)).resize((C, C), Image.BICUBIC), np.float32) / 255
rgb = mix(col(150, 150, 156), col(215, 215, 222), bn)
put("metal", rgb, 0.1 * bn)

# --- brass horn: warm gold with long brushed streaks and a few dull patches
x, y = cell_grid(1, 1)
bn = np.asarray(Image.fromarray((noise(C, 4, 1, 9) * 255).astype(np.uint8)).resize((C, C), Image.BICUBIC), np.float32) / 255
dull = noise(C, C, 8)
rgb = mix(col(150, 105, 30), col(238, 196, 90), bn)
rgb = mix(rgb, col(120, 90, 40), (dull > 0.7).astype(np.float32) * 0.4)
put("brass", rgb, 0.15 * bn)

# --- green rubber bulb: matte teal with fine mottling
n = noise(C, C, 2)
x, y = cell_grid(1, 1)
rgb = mix(col(40, 140, 120), col(70, 175, 150), n)
put("bulb", rgb, 0.2 * n)

# --- chrome: smooth tube shading across u (bright core line, darker edges), constant along v
x, y = cell_grid(1, 1)
band = 0.5 + 0.5 * np.cos((x - 0.35) * 2 * np.pi)
rgb = mix(col(110, 112, 118), col(235, 238, 245), band ** 1.6)
put("chrome", rgb, np.zeros((C, C), np.float32))

# --- leaf / calyx
n = noise(C, C, 2)
put("leaf", mix(col(40, 110, 30), col(90, 160, 50), n), 0.4 * n)


def cloth(name, base, hi, border=None, stripe_gold=False):
    x, y = cell_grid(1, 1)
    gx, gy = x * C, y * C
    weave = 0.5 + 0.25 * np.sin(gx * 2.4) + 0.25 * np.sin(gy * 2.4)
    n = noise(C, C, 1.5)
    rgb = mix(base, hi, np.clip(weave * 0.6 + n * 0.4, 0, 1))
    if border is not None:
        band = (np.abs(y - 0.5) > 0.38) if stripe_gold else (((x + y) * 6) % 1 < 0.15)
        rgb = mix(rgb, border * (0.85 + 0.15 * weave[..., None]), band.astype(np.float32) * 0.9)
    put(name, rgb, weave * 0.9)


cloth("turban", col(235, 120, 20), col(255, 160, 50), col(240, 200, 70), True)
cloth("robe", col(150, 20, 24), col(190, 40, 40), col(235, 190, 60), False)

# --- bobblehead face (256x256): warm skin, eyes, brows, moustache, tilak, smile, ears, cheeks
F = 256
img = Image.new("RGB", (F, F))
px = np.zeros((F, F, 3), np.float32)
yy, xx = np.mgrid[0:F, 0:F]
n = noise(F, F, 3)
skin = mix(col(214, 150, 104), col(232, 172, 124), n)
cheek = np.exp(-(((xx - 128) / 90.0) ** 2 + ((yy - 140) / 45.0) ** 2))
skin = mix(skin, col(226, 120, 96), cheek * 0.35)
px[:] = skin
img = Image.fromarray((np.clip(px, 0, 1) * 255).astype(np.uint8))
d = ImageDraw.Draw(img)
# front of the head is the middle of the cell (u = 0.5). Sphere wraps, so features are narrow.
d.ellipse((92, 98, 118, 118), fill=(250, 248, 240))
d.ellipse((138, 98, 164, 118), fill=(250, 248, 240))
d.ellipse((101, 100, 114, 116), fill=(35, 22, 16))
d.ellipse((147, 100, 160, 116), fill=(35, 22, 16))
d.ellipse((105, 103, 109, 107), fill=(255, 255, 255))
d.ellipse((151, 103, 155, 107), fill=(255, 255, 255))
d.arc((88, 82, 120, 100), 200, 340, fill=(30, 20, 14), width=5)
d.arc((136, 82, 168, 100), 200, 340, fill=(30, 20, 14), width=5)
d.polygon([(128, 112), (122, 140), (134, 140)], fill=(196, 128, 88))  # nose shadow
# moustache
d.polygon([(128, 150), (96, 146), (84, 158), (98, 160), (128, 156), (158, 160), (172, 158), (160, 146)], fill=(24, 16, 12))
d.arc((104, 156, 152, 184), 20, 160, fill=(130, 40, 40), width=4)  # smile
d.rectangle((125, 70, 131, 90), fill=(200, 30, 30))  # tilak
img = img.filter(ImageFilter.GaussianBlur(0.6))
fa = np.asarray(img, np.float32) / 255
cx, cy, w, h = CELLS["face"]
alb[cy * C:cy * C + F, cx * C:cx * C + F] = fa
hgt[cy * C:cy * C + F, cx * C:cx * C + F] = 0.3 * n

# --- normal map from the height field
gy, gx = np.gradient(hgt)
strength = 2.0
nx, ny, nz = -gx * strength, -gy * strength, np.ones_like(hgt)
ln = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
nrm = np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5
Image.fromarray((np.clip(alb, 0, 1) * 255).astype(np.uint8)).save("assets/textures/charms_albedo.png", optimize=True)
Image.fromarray((nrm * 255).astype(np.uint8)).save("assets/textures/charms_normal.png", optimize=True)
print("wrote assets/textures/charms_albedo.png and charms_normal.png")
