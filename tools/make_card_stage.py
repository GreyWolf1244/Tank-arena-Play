#!/usr/bin/env python3
"""Backdrop for the Progression card group shots: textures/cards/stage.jpg (dark studio wall,
floor with a soft spotlight pool and faint perspective lines)."""
from PIL import Image, ImageDraw, ImageFilter
import math
W, H = 720, 320
HORIZON = 0.56
im = Image.new("RGB", (W, H))
px = im.load()
for y in range(H):
    for x in range(W):
        v = y / H
        if v < HORIZON:  # wall: dark blue, lighter in the middle
            c = 0.06 + 0.07 * (v / HORIZON) ** 1.5
            dx = (x - W / 2) / (W / 2)
            c *= 1.0 - 0.45 * dx * dx
            px[x, y] = (int(255 * c * 0.75), int(255 * c * 0.88), int(255 * c * 1.25))
        else:  # floor with a spotlight pool
            fy = (v - HORIZON) / (1 - HORIZON)
            dx = (x - W / 2) / (W * 0.42)
            dy = (fy - 0.45) / 0.55
            pool = max(0.0, 1.0 - (dx * dx + dy * dy)) ** 1.6
            c = 0.045 + 0.2 * pool
            px[x, y] = (int(255 * c * 0.85), int(255 * c * 0.95), int(255 * c * 1.15))
d = ImageDraw.Draw(im, "RGBA")
hy = int(H * HORIZON)
d.line([(0, hy), (W, hy)], fill=(120, 200, 255, 60), width=1)
for i in range(-12, 13):  # floor lines to a vanishing point
    x0 = W / 2 + i * 28
    x1 = W / 2 + i * 150
    d.line([(x0, hy), (x1, H)], fill=(120, 180, 255, 18), width=1)
for j in range(1, 7):
    y = hy + (H - hy) * (j / 7) ** 1.7
    d.line([(0, y), (W, y)], fill=(120, 180, 255, 14), width=1)
im = im.filter(ImageFilter.GaussianBlur(0.6))
im.save("textures/cards/stage.jpg", quality=88)
print("stage", im.size)
