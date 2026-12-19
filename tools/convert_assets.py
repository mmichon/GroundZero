#!/usr/bin/env python3
"""One-time conversion of the original Avigo bitmaps into PNGs for the iOS app.

Ink pixels (the ones gfx_blit ORs onto the LCD) become opaque ink colour;
everything else becomes transparent, so the LCD background shows through.

usage: convert_assets.py <path to original Ground Zero source folder>
"""
import json
import os
import sys

from PIL import Image

INK = (0x1E, 0x24, 0x16, 255)
LCD = (0xB8, 0xC4, 0xA0, 255)
CLEAR = (0, 0, 0, 0)

src = sys.argv[1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
res = os.path.join(root, "Resources")
icon_dir = os.path.join(root, "App", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(res, exist_ok=True)
os.makedirs(icon_dir, exist_ok=True)


def to_ink(im, is_ink):
    out = Image.new("RGBA", im.size, CLEAR)
    px = out.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if is_ink(im.getpixel((x, y))):
                px[x, y] = INK
    return out


# Sprite sheet: bmp2asm emits a set bit for palette index 0.
sheet = Image.open(os.path.join(src, "g0sprites.bmp"))
to_ink(sheet, lambda p: p == 0).save(os.path.join(res, "sprites.png"))

# Title screen: v1.1 draws it from three 64x240 strips in the sprite sheet
# (S_INTRO1..3 at y=80/320/560), clipped to the 160px LCD. G0START6.BMP is the
# older v1.0 mockup, so it isn't used.
sheet_ink = Image.open(os.path.join(res, "sprites.png"))
title = Image.new("RGBA", (160, 240), CLEAR)
for i, y in enumerate((80, 320, 560)):
    title.alpha_composite(sheet_ink.crop((0, y, 64, y + 240)), (i * 64, 0)) if i < 2 else \
        title.alpha_composite(sheet_ink.crop((0, y, 32, y + 240)), (128, 0))
title.save(os.path.join(res, "title.png"))

# App icon: 52x50 1-bit, palette index 0 is the dark colour.
icon = Image.open(os.path.join(src, "ICON.BMP"))
canvas = Image.new("RGBA", (64, 64), LCD)
canvas.alpha_composite(to_ink(icon, lambda p: p == 0), (6, 7))
canvas.convert("RGB").resize((1024, 1024), Image.NEAREST).save(os.path.join(icon_dir, "icon.png"))
with open(os.path.join(icon_dir, "Contents.json"), "w") as f:
    json.dump({
        "images": [{"filename": "icon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
        "info": {"author": "xcode", "version": 1},
    }, f, indent=2)
with open(os.path.join(root, "App", "Assets.xcassets", "Contents.json"), "w") as f:
    json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
print("ok")
