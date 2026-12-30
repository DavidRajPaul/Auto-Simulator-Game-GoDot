"""Rebuild the small procedural tea shop surface field and Tamil signs.
Run with Pillow (Raqm enabled) and the repository's Baloo Thambi 2 font.
"""
from pathlib import Path
import math
import random
from PIL import Image, ImageDraw, ImageFont, features
ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "assets/textures/tea_shop"
DEST.mkdir(parents=True, exist_ok=True)
rng = random.Random(43107)
size = 128
noise = Image.new("RGB", (size, size))
for y in range(size):
    for x in range(size):
        u, v = math.tau*x/size, math.tau*y/size
        grain = 0.5 + 0.22*math.sin(19*v+0.55*math.sin(2*u)+0.3*math.sin(3*u+2*v)) + 0.11*math.sin(39*v+math.sin(u))
        brush = 0.5 + 0.19*math.sin(41*v+0.15*math.sin(3*u)) + 0.14*math.sin(17*v)
        flecks = rng.random()
        noise.putpixel((x,y), tuple(round(255*max(0,min(1,a))) for a in (grain,brush,flecks)))
noise.save(DEST / "surface_field.png", optimize=True)
fontpath = ROOT / "assets/fonts/baloo_thambi_2/BalooThambi2-Variable.ttf"
assert features.check_feature("raqm"), "Tamil shaping needs Raqm"
# Everyday shop words, never a locality (a stall of any livery can stand anywhere) or a business.
names = [
    ("தெருமுனை", "டீ கடை", "#174740", "#fff0ac"),
    ("நம்ம ஊர்", "டீ ஸ்டால்", "#e4d5a0", "#214c35"),
    ("சூடான தேநீர்", "டீ • காபி", "#8d252b", "#ffe5a4"),
    ("அன்பு", "தேநீர் கடை", "#513a65", "#fff2cb"),
]
for i, (name, subtitle, bg, fg) in enumerate(names):
    img = Image.new("RGB", (512,176), bg)
    draw=ImageDraw.Draw(img)
    draw.rectangle((5,5,506,170), outline=fg, width=3)
    draw.line((38,112,474,112),fill=fg,width=1)
    for text, y, maxsize in [(name,62,70),(subtitle,139,46)]:
        for font_size in range(maxsize, 19, -1):
            font=ImageFont.truetype(str(fontpath),font_size,layout_engine=ImageFont.Layout.RAQM)
            if draw.textlength(text,font=font)<460: break
        box=draw.textbbox((0,0), text,font=font)
        draw.text((256-(box[2]-box[0])/2-box[0], y-(box[3]-box[1])/2-box[1]), text, fill=fg, font=font)
    img.save(DEST / f"sign_{'abcd'[i]}.png",optimize=True)
