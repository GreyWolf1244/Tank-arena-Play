#!/usr/bin/env python3
"""Trims the Progression card cut-outs from tests/card_art.tscn (user://card_<id>.png) into
textures/cards/<id>.png. Every tank keeps the same scale (SCALE), so a card can stand them side
by side at their real relative sizes. Run from the repo root after the render."""
import glob, os
from PIL import Image

SRC = os.path.expanduser("~/.local/share/godot/app_userdata/Overmatch")
SCALE = 0.6
PAD = 6
os.makedirs("textures/cards", exist_ok=True)
for f in sorted(glob.glob(os.path.join(SRC, "card_*.png"))):
    key = os.path.basename(f)[5:-4]
    im = Image.open(f).convert("RGBA")
    a = im.split()[-1].point(lambda v: 255 if v > 8 else 0)
    x0, y0, x1, y1 = a.getbbox()
    im = im.crop((max(0, x0 - PAD), max(0, y0 - PAD), min(im.width, x1 + PAD), min(im.height, y1 + PAD)))
    im = im.resize((round(im.width * SCALE), round(im.height * SCALE)), Image.LANCZOS)
    im.save("textures/cards/%s.png" % key, optimize=True)
    print(key, im.size)
