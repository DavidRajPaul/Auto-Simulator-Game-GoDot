#!/usr/bin/env python3
"""Art for the G. K. Moopanar flyover: invented names (Tamil first) and our own paintings.

assets/textures/moopanar_signs.png  4 x 8 cells of 512 x 128.
assets/textures/moopanar_mural.png  three bands of 2048 x 256: mountains, waves, flowers.
Run from the repo root: python3 tools/art/make_moopanar_art.py
"""
import random

from PIL import Image, ImageDraw

from make_music_art import BOARDS, OUT, SHOPS, cell

WHITE, BLUE, RED, DARK = (244, 244, 244), (24, 62, 130), (170, 24, 30), (28, 30, 34)
MARKS = [  # cells 16-31: MoopanarKit.SIGN points here
    ("வளைவு கைத்தறி", "VALAIVU SILKS", (170, 40, 36), WHITE), ("செங்கதிர் மோட்டார்ஸ்", "SENGATHIR MOTORS", WHITE, RED),
    ("புளியமரம் சமையல்", "PULIYAMARAM KITCHEN", (40, 70, 44), (236, 224, 190)), ("நம்பிக்கை வங்கி", "NAMBIKKAI BANK", BLUE, WHITE),
    ("சந்திப்பு முனை", "SANTHIPPU CORNER", (236, 176, 30), DARK), ("அமுதம் கஃபே", "AMUTHAM CAFE", (44, 74, 62), (232, 228, 210)),
    ("வேகா அரங்கம்", "VEGA ARENA CARS", WHITE, BLUE), ("பிரசாந்தி குடியிருப்பு", "PRASAANTHI APARTMENTS", DARK, WHITE),
    ("முத்துப்பல் மருத்துவம்", "MUTHU DENTAL STUDIO", (206, 220, 228), (120, 90, 20)),
    ("செம்பருத்தி சலவையகம்", "SEMBARUTHI CLEANERS", (248, 216, 40), RED), ("வாடகைக்கு", "FOR RENT", (248, 216, 40), DARK),
    ("சென்னை மாநகராட்சி", "CORPORATION OF CHENNAI", BLUE, WHITE),
    ("ஜி.கே. மூப்பனார் மேம்பாலம்", "G.K. MOOPANAR FLYOVER", (20, 110, 66), WHITE),
    ("காவல் உதவி மையம்", "POLICE ASSISTANCE", WHITE, BLUE), ("தென்றல் கோபுரம்", "THENDRAL TOWERS", (60, 66, 80), (240, 210, 120)),
    ("மெதுவாகச் செல்லவும்", "GO SLOW", RED, WHITE),
]
W, H = 2048, 256


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    cells = [cell(ta, en, *BOARDS[(i * 3 + 2 + i // 4) % len(BOARDS)]) for i, (ta, en) in enumerate(SHOPS)]
    cells += [cell(ta, en, back, ink) for ta, en, back, ink in MARKS]
    for i, im in enumerate(cells):
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "moopanar_signs.png")


def mountains(rng) -> Image.Image:
    im = Image.new("RGB", (W, H), (142, 190, 200))
    d = ImageDraw.Draw(im)
    tones = [(128, 140, 150), (152, 158, 118), (108, 122, 138), (166, 170, 140)]
    for i in range(16):
        x = i * 128 + rng.randrange(-30, 30)
        top, half = rng.randrange(50, 130), rng.randrange(110, 180)
        peak = [(x - half, H - 40), (x, top), (x + half, H - 40)]
        d.polygon(peak, fill=tones[i % 4], outline=(30, 44, 58), width=5)
        for k in range(-3, 4):
            d.line([(x, top), (x + k * half // 4, H - 40)], fill=(40, 56, 70), width=3)
    d.rectangle([0, H - 40, W, H], fill=(40, 96, 92))
    for _ in range(40):  # birds
        x, y, s = rng.randrange(W), rng.randrange(15, 80), rng.randrange(8, 16)
        d.line([(x - s, y), (x - s // 3, y - s // 2), (x, y), (x + s // 3, y - s // 2), (x + s, y)], fill=(40, 60, 90), width=3)
    for x in (300, 1300):  # a striped tiger
        d.ellipse([x, 160, x + 120, 215], fill=(72, 150, 160), outline=WHITE, width=4)
        d.ellipse([x - 38, 140, x + 24, 198], fill=(72, 150, 160), outline=WHITE, width=4)
        for k in range(5):
            d.line([(x + 30 + k * 18, 163), (x + 38 + k * 18, 196)], fill=DARK, width=5)
        for leg in (12, 38, 82, 104):
            d.rectangle([x + leg, 206, x + leg + 10, 236], fill=(72, 150, 160))
        d.arc([x + 90, 140, x + 160, 210], 200, 40, fill=WHITE, width=7)
    for x in (820, 1820):  # a blue deer
        d.ellipse([x, 150, x + 100, 195], fill=(48, 78, 160), outline=WHITE, width=4)
        d.line([(x + 14, 164), (x - 14, 112)], fill=(48, 78, 160), width=20)
        d.ellipse([x - 36, 96, x, 122], fill=(48, 78, 160), outline=WHITE, width=3)
        for sx in (-22, -8):
            d.line([(x + sx, 98), (x + sx + 6, 64), (x + sx + 24, 48)], fill=WHITE, width=4)
        for leg in (10, 28, 72, 90):
            d.line([(x + leg, 190), (x + leg, 238)], fill=(48, 78, 160), width=7)
    return im


def waves(rng) -> Image.Image:
    im = Image.new("RGB", (W, H), (150, 200, 226))
    d = ImageDraw.Draw(im)
    for row, (y, col) in enumerate(((110, (60, 140, 196)), (160, (32, 104, 170)), (208, (20, 70, 132)))):
        for i in range(-1, 17):
            x = i * 128 + row * 44
            d.pieslice([x - 80, y - 60, x + 80, y + 100], 180, 360, fill=col)
            for r in (56, 36, 18):
                d.arc([x - r, y - r, x + r, y + r], 180, 40, fill=(222, 240, 248), width=6)
        d.rectangle([0, y + 20, W, H], fill=col)
    for _ in range(140):
        x, y = rng.randrange(W), rng.randrange(20, 90)
        d.ellipse([x, y, x + 6, y + 6], fill=(236, 246, 252))
    return im


def flowers(rng) -> Image.Image:
    im = Image.new("RGB", (W, H), (40, 30, 30))
    d = ImageDraw.Draw(im)
    for _ in range(130):
        x, y = rng.randrange(W), rng.randrange(H)
        d.ellipse([x - 34, y - 12, x + 34, y + 12], fill=rng.choice(((52, 104, 48), (34, 80, 40), (80, 128, 56))))
    for i in range(34):
        x, y, r = i * 61 + rng.randrange(-14, 14), rng.randrange(40, H - 40), rng.randrange(26, 42)
        petal = (196, 30, 40) if i % 5 else (232, 150, 30)
        for k, s in enumerate((1.0, 0.72, 0.46, 0.22)):
            rr = int(r * s)
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=tuple(min(255, int(c * (1 + 0.12 * k))) for c in petal),
                      outline=(110, 10, 20), width=3)
    return im


def mural() -> None:
    rng = random.Random(31)
    sheet = Image.new("RGB", (W, H * 3))
    for i, band in enumerate((mountains(rng), waves(rng), flowers(rng))):
        sheet.paste(band, (0, i * H))
    sheet.save(OUT / "moopanar_mural.png")


if __name__ == "__main__":
    signs()
    mural()
