#!/usr/bin/env python3
"""Paradox's hourglass emblem (Daniel's card: a dark hourglass on the white turret side).
Writes textures/tanks/emblem_hourglass.png (256 px, white on transparent; the model tints it)."""
from PIL import Image, ImageDraw
import os

S = 1024
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
W = (255, 255, 255, 255)
m = 0.18 * S
top, bot = 0.1 * S, 0.9 * S
bar = 0.075 * S
# caps
d.rectangle([m, top, S - m, top + bar], fill=W)
d.rectangle([m, bot - bar, S - m, bot], fill=W)
# glass outline: two triangles meeting at the waist, drawn thick
cx, cy = S / 2, S / 2
gw = 0.27 * S
t = 0.06 * S
y0, y1 = top + bar, bot - bar
outer = [(cx - gw, y0), (cx + gw, y0), (cx + t * 0.6, cy), (cx + gw, y1), (cx - gw, y1), (cx - t * 0.6, cy)]
d.polygon(outer, fill=W)
inner_g = gw - t * 1.3
inner_top = [(cx - inner_g, y0 + t * 0.9), (cx + inner_g, y0 + t * 0.9), (cx, cy - t * 1.2)]
inner_bot = [(cx - inner_g, y1 - t * 0.9), (cx + inner_g, y1 - t * 0.9), (cx, cy + t * 1.2)]
d.polygon(inner_top, fill=(0, 0, 0, 0))
d.polygon(inner_bot, fill=(0, 0, 0, 0))
# sand: a small heap in the bottom bulb
sand = [(cx - inner_g * 0.75, y1 - t * 0.9), (cx + inner_g * 0.75, y1 - t * 0.9), (cx, y1 - t * 0.9 - inner_g * 0.55)]
d.polygon(sand, fill=W)
out = os.path.join(os.path.dirname(__file__), "..", "textures", "tanks", "emblem_hourglass.png")
img.resize((256, 256), Image.LANCZOS).save(out)
print("wrote", out)
