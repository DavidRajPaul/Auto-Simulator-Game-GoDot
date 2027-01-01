#!/usr/bin/env python3
"""Sign art for the Sathyam (Peters Road) flyover: invented names, Tamil first. No photographs.

assets/textures/sathyam_signs.png  4 x 8 cells of 512 x 128.
Run from the repo root: python3 tools/art/make_sathyam_art.py
"""
from PIL import Image

from make_bazulla_art import cell
from make_kodambakkam_art import BOARDS
from make_usman_art import OUT

SHOPS = [  # cells 0-15, the small frontages
    ("கபிலன் டயர் இல்லம்", "KABILAN TYRE HOUSE"), ("வலிமை ஊட்டச்சத்து", "VALIMAI SUPPLEMENTS"),
    ("செந்தில் டிராவல்ஸ்", "SENTHIL TRAVELS"), ("பிறை ஹலீம்", "PIRAI HALEEM"),
    ("மீனவன் சமையல்", "MEENAVAN KITCHEN"), ("தாரா எலக்ட்ரானிக்ஸ்", "THARA ELECTRONICS"),
    ("குளிர் ஏர் கூலர்", "KULIR APPLIANCES"), ("அன்பு டிரேடிங்", "ANBU TRADING CO"),
    ("மருதம் மருந்தகம்", "MARUTHAM MEDICALS"), ("ராஜ் ஜெராக்ஸ்", "RAJ XEROX"),
    ("தென்றல் தேநீர்", "THENDRAL TEA"), ("நிலா பிரியாணி", "NILA BIRIYANI"),
    ("வேல் ஹார்டுவேர்", "VEL HARDWARE"), ("அழகு சலூன்", "AZHAGU SALON"),
    ("கனி பழமுதிர்", "KANI FRUITS"), ("சூர்யா மொபைல்", "SURYA MOBILES"),
]
MARKS = [  # cells 16-27: SathyamKit.NAMED points here
    ("சாலையோர விருந்தினர் இல்லம்", "ROOMS · GUEST HOUSE"), ("ஒலிவம் தலைமையகம்", "OLIVAM HEADQUARTERS"),
    ("இந்திய கிராம வங்கி", "INDIA GRAMA BANK"), ("பிறை ஸ்பெஷல் ஹலீம்", "PIRAI SPECIAL HALEEM"),
    ("எழுத்தாளர் காபி", "EZHUTHALAR CAFE"), ("மாணவர் சேர்க்கை", "ADMISSIONS OPEN · MANAGEMENT"),
    ("கண் மருத்துவமனை", "NALAM EYE CARE"), ("அரசு கல்வித் துறை", "DEPARTMENT OF EDUCATION"),
    ("மேம்பாலம் வழி", "ICE HOUSE · USE FLYOVER"), ("சேவைச் சாலை", "GOPALAPURAM · SERVICE ROAD"),
    ("தலைக்கவசம் அணிவீர்", "WEAR A HELMET"), ("பணி நடைபெறுகிறது", "WORK IN PROGRESS"),
]


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    cells = [cell(ta, en, *BOARDS[(i * 3 + 2 + i // 4) % len(BOARDS)]) for i, (ta, en) in enumerate(SHOPS)]
    white, blue, red = (244, 244, 244), (24, 62, 130), (170, 24, 30)
    looks = [((96, 60, 40), (246, 214, 150)), ((70, 74, 72), white), (blue, white), (red, (255, 238, 200)),
             ((34, 34, 36), (238, 224, 190)), ((176, 30, 46), white), (white, blue), ((232, 232, 224), blue),
             (blue, white), (blue, white), ((236, 196, 40), (30, 30, 34)), ((232, 110, 24), white)]
    cells += [cell(ta, en, *looks[i]) for i, (ta, en) in enumerate(MARKS)]
    cells += cells[:32 - len(cells)]
    for i, im in enumerate(cells):
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "sathyam_signs.png")


if __name__ == "__main__":
    signs()
