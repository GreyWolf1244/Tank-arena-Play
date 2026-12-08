#!/usr/bin/env python3
"""Tank tier badges -> textures/ui/tier_<tier>.png (128x128, transparent).

Same family as the GSL Credit coin (tools/make_credit_icon.py): a thin silver rim, a bevelled
coloured ring lit from the top left and a glossy black face. But a pointed shield instead of
the coin's hexagon, and a faceted gem instead of the chevrons, so the two never read as the
same thing. Rank is the count of pips over the gem (Rare 1, Epic 2, Legendary 3, Mythic 4);
Legendary gets side wings on the rim and Mythic wings plus a crown of spikes.
Drawn at 8x and downsampled so it stays crisp at 20-32 px.

The colours must match scripts/game/tiers.gd.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT_SIZE = 128
S = 1024  # work size (8x)
HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "..", "textures", "ui")

SHRINK = 1.0  # Mythic: the shield sits a little smaller and lower to make room for its crown
SHIFT = 0.0

TIERS = {
    # name: (hex, pips)
    "rare": ("3D8BFF", 1),
    "epic": ("B13DFF", 2),
    "legendary": ("FF9F1C", 3),
    "mythic": ("FF3B4E", 4),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(round(a[i] * (1 - t) + b[i] * t)) for i in range(3))


def shield(scale, dy=0.0):
    """Pointed heater shield around the canvas centre; scale 1.0 nearly fills the canvas."""
    cx, cy = S / 2, S / 2 + dy + SHIFT
    scale *= SHRINK
    pts = []
    # Top edge: flat shoulders, cut corners, a shallow notch dip in the middle.
    top = [(-0.40, -0.40), (-0.30, -0.47), (-0.08, -0.43), (0.0, -0.47), (0.08, -0.43), (0.30, -0.47), (0.40, -0.40)]
    pts += top
    # Right side straight down, then a curve into the bottom point.
    pts.append((0.42, -0.05))
    for k in range(1, 13):
        t = k / 12
        x = 0.42 * (1 - t) ** 1.25
        y = -0.05 + 0.53 * (1 - (1 - t) ** 2)
        pts.append((x, y))
    # Mirror back up the left.
    left = [(-x, y) for (x, y) in reversed(pts[len(top):-1])]
    pts += left
    return [(cx + x * S * scale, cy + y * S * scale) for (x, y) in pts]


def mask(poly):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def gradient(c0, c1, angle_deg):
    ys, xs = np.mgrid[0:S, 0:S] / S - 0.5
    a = math.radians(angle_deg)
    t = np.clip(xs * math.cos(a) + ys * math.sin(a) + 0.5, 0, 1)[..., None]
    arr = np.array(c0, float) * (1 - t) + np.array(c1, float) * t
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGB")


def solid(c):
    return Image.new("RGB", (S, S), c)


def badge(name, hexc, pips):
    global SHRINK, SHIFT
    SHRINK, SHIFT = (0.93, 0.04 * S) if pips >= 4 else (1.0, 0.0)
    base = rgb(hexc)
    light = mix(base, (255, 255, 255), 0.38)
    dark = mix(base, (0, 0, 0), 0.40)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cx = S / 2

    # Wings (Legendary, Mythic) and spikes (Mythic) sit behind the shield.
    deco = []
    if pips >= 3:
        for sgn in (1, -1):
            deco.append([(cx + sgn * 0.33 * S, 0.30 * S), (cx + sgn * 0.495 * S, 0.22 * S), (cx + sgn * 0.47 * S, 0.40 * S), (cx + sgn * 0.33 * S, 0.50 * S)])
            deco.append([(cx + sgn * 0.33 * S, 0.50 * S), (cx + sgn * 0.47 * S, 0.47 * S), (cx + sgn * 0.42 * S, 0.62 * S), (cx + sgn * 0.30 * S, 0.66 * S)])
    if pips >= 4:
        for x0, h in ((-0.17, 0.035), (0.0, 0.008), (0.17, 0.035)):
            deco.append([(cx + (x0 - 0.065) * S, 0.16 * S), (cx + x0 * S, h * S), (cx + (x0 + 0.065) * S, 0.16 * S)])
    if deco:
        dm = Image.new("L", (S, S), 0)
        d = ImageDraw.Draw(dm)
        for p in deco:
            d.polygon(p, fill=255)
        # Dark outline, then tier gradient fill.
        outline = dm.filter(ImageFilter.MaxFilter(25))
        img.paste(solid((14, 14, 18)), (0, 0), outline)
        img.paste(gradient(mix(base, (255, 255, 255), 0.2), mix(base, (0, 0, 0), 0.3), 70), (0, 0), dm)

    # Drop shadow.
    sh = mask(shield(0.96, 14)).filter(ImageFilter.GaussianBlur(14))
    img.paste(solid((0, 0, 0)), (0, 0), sh.point(lambda v: int(v * 0.55)))
    # Dark outline, silver rim, coloured bevel ring, inner edge, black face.
    img.paste(solid((14, 14, 18)), (0, 0), mask(shield(0.965)))
    img.paste(gradient((250, 250, 248), (120, 122, 128), 55), (0, 0), mask(shield(0.94)))
    img.paste(gradient(light, dark, 50), (0, 0), mask(shield(0.90)))
    img.paste(gradient(dark, light, 50), (0, 0), mask(shield(0.73)))
    face_m = mask(shield(0.70))
    img.paste(gradient((46, 48, 56), (8, 8, 11), 60), (0, 0), face_m)
    # Glossy diagonal sheen on the face.
    sheen = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(sheen)
    d.polygon([(cx - 380, 380), (cx - 60, 60), (cx + 60, 60), (cx - 260, 380)], fill=40)
    sheen = Image.composite(sheen, Image.new("L", (S, S), 0), face_m)
    img.paste(solid((255, 255, 255)), (0, 0), sheen)

    # The gem: a cut diamond with four lit facets and a bright table.
    gy = 0.565 * S + SHIFT
    gw, gh = 0.205 * S, 0.235 * S
    T, B, L, R = (cx, gy - gh), (cx, gy + gh), (cx - gw, gy), (cx + gw, gy)
    C = (cx, gy)
    out = Image.new("L", (S, S), 0)
    ImageDraw.Draw(out).polygon([T, R, B, L], fill=255)
    img.paste(solid((10, 10, 14)), (0, 0), out.filter(ImageFilter.MaxFilter(31)))
    d = ImageDraw.Draw(img)
    d.polygon([T, C, L], fill=mix(base, (255, 255, 255), 0.62))
    d.polygon([T, R, C], fill=mix(base, (255, 255, 255), 0.22))
    d.polygon([L, C, B], fill=base)
    d.polygon([C, R, B], fill=mix(base, (0, 0, 0), 0.42))
    tw = 0.36
    d.polygon([(cx, gy - gh * tw), (cx + gw * tw, gy), (cx, gy + gh * tw), (cx - gw * tw, gy)], fill=mix(base, (255, 255, 255), 0.8))
    # Small white glint top-left.
    d.polygon([(cx - gw * 0.55, gy - gh * 0.38), (cx - gw * 0.42, gy - gh * 0.52), (cx - gw * 0.30, gy - gh * 0.38), (cx - gw * 0.42, gy - gh * 0.24)], fill=(255, 255, 255))

    # Rank pips: bold diamonds in a row across the top of the face.
    py = 0.235 * S + SHIFT * 1.2
    pr = 0.052 * S
    gap = 0.125 * S
    xs = [cx + (k - (pips - 1) / 2) * gap for k in range(pips)]
    pm = Image.new("L", (S, S), 0)
    dp = ImageDraw.Draw(pm)
    for x in xs:
        dp.polygon([(x, py - pr), (x + pr, py), (x, py + pr), (x - pr, py)], fill=255)
    img.paste(solid((10, 10, 14)), (0, 0), pm.filter(ImageFilter.MaxFilter(21)))
    img.paste(gradient(mix(base, (255, 255, 255), 0.45), base, 70), (0, 0), pm)

    small = img.resize((OUT_SIZE, OUT_SIZE), Image.LANCZOS)
    path = os.path.join(OUT_DIR, "tier_%s.png" % name)
    small.save(path)
    return path


if __name__ == "__main__":
    for n, (h, p) in TIERS.items():
        print(badge(n, h, p))
