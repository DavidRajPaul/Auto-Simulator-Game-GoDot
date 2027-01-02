#!/usr/bin/env python3
"""Sign art for the Alwarpet flyover: invented names, Tamil first. No photographs.

assets/textures/alwarpet_signs.png  4 x 8 cells of 512 x 128.
Run from the repo root: python3 tools/art/make_alwarpet_art.py
"""
from PIL import Image

from make_music_art import BOARDS, OUT, SHOPS, cell

WHITE, BLUE, RED = (244, 244, 244), (24, 62, 130), (170, 24, 30)
MARKS = [  # cells 16-31: AlwarpetKit.BOARDS_AT and BANNERS point here
    ("பொன்மணி ஜுவல்லர்ஸ்", "PONMANI JEWELLERS", WHITE, BLUE), ("இல்லம் அலங்காரம்", "ILLAM FURNISHINGS", (40, 30, 24), WHITE),
    ("தென்றல் மருத்துவமனை", "THENDRAL HOSPITAL", (150, 30, 110), WHITE), ("வேகா கார்ஸ்", "VEGA CARS", (30, 32, 36), WHITE),
    ("வலிமை உடற்பயிற்சி", "VALIMAI FITNESS", (150, 196, 40), (20, 20, 22)),
    ("வெள்ளி மாளிகை", "VELLI MAALIGAI SILVER & GOLD", (132, 112, 90), WHITE),
    ("ஆரோக்கியா மருத்துவமனை", "AROKIYA HOSPITAL", WHITE, (20, 110, 110)),
    ("அவசரப் பிரிவு", "24 HOUR EMERGENCY", RED, WHITE), ("நிலா குடியிருப்பு", "NILAA RESIDENCES", (96, 52, 30), (238, 224, 190)),
    ("கண்ணொளி ஆப்டிகல்ஸ்", "KANNOLI OPTICIANS", (70, 40, 130), WHITE),
    ("கடலோர எரிவாயு", "KADALORA GAS STATION", (40, 90, 170), WHITE),
    ("மது அருந்தி ஓட்டாதீர்", "DO NOT DRINK AND DRIVE", RED, WHITE), ("தலைக்கவசம் அணியுங்கள்", "WEAR A HELMET", BLUE, WHITE),
    ("வேகம் வேண்டாம்", "DO NOT OVERSPEED", WHITE, RED), ("சாலையை கவனமாக கடக்கவும்", "CROSS WITH CARE", BLUE, WHITE),
    ("நோ பார்க்கிங்", "NO PARKING", WHITE, RED),
]


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    cells = [cell(ta, en, *BOARDS[(i * 5 + 1 + i // 4) % len(BOARDS)]) for i, (ta, en) in enumerate(SHOPS)]
    cells += [cell(ta, en, back, ink) for ta, en, back, ink in MARKS]
    for i, im in enumerate(cells):
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "alwarpet_signs.png")


if __name__ == "__main__":
    signs()
