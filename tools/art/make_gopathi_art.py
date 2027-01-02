#!/usr/bin/env python3
"""Art for the Gopathi Narayana flyover and the railway wall, all drawn here: invented names, a
bird-and-leaf parapet mural and a weathered compound wall with painted notices. No photographs.

assets/textures/gopathi_signs.png   4 x 8 cells of 512 x 128, Tamil first.
assets/textures/gopathi_mural.png   2048 x 128, repeats every 24 m of parapet.
assets/textures/railway_wall.png    2048 x 256, repeats every 16 m of wall.
Run from the repo root: python3 tools/art/make_gopathi_art.py
"""
import math
import random

from PIL import Image, ImageDraw, ImageFilter

from make_bazulla_art import BANNERS, cell
from make_kodambakkam_art import BOARDS
from make_usman_art import OUT, font

SHOPS = [  # cells 0-15, the small frontages
    ("கமலம் மருந்தகம்", "KAMALAM PHARMACY"), ("ஜாக்குவார் குளியலறை", "JAGUAR BATH STUDIO"), ("அரச தொடுகை", "ARASA TOUCH"),
    ("விரைவு கூரியர்", "VIRAIVU COURIER"), ("தேனி காபி", "THENI COFFEE"), ("இந்திரா முதல் காப்பீடு", "INDIRA LIFE COVER"),
    ("சாய் கோபுரம்", "SAI TOWERS"), ("மாலா ஆடையகம்", "MAALA CLOTHING"), ("ஜாக்கோ டிஜிட்டல்", "ZAKKO DIGITAL"),
    ("ஆந்திர செய்தி", "ANDRA SEITHI DAILY"), ("சாந்தி மருத்துவமனை", "SHANTI CLINIC"), ("வளை நகை", "VALAI JEWELS"),
    ("நம்ம ஏடிஎம்", "NAMMA BANK ATM"), ("ஒளி விளக்குகள்", "OLI LIGHTS & FANS"), ("பொற்றாமரை பரிசகம்", "LOTUS GIFTS"),
    ("கிரேசென்ட் சட்ட அலுவலகம்", "CRESCENT ASSOCIATES"),
]
LANDMARKS = [  # cells 16-23, then 28-31
    ("அங்குசம் பிளாசா", "ANGUSAM PLAZA"), ("பழனி ஆடியோ", "PALANI AUDIO"), ("மகுடம் பட்டு", "MAGUDAM SILKS"),
    ("மணமகன்", "MANAMAGAN WEDDING WEAR"), ("ஸ்ரீ ராக சபா", "SRI RAGA SABHA"), ("தளவாழை", "THALAVAAZHAI VEG"),
    ("அனல் கிரில்", "ANAL GRILL"), ("வீரம் ஃபிட்னஸ்", "VEERAM FITNESS"),
]
MORE = [("பெருநகர் அரண்மனை", "GRAND METRO HOTEL"), ("ஹேவன் பணியிடம்", "HAVEN WORKSPACE"),
        ("கிரேயா", "KREYA SALON"), ("லைஃப் மேடை", "LIFE PODIUM")]


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    cells = [cell(ta, en, *BOARDS[(i * 3 + 1 + i // 4) % len(BOARDS)]) for i, (ta, en) in enumerate(SHOPS)]
    rich = [((32, 60, 110), (244, 244, 244)), ((238, 236, 230), (40, 40, 44)), ((120, 22, 44), (244, 206, 120)),
            ((214, 82, 34), (255, 246, 230)), ((244, 244, 238), (150, 30, 34)), ((24, 92, 52), (246, 238, 200)),
            ((170, 24, 30), (255, 240, 210)), ((228, 96, 20), (255, 255, 255))]
    cells += [cell(ta, en, *rich[i]) for i, (ta, en) in enumerate(LANDMARKS)]
    for i, (ta, en) in enumerate(BANNERS):
        bg, fg = [((244, 206, 44), (30, 24, 90)), ((236, 236, 232), (160, 20, 30))][i % 2]
        cells.append(cell(ta, en, bg, fg, (30, 40, 130) if i % 2 == 0 else (170, 26, 34)))
    cells += [cell(ta, en, *rich[(i * 3) % len(rich)]) for i, (ta, en) in enumerate(MORE)]
    for i, im in enumerate(cells):
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "gopathi_signs.png")


def leaf(d: ImageDraw.ImageDraw, x: float, y: float, angle: float, long: float, wide: float, fill: tuple) -> None:
    c, s = math.cos(angle), math.sin(angle)
    pts = []
    for side in (1, -1):
        for i in range(9):
            t = i / 8 if side == 1 else 1 - i / 8
            u, v = t * long, math.sin(math.pi * t) * wide * side
            pts.append((x + u * c - v * s, y + u * s + v * c))
    d.polygon(pts, fill=fill)
    d.line((x, y, x + long * c, y + long * s), fill=tuple(max(0, k - 45) for k in fill), width=2)


def bird(d: ImageDraw.ImageDraw, x: float, y: float, way: int, body: tuple, wing: tuple) -> None:
    d.ellipse((x - 26, y - 14, x + 26, y + 16), fill=body)
    d.ellipse((x + way * 12 - 13, y - 28, x + way * 12 + 13, y - 4), fill=body)
    d.polygon([(x + way * 23, y - 20), (x + way * 42, y - 15), (x + way * 23, y - 10)], fill=(240, 170, 30))
    d.ellipse((x + way * 16 - 3, y - 22, x + way * 16 + 3, y - 16), fill=(20, 20, 24))
    d.polygon([(x - way * 4, y - 8), (x - way * 44, y + 2), (x - way * 8, y + 14)], fill=wing)
    d.polygon([(x - way * 22, y + 4), (x - way * 62, y + 26), (x - way * 18, y + 14)], fill=body)


def mural() -> None:
    rng = random.Random(912)
    w, h = 2048, 128
    im = Image.new("RGB", (w, h), (196, 220, 206))
    d = ImageDraw.Draw(im)
    for i in range(16):  # washes of sky colour behind
        x = i * 128
        d.ellipse((x - 60, -50, x + 190, 170), fill=rng.choice(((210, 226, 214), (236, 214, 190), (188, 214, 224), (226, 200, 214))))
    greens = ((38, 110, 70), (70, 140, 60), (24, 84, 78), (130, 160, 50))
    brights = ((222, 62, 44), (236, 134, 30), (196, 48, 120), (40, 110, 176), (240, 196, 40), (112, 60, 150))
    for _ in range(210):
        x = rng.uniform(0, w)
        fill = rng.choice(greens if rng.random() < 0.72 else brights)
        for off in (-w, 0, w):
            leaf(d, x + off, h + 6, -math.pi / 2 + rng.uniform(-1.1, 1.1), rng.uniform(44, 118), rng.uniform(8, 19), fill)
    for _ in range(46):  # flowers
        x, y, r = rng.uniform(20, w - 20), rng.uniform(42, 112), rng.uniform(9, 17)
        col = rng.choice(brights + ((245, 240, 232),))
        for k in range(6):
            leaf(d, x, y, k * math.pi / 3, r * 1.4, r * 0.45, col)
        d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=(250, 210, 40))
    for i in range(11):
        bird(d, 90 + i * 184 + rng.uniform(-30, 30), rng.uniform(48, 80), rng.choice((1, -1)), rng.choice(brights), rng.choice(brights + greens))
    d.rectangle((0, h - 7, w, h), fill=(86, 86, 82))
    im.filter(ImageFilter.SMOOTH).save(OUT / "gopathi_mural.png")


def wall() -> None:
    rng = random.Random(57)
    w, h = 2048, 256
    im = Image.new("RGB", (w, h), (168, 160, 146))
    d = ImageDraw.Draw(im)
    for _ in range(900):  # weathering
        x, y, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(4, 28)
        k = rng.choice((-26, -14, -8, 8, 12))
        d.ellipse((x - r, y - r * 0.6, x + r, y + r * 0.6), fill=(168 + k, 160 + k, 146 + k))
    im = im.filter(ImageFilter.GaussianBlur(3))
    d = ImageDraw.Draw(im)
    for x in range(0, w, 128):  # black damp running down from the coping
        for _ in range(9):
            sx, long = x + rng.uniform(0, 128), rng.uniform(20, 130)
            d.line((sx, 14, sx, 14 + long), fill=(104, 100, 92), width=rng.randrange(2, 7))
    d.rectangle((0, 0, w, 16), fill=(108, 104, 96))
    d.rectangle((0, h - 30, w, h), fill=(112, 96, 80))
    # Painted wall adverts, invented, Tamil first.
    for x, ta, en, bg, fg in ((70, "செல்வி டைப்ரைட்டிங்", "SELVI TYPING CLASS", (232, 232, 224), (24, 40, 110)),
                              (760, "ரவி பெயிண்ட்ஸ்", "RAVI PAINTS 98400 00000", (34, 34, 36), (238, 238, 232)),
                              (1420, "சுத்தம் சுகம் தரும்", "KEEP OUR STATION CLEAN", (236, 196, 40), (30, 30, 34))):
        d.rectangle((x, 60, x + 440, 196), fill=bg)
        d.text((x + 220, 106), ta, font=font(d, ta, 48, 416), fill=fg, anchor="mm")
        d.text((x + 220, 164), en, font=font(d, en, 28, 416), fill=fg, anchor="mm")
    for _ in range(26):  # torn posters
        x, y = rng.uniform(0, w - 60), rng.uniform(80, 170)
        if any(a - 60 < x < a + 450 for a in (70, 760, 1420)):
            d.rectangle((x, y, x + rng.uniform(22, 46), y + rng.uniform(30, 60)),
                        fill=rng.choice(((220, 214, 200), (200, 70, 60), (70, 110, 170), (226, 188, 60))))
    im.save(OUT / "railway_wall.png")
    lit = Image.new("RGB", (w, h))  # only the painted adverts glow, never the masonry
    for x in (70, 760, 1420):
        lit.paste(im.crop((x, 60, x + 441, 197)), (x, 60))
    lit.save(OUT / "railway_wall_lit.png")


if __name__ == "__main__":
    signs()
    mural()
    wall()
