"""Original deterministic parotta showcase PBR atlas (no downloaded pixels).
Run: python3 tools/art/bake_parotta_materials.py --font /path/to/NotoSansTamil-Bold.ttf
Dependencies: numpy, Pillow with libraqm. All output maps are 1024x1024.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, features

SIZE = 256
PAD = 8
N = SIZE - 2 * PAD
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/textures/parotta"
NAMES = ("steel", "iron", "paint", "roof", "plaster", "wood", "dough", "parotta",
         "gravy", "leaf", "onion", "plastic", "rubber", "cloth", "sign", "egg")
rng = np.random.default_rng(187)
y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N

def noise(scale):
    pix = rng.random((scale, scale), dtype=np.float32)
    return np.asarray(Image.fromarray(pix).resize((N, N), Image.Resampling.BICUBIC))

def tile(name):
    fine, mid, broad = noise(96), noise(24), noise(7)
    height = .03 * fine + .1 * mid
    metal = np.zeros_like(x)
    ao = np.ones_like(x) * .96
    rough = np.ones_like(x) * .65
    col = np.zeros((N,N,3), np.float32)
    def color(rgb, amount, field):
        return np.asarray(rgb, np.float32)[None,None,:] + amount * (field[...,None] - .5)
    if name == "steel":
        scratch = noise(64)
        scratch = np.asarray(Image.fromarray(scratch).resize((N, 24), Image.Resampling.BILINEAR).resize((N,N),Image.Resampling.BILINEAR))
        brush = .5 * np.sin(y * 370 + 1.7 * broad) + .5
        col = color((166,173,177), 34, .6 * brush + .4 * scratch)
        rough = .27 + .22 * scratch + .1 * mid
        height = .018 * brush + .03 * scratch
        metal[:] = .92
    elif name == "iron":
        oil = np.clip(.7*broad + .6*mid,0,1)
        col = color((65,59,53), 36, oil)
        rough = .76 - .42 * oil
        metal[:] = .65
        height += .055 * mid
        ao = .84 + .16 * broad
    elif name == "paint":
        chip = (fine*.30 + mid*.45 + broad*.25 > .79).astype(np.float32)
        col = color((36,113,109), 46, broad) * (1-chip[...,None]) + color((109,103,86),35,mid)*chip[...,None]
        metal = .05 + .70*chip
        rough = .61 + .2*mid
        height += .02*chip
    elif name == "roof":
        corr = .5 + .5*np.cos(x*2*np.pi*8)
        rust = np.clip((.6*broad+.4*mid-.63)*3,0,1)
        col = color((128,146,145),35,mid) * (1-rust[...,None]) + color((132,75,40),35,mid)*rust[...,None]
        metal = .70*(1-rust)
        rough = .42+.3*rust+.12*mid
        height = .15*corr + .022*fine
    elif name == "plaster":
        col = color((214,193,153),55,.6*broad+.4*mid)
        rough = .83+.1*fine
        height += .09*mid
    elif name == "wood":
        grain = .5+.5*np.sin(x*82+6*broad+2*mid)
        col = color((112,78,43),77,.7*grain+.3*broad)
        rough = .54+.3*mid
        height = .08*grain+.025*fine
    elif name == "dough":
        col = color((230,215,180),22,.55*broad+.45*fine)
        rough = .39+.35*mid
        height = .025*fine+.035*broad
    elif name == "parotta":
        r=np.hypot(x-.5,y-.5)
        angle=np.arctan2(y-.5,x-.5)
        layers=.5+.5*np.sin(r*138-angle*1.25+3*broad)
        toast=np.clip((.54*mid+.27*broad+.19*fine-.40)*3.6,0,1)
        col = color((220,178,110),47,layers)*(1-toast[...,None]*.72)+color((118,55,20),52,mid)*toast[...,None]*.72
        rough=.37+.28*layers+.12*fine
        height=.055*layers+.07*mid+.02*fine
        ao=.85+.15*layers
    elif name == "gravy":
        oil = np.clip((mid*.8+broad*.2-.56)*6,0,1)
        speck=(fine>.89).astype(np.float32)
        col=color((161,73,33),46,.5*mid+.5*broad)*(1-oil[...,None]*.35)+color((230,128,29),25,mid)*oil[...,None]*.35
        col*=1-.36*speck[...,None]
        rough=.39-.26*oil
        height=.025*mid+.01*fine
    elif name == "leaf":
        veins=np.exp(-abs(x-.5)*90)+.45*np.exp(-np.abs(np.sin(y*44+abs(x-.5)*25))*16)
        col=color((55,112,38),48,.55*mid+.45*veins)
        rough=.53+.18*mid
        height=.035*veins+.025*fine
    elif name == "onion":
        col=color((201,152,168),34,.5+.5*np.sin(x*90+3*broad))
        rough=.38+.18*mid; height=.02*mid
    elif name == "plastic":
        col=color((171,68,45),26,.6*broad+.4*fine)
        rough=.40+.33*mid
        height=.02*fine
    elif name == "rubber":
        col=color((40,40,38),19,mid)
        rough=.86+.1*fine
    elif name == "cloth":
        weave=(np.sin(x*580)*np.sin(y*580)+1)*.5
        stripe=(np.sin(x*26)+1)*.5
        col=color((192,188,159),45,mid)-stripe[...,None]*np.asarray((25,6,0))
        rough=.9+.07*fine
        height=.045*weave
    elif name == "sign":
        col=color((20,62,81),23,broad)
        rough=.64+.18*fine
    elif name == "egg":
        col=color((240,226,190),26,.6*broad+.4*mid)
        rough=.67+.22*fine
        height=.023*mid
    # Maps are authored in sRGB RGB (color); ORM/normal are linear data.
    dx=np.gradient(height,axis=1)*3.0
    dy=np.gradient(height,axis=0)*3.0
    norm=np.stack((-dx,dy,np.ones_like(dx)),axis=-1)
    norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
    return (np.uint8(np.clip(col,0,255)), np.uint8(np.clip(np.stack((ao,rough,metal),axis=-1)*255,0,255)), np.uint8(np.clip((norm*.5+.5)*255,0,255)))

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--font", required=True, type=Path)
    args=parser.parse_args()
    if not features.check("raqm"):
        raise SystemExit("Tamil shaping requires Pillow built with libraqm")
    OUT.mkdir(parents=True,exist_ok=True)
    atlas=[Image.new("RGB",(SIZE*4,SIZE*4)) for _ in range(3)]
    for i,name in enumerate(NAMES):
        maps=list(tile(name))
        if name=="sign":
            # Sign art is authored at the physical board aspect, then mapped to the square UV tile.
            sign=Image.new("RGB",(720,150),(24,65,79))
            draw=ImageDraw.Draw(sign)
            draw.rounded_rectangle((6,6,713,143),radius=13,outline=(232,181,77),width=5)
            draw.rounded_rectangle((14,14,705,135),radius=8,outline=(177,135,60),width=2)
            label="அண்ணன் பரோட்டா கடை"
            size=56
            while True:
                font=ImageFont.truetype(str(args.font),size,layout_engine=ImageFont.Layout.RAQM)
                if draw.textbbox((0,0),label,font=font)[2] < 650: break
                size-=1
            draw.text((360,75),label,font=font,fill=(251,226,154),anchor="mm")
            maps[0]=np.asarray(sign.resize((N,N),Image.Resampling.LANCZOS))
        for a,data in zip(atlas,maps):
            a.paste(Image.fromarray(np.pad(data,((PAD,PAD),(PAD,PAD),(0,0)),mode="edge")),(i%4*SIZE,i//4*SIZE))
    for name,im in zip(("albedo","orm","normal"),atlas):
        im.save(OUT/f"{name}.png", optimize=True)
    # Additional sign sheet; original albedo/ORM/normal tiles remain byte-identical.
    signs=Image.new("RGB",(768,384))
    for i,(label,bg,fg,trim) in enumerate([
        ("அண்ணன் பரோட்டா கடை",(24,65,79),(251,226,154),(232,181,77)),
        ("முருகன் பரோட்டா கடை",(106,36,28),(255,238,204),(241,184,83)),
        ("மணி உணவகம்",(237,201,115),(53,38,26),(110,54,29)),
    ]):
        sign=Image.new("RGB",(768,128),bg); draw=ImageDraw.Draw(sign)
        draw.rounded_rectangle((7,7,760,120),radius=11 if i!=1 else 3,outline=trim,width=5)
        if i==2: draw.rectangle((17,17,750,110),outline=trim,width=2)
        size=66
        while True:
            font=ImageFont.truetype(str(args.font),size,layout_engine=ImageFont.Layout.RAQM)
            if draw.textbbox((0,0),label,font=font)[2]<700: break
            size-=1
        draw.text((384,63),label,font=font,fill=fg,anchor="mm")
        signs.paste(sign,(0,128*i))
    signs.save(OUT/"signs.png",optimize=True)
    print("Wrote original 16-slot PBR atlas to",OUT)
if __name__=="__main__":
    main()
