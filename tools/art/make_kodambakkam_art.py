#!/usr/bin/env python3
"""Art for the Kodambakkam bridge's frontages, all drawn here: respelled, invented shops and
brands, no photographs and no real faces.

assets/textures/arcot_signs.png       4 x 8 cells of 512 x 128 name boards, Tamil first.
assets/textures/arcot_billboards.png  4 x 2 cells of 512 x 512 hoardings.
Run from the repo root: python3 tools/art/make_kodambakkam_art.py
"""
import math
import random

from PIL import Image, ImageDraw

from make_usman_art import OUT, font

SIGNS = [
    ("சூர்யோதயா மருத்துவமனை", "SURYODHAYA HOSPITAL"), ("சாண்டியா நடனப் பள்ளி", "SANDIYA DANCE STUDIO"),
    ("ஸ்ரீபாலன் தஞ்சை ஓவியம்", "SRIBALAN TANJORE ARTS"), ("சன்வீ டீ கடை", "SUNVEE TEA"),
    ("லிங்கன் காபி", "LINGAN COFFEE"), ("லிட்டில் ராஜா", "LITTLE RAJA KIDS"),
    ("அண்ணாமலர் மெடிக்கல்ஸ்", "ANNAMALAR MEDICALS"), ("ஐ பாயிண்ட் மொபைல்ஸ்", "I-POINT MOBILES"),
    ("மொபிசோன்", "MOBIZONE CELL SHOP"), ("ரெட் டீர் ஹோட்டல்", "RED DEER HOTEL"),
    ("ரோஸ்ஸ்டோன் ரெசிடென்சி", "ROSESTONE RESIDENCY"), ("கோமள் மெத்தை", "KOMAL MATTRESS"),
    ("அக்‌ஷயா அழகு சாதனம்", "AKSHAYA BEAUTY"), ("பாரதி அக்வாரியம்", "BHARATHI AQUARIUM"),
    ("சாரதா செல்லப்பிராணிகள்", "SARADHA PETS"), ("பிரியங்கா தையல் பயிற்சி", "PRIYANKA TAILORING"),
    ("காந்திமதி அகாடமி", "GANDHIMATHI IAS ACADEMY"), ("ருசிகிராம்", "RUSIGRAM TAKEAWAY"),
    ("கிருஷ் பூக்கடை", "KRISH FLORIST"), ("ஜனனி பழமுதிர்", "JANANI FRUITS"),
    ("மதராஸ் மோட்டார் ஸ்பேர்ஸ்", "MADRAS MOTO PARTS"), ("வேகா ஆட்டோமோட்டிவ்", "VEGA AUTOMOTIVE"),
    ("நந்தனா பிரிண்டர்ஸ்", "NANDHANA PRINTERS"), ("அன்பு திருமண அட்டைகள்", "ANBU WEDDING CARDS"),
    ("மேகலா கார்ட்ஸ்", "MEGALA CARDS"), ("பசுமை இ-பைக்", "PASUMAI E-BIKES"),
    ("சித்தி ஸ்டுடியோ", "SIDDHI STUDIOS"), ("கதர் அங்காடி", "KHADI VASTRALAYA"),
    ("குணா மோட்டார்ஸ்", "GUNA TWO WHEELERS"), ("சேகரன் சென்டர்", "SEKARAN CENTRE"),
    ("ஆசியா விளம்பரப் பலகை", "ASIA FLEX & SIGNS"), ("ஆடவர் தங்கும் விடுதி", "MEN'S MANSION"),
]
BOARDS = [((178, 20, 30), (255, 244, 214)), ((20, 70, 150), (255, 255, 255)), ((245, 200, 30), (60, 20, 10)),
          ((18, 110, 70), (255, 250, 230)), ((236, 236, 232), (150, 24, 30)), ((28, 26, 30), (246, 208, 110)),
          ((200, 80, 20), (255, 246, 226)), ((110, 30, 110), (255, 236, 250))]
# Tamil headline, English line, sky top, sky bottom, ink, picture.
HOARDINGS = [
    ("குளிர் கேரமல்", "CHOCO CARAMEL BAR", (70, 30, 16), (150, 84, 40), (255, 226, 170), "bar"),
    ("கருமை கூந்தல்", "HERBAL HAIR COLOUR", (232, 244, 232), (170, 214, 170), (30, 80, 40), "bottle"),
    ("புதிய ஆடைகள்", "NEW SEASON SALE", (28, 40, 96), (80, 110, 190), (255, 255, 255), "shirts"),
    ("வேகம்", "IN CINEMAS SOON", (12, 20, 44), (190, 70, 30), (255, 214, 90), "film"),
    ("கனவு இல்லம்", "HOMES IN PORUR", (255, 255, 255), (214, 232, 250), (190, 30, 40), "homes"),
    ("தங்க விழா", "GOLD FESTIVAL OFFERS", (120, 14, 30), (190, 40, 50), (255, 220, 130), "bangles"),
    ("திருமண மண்டபம்", "WEDDING HALL BOOKING", (150, 30, 90), (220, 90, 140), (255, 244, 220), "lamp"),
    ("புத்தம் புது ஸ்கூட்டர்", "RIDE HOME TODAY", (236, 240, 244), (250, 190, 40), (30, 30, 36), "scooter"),
]


def signs() -> None:
    sheet = Image.new("RGB", (2048, 1024))
    for i, (ta, en) in enumerate(SIGNS):
        bg, fg = BOARDS[(i * 3 + i // 4) % len(BOARDS)]
        im = Image.new("RGB", (512, 128), bg)
        d = ImageDraw.Draw(im)
        d.rectangle((3, 3, 508, 124), outline=fg, width=3)
        d.text((256, 46), ta, font=font(d, ta, 60, 480), fill=fg, anchor="mm")
        d.text((256, 99), en, font=font(d, en, 32, 480), fill=fg, anchor="mm")
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "arcot_signs.png")


def picture(d, kind: str, ink) -> None:
    if kind == "bar":
        d.rounded_rectangle((190, 190, 322, 420), 60, fill=(92, 50, 28), outline=ink, width=5)
        d.rectangle((244, 420, 268, 490), fill=(214, 170, 110))
        for k in range(5):
            d.line((196, 230 + k * 36, 316, 250 + k * 36), fill=(228, 170, 70), width=9)
    elif kind == "bottle":
        d.rounded_rectangle((200, 220, 312, 460), 26, fill=(36, 100, 56))
        d.rectangle((232, 180, 280, 220), fill=(20, 40, 28))
        d.rectangle((210, 300, 302, 390), fill=(244, 240, 220))
        for a in range(0, 360, 45):
            x, y = 256 + math.cos(math.radians(a)) * 150, 320 + math.sin(math.radians(a)) * 120
            d.ellipse((x - 30, y - 12, x + 30, y + 12), fill=(76, 150, 70))
    elif kind == "shirts":
        for x, col in ((90, (230, 70, 60)), (216, (240, 200, 40)), (342, (40, 170, 160))):
            d.polygon([(x, 240), (x + 26, 220), (x + 54, 220), (x + 80, 240), (x + 68, 280), (x + 62, 270),
                       (x + 62, 430), (x + 18, 430), (x + 18, 270), (x + 12, 280)], fill=col)
    elif kind == "film":
        d.ellipse((156, 190, 356, 390), fill=(250, 170, 60))
        d.polygon([(0, 470), (130, 330), (220, 420), (300, 300), (512, 470)], fill=(16, 12, 22))
        d.ellipse((236, 252, 276, 292), fill=(16, 12, 22))  # a far-off rider, no likeness
        d.polygon([(232, 292), (282, 292), (300, 380), (214, 380)], fill=(16, 12, 22))
    elif kind == "homes":
        for x, h in ((80, 180), (200, 260), (340, 210)):
            d.rectangle((x, 460 - h, x + 100, 460), fill=(190, 198, 210))
            for y in range(470 - h, 440, 34):
                for wx in (x + 12, x + 58):
                    d.rectangle((wx, y, wx + 28, y + 20), fill=(60, 100, 150))
        d.rectangle((0, 460, 512, 512), fill=(80, 150, 70))
    elif kind == "bangles":
        for k, x in enumerate((110, 200, 290)):
            for r in (70, 56):
                d.ellipse((x - r + 60, 320 - r + k * 12, x + r + 60, 320 + r + k * 12), outline=(236, 190, 70), width=10)
    elif kind == "lamp":
        d.polygon([(150, 300), (362, 300), (310, 360), (202, 360)], fill=(236, 190, 70))
        d.rectangle((244, 360, 268, 440), fill=(236, 190, 70))
        d.polygon([(190, 462), (322, 462), (268, 430), (244, 430)], fill=(236, 190, 70))
        d.polygon([(256, 200), (284, 270), (256, 298), (228, 270)], fill=(255, 150, 40))
    else:
        for x in (140, 372):
            d.ellipse((x - 48, 370, x + 48, 466), fill=(30, 30, 34))
            d.ellipse((x - 18, 400, x + 18, 436), fill=(180, 184, 190))
        d.polygon([(130, 390), (190, 310), (260, 330), (290, 400), (330, 290), (356, 296), (380, 400)], fill=(200, 40, 50))
        d.line((345, 296, 318, 240), fill=(30, 30, 34), width=12)


def billboards() -> None:
    rng = random.Random(5)
    sheet = Image.new("RGB", (2048, 1024))
    for i, (ta, en, top, low, ink, kind) in enumerate(HOARDINGS):
        im = Image.new("RGB", (512, 512), top)
        d = ImageDraw.Draw(im)
        for y in range(512):
            d.line((0, y, 512, y), fill=tuple(int(a + (b - a) * y / 511) for a, b in zip(top, low)))
        picture(d, kind, ink)
        d.text((256, 72), ta, font=font(d, ta, 84, 470), fill=ink, anchor="mm")
        d.text((256, 148), en, font=font(d, en, 40, 470), fill=ink, anchor="mm")
        d.rectangle((2, 2, 509, 509), outline=(rng.randrange(60), 30, 30), width=6)
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 512))
    sheet.save(OUT / "arcot_billboards.png")


# The temple corner: three stalls, the police help booth, the street sign and a gold-loan board.
CORNER = [
    ("டீ தம்பி", "TEA THAMBI  -  CHAI & SNACKS", (26, 26, 30), (250, 180, 40)),
    ("குளிர் நாள் கஃபே", "LASSI - MILKSHAKE - MOMOS", (240, 238, 232), (200, 40, 40)),
    ("இனிமை ஸ்வீட்ஸ் & பேக்கரி", "INIMAI SWEETS & BAKERY", (246, 196, 24), (20, 100, 60)),
    ("காவல் உதவி மையம்", "POLICE - MAY I HELP YOU", (24, 44, 110), (255, 255, 255)),
    ("என்.எஸ்.கே சாலை", "\u2190  N.S.K SALAI", (20, 70, 170), (255, 255, 255)),
    ("தங்கக் கடன்", "MEENA GOLD  -  CASH FOR GOLD", (190, 30, 34), (255, 226, 130)),
    ("\u0bb5\u0bb0\u0bb5\u0bc7\u0bb1\u0bcd\u0b95\u0bbf\u0bb1\u0bcb\u0bae\u0bcd", "WELCOME", (110, 30, 40), (246, 208, 110)),
    ("வடை - போண்டா - பஜ்ஜி", "HOT SNACKS", (20, 110, 80), (255, 250, 225)),
]


def corner() -> None:
    sheet = Image.new("RGB", (2048, 256))
    for i, (ta, en, bg, fg) in enumerate(CORNER):
        im = Image.new("RGB", (512, 128), bg)
        d = ImageDraw.Draw(im)
        d.rectangle((3, 3, 508, 124), outline=fg, width=4)
        d.text((256, 46), ta, font=font(d, ta, 62, 480), fill=fg, anchor="mm")
        d.text((256, 100), en, font=font(d, en, 30, 480), fill=fg, anchor="mm")
        sheet.paste(im, ((i % 4) * 512, (i // 4) * 128))
    sheet.save(OUT / "arcot_corner.png")


if __name__ == "__main__":
    corner()
    signs()
    billboards()
