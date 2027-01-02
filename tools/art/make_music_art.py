#!/usr/bin/env python3
"""Sign art for the Music Academy flyover: invented names, Tamil first. No photographs.

assets/textures/music_signs.png  4 x 8 cells of 512 x 128.
Run from the repo root: python3 tools/art/make_music_art.py
"""
from PIL import Image

from make_bazulla_art import cell
from make_kodambakkam_art import BOARDS
from make_usman_art import OUT

SHOPS = [  # cells 0-15, the small frontages
    ("இசைமணி ஸ்டோர்ஸ்", "ISAIMANI STORES"), ("வீணை கஃபே", "VEENAI CAFE"),
    ("சாரல் சில்க்ஸ்", "SAARAL SILKS"), ("தமிழ் புத்தக நிலையம்", "THAMIZH BOOK HOUSE"),
    ("மயில் டெய்லர்ஸ்", "MAYIL TAILORS"), ("அமுதம் இனிப்பகம்", "AMUDHAM SWEETS"),
    ("நிழல் ஆப்டிகல்ஸ்", "NIZHAL OPTICALS"), ("கடல் டிராவல்ஸ்", "KADAL TRAVELS"),
    ("பூங்கா ஃப்ளோரிஸ்ட்", "POONGA FLORIST"), ("சுடர் எலக்ட்ரிக்", "SUDAR ELECTRICALS"),
    ("தேன்மொழி பார்மசி", "THENMOZHI PHARMACY"), ("இளநீர் ஜூஸ் கடை", "ILANEER JUICE STOP"),
    ("கோபுரம் ஜுவல்லர்ஸ்", "GOPURAM JEWELLERS"), ("அருவி அக்வா", "ARUVI AQUA"),
    ("பனை கைவினை", "PANAI HANDICRAFTS"), ("ஒளி ஸ்டுடியோ", "OLI STUDIO"),
]
MARKS = [  # cells 16-29: MusicAcademyKit.BOARDS_AT and QUOTE_CELL point here
    ("அருள் சதுக்கம்", "ARUL SQUARE INTERNATIONAL"), ("நவரத்தினா வணிக வளாகம்", "NAVARATHNA PLAZA"),
    ("வேகம் டயர் உலகம்", "VEGAM TYRE WORLD"), ("சங்கீத அரங்கம்", "SANGEETHA ARANGAM"),
    ("சோலை ஓட்டல்", "THE SOLAI HOTEL"), ("புதிய தோட்டம் விடுதி", "NEW THOTTAM LODGE"),
    ("நகர வங்கி", "NAGARA BANK"), ("நல்லாயன் பள்ளி", "SHEPHERD SCHOOL"),
    ("தில்லி சாட் இல்லம்", "DELHI CHAAT HOUSE"), ("செல்வா கோபுரம்", "SELVA TOWER"),
    ("பயணப் பெட்டி", "TRAVEL BAGS"), ("அன்பே பெரிது", "LOVE ONE ANOTHER"),
    ("கல்வியே செல்வம்", "LEARNING IS WEALTH"), ("இன்று நல்ல நாள்", "TODAY IS A GOOD DAY"),
]


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    cells = [cell(ta, en, *BOARDS[(i * 7 + 3 + i // 4) % len(BOARDS)]) for i, (ta, en) in enumerate(SHOPS)]
    white, blue, red = (244, 244, 244), (24, 62, 130), (170, 24, 30)
    looks = [((96, 20, 34), white), ((232, 232, 224), blue), ((186, 30, 34), white), (white, blue),
             ((40, 30, 24), (246, 214, 150)), ((70, 44, 36), (246, 214, 150)), (blue, white), ((110, 30, 40), white),
             ((236, 196, 40), red), ((96, 20, 34), (238, 224, 190)), ((34, 34, 36), white),
             (white, red), (white, blue), (white, (30, 110, 60))]
    cells += [cell(ta, en, *looks[i]) for i, (ta, en) in enumerate(MARKS)]
    cells += cells[:32 - len(cells)]
    for i, im in enumerate(cells):
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "music_signs.png")


if __name__ == "__main__":
    signs()
