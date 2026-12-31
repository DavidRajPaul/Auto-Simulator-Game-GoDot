#!/usr/bin/env python3
"""Art for the Anna (Gemini) Flyover, all our own:
assets/textures/flyover_wall.png  off-white parapet with its row of slots (top 70%) and the
                                  black-and-white kerb at its foot (bottom 30%); tiles along x.
assets/textures/hoardings.png     8 invented advertisements (2 x 4, each 1024 x 256), Tamil first.
Run from the repo root: python3 tools/art/make_flyover_art.py
"""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures"
FONT = next((ROOT / "assets" / "fonts" / "baloo_thambi_2").glob("*.ttf"))

ADS = [  # Tamil, English, line, background, text, accent, motif
    ("வசந்தம் பட்டு", "VASANTHAM SILKS", "Wedding collection", (128, 24, 54), (255, 236, 200), (236, 180, 60), "drape"),
    ("நேரம் கடிகாரம்", "NERAM WATCHES", "Since always on time", (236, 236, 232), (24, 30, 44), (30, 70, 130), "watch"),
    ("பொன்மலர் நகை", "PONMALAR JEWELLERS", "Gold · Diamonds", (24, 74, 58), (255, 222, 140), (240, 196, 80), "ring"),
    ("இனிப்பு இல்லம்", "INIPPU ILLAM", "Ghee sweets and savouries", (232, 140, 28), (60, 16, 8), (255, 240, 200), "dots"),
    ("அறிவொளி கல்லூரி", "ARIVOLI COLLEGE", "Admissions open", (20, 36, 90), (240, 244, 255), (255, 196, 40), "bars"),
    ("கடல் விருந்து", "KADAL VIRUNDHU", "Family dining", (64, 36, 24), (250, 232, 205), (200, 120, 70), "ring"),
    ("வீடு அழகு", "VEEDU AZHAGU", "Tiles · Sanitary ware", (240, 240, 238), (20, 40, 100), (30, 130, 190), "bars"),
    ("விளம்பரம் செய்யுங்கள்", "ADVERTISE HERE", "Sun Outdoor Media", (22, 24, 28), (245, 245, 245), (30, 90, 200), "dots"),
]


def font(draw, text, size, width):
    while True:
        f = ImageFont.truetype(str(FONT), size, layout_engine=ImageFont.Layout.RAQM)
        f.set_variation_by_name("ExtraBold")
        if draw.textlength(text, font=f) <= width or size <= 14:
            return f
        size -= 2


def wall() -> None:
    w, h = 256, 256
    rng = random.Random(5)
    im = Image.new("RGB", (w, h), (196, 192, 180))
    d = ImageDraw.Draw(im)
    for _ in range(2600):
        x, y = rng.randrange(w), rng.randrange(180)
        g = rng.randrange(-16, 10)
        d.rectangle((x, y, x + rng.randrange(1, 4), y + rng.randrange(1, 9)), fill=(196 + g, 192 + g, 180 + g))
    for x in range(10, w, 32):  # slots: 4 m of wall per tile, one every half metre
        d.rectangle((x, 112, x + 10, 160), fill=(58, 56, 52))
    d.rectangle((0, 0, w, 10), fill=(214, 210, 200))
    for k in range(4):
        d.rectangle((k * 64, 180, k * 64 + 31, h), fill=(30, 30, 32))
        d.rectangle((k * 64 + 32, 180, k * 64 + 63, h), fill=(214, 212, 204))
    im.save(OUT / "flyover_wall.png")


def hoardings() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    for i, (ta, en, line, bg, fg, accent, motif) in enumerate(ADS):
        im = Image.new("RGB", (1024, 256), bg)
        d = ImageDraw.Draw(im)
        if motif == "drape":
            for k in range(9):
                d.polygon([(30 + k * 22, 0), (52 + k * 22, 0), (110 + k * 14, 256), (84 + k * 14, 256)],
                          fill=accent if k % 2 else (170, 40, 80))
        elif motif == "watch":
            d.ellipse((60, 24, 268, 232), fill=accent)
            d.ellipse((82, 46, 246, 210), fill=(250, 250, 250))
            d.line((164, 128, 164, 66), fill=(20, 20, 20), width=10)
            d.line((164, 128, 214, 150), fill=(20, 20, 20), width=10)
        elif motif == "ring":
            for r, c in ((100, accent), (78, bg), (46, accent), (30, bg)):
                d.ellipse((170 - r, 128 - r, 170 + r, 128 + r), fill=c)
        elif motif == "dots":
            for gx in range(4):
                for gy in range(3):
                    d.ellipse((30 + gx * 70, 28 + gy * 70, 86 + gx * 70, 84 + gy * 70), fill=accent)
        else:
            for k in range(6):
                d.rectangle((40 + k * 44, 220 - (k + 1) * 30, 70 + k * 44, 220), fill=accent)
        cx = 668
        d.text((cx, 74), ta, font=font(d, ta, 96, 660), fill=fg, anchor="mm")
        d.text((cx, 160), en, font=font(d, en, 58, 660), fill=fg, anchor="mm")
        d.text((cx, 224), line, font=font(d, line, 34, 660), fill=accent, anchor="mm")
        d.rectangle((0, 0, 1023, 255), outline=(60, 60, 64), width=6)
        sheet.paste(im, ((i % 2) * 1024, (i // 2) * 256))
    sheet.save(OUT / "hoardings.png")


if __name__ == "__main__":
    wall()
    hoardings()
