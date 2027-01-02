#!/usr/bin/env python3
"""Sign art for the Royapettah flyover: invented names, Tamil first. No photographs.

assets/textures/royapettah_signs.png  4 x 8 cells of 512 x 128.
Run from the repo root: python3 tools/art/make_royapettah_art.py
"""
from PIL import Image

from make_bazulla_art import cell
from make_kodambakkam_art import BOARDS
from make_usman_art import OUT

SHOPS = [  # cells 0-15, the small frontages
    ("பொன்னி டிரேடர்ஸ்", "PONNI TRADERS"), ("யாழ் ஸ்டுடியோ", "YAAZH STUDIO"),
    ("கதிர் லைட் ஹவுஸ்", "KATHIR LIGHT HOUSE"), ("மல்லிகை மளிகை", "MALLIGAI STORES"),
    ("ஆதவன் விளையாட்டு", "AADHAVAN SPORTS"), ("நெய்தல் இமேஜிங்", "NEITHAL IMAGING"),
    ("குறிஞ்சி கஃபே", "KURINJI CAFE"), ("முகில் கபாப்", "MUGIL KEBAB CORNER"),
    ("செல்வம் மர வேலை", "SELVAM WOOD WORKS"), ("தமிழ் அச்சகம்", "THAMIZH PRINTERS"),
    ("இனிய ஸ்வீட்ஸ்", "INIYA SWEETS"), ("பாரி எலக்ட்ரிக்கல்ஸ்", "PAARI ELECTRICALS"),
    ("முல்லை துணிக்கடை", "MULLAI TEXTILES"), ("வானவில் பெயிண்ட்ஸ்", "VAANAVIL PAINTS"),
    ("கார்த்திக் டிஜிட்டல்", "KARTHIK DIGITAL"), ("நண்பன் சைக்கிள்ஸ்", "NANBAN CYCLES"),
]
MARKS = [  # cells 16-27: RoyapettahKit.BOARDS_AT points here
    ("நகர ஜெராக்ஸ்", "NAGARA XEROX · PLAN PRINT"), ("அறிவொளி கல்லூரி", "ARIVOLI COLLEGE"),
    ("இளைஞர் மன்றம்", "YOUTH ASSOCIATION"), ("பொன்மகள் வளாகம்", "PONMAGAL CHAMBERS"),
    ("ஆனந்த மகால்", "ANANDHA MAHAL"), ("தங்கும் விடுதி", "VAIGAI RESIDENCY"),
    ("அரசு பொது மருத்துவமனை", "GOVERNMENT HOSPITAL"), ("பாலு கோபுரம்", "BAALU TOWERS"),
    ("பொதுக் கழிப்பிடம்", "PUBLIC TOILET"), ("தூய எரிவாயு நிலையம்", "CNG STATION"),
    ("ஆலமரம் ஹார்டுவேர்ஸ்", "AALAMARAM HARDWARES"), ("மெட்ரோ பணி நடைபெறுகிறது", "METRO WORK IN PROGRESS"),
]


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    cells = [cell(ta, en, *BOARDS[(i * 5 + 1 + i // 4) % len(BOARDS)]) for i, (ta, en) in enumerate(SHOPS)]
    white, blue, red = (244, 244, 244), (24, 62, 130), (170, 24, 30)
    looks = [((236, 196, 40), red), ((70, 44, 36), (246, 214, 150)), (white, red), ((96, 20, 34), (238, 224, 190)),
             ((40, 30, 24), (246, 214, 150)), ((34, 34, 36), white), (red, white), ((58, 62, 66), white),
             (blue, white), ((20, 110, 60), white), ((232, 232, 224), blue), ((236, 196, 40), (30, 30, 34))]
    cells += [cell(ta, en, *looks[i]) for i, (ta, en) in enumerate(MARKS)]
    cells += cells[:32 - len(cells)]
    for i, im in enumerate(cells):
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "royapettah_signs.png")


if __name__ == "__main__":
    signs()
