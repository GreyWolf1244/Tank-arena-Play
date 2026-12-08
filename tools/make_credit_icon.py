#!/usr/bin/env python3
"""GSL Credits icon -> textures/ui/gsl_credit.png (256x256, transparent).

A hexagonal coin in the team-intro banner style (textures/banners/team): a thin silver rim,
a thick gold bevel ring lit from the top left, a glossy black face with a faint diagonal sheen,
and in the middle a bold gold double chevron (the GSL rank mark) with a blue tech accent.
Drawn at 4x and downsampled so the edges stay crisp at 24-48 px.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 1024  # work size (4x)
OUT = os.path.join(os.path.dirname(__file__), "..", "textures", "ui", "gsl_credit.png")


def hexagon(cx, cy, r, rot=90.0):
    return [(cx + r * math.cos(math.radians(rot + 60 * k)), cy + r * math.sin(math.radians(rot + 60 * k))) for k in range(6)]


def mask(poly):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def gradient(c0, c1, angle_deg):
    """Linear gradient across the canvas from c0 to c1 along angle (0 = left->right)."""
    ys, xs = np.mgrid[0:S, 0:S] / S - 0.5
    a = math.radians(angle_deg)
    t = np.clip(xs * math.cos(a) + ys * math.sin(a) + 0.5, 0, 1)[..., None]
    arr = np.array(c0, float) * (1 - t) + np.array(c1, float) * t
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGB")


def paste(base, layer, m):
    base.paste(layer, (0, 0), m)


def main():
    cx = cy = S / 2
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # Soft dark drop shadow so it reads on light and dark UI.
    sh = mask(hexagon(cx + 10, cy + 18, 478)).filter(ImageFilter.GaussianBlur(14))
    img.paste(Image.new("RGB", (S, S), (0, 0, 0)), (0, 0), sh.point(lambda v: int(v * 0.55)))
    # Silver rim.
    rim = gradient((250, 250, 248), (120, 122, 128), 55)
    paste(img, rim, mask(hexagon(cx, cy, 468)))
    # Gold bevel ring: bright top-left, deep amber bottom-right.
    gold = gradient((255, 228, 120), (176, 96, 8), 50)
    paste(img, gold, mask(hexagon(cx, cy, 448)))
    # Inner bevel edge (darker gold line), then the black glossy face.
    paste(img, gradient((150, 88, 10), (255, 214, 90), 50), mask(hexagon(cx, cy, 360)))
    face = gradient((44, 46, 52), (8, 8, 10), 60)
    paste(img, face, mask(hexagon(cx, cy, 344)))
    # Diagonal sheen across the face (the banner's glossy black).
    sheen = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(sheen)
    d.polygon([(cx - 420, cy - 40), (cx - 120, cy - 420), (cx + 20, cy - 420), (cx - 280, cy - 40)], fill=46)
    d.polygon([(cx - 240, cy + 40), (cx + 60, cy - 340), (cx + 110, cy - 340), (cx - 190, cy + 40)], fill=26)
    sheen = Image.composite(sheen, Image.new("L", (S, S), 0), mask(hexagon(cx, cy, 344)))
    img.paste(Image.new("RGB", (S, S), (255, 255, 255)), (0, 0), sheen)
    # Dark slant stripes cut into the gold ring (the banner's stripes), top-right and bottom-left.
    notch = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(notch)
    for k in range(3):
        o = k * 52
        for sgn in (1, -1):
            x0 = cx + sgn * (120 + o)
            d.polygon([(x0, cy - sgn * 470), (x0 + sgn * 30, cy - sgn * 470), (x0 + sgn * 30 - sgn * 170, cy - sgn * 250), (x0 - sgn * 170, cy - sgn * 250)], fill=200)
    ring = Image.composite(mask(hexagon(cx, cy, 440)), Image.new("L", (S, S), 0), Image.eval(mask(hexagon(cx, cy, 368)), lambda v: 255 - v))
    notch = Image.composite(notch, Image.new("L", (S, S), 0), ring)
    img.paste(Image.new("RGB", (S, S), (130, 70, 4)), (0, 0), notch)
    # The GSL double chevron: two bold up-pointing chevrons, gold with a dark outline.
    def chevron(top, h, w, t):
        return [(cx, top), (cx + w, top + h), (cx + w, top + h + t), (cx, top + t), (cx - w, top + h + t), (cx - w, top + h)]
    chevs = [chevron(cy - 205, 150, 190, 92), chevron(cy - 30, 150, 190, 92)]
    outline = Image.new("L", (S, S), 0)
    for c in chevs:
        ImageDraw.Draw(outline).polygon(c, fill=255)
    outline = outline.filter(ImageFilter.MaxFilter(25))
    img.paste(Image.new("RGB", (S, S), (6, 6, 8)), (0, 0), outline)
    chev_gold = gradient((255, 240, 160), (214, 130, 12), 75)
    for c in chevs:
        paste(img, chev_gold, mask(c))
    # Highlight on the chevrons' upper edges.
    hl = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(hl)
    for c in chevs:
        top = c[0][1]
        d.polygon([(cx, top + 6), (cx + 176, top + 6 + 139), (cx + 176, top + 6 + 160), (cx, top + 28), (cx - 176, top + 160), (cx - 176, top + 145)], fill=110)
    img.paste(Image.new("RGB", (S, S), (255, 255, 235)), (0, 0), hl)
    # Blue tech bar under the chevrons.
    bar = [(cx - 150, cy + 196), (cx + 150, cy + 196), (cx + 128, cy + 236), (cx - 172, cy + 236)]
    bo = mask(bar).filter(ImageFilter.MaxFilter(17))
    img.paste(Image.new("RGB", (S, S), (6, 6, 8)), (0, 0), bo)
    paste(img, gradient((120, 200, 255), (30, 100, 240), 90), mask(bar))
    out = img.resize((256, 256), Image.LANCZOS)
    out.save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
