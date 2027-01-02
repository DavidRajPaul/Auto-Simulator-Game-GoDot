#!/usr/bin/env python3
"""Textures for StreetFront.gd: invented shop-name boards, cloth weave and a plaster/wood bump.

Every name here is made up in the local style (Dec 31 owner request: realistic, but no real
business). The few real names the owner asked for later that day live apart, in
tools/osm/place_real_names.py; keep this list invented.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "street"
TAMIL = str(ROOT / "assets" / "fonts" / "NotoSansTamil-Regular.ttf")
LATIN = str(ROOT / "assets" / "fonts" / "baloo_thambi_2" / "BalooThambi2-Variable.ttf")
COLS, ROWS, W, H = 4, 8, 512, 128
# Grouped by trade in BuildingStyles.SHOPS order; StreetFront.gd TRADE_BOARDS must match.
NAMES = [
    ("இளங்காலை டீ & காபி", "ILANKAALAI TEA STALL"),
    ("திண்ணை டீ கடை", "THINNAI TEA STALL"),
    ("அன்னம் மளிகை", "ANNAM PROVISIONS"),
    ("மருதம் ஸ்டோர்ஸ்", "MARUTHAM STORES"),
    ("பனங்காடு அப்பளம்", "PANANGAADU APPALAM"),
    ("வானவில் ஜவுளி", "VAANAVIL TEXTILES"),
    ("மயில் பட்டு மாளிகை", "MAYIL SILKS"),
    ("நலம் மருந்தகம்", "NALAM MEDICALS"),
    ("குறிஞ்சி நாட்டு மருந்து", "KURINJI HERBALS"),
    ("ஆலமரம் உணவகம்", "AALAMARAM TIFFIN"),
    ("தாமரை பவன்", "THAAMARAI BHAVAN"),
    ("மண்வாசம் மெஸ்", "MANVASAM MESS"),
    ("தோழன் மொபைல்ஸ்", "THOZHAN MOBILES"),
    ("அலை செல் சர்வீஸ்", "ALAI CELL SERVICE"),
    ("தேன்சுவை இனிப்புகள்", "THENSUVAI SWEETS"),
    ("திண்ணை பேக்கரி", "THINNAI BAKERY"),
    ("விரைவு ஜெராக்ஸ்", "VIRAIVU XEROX"),
    ("ஏடு ஜெராக்ஸ்", "YEDU XEROX"),
    ("மல்லிகை பூக்கடை", "MALLIGAI FLOWER MART"),
    ("துளசி பூஜை பொருட்கள்", "THULASI POOJA STORES"),
    ("முல்லை பூக்கடை", "MULLAI FLOWERS"),
    ("கனி பழரசம்", "KANI FRUIT JUICE"),
    ("நெய்தல் ஜூஸ்", "NEITHAL JUICE CORNER"),
    ("வேம்பு ஹார்டுவேர்ஸ்", "VEMBU HARDWARES"),
    ("சுடர் எலக்ட்ரிக்கல்ஸ்", "SUDAR ELECTRICALS"),
    ("கதிர் தையலகம்", "KATHIR TAILORS"),
    ("ஊசிநூல் தையலகம்", "OOSINOOL TAILORS"),
    ("பொன்வண்டு ஃபேன்சி", "PONVANDU FANCY STORE"),
    ("பவளம் வளையல் கடை", "PAVALAM BANGLES"),
    ("சங்கு கவரிங்", "SANGU COVERING"),
    ("செம்பருத்தி பாத்திரக் கடை", "SEMBARUTHI VESSELS"),
    ("குயில் பரிசுப் பொருட்கள்", "KUYIL GIFT CENTRE"),
]
# (board, text): the painted and flex colours of an old Chennai street.
STYLES = [((172, 30, 34), (255, 236, 170)), ((20, 70, 150), (255, 255, 255)), ((246, 196, 40), (150, 20, 20)),
          ((22, 100, 62), (255, 244, 200)), ((242, 238, 226), (30, 40, 110)), ((110, 26, 70), (255, 214, 120))]


def fitted(draw, text, path, size, width):
    while True:
        font = ImageFont.truetype(path, size)
        if draw.textlength(text, font=font) <= width or size <= 14:
            return font
        size -= 2


def bump(seed: int, size: int, strength: float, stretch: int = 1) -> Image.Image:
    rng = np.random.default_rng(seed)
    h = np.zeros((size, size))
    for cells, amp in ((8, 1.0), (32, 0.6), (128, 0.35)):
        n = rng.random((max(1, cells // stretch), cells))
        h += amp * np.array(Image.fromarray((n * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)) / 255.0
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    atlas = Image.new("RGB", (COLS * W, ROWS * H))
    rng = np.random.default_rng(31)
    for i, (ta, en) in enumerate(NAMES):
        bg, fg = STYLES[i % len(STYLES)]
        cell = Image.new("RGB", (W, H), bg)
        d = ImageDraw.Draw(cell)
        d.rectangle([5, 5, W - 6, H - 6], outline=fg, width=3)
        d.text((W / 2, 46), ta, font=fitted(d, ta, TAMIL, 46, W - 36), fill=fg, anchor="mm", stroke_width=1, stroke_fill=fg)
        d.text((W / 2, 96), en, font=fitted(d, en, LATIN, 36, W - 36), fill=fg, anchor="mm", stroke_width=1, stroke_fill=fg)
        # Sun fade and road dust, stronger towards the bottom.
        a = np.array(cell, dtype=np.float32)
        fade = rng.uniform(0.0, 0.16)
        dust = np.linspace(0.02, 0.2, H)[:, None, None] * rng.uniform(0.4, 1.0)
        a = a * (1 - fade) + 205 * fade
        a = a * (1 - dust) + np.array([150, 128, 100]) * dust
        a += rng.normal(0, 3.5, (H, W, 1))
        atlas.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), ((i % COLS) * W, (i // COLS) * H))
    atlas.save(OUT / "shop_signs.png")
    # Woven cotton / tarpaulin: near-white, tinted by the vertex colour.
    y, x = np.mgrid[0:256, 0:256]
    weave = 232 + 9 * np.sin(x * np.pi / 2) * np.sin(y * np.pi / 2) + rng.normal(0, 5, (256, 256))
    stain = np.array(Image.fromarray((rng.random((8, 8)) * 255).astype(np.uint8)).resize((256, 256), Image.BICUBIC), dtype=np.float32)
    weave -= stain * 0.09
    Image.fromarray(np.clip(weave, 0, 255).astype(np.uint8)).convert("RGB").save(OUT / "cloth_albedo.png")
    bump(5, 256, 2.2).save(OUT / "cloth_normal.png")
    bump(9, 256, 3.0, 2).save(OUT / "surface_normal.png")
    print(f"street textures: {len(NAMES)} invented names -> {OUT}")


if __name__ == "__main__":
    main()
