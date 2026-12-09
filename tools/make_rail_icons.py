#!/usr/bin/env python3
"""Garage rail icons from Daniel's badges (2026-12-09): files/uploads/{Tank,Unlocked padlock,
Shopping cart} icon-*.webp sit on a flat light blue (#67CCFD) with a pale cyan glow rim. Keys
the blue + glow out (flood from the border, so the badges' own cyan stays), keeps the biggest
shape (the padlock file has slivers of its neighbours at the edges), trims and writes
textures/ui/rail_{collection,progression,shop}.webp at 192 px.
Usage: python3 tools/make_rail_icons.py <uploads dir>   (numpy + scipy)"""
import glob, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = sys.argv[1]
OUT = {"Tank icon": "collection", "Unlocked padlock icon": "progression", "Shopping cart icon": "shop"}
SIZE = 192
for prefix, name in OUT.items():
    f = sorted(glob.glob(os.path.join(SRC, prefix + "-*.webp")))[-1]
    a = np.asarray(Image.open(f).convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # Background blue and the glow that fades from it toward white (both: B high, G high,
    # R below the badge's whites and yellows).
    bgish = (b >= 232) & (g >= 180) & (r >= 55) & (r <= 228)
    lab, n = ndimage.label(bgish)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(edge))
    fg = ~bg
    lab2, n2 = ndimage.label(fg)
    sizes = ndimage.sum(fg, lab2, range(1, n2 + 1))
    fg = ndimage.binary_fill_holes(lab2 == (np.argmax(sizes) + 1))
    # Eat one more pixel of the antialiased rim (it is half glow), then a soft 1 px edge.
    fg = ndimage.binary_erosion(fg, iterations=1)
    alpha = ndimage.gaussian_filter(fg.astype(np.float32), 0.7)
    alpha = np.clip((alpha - 0.15) / 0.7, 0, 1)
    im = Image.fromarray(np.dstack([a, alpha * 255]).astype(np.uint8), "RGBA")
    im = im.crop(im.split()[-1].point(lambda v: 255 if v > 20 else 0).getbbox())
    im.thumbnail((SIZE, SIZE), Image.LANCZOS)
    path = "textures/ui/rail_%s.webp" % name
    im.save(path, "WEBP", quality=88, method=6)
    print(name, im.size, os.path.getsize(path) // 1024, "KB")
