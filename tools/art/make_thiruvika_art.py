#!/usr/bin/env python3
"""Sign art for Royapettah High Road and its Metro works: invented names, Tamil first. No photographs.

assets/textures/thiruvika_signs.png  4 x 8 cells of 512 x 128.
Run from the repo root: python3 tools/art/make_thiruvika_art.py
"""
from PIL import Image

from make_music_art import BOARDS, OUT, SHOPS, cell

WHITE, BLUE, RED = (244, 244, 244), (24, 62, 130), (170, 24, 30)
SKY, YELLOW, INK = (44, 140, 200), (238, 190, 30), (24, 24, 28)
MARKS = [  # cells 16-31: ThiruVikaKit.BOARDS_AT, EMERGENCY, METRO, DANGER and POSTERS point here
    ("ராஜ மாளிகை விடுதி", "RAJA MAALIGAI HOTEL", (96, 40, 30), (246, 214, 150)),
    ("சங்கமம் வணிக வளாகம்", "SANGAMAM PLAZA", WHITE, BLUE), ("நலம் மருத்துவமனை", "NALAM HOSPITAL", WHITE, (20, 110, 110)),
    ("அவசர சிகிச்சை 24 மணி", "EMERGENCY 24/7", RED, WHITE), ("செம்பருத்தி மஹால்", "SEMBARUTHI MAHAL", (110, 30, 40), WHITE),
    ("அலை கோபுரம்", "ALAI TOWERS", (30, 32, 36), WHITE), ("வானவில் துணிக்கடை", "VAANAVIL TEXTILES", (186, 30, 34), WHITE),
    ("துளசி மருத்துவ மையம்", "THULASI CLINIC", (30, 110, 60), WHITE),
    ("இளைஞர் மன்ற விடுதி", "ILAINAR MANDRAM HOSTEL", WHITE, BLUE), ("துல்லியம் ஆய்வகம்", "THULLIYAM LABS", (232, 232, 224), BLUE),
    ("மெட்ரோ ரயில் பணி", "METRO RAIL WORK - PHASE 2", SKY, WHITE), ("சிரமத்திற்கு வருந்துகிறோம்", "SORRY FOR THE INCONVENIENCE", WHITE, SKY),
    ("சாலை மூடப்பட்டுள்ளது", "ROAD CLOSED", YELLOW, INK), ("ஆட்கள் வேலை செய்கிறார்கள்", "MEN AT WORK", YELLOW, INK),
    ("மழைநீர் சேமிப்போம்", "SAVE RAIN WATER", (30, 120, 160), WHITE), ("மரம் வளர்ப்போம்", "GROW A TREE", (40, 120, 50), WHITE),
]


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    cells = [cell(ta, en, *BOARDS[(i * 3 + 2 + i // 4) % len(BOARDS)]) for i, (ta, en) in enumerate(SHOPS)]
    cells += [cell(ta, en, back, ink) for ta, en, back, ink in MARKS]
    for i, im in enumerate(cells):
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "thiruvika_signs.png")


if __name__ == "__main__":
    signs()
