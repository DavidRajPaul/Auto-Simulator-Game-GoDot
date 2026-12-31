#!/usr/bin/env python3
"""Art for the T. Nagar (Usman Road) flyover's showrooms, all drawn here: invented shops, our own
emblems, no photographs.

assets/textures/usman_facades.png  4 x 4 cells of 256 px, one bay by one floor each.
assets/textures/usman_facades_lit.png  what glows of each cell at night (windows, displays).
assets/textures/usman_signs.png    2 columns x 8 rows of 1024 x 256 name boards, Tamil first.
assets/textures/usman_wall.png     the deck's pale parapet with white chevrons.
assets/textures/light_pool.png     the soft round pool a lamp throws.
Run from the repo root: python3 tools/art/make_usman_art.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures"
FONT = next((ROOT / "assets" / "fonts" / "baloo_thambi_2").glob("*.ttf"))
S = 256
GOLD = (214, 168, 70)

# Cell order is the style table in scripts/world/ShowroomKit.gd.
SIGNS = [  # Tamil, English, background, text, accent, emblem
    ("சண்முகா ஸ்டோர்ஸ்", "SHANMUGA STORES", (178, 20, 30), (255, 240, 200), GOLD, "lotus"),
    ("மெட்ராஸ் சில்க்ஸ்", "THE MADRAS SILKS", (90, 16, 60), (255, 230, 190), GOLD, "leaf"),
    ("பொன்னி பட்டு மாளிகை", "PONNI SILK HOUSE", (18, 96, 60), (255, 250, 230), GOLD, "ring"),
    ("ரத்தினம் தங்க மாளிகை", "RATNAM GOLD PALACE", (240, 236, 224), (130, 30, 30), GOLD, "gem"),
    ("லட்சுமி நகை மாளிகை", "LAKSHMI JEWELLERY", (120, 22, 40), (255, 222, 140), GOLD, "lotus"),
    ("மல்லிகை சில்க்ஸ்", "MALLIGAI SILKS", (236, 228, 204), (20, 90, 100), (20, 130, 130), "flower"),
    ("கே.எம்.எஸ் கோல்டு ஹவுஸ்", "KMS GOLD HOUSE", (30, 24, 20), (244, 206, 110), GOLD, "gem"),
    ("கே.வி.எஸ் திருமண பட்டு", "KVS WEDDING SILKS", (150, 24, 96), (255, 232, 244), GOLD, "leaf"),
    ("ஜெயம் டெக்ஸ்டைல்ஸ்", "JAYAM TEXTILES", (24, 50, 130), (240, 244, 255), (255, 196, 40), "ring"),
    ("வேலன் சில்க்ஸ்", "VELAN SILKS", (190, 70, 20), (255, 244, 220), (255, 214, 120), "flower"),
    ("நிதி ஜுவல்லர்ஸ்", "NIDHI JEWELLERS", (16, 60, 52), (250, 224, 150), GOLD, "gem"),
    ("மங்களம் நகைக்கடை", "MANGALAM JEWELLERS", (100, 18, 24), (255, 226, 160), GOLD, "ring"),
    ("வெற்றி ஸ்டோர்ஸ்", "VETRI STORES", (245, 196, 30), (70, 20, 10), (180, 30, 30), "flower"),
    ("அன்னம் பாத்திர மாளிகை", "ANNAM VESSEL MART", (20, 110, 150), (255, 255, 255), (255, 220, 90), "ring"),
    ("தங்கம் காலணிகள்", "THANGAM FOOTWEAR", (235, 235, 232), (30, 30, 34), (200, 40, 40), "leaf"),
    ("சுபம் ரெடிமேட்ஸ்", "SUBAM READYMADES", (60, 26, 110), (255, 240, 255), (255, 180, 60), "lotus"),
]


def font(draw, text, size, width):
    while True:
        f = ImageFont.truetype(str(FONT), size, layout_engine=ImageFont.Layout.RAQM)
        f.set_variation_by_name("ExtraBold")
        if draw.textlength(text, font=f) <= width or size <= 14:
            return f
        size -= 2


def emblem(d, kind: str, cx: int, cy: int, r: int, col, bg) -> None:
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col, width=7)
    r = int(r * 0.7)
    if kind in ("lotus", "flower", "leaf"):
        n = {"lotus": 5, "flower": 8, "leaf": 3}[kind]
        for k in range(n):
            a = -math.pi / 2 + (k - (n - 1) / 2) * (math.pi / 4 if kind != "flower" else math.tau / 8)
            tip = (cx + math.cos(a) * r, cy + math.sin(a) * r)
            side = a + math.pi / 2
            mid = (cx + math.cos(a) * r * 0.5, cy + math.sin(a) * r * 0.5)
            w = r * 0.22
            d.polygon([(cx, cy), (mid[0] + math.cos(side) * w, mid[1] + math.sin(side) * w), tip,
                       (mid[0] - math.cos(side) * w, mid[1] - math.sin(side) * w)], fill=col)
    elif kind == "gem":
        d.polygon([(cx - r, cy - r * 0.2), (cx - r * 0.5, cy - r * 0.7), (cx + r * 0.5, cy - r * 0.7),
                   (cx + r, cy - r * 0.2), (cx, cy + r)], fill=col)
        d.line((cx - r, cy - r * 0.2, cx + r, cy - r * 0.2), fill=bg, width=4)
    else:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col, width=12)
        d.ellipse((cx - r // 3, cy - r // 3, cx + r // 3, cy + r // 3), fill=col)


def signs() -> None:
    sheet = Image.new("RGB", (2048, 2048))
    for i, (ta, en, bg, fg, accent, kind) in enumerate(SIGNS):
        im = Image.new("RGB", (1024, 256), bg)
        d = ImageDraw.Draw(im)
        d.rectangle((8, 8, 1015, 247), outline=accent, width=6)
        emblem(d, kind, 122, 128, 92, accent, bg)
        d.text((616, 92), ta, font=font(d, ta, 104, 760), fill=fg, anchor="mm")
        d.text((616, 192), en, font=font(d, en, 56, 760), fill=fg, anchor="mm")
        sheet.paste(im, ((i % 2) * 1024, (i // 2) * 256))
    sheet.save(OUT / "usman_signs.png")


def speckle(d, rng, base, n=900, spread=12) -> None:
    for _ in range(n):
        x, y = rng.randrange(S), rng.randrange(S)
        g = rng.randrange(-spread, spread)
        d.rectangle((x, y, x + 2, y + 2), fill=tuple(max(0, min(255, c + g)) for c in base))


def glazing(d, lit, rng, box, tint=(46, 66, 92), warm=(255, 214, 150), mullions=2, glow=0.8) -> None:
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0)
        d.line((x0, y, x1, y), fill=tuple(int(c * (1.35 - 0.6 * t)) for c in tint))
    d.polygon([(x0, y1), (x0 + (x1 - x0) * 0.45, y0), (x0 + (x1 - x0) * 0.62, y0), (x0 + (x1 - x0) * 0.17, y1)],
              fill=tuple(min(255, c + 34) for c in tint))
    if lit is not None:
        lit.rectangle(box, fill=tuple(int(c * glow) for c in warm))
    for k in range(1, mullions + 1):
        x = x0 + (x1 - x0) * k // (mullions + 1)
        d.rectangle((x - 2, y0, x + 2, y1), fill=(150, 154, 160))
        if lit is not None:
            lit.rectangle((x - 3, y0, x + 3, y1), fill=(0, 0, 0))


def mannequins(d, lit, rng, y_floor=232, n=3, h=130) -> None:
    for k in range(n):
        x = int(S * (k + 0.5) / n)
        col = rng.choice([(170, 30, 60), (30, 110, 90), (200, 130, 30), (60, 50, 140), (180, 60, 130)])
        for dr, ink in ((d, col), (lit, tuple(c // 3 + 30 for c in col))):
            dr.ellipse((x - 9, y_floor - h, x + 9, y_floor - h + 20), fill=ink)
            dr.polygon([(x - 13, y_floor - h + 24), (x + 13, y_floor - h + 24), (x + 26, y_floor), (x - 26, y_floor)], fill=ink)
            dr.line((x - 11, y_floor - h + 28, x + 20, y_floor - 40), fill=GOLD if dr is d else (150, 120, 60), width=5)


def cell(style: int):
    rng = random.Random(100 + style)
    im = Image.new("RGB", (S, S), (200, 200, 196))
    lt = Image.new("RGB", (S, S), (0, 0, 0))
    d, lit = ImageDraw.Draw(im), ImageDraw.Draw(lt)
    if style == 0:  # white grid: deep piers, glass, mannequins
        d.rectangle((0, 0, S, S), fill=(232, 232, 228))
        glazing(d, lit, rng, (26, 22, 230, 222), mullions=1, glow=0.45)
        mannequins(d, lit, rng, 222, 2, 120)
        d.rectangle((0, 222, S, S), fill=(222, 222, 218))
    elif style == 1:  # blue mosaic with a gilded arch
        d.rectangle((0, 0, S, S), fill=(24, 60, 140))
        for y in range(0, S, 12):
            for x in range(0, S, 12):
                g = rng.randrange(-22, 30)
                d.rectangle((x, y, x + 10, y + 10), fill=(30 + g // 2, 74 + g, 160 + g))
        d.pieslice((50, 40, 206, 196), 180, 360, fill=GOLD)
        d.rectangle((50, 118, 206, 232), fill=GOLD)
        d.pieslice((62, 52, 194, 184), 180, 360, fill=(36, 50, 80))
        glazing(d, lit, rng, (62, 118, 194, 222), mullions=1)
        lit.pieslice((62, 52, 194, 184), 180, 360, fill=(190, 150, 90))
        for x in (20, 236):  # palm fronds in the mosaic
            for a in range(-160, -10, 24):
                d.line((x, 150, x + math.cos(math.radians(a)) * 40, 150 + math.sin(math.radians(a)) * 40), fill=GOLD, width=4)
            d.line((x, 150, x, 240), fill=GOLD, width=5)
    elif style == 2:  # grey tile with ribbon windows
        d.rectangle((0, 0, S, S), fill=(150, 154, 160))
        for y in range(0, S, 32):
            d.line((0, y, S, y), fill=(132, 136, 142), width=2)
        for x in range(0, S, 64):
            d.line((x, 0, x, S), fill=(132, 136, 142), width=2)
        glazing(d, lit, rng, (10, 80, 246, 190), mullions=3, glow=0.6)
    elif style == 3:  # gold lattice over white mosaic
        d.rectangle((0, 0, S, S), fill=(234, 230, 218))
        speckle(d, rng, (234, 230, 218), 1400, 16)
        glazing(d, lit, rng, (40, 30, 216, 226), tint=(90, 70, 40), mullions=0, glow=0.9)
        for k in range(-6, 12):
            d.line((40 + k * 36, 30, 40 + k * 36 + 196, 226), fill=GOLD, width=6)
            d.line((40 + k * 36 + 196, 30, 40 + k * 36, 226), fill=GOLD, width=6)
            lit.line((40 + k * 36, 30, 40 + k * 36 + 196, 226), fill=(0, 0, 0), width=8)
        for box in ((0, 30, 39, 226), (217, 30, S, 226), (0, 0, S, 29), (0, 227, S, S)):
            d.rectangle(box, fill=(234, 230, 218))
            lit.rectangle(box, fill=(0, 0, 0))
        d.rectangle((40, 30, 216, 226), outline=GOLD, width=7)
    elif style == 4:  # red brick, white trim, arched window, iron balcony
        d.rectangle((0, 0, S, S), fill=(150, 62, 44))
        for row, y in enumerate(range(0, S, 14)):
            d.line((0, y, S, y), fill=(190, 150, 132), width=2)
            for x in range((row % 2) * 16, S, 32):
                d.line((x, y, x, y + 14), fill=(190, 150, 132), width=2)
        d.pieslice((66, 30, 190, 154), 180, 360, fill=(238, 234, 222))
        d.rectangle((66, 92, 190, 212), fill=(238, 234, 222))
        d.pieslice((78, 42, 178, 142), 180, 360, fill=(48, 62, 84))
        glazing(d, lit, rng, (78, 92, 178, 204), mullions=1, glow=0.6)
        d.rectangle((46, 176, 210, 182), fill=(34, 32, 32))
        for x in range(50, 210, 12):
            d.line((x, 180, x, 220), fill=(34, 32, 32), width=3)
        d.rectangle((0, 226, S, S), fill=(238, 234, 222))
    elif style == 5:  # cream classical: pilasters, teal bands
        d.rectangle((0, 0, S, S), fill=(236, 224, 190))
        speckle(d, rng, (236, 224, 190))
        d.rectangle((0, 0, S, 22), fill=(30, 128, 128))
        d.rectangle((0, 22, S, 32), fill=(250, 244, 222))
        for x in (0, 224):
            d.rectangle((x, 32, x + 32, S), fill=(250, 240, 210))
            for k in (8, 16, 24):
                d.line((x + k, 40, x + k, S - 8), fill=(206, 192, 156), width=3)
        d.pieslice((56, 46, 200, 150), 180, 360, fill=(30, 128, 128))
        glazing(d, lit, rng, (60, 98, 196, 228), mullions=2)
    elif style == 6:  # diamond lattice
        d.rectangle((0, 0, S, S), fill=(214, 196, 170))
        glazing(d, lit, rng, (0, 0, S, S), tint=(70, 40, 60), warm=(255, 190, 170), mullions=0, glow=0.55)
        for k in range(-4, 9):
            for a, b in (((k * 64, 0), (k * 64 + S, S)), ((k * 64 + S, 0), (k * 64, S))):
                d.line((*a, *b), fill=(240, 232, 214), width=11)
                lit.line((*a, *b), fill=(0, 0, 0), width=13)
    elif style == 7:  # gold cladding
        d.rectangle((0, 0, S, S), fill=(188, 150, 92))
        for x in range(0, S, 32):
            g = rng.randrange(-18, 22)
            d.rectangle((x, 0, x + 30, S), fill=(188 + g, 150 + g, 92 + g))
        d.rectangle((96, 26, 160, 230), fill=(120, 88, 50))
        glazing(d, lit, rng, (102, 32, 154, 224), tint=(70, 56, 40), mullions=0)
        d.rectangle((0, 240, S, S), fill=(236, 214, 160))
    elif style == 8:  # dressed stone (the round tower)
        d.rectangle((0, 0, S, S), fill=(184, 172, 150))
        speckle(d, rng, (184, 172, 150), 2400, 24)
        for row, y in enumerate(range(0, S, 42)):
            d.line((0, y, S, y), fill=(130, 118, 100), width=3)
            for x in range((row % 2) * 32, S, 64):
                d.line((x, y, x, y + 42), fill=(130, 118, 100), width=3)
        glazing(d, lit, rng, (112, 60, 144, 200), mullions=0)
    elif style == 9:  # cream arcade
        d.rectangle((0, 0, S, S), fill=(238, 226, 200))
        speckle(d, rng, (238, 226, 200))
        d.pieslice((36, 24, 220, 208), 180, 360, fill=(170, 148, 112))
        d.rectangle((36, 116, 220, S), fill=(170, 148, 112))
        d.pieslice((50, 38, 206, 194), 180, 360, fill=(52, 48, 50))
        glazing(d, lit, rng, (50, 116, 206, S), tint=(56, 50, 50), mullions=2, glow=0.8)
        lit.pieslice((50, 38, 206, 194), 180, 360, fill=(200, 164, 108))
    elif style == 10:  # white steps with brown panels
        d.rectangle((0, 0, S, S), fill=(236, 236, 232))
        d.rectangle((14, 18, 116, 238), fill=(104, 70, 50))
        for y in range(40, 230, 24):
            d.line((14, y, 116, y), fill=(130, 92, 66), width=3)
        glazing(d, lit, rng, (136, 30, 240, 230), mullions=1, glow=0.75)
    elif style == 11:  # ground floor: lit display window under a canopy
        d.rectangle((0, 0, S, S), fill=(60, 44, 36))
        glazing(d, lit, rng, (8, 24, 248, 236), tint=(120, 96, 64), warm=(255, 228, 176), mullions=1, glow=1.0)
        mannequins(d, lit, rng, 236, 3, 160)
        d.rectangle((0, 236, S, S), fill=(150, 140, 128))
    elif style == 12:  # billboard: a silk saree falling in folds (no people)
        d.rectangle((0, 0, S, S), fill=(250, 232, 200))
        for k in range(8):
            col = (150, 20, 60) if k % 2 else (184, 34, 78)
            d.polygon([(30 + k * 20, 14), (52 + k * 20, 14), (86 + k * 22, 242), (60 + k * 22, 242)], fill=col)
        d.polygon([(46, 196), (232, 196), (240, 224), (54, 224)], fill=GOLD)
        for x in range(60, 232, 18):
            d.ellipse((x, 204, x + 9, 213), fill=(150, 20, 60))
        d.rectangle((0, 0, S - 1, S - 1), outline=(40, 30, 30), width=8)
    elif style == 13:  # billboard: a necklace on velvet
        d.rectangle((0, 0, S, S), fill=(40, 8, 26))
        for r, w in ((92, 12), (70, 8)):
            d.arc((128 - r, 46 - r // 2, 128 + r, 46 + r + 40), 0, 180, fill=GOLD, width=w)
        for k in range(13):
            a = math.radians(14 + k * 12.7)
            x, y = 128 + math.cos(a) * 92, 66 + math.sin(a) * 96
            d.ellipse((x - 8, y - 2, x + 8, y + 20), fill=GOLD)
            d.ellipse((x - 3, y + 5, x + 3, y + 12), fill=(200, 30, 50) if k % 2 else (30, 140, 90))
        d.rectangle((0, 0, S - 1, S - 1), outline=GOLD, width=8)
    elif style == 14:  # round porthole windows on tan stripes
        d.rectangle((0, 0, S, S), fill=(206, 176, 130))
        for y in range(0, S, 32):
            d.rectangle((0, y, S, y + 14), fill=(176, 140, 98))
        d.ellipse((66, 66, 190, 190), fill=(240, 236, 224))
        d.ellipse((80, 80, 176, 176), fill=(48, 66, 90))
        d.line((128, 80, 128, 176), fill=(240, 236, 224), width=5)
        d.line((80, 128, 176, 128), fill=(240, 236, 224), width=5)
        lit.ellipse((80, 80, 176, 176), fill=(220, 186, 130))
    else:  # plain painted wall with two small windows
        d.rectangle((0, 0, S, S), fill=(226, 224, 216))
        speckle(d, rng, (226, 224, 216), 1600, 10)
        for x in (44, 156):
            glazing(d, lit, rng, (x, 90, x + 56, 170), mullions=0, glow=0.5)
            d.rectangle((x - 8, 170, x + 64, 182), fill=(170, 168, 160))
    return im, lt


def facades() -> None:
    sheet, glow = Image.new("RGB", (S * 4, S * 4)), Image.new("RGB", (S * 4, S * 4))
    for i in range(16):
        im, lt = cell(i)
        if i in (12, 13):  # a lit hoarding keeps its own picture: bright gold, dark ground
            lt = im.point(lambda v: int(v * 0.8))
        at = ((i % 4) * S, (i // 4) * S)
        sheet.paste(im, at)
        glow.paste(lt, at)
    sheet.save(OUT / "usman_facades.png")
    glow.save(OUT / "usman_facades_lit.png")


def wall() -> None:
    rng = random.Random(9)
    im = Image.new("RGB", (S, S), (204, 214, 224))
    d = ImageDraw.Draw(im)
    speckle(d, rng, (204, 214, 224), 1800, 10)
    d.rectangle((0, 0, S, 12), fill=(232, 236, 240))
    d.rectangle((0, 110, S, 180), fill=(112, 134, 160))
    for x in range(-64, S + 64, 64):  # white chevrons along the lower band
        d.polygon([(x, 110), (x + 22, 110), (x + 52, 145), (x + 22, 180), (x, 180), (x + 30, 145)], fill=(238, 240, 242))
    for k in range(4):  # the kerb at its foot (bottom 30%)
        d.rectangle((k * 64, 180, k * 64 + 31, S), fill=(30, 30, 32))
        d.rectangle((k * 64 + 32, 180, k * 64 + 63, S), fill=(214, 212, 204))
    im.save(OUT / "usman_wall.png")


def light_pool() -> None:
    im = Image.new("RGB", (64, 64))
    for y in range(64):
        for x in range(64):
            v = max(0.0, 1.0 - math.hypot(x - 31.5, y - 31.5) / 31.5) ** 1.8
            im.putpixel((x, y), (int(255 * v), int(214 * v), int(150 * v)))
    im.save(OUT / "light_pool.png")


if __name__ == "__main__":
    signs()
    facades()
    wall()
    light_pool()
