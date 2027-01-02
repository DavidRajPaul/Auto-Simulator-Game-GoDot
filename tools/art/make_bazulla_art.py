#!/usr/bin/env python3
"""Art for the Bazulla flyover, all drawn here: invented shop names and road-safety banners, and a
lattice front of our own pattern. No photographs, real brands or police emblems.

assets/textures/bazulla_signs.png    4 x 8 cells of 512 x 128, Tamil first: 24 frontage boards,
                                     4 barrier banners, showroom, apartment, glass block, inn.
assets/textures/bazulla_lattice.png  1024 x 256 white line-work on black.
Run from the repo root: python3 tools/art/make_bazulla_art.py
"""
import random

from PIL import Image, ImageDraw

from make_kodambakkam_art import BOARDS
from make_usman_art import OUT, font

SHOPS = [
    ("மலர் மருந்தகம்", "MALAR PHARMACY"), ("செல்வம் காபி", "SELVAM COFFEE BAR"), ("அருணா அச்சகம்", "ARUNA PRINTS"),
    ("கண்ணன் ஸ்டோர்ஸ்", "KANNAN STORES"), ("ரோஜா தையலகம்", "ROJA TAILORS"), ("ஒலி பதிவுக் கூடம்", "OLI SOUND LABS"),
    ("இ-சக்கரம் வாடகை", "E-CHAKRAM BIKE RENTAL"), ("பொருளியல் பயிற்சி", "ECONOMICS TUITION"),
    ("விருத்தி முதலீடு", "VIRUTHI INVESTMENTS"), ("ஆனந்தா பேக்கரி", "ANANDHA BAKES"), ("கதிர் எலக்ட்ரிக்கல்ஸ்", "KATHIR ELECTRICALS"),
    ("மீனா அழகு நிலையம்", "MEENA BEAUTY CARE"), ("சபரி டிராவல்ஸ்", "SABARI TRAVELS"), ("நிலா குழந்தைகள்", "NILA KIDS WEAR"),
    ("பவானி பூக்கடை", "BHAVANI FLOWERS"), ("தமிழன் உணவகம்", "THAMIZHAN MESS"), ("சுடர் கணினி", "SUDAR COMPUTERS"),
    ("வசந்தம் வீட்டுப் பொருள்", "VASANTHAM HOME NEEDS"), ("இனிமை இனிப்பகம்", "INIMAI SWEETS"), ("துளசி ஆயுர்வேதம்", "THULASI AYURVEDA"),
    ("ஜோதி கண்ணாடியகம்", "JOTHI OPTICALS"), ("மருதம் காய்கனி", "MARUDHAM VEGETABLES"), ("அகரம் புத்தகம்", "AGARAM BOOKS"),
    ("குமரன் சைக்கிள்", "KUMARAN CYCLES"),
]
BANNERS = [("தலைக்கவசம் அணியுங்கள்", "WEAR A HELMET"), ("ஓட்டும்போது கைபேசி வேண்டாம்", "NO PHONE WHILE DRIVING"),
           ("வரிக்குதிரைக் கோட்டில் கடக்கவும்", "USE THE ZEBRA CROSSING"), ("வேகம் விவேகமல்ல", "SPEED THRILLS AND KILLS")]
NAMES = [("வித்யாஸ்", "VIDYAS ELECTRONICS"), ("வாடல் குடியிருப்பு", "VATAL RESIDENCES"),
         ("ஆர்கா இன்டீரியர்", "ARGA INTERIORS"), ("ஸ்டே நெஸ்ட் விடுதி", "STAY NEST INN")]


def cell(ta: str, en: str, bg: tuple, fg: tuple, band: tuple | None = None) -> Image.Image:
    im = Image.new("RGB", (512, 128), bg)
    d = ImageDraw.Draw(im)
    if band:
        d.rectangle((0, 0, 511, 26), fill=band)
        d.text((256, 13), "போக்குவரத்து பாதுகாப்பு · ROAD SAFETY",
               font=font(d, "போக்குவரத்து பாதுகாப்பு · ROAD SAFETY", 19, 490), fill=(255, 255, 255), anchor="mm")
    else:
        d.rectangle((3, 3, 508, 124), outline=fg, width=3)
    top, low = (62, 104) if band else (46, 99)
    d.text((256, top), ta, font=font(d, ta, 46 if band else 60, 480), fill=fg, anchor="mm")
    d.text((256, low), en, font=font(d, en, 28 if band else 32, 480), fill=fg, anchor="mm")
    return im


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    cells = [cell(ta, en, *BOARDS[(i * 3 + i // 4) % len(BOARDS)]) for i, (ta, en) in enumerate(SHOPS)]
    for i, (ta, en) in enumerate(BANNERS):
        bg, fg = [((244, 206, 44), (30, 24, 90)), ((236, 236, 232), (160, 20, 30))][i % 2]
        cells.append(cell(ta, en, bg, fg, (30, 40, 130) if i % 2 == 0 else (170, 26, 34)))
    for (ta, en), (bg, fg) in zip(NAMES, [((244, 244, 240), (190, 24, 34)), ((228, 222, 210), (50, 46, 44)),
                                         ((236, 236, 232), (150, 24, 30)), ((232, 232, 228), (60, 30, 30))]):
        cells.append(cell(ta, en, bg, fg))
    for i, im in enumerate(cells):
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "bazulla_signs.png")


def lattice() -> None:
    rng = random.Random(38)
    im = Image.new("RGB", (1024, 256), (22, 23, 27))
    d = ImageDraw.Draw(im)
    line = (196, 204, 214)
    for row in range(4):
        x = 0
        while x < 1024:
            w, y = rng.choice((32, 48, 64)), row * 64
            d.rectangle((x, y, x + w, y + 63), outline=line, width=2)
            if rng.random() < 0.6:
                d.arc((x + 8, y + 10, x + w - 8, y + 10 + w - 16), 180, 360, fill=line, width=2)
                d.line((x + 8, y + 2 + w // 2, x + 8, y + 63), fill=line, width=2)
                d.line((x + w - 8, y + 2 + w // 2, x + w - 8, y + 63), fill=line, width=2)
            else:
                d.line((x + w // 2, y, x + w // 2, y + rng.choice((24, 40))), fill=line, width=2)
            x += w
    im.save(OUT / "bazulla_lattice.png")


if __name__ == "__main__":
    signs()
    lattice()
