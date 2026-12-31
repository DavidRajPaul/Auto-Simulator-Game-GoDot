#!/usr/bin/env python3
"""Invented shop names for the painted boards of every street front: assets/textures/shop_names.png
(white lettering on black, read as a mask by shaders/building_facade.gdshader).

Names are everyday given names and family words of the communities that trade in Chennai (Tamil,
Telugu, Malayali, Kannadiga, Muslim, Christian, Marwari / Gujarati / Jain, Sikh), written in
Tamil first and English second. None is meant to be a real business; big Chennai chain names are
left out on purpose. The shader pairs any name with the board's trade, so 150 names x 14 trades.
Run from the repo root: python3 tools/art/make_shop_names.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "shop_names.png"
FONT = ROOT / "assets" / "fonts"
COLS, CW, NAME_H, TRADE_H = 4, 512, 96, 32
NAME_ROWS = 39
W, H = COLS * CW, 4096

NAMES = """செல்வி SELVI|கார்த்திக் KARTHIK|மீனா MEENA|அருள் ARUL|கண்ணன் KANNAN|தேவி DEVI|
பாண்டியன் PANDIAN|ராஜா RAJA|வள்ளி VALLI|சுந்தரம் SUNDARAM|பொன்னி PONNI|இளங்கோ ELANGO|அன்னம் ANNAM|
மாரியப்பன் MARIAPPAN|தங்கம் THANGAM|குமரன் & சன்ஸ் KUMARAN & SONS|வேல் முருகன் VEL MURUGAN|
சிவகாமி SIVAGAMI|பெருமாள் PERUMAL|ரேவதி REVATHI|துரைசாமி DURAISAMY|கலைவாணி KALAIVANI|
ஆறுமுகம் ARUMUGAM|நித்யா NITHYA|சரவணன் பிரதர்ஸ் SARAVANAN BROS|பழனியம்மாள் PALANIAMMAL|
வெங்கடேஸ்வரா VENKATESWARA|ஸ்ரீநிவாசா SRINIVASA|லட்சுமி நரசிம்மா LAKSHMI NARASIMHA|பத்மாவதி PADMAVATHI|
ரெட்டி பிரதர்ஸ் REDDY BROTHERS|சாய் தேஜா SAI TEJA|துர்கா DURGA|நாயுடு & கோ NAIDU & CO|
வெங்கட ரமணா VENKATA RAMANA|அன்னபூர்ணா ANNAPURNA|சீதா ராமா SEETHA RAMA|கனக துர்கா KANAKA DURGA|
திருமலா TIRUMALA|மஞ்சுளா MANJULA|
ஐயப்பா AYYAPPA|மலபார் MALABAR|நாயர் NAIR'S|குருவாயூரப்பன் GURUVAYURAPPAN|கேரளா KERALA|
தாமஸ் THOMAS|வர்கீஸ் VARGHESE|கொச்சின் COCHIN|மேனன் MENON'S|அனந்தபுரி ANANTHAPURI|பகவதி BHAGAVATHI|
சசிதரன் SASIDHARAN|தலசேரி THALASSERY|பாலக்காடு PALAKKAD|
மைசூர் MYSORE|உடுப்பி கிருஷ்ணா UDUPI KRISHNA|மஞ்சுநாதா MANJUNATHA|ஷெட்டி SHETTY'S|
அல் அமீன் AL AMEEN|பிஸ்மில்லா BISMILLAH|ரஹ்மானியா RAHMANIYA|காதர் KADER|யூசுப் & சன்ஸ் YUSUF & SONS|
நூர் NOOR|ஸ்டார் ஃபாத்திமா STAR FATHIMA|ஹபீப் HABEEB|அப்துல்லா ABDULLAH|சுலைமான் SULAIMAN|
மதீனா MADEENA|பர்வீன் PARVEEN|இப்ராஹிம் IBRAHIM|ஜமால் JAMAL|
செயின்ட் மேரீஸ் ST. MARY'S|அந்தோணி ANTONY|ஜான்சன் JOHNSON|கிரேஸ் GRACE|செபாஸ்டியன் SEBASTIAN|
ரோஸ்லின் ROSELYN|டேவிட் & கோ DAVID & CO|ஆரோக்கியா AROCKIA|பெர்னாண்டோ FERNANDO|எபினேசர் EBENEZER|
ஸ்டெல்லா STELLA|ஜோசப் JOSEPH|
மகாவீர் MAHAVEER|ஜெயின் JAIN|அகர்வால் AGARWAL|ராஜஸ்தான் RAJASTHAN|ஸ்ரீ கணேஷ் SHREE GANESH|
பவானி BHAVANI|சௌகார் SOWCAR|மோதிலால் MOTILAL|படேல் PATEL|குஜராத் GUJARAT|பாரஸ் PARAS|
ஆதிநாத் ADINATH|ஷா & சன்ஸ் SHAH & SONS|
குரு நானக் GURU NANAK|பஞ்சாப் PUNJAB|சிங் பிரதர்ஸ் SINGH BROTHERS|
புதிய பாரதம் NEW BHARATH|ஜனதா JANATHA|விஜயா VIJAYA|ராயல் ROYAL|சக்தி SAKTHI|அமுதம் AMUDHAM|
கற்பகம் KARPAGAM|பாலாஜி BALAJI|ஜோதி JOTHI|சாந்தி SHANTHI|உதயம் UDHAYAM|பிரியா PRIYA|
ராம் & கோ RAM & CO|மணி MANI|ஸ்ரீ அம்மன் SRI AMMAN|விநாயகா VINAYAGA|இந்திரா INDIRA|
கோபால் GOPAL|சுகந்தி SUGANTHI|ரவி பிரதர்ஸ் RAVI BROTHERS"""

# The board's trade, in BuildingStyles.SHOPS order, then the closed shutter.
TRADES = [("டீ கடை", "TEA STALL"), ("மளிகை", "PROVISIONS"), ("ஜவுளி", "TEXTILES"), ("மருந்தகம்", "MEDICALS"),
          ("சைவ உணவகம்", "VEG HOTEL"), ("செல்போன்", "MOBILES"), ("பேக்கரி", "BAKERY & SWEETS"),
          ("ஜெராக்ஸ்", "XEROX"), ("பூக்கடை", "FLOWERS"), ("பழரசம்", "JUICE SHOP"),
          ("ஹார்டுவேர்ஸ்", "HARDWARES & PAINTS"), ("தையலகம்", "TAILORS"), ("ஃபேன்சி ஸ்டோர்", "FANCY STORE"),
          ("ஸ்டோர்ஸ்", "STORES")]


def names() -> list[tuple[str, str]]:
    out = []
    for item in NAMES.replace("\n", "").split("|"):
        words = item.split()
        cut = next(i for i, w in enumerate(words) if w.isascii() and w != "&")
        out.append((" ".join(words[:cut]), " ".join(words[cut:])))
    return out


def fitted(draw, text: str, size: int, width: int) -> ImageFont.FreeTypeFont:
    path = FONT / "baloo_thambi_2" / "BalooThambi2-Variable.ttf"
    while True:
        font = ImageFont.truetype(str(path), size, layout_engine=ImageFont.Layout.RAQM)
        font.set_variation_by_name("ExtraBold")
        if draw.textlength(text, font=font) <= width or size <= 12:
            return font
        size -= 2


def main() -> None:
    all_names = names()
    assert len(all_names) <= COLS * NAME_ROWS, len(all_names)
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    for i, (ta, en) in enumerate(all_names):
        x, y = (i % COLS) * CW + CW / 2, (i // COLS) * NAME_H
        d.text((x, y + 34), ta, font=fitted(d, ta, 52, CW - 24), fill=255, anchor="mm")
        d.text((x, y + 76), en, font=fitted(d, en, 32, CW - 24), fill=255, anchor="mm")
    for i, (ta, en) in enumerate(TRADES):
        line = f"{ta}  •  {en}"
        x, y = (i % COLS) * CW + CW / 2, NAME_ROWS * NAME_H + (i // COLS) * TRADE_H
        d.text((x, y + TRADE_H / 2), line, font=fitted(d, line, 26, CW - 16), fill=255, anchor="mm")
    img.save(OUT)
    print(f"wrote {OUT.name}: {len(all_names)} names, {len(TRADES)} trades")


if __name__ == "__main__":
    main()
