"""Bakes the tank textures (no shaders needed in game).

    pip install numpy pillow
    python3 tools/gen_tank_textures.py

Writes into textures/tanks/:
  camo_blue.jpg, camo_red.jpg  angular blue/white (red/white) camo over gunmetal, chipped and dirty
  panel_normal.png             normal map: armor panel seams and bolts (shared by both camos)
  metal.jpg                    worn dark gunmetal for guns, grilles, fittings
  track.jpg                    track links
  emblem.png                   white winged star (alpha)
  numbers.png                  4x4 atlas of tank numbers (alpha), order in NUMBERS
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "textures", "tanks")
os.makedirs(OUT, exist_ok=True)
NUMBERS = ["07", "03", "12", "21", "44", "05", "09", "17", "33", "88", "02", "11", "26", "39", "04", "01"]  # 01 = Commander (index 15), 04 = Enforcer (index 14, was 51)


def value_noise(n, cells, seed):
    r = np.random.default_rng(seed)
    g = r.random((cells, cells))
    t = np.linspace(0, cells, n, endpoint=False)
    i = np.floor(t).astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    a = g[i[:, None] % cells, i[None, :] % cells]
    b = g[i[:, None] % cells, (i[None, :] + 1) % cells]
    c = g[(i[:, None] + 1) % cells, i[None, :] % cells]
    d = g[(i[:, None] + 1) % cells, (i[None, :] + 1) % cells]
    top = a + (b - a) * f[None, :]
    bot = c + (d - c) * f[None, :]
    return top + (bot - top) * f[:, None]


def fbm(n, seed, octaves=((6, 0.5), (24, 0.3), (96, 0.2))):
    return sum(value_noise(n, c, seed + k) * w for k, (c, w) in enumerate(octaves))


def save(arr, name, q=90):
    Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name), quality=q)
    print("wrote", name)


def camo_cells(n=1024, seed=7):
    """Angular camo: tileable Voronoi with a rotated Chebyshev metric gives hard, faceted
    shapes like the reference's painted chevrons. Returns per-pixel class 0 dark, 1 team, 2 white."""
    r = np.random.default_rng(seed)
    pts = r.random((22, 2))
    cls = r.choice([0, 0, 1, 1, 2], size=len(pts))
    ys, xs = np.mgrid[0:n, 0:n] / n
    best = np.full((n, n), 9.0)
    out = np.zeros((n, n), dtype=int)
    ang = np.radians(28)
    ca, sa = np.cos(ang), np.sin(ang)
    for p, c in zip(pts, cls):
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                dx = xs - (p[0] + ox)
                dy = ys - (p[1] + oy)
                u = dx * ca - dy * sa
                v = dx * sa + dy * ca
                d = np.maximum(np.abs(u) * 1.0, np.abs(v) * 1.6)
                m = d < best
                best[m] = d[m]
                out[m] = c
    return out


def camo(team, name, n=1024, base=(0.14, 0.15, 0.17), white=(0.8, 0.81, 0.8), wide=False, seed=7, blotch=None):
    """Gunmetal base with hard-edged diagonal blue (or red) and white bands, broken up by
    angular regions so they read as painted chevrons rather than endless stripes."""
    ys, xs = np.mgrid[0:n, 0:n] / n
    region = camo_cells(n, seed=seed)
    u1 = (1 * xs + 2 * ys) % 1.0
    u2 = (2 * xs - 1 * ys + 0.37) % 1.0
    u = np.where(region == 1, u2, u1)
    on = region != 0
    gun = np.array(base)
    white = np.array(white)
    col = np.broadcast_to(gun, (n, n, 3)).copy()
    if blotch is not None:
        # Woodland base (Commander): olive with near-black and grey-green blotches.
        b1 = value_noise(n, 10, seed + 100) * 0.7 + value_noise(n, 30, seed + 101) * 0.3
        b2 = value_noise(n, 14, seed + 102) * 0.7 + value_noise(n, 40, seed + 103) * 0.3
        col[b1 > 0.6] = np.array(blotch[0])
        col[(b2 > 0.62) & (b1 <= 0.6)] = np.array(blotch[1])
    if wide:
        # Hazard style: broad bands with a thin second stripe (Wasp).
        on = region != 2
        blue_band = ((u > 0.02) & (u < 0.3)) | ((u > 0.36) & (u < 0.42)) | ((u > 0.6) & (u < 0.72))
        white_band = np.zeros_like(blue_band)
    else:
        blue_band = ((u > 0.04) & (u < 0.22)) | ((u > 0.58) & (u < 0.65))
        white_band = ((u > 0.24) & (u < 0.3)) | ((u > 0.67) & (u < 0.7))
    col[on & blue_band] = team
    col[on & white_band] = white
    cls = np.zeros((n, n), dtype=int)
    cls[on & blue_band] = 1
    cls[on & white_band] = 2
    # Panel seams (match the normal map) darken a touch.
    seam = panel_height(n)
    col *= (0.72 + 0.28 * seam)[..., None]
    # Chips: paint flaked off to dark metal on the coloured cells; light scuffs on the dark.
    chip_n = value_noise(n, 90, 41) * 0.55 + value_noise(n, 300, 42) * 0.45
    chips = np.clip((chip_n - 0.74) / 0.05, 0, 1)
    painted = (cls > 0)[..., None]
    col = np.where(painted, col * (1 - chips[..., None] * 0.75) + gun * 0.6 * chips[..., None] * 0.75, col)
    scuff = np.clip((value_noise(n, 300, 43) - 0.72) / 0.08, 0, 1)
    col = np.where(painted, col, col + scuff[..., None] * 0.06)
    # Grime and dust.
    grime = fbm(n, 50)
    dust = np.clip((value_noise(n, 12, 60) - 0.45) * 2.0, 0, 1)
    col = col * (0.78 + 0.32 * grime)[..., None]
    col = col * (1 - dust[..., None] * 0.25) + np.array([0.42, 0.38, 0.32]) * dust[..., None] * 0.25
    save(col, name)


def panel_height(n=1024):
    """1 on panels, 0 in seams; bolts are bumps. Panels are irregular rectangles."""
    h = np.ones((n, n))
    r = np.random.default_rng(11)
    img = Image.new("L", (n, n), 255)
    d = ImageDraw.Draw(img)
    xs = np.cumsum(r.integers(110, 260, 8))
    for x in xs:
        x = int(x) % n
        d.line([(x, 0), (x, n)], fill=60, width=3)
        y0 = 0
        while y0 < n:
            y1 = y0 + int(r.integers(90, 240))
            d.line([(x, y0), ((x + int(r.integers(110, 260))) % n, y0)], fill=60, width=3)
            for k in range(3):
                bx = (x + 10 + k * 22) % n
                d.ellipse([bx - 3, y0 + 8, bx + 3, y0 + 14], fill=255)
            y0 = y1
    h = np.asarray(img.filter(ImageFilter.GaussianBlur(1.0)), dtype=float) / 255.0
    return h


def panel_normal(n=1024):
    h = panel_height(n)
    gy, gx = np.gradient(h)
    k = 3.0
    nx, ny, nz = -gx * k, -gy * k, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / l * 0.5 + 0.5, -ny / l * 0.5 + 0.5, nz / l * 0.5 + 0.5], axis=-1)
    Image.fromarray((nrm * 255).astype(np.uint8)).save(os.path.join(OUT, "panel_normal.png"))
    print("wrote panel_normal.png")


def metal(n=256):
    g = fbm(n, 70, ((4, 0.5), (16, 0.3), (64, 0.2)))
    streak = value_noise(n, 64, 80)[:, :1].repeat(n, 1) * 0.3 + 0.7
    v = (0.16 + 0.1 * g) * streak
    col = np.stack([v, v * 1.03, v * 1.1], axis=-1)
    rust = np.clip((value_noise(n, 20, 81) - 0.68) / 0.15, 0, 1)
    col = col * (1 - rust[..., None] * 0.4) + np.array([0.32, 0.2, 0.12]) * rust[..., None] * 0.4
    save(col, "metal.jpg")


def track(n=256):
    ys, xs = np.mgrid[0:n, 0:n]
    link = 32
    fx = (xs % link) / link
    fy = (ys % link) / link
    plate = (np.abs(fx - 0.5) < 0.42) & (np.abs(fy - 0.5) < 0.42)
    grouser = np.abs(fx - 0.5) < 0.1
    pin = (np.abs(fy - 0.5) > 0.44)
    v = np.where(plate, 0.2, 0.07)
    v = np.where(plate & grouser, 0.3, v)
    v = np.where(pin, 0.04, v)
    g = fbm(n, 90, ((8, 0.6), (32, 0.4)))
    v = v * (0.7 + 0.6 * g)
    col = np.stack([v * 1.05, v, v * 0.95], axis=-1)
    dirt = np.clip((value_noise(n, 10, 91) - 0.4) * 1.5, 0, 1)
    col = col * (1 - dirt[..., None] * 0.4) + np.array([0.3, 0.26, 0.2]) * dirt[..., None] * 0.4
    save(col, "track.jpg")


def wasp_emblem(n=256):
    img = Image.new("RGBA", (n * 2, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = n, n * 0.5
    w = (255, 255, 255, 255)
    # Wings: two swept blades each side.
    for side in (-1, 1):
        d.polygon([(cx + side * 18, cy - 20), (cx + side * 190, cy - 96), (cx + side * 150, cy - 30), (cx + side * 30, cy + 2)], fill=w)
        d.polygon([(cx + side * 20, cy + 4), (cx + side * 150, cy - 10), (cx + side * 120, cy + 30), (cx + side * 26, cy + 22)], fill=w)
    # Head, thorax, striped abdomen and stinger.
    d.ellipse([cx - 16, cy - 64, cx + 16, cy - 34], fill=w)
    d.ellipse([cx - 22, cy - 36, cx + 22, cy + 8], fill=w)
    d.polygon([(cx - 28, cy + 12), (cx + 28, cy + 12), (cx + 6, cy + 108), (cx - 6, cy + 108)], fill=w)
    for k in range(3):
        y = cy + 30 + k * 22
        d.rectangle([cx - 30, y, cx + 30, y + 7], fill=(0, 0, 0, 0))
    for side in (-1, 1):
        d.line([(cx + side * 6, cy - 60), (cx + side * 30, cy - 98)], fill=w, width=5)
    img.save(os.path.join(OUT, "emblem_wasp.png"))
    print("wrote emblem_wasp.png")


def hamr_emblem(n=256):
    """Red winged arrowhead star (HAMR-9)."""
    img = Image.new("RGBA", (n * 2, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = n, n * 0.55
    red = (236, 58, 32, 255)
    for side in (-1, 1):
        for k in range(3):
            y = cy + 4 + k * 22
            d.polygon([(cx + side * 40, y), (cx + side * (200 - k * 38), y - 30 + k * 6), (cx + side * (178 - k * 38), y - 6 + k * 6), (cx + side * 44, y + 16)], fill=red)
    d.polygon([(cx, cy - 110), (cx + 62, cy + 70), (cx, cy + 30), (cx - 62, cy + 70)], fill=red)
    d.polygon([(cx, cy - 58), (cx + 22, cy + 16), (cx, cy + 2), (cx - 22, cy + 16)], fill=(0, 0, 0, 0))
    img.save(os.path.join(OUT, "emblem_hamr.png"))
    print("wrote emblem_hamr.png")


def commander_emblem(n=256):
    """White winged shield with a stylised C (Commander)."""
    img = Image.new("RGBA", (n * 2, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = n, n * 0.5
    w = (240, 240, 236, 255)
    for side in (-1, 1):
        for k in range(4):
            y = cy - 62 + k * 24
            x0 = cx + side * 52
            x1 = cx + side * (220 - k * 34)
            d.polygon([(x0, y), (x1, y - 22 + k * 6), (x1 - side * 26, y + 12), (x0, y + 17)], fill=w)
    d.polygon([(cx - 48, cy - 80), (cx + 48, cy - 80), (cx + 48, cy + 20), (cx, cy + 90), (cx - 48, cy + 20)], fill=w)
    d.polygon([(cx - 30, cy - 62), (cx + 30, cy - 62), (cx + 30, cy + 12), (cx, cy + 62), (cx - 30, cy + 12)], fill=(0, 0, 0, 0))
    d.polygon([(cx - 12, cy - 50), (cx + 12, cy - 50), (cx + 12, cy + 30), (cx, cy + 44), (cx - 12, cy + 30)], fill=w)
    img.save(os.path.join(OUT, "emblem_commander.png"))
    print("wrote emblem_commander.png")


def emblem(n=256):
    img = Image.new("RGBA", (n * 2, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = n, n * 0.52
    w = (255, 255, 255, 255)
    # Wings: three swept feathers each side.
    for side in (-1, 1):
        for k in range(3):
            y = cy - 40 + k * 26
            x0 = cx + side * 58
            x1 = cx + side * (210 - k * 40)
            d.polygon([(x0, y), (x1, y - 26 + k * 8), (x1 - side * 24, y + 12), (x0, y + 18)], fill=w)
    # Star in a ring.
    d.ellipse([cx - 66, cy - 66, cx + 66, cy + 66], outline=w, width=10)
    pts = []
    for i in range(10):
        a = -np.pi / 2 + i * np.pi / 5
        r = 56 if i % 2 == 0 else 23
        pts.append((cx + r * np.cos(a), cy + r * np.sin(a)))
    d.polygon(pts, fill=w)
    img.save(os.path.join(OUT, "emblem.png"))
    print("wrote emblem.png")


def numbers(cell=128):
    img = Image.new("RGBA", (cell * 4, cell * 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 104)
    for i, s in enumerate(NUMBERS):
        x = (i % 4) * cell
        y = (i // 4) * cell
        bb = d.textbbox((0, 0), s, font=font)
        tw, th = bb[2] - bb[0], bb[3] - bb[1]
        d.text((x + (cell - tw) / 2 - bb[0], y + (cell - th) / 2 - bb[1]), s, font=font, fill=(240, 240, 236, 255))
        # Stencil breaks.
        d.rectangle([x, y + cell * 0.47, x + cell, y + cell * 0.53], fill=(0, 0, 0, 0))
    img.save(os.path.join(OUT, "numbers.png"))
    print("wrote numbers.png")


def pulse_textures():
    """Pulse (support): white hull with teal-green bands and dark grey panels, plus the
    side emblem: a green medical cross and PULSE in dark letters (alpha)."""
    camo(np.array([0.05, 0.62, 0.48]), "camo_pulse.jpg", base=(0.97, 0.97, 0.96), white=(0.13, 0.14, 0.15), seed=71)
    w, h = 640, 192
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy, a, b = 92, 96, 76, 26  # cross centre, arm half-length, arm half-width
    dark = (22, 24, 26, 255)
    green = (40, 205, 110, 255)
    d.rectangle([cx - a - 7, cy - b - 7, cx + a + 7, cy + b + 7], fill=dark)
    d.rectangle([cx - b - 7, cy - a - 7, cx + b + 7, cy + a + 7], fill=dark)
    d.rectangle([cx - a, cy - b, cx + a, cy + b], fill=green)
    d.rectangle([cx - b, cy - a, cx + b, cy + a], fill=green)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 120)
    bb = d.textbbox((0, 0), "PULSE", font=font)
    d.text((190 - bb[0], cy - (bb[3] - bb[1]) / 2 - bb[1]), "PULSE", font=font, fill=dark)
    img.save(os.path.join(OUT, "emblem_pulse.png"))
    print("wrote emblem_pulse.png")


def vehement_textures(n=1024):
    """Vehement (heavy): olive and dark-grey woodland camo with bold, broad orange and white
    diagonal stripes (Daniel's card), chipped and dirty like the others."""
    ys, xs = np.mgrid[0:n, 0:n] / n
    col = np.broadcast_to(np.array([0.23, 0.245, 0.165]), (n, n, 3)).copy()  # olive
    b1 = value_noise(n, 9, 300) * 0.7 + value_noise(n, 28, 301) * 0.3
    b2 = value_noise(n, 13, 302) * 0.7 + value_noise(n, 36, 303) * 0.3
    col[b1 > 0.58] = np.array([0.1, 0.105, 0.1])  # dark grey
    col[(b2 > 0.6) & (b1 <= 0.58)] = np.array([0.3, 0.31, 0.27])  # grey-green
    # Broad diagonal bands: orange, a gap, white; repeated twice per tile, gated by a coarse
    # mask so some panels carry them and others are plain camo.
    u = (xs + ys) % 0.5 / 0.5  # tiles: both coefficients are whole periods
    gate = camo_cells(n, seed=89) != 0  # hard-edged angular panels
    orange = (u > 0.02) & (u < 0.2)
    white = (u > 0.24) & (u < 0.34)
    col[gate & orange] = np.array([0.93, 0.47, 0.08])
    col[gate & white] = np.array([0.84, 0.84, 0.8])
    painted = (gate & (orange | white))[..., None]
    seam = panel_height(n)
    col *= (0.72 + 0.28 * seam)[..., None]
    chip_n = value_noise(n, 90, 41) * 0.55 + value_noise(n, 300, 42) * 0.45
    chips = np.clip((chip_n - 0.72) / 0.05, 0, 1)[..., None]
    col = np.where(painted, col * (1 - chips * 0.7) + np.array([0.12, 0.12, 0.11]) * chips * 0.7, col)
    scuff = np.clip((value_noise(n, 300, 43) - 0.72) / 0.08, 0, 1)[..., None]
    col = np.where(painted, col, col + scuff * 0.06)
    grime = fbm(n, 50)
    dust = np.clip((value_noise(n, 12, 60) - 0.45) * 2.0, 0, 1)[..., None]
    col = col * (0.78 + 0.32 * grime)[..., None]
    col = col * (1 - dust * 0.22) + np.array([0.42, 0.38, 0.32]) * dust * 0.22
    save(col, "camo_vehement.jpg")


def enforcer_textures(n=1024):
    """Enforcer (medium, Daniel's card 2026-12-07): black/charcoal armour with big angular white
    panels, and bold blue diagonal stripes running across the white (some cross onto the dark),
    chipped and dirty like the others. Also the yellow-black hazard stripes for its front rams."""
    ys, xs = np.mgrid[0:n, 0:n] / n
    base = np.array([0.075, 0.078, 0.085])
    col = np.broadcast_to(base, (n, n, 3)).copy()
    region = camo_cells(n, seed=113)
    white = region == 1  # one cell class: about 40% of the armour is white
    col[white] = np.array([0.86, 0.865, 0.86])
    u = (xs + ys) % 1.0  # tileable diagonal (whole periods on both axes)
    blue = ((u > 0.08) & (u < 0.2)) | ((u > 0.24) & (u < 0.27)) | ((u > 0.58) & (u < 0.68))
    deep = np.array([0.06, 0.27, 0.9])
    col[white & blue] = deep
    # A thinner stripe that carries on across some dark panels, like the card's hull side.
    blue2 = (u > 0.71) & (u < 0.74) & (region == 2)
    col[blue2] = deep * 0.9
    painted = (white | blue2)[..., None]
    seam = panel_height(n)
    col *= (0.72 + 0.28 * seam)[..., None]
    chip_n = value_noise(n, 90, 141) * 0.55 + value_noise(n, 300, 142) * 0.45
    chips = np.clip((chip_n - 0.79) / 0.04, 0, 1)[..., None]
    col = np.where(painted, col * (1 - chips * 0.7) + base * chips * 0.7, col)
    scuff = np.clip((value_noise(n, 300, 143) - 0.72) / 0.08, 0, 1)[..., None]
    col = np.where(painted, col, col + scuff * 0.05)
    # Bolt heads / rust specks on the white (the card's little orange dots).
    speck = (value_noise(n, 400, 150) > 0.93) & white
    col[speck] = col[speck] * 0.5 + np.array([0.45, 0.25, 0.1]) * 0.5
    grime = fbm(n, 150)
    dust = np.clip((value_noise(n, 12, 160) - 0.45) * 2.0, 0, 1)[..., None]
    col = col * (0.8 + 0.28 * grime)[..., None]
    col = col * (1 - dust * 0.18) + np.array([0.4, 0.37, 0.33]) * dust * 0.18
    save(col, "camo_enforcer.jpg")
    # Hazard stripes: 45 degree yellow / black bands (triplanar on the ram blocks).
    m = 256
    ys, xs = np.mgrid[0:m, 0:m] / m
    band = ((xs + ys) * 4.0) % 1.0 < 0.5
    hz = np.where(band[..., None], np.array([0.95, 0.72, 0.05]), np.array([0.06, 0.06, 0.06]))
    hz = hz * (0.82 + 0.2 * fbm(m, 170, ((8, 0.5), (32, 0.3), (64, 0.2))))[..., None]
    save(hz, "hazard.jpg")


def ghost_textures(n=1024):
    """Ghost (flanker, Daniel's card 2026-12-07): black/charcoal armour crossed by bold purple
    and white diagonal bands (purple broad, white narrower beside it), broken up by hard angular
    panels so some plates stay dark, chipped and dirty like the others."""
    ys, xs = np.mgrid[0:n, 0:n] / n
    base = np.array([0.06, 0.06, 0.07])
    col = np.broadcast_to(base, (n, n, 3)).copy()
    region = camo_cells(n, seed=131)
    # A few dark plates a shade lighter (charcoal) so the black reads as panels, like the card.
    col[region == 2] = np.array([0.12, 0.12, 0.135])
    u = (xs + ys) % 0.5 / 0.5  # two bands per tile on the diagonal (whole periods: tiles)
    gate = region != 0
    purple = ((u > 0.04) & (u < 0.27)) | ((u > 0.56) & (u < 0.64))
    white = ((u > 0.31) & (u < 0.4)) | ((u > 0.67) & (u < 0.7))
    pc = np.array([0.42, 0.12, 0.86])
    col[gate & purple] = pc
    col[gate & white] = np.array([0.86, 0.86, 0.88])
    # A thin purple stripe that carries across the plain panels too.
    thin = (u > 0.8) & (u < 0.825) & ~gate
    col[thin] = pc * 0.85
    painted = ((gate & (purple | white)) | thin)[..., None]
    seam = panel_height(n)
    col *= (0.72 + 0.28 * seam)[..., None]
    chip_n = value_noise(n, 90, 181) * 0.55 + value_noise(n, 300, 182) * 0.45
    chips = np.clip((chip_n - 0.79) / 0.04, 0, 1)[..., None]
    col = np.where(painted, col * (1 - chips * 0.7) + base * chips * 0.7, col)
    scuff = np.clip((value_noise(n, 300, 183) - 0.72) / 0.08, 0, 1)[..., None]
    col = np.where(painted, col, col + scuff * 0.05)
    speck = (value_noise(n, 400, 190) > 0.94) & (gate & white)
    col[speck] = col[speck] * 0.5 + np.array([0.45, 0.25, 0.1]) * 0.5
    grime = fbm(n, 191)
    dust = np.clip((value_noise(n, 12, 192) - 0.45) * 2.0, 0, 1)[..., None]
    col = col * (0.8 + 0.28 * grime)[..., None]
    col = col * (1 - dust * 0.15) + np.array([0.4, 0.37, 0.36]) * dust * 0.15
    save(col, "camo_ghost.jpg")


def relentless_textures(n=1024):
    """Relentless (heavy modern, Daniel's card 2026-12-07): black and deep red blocky camo. Big
    angular red and black blocks (axis-aligned rectangles cut by 45 degree slants, like the
    card's painted panels), a charcoal shade on some black plates, and a fringe of small square
    "digital" pixels along the red edges; rivet heads, chips, grime and dust like the others."""
    r = np.random.default_rng(211)
    ys, xs = np.mgrid[0:n, 0:n] / n
    base = np.array([0.04, 0.036, 0.034])
    red = np.array([0.72, 0.035, 0.02])
    col = np.broadcast_to(base, (n, n, 3)).copy()
    # Big slanted blocks: steep parallelogram bands (edges on 2x + y = c, so it tiles), red and
    # black in turn, each band cut across at two heights where the colour flips.
    u = (2 * xs + ys) % 1.0
    wid = r.uniform(0.7, 1.4, 6)
    edges = np.cumsum(wid / wid.sum()) - wid[0] / wid.sum() * 0.5  # no band thinner than ~10%
    band = np.searchsorted(edges, u) % 6
    out = (band % 2).astype(int)  # 1 red, 0 black
    for k in range(6):
        c1, c2 = np.sort(r.uniform(0, 1, 2))
        m = (band == k) & (ys > c1) & (ys < c2) & (r.random() < 0.8)
        out[m] = 1 - out[m]
    # Axis-aligned blocks laid over it (the card's boxy panels), wrapping at the tile edges.
    for k in range(14):
        x0, y0 = r.uniform(0, 1, 2)
        w, h = r.uniform(0.12, 0.32), r.uniform(0.1, 0.24)
        m = (((xs - x0) % 1.0) < w) & (((ys - y0) % 1.0) < h)
        cx = int(((x0 + w / 2) % 1.0) * n)
        cy = int(((y0 + h / 2) % 1.0) * n)
        out[m] = 0 if k % 4 != 3 else 1 - out[cy, cx]  # mostly black blocks over the red
    # A few black plates a shade lighter (charcoal), so the black reads as separate panels.
    pan = (((xs * 8).astype(int) + (ys * 8).astype(int) * 3) % 7 == 0) & (out == 0)
    out[pan] = 2
    is_red = out == 1
    col[out == 2] = np.array([0.1, 0.1, 0.108])
    col[is_red] = red
    # Digital fringe: 1/64-tile squares near the red block borders flip colour at random.
    cell = 16
    gy, gx = np.mgrid[0:n // cell, 0:n // cell]
    redc = is_red[cell // 2::cell, cell // 2::cell]
    edge = np.zeros_like(redc)
    for sh in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        edge |= np.roll(redc, sh, axis=(0, 1)) != redc
    flip = edge & (r.random(redc.shape) < 0.08)
    flip_big = np.kron(flip, np.ones((cell, cell), dtype=bool))
    to_red = flip_big & ~is_red
    to_blk = flip_big & is_red
    col[to_red] = red * 0.92
    col[to_blk] = base
    painted_red = (is_red & ~to_blk) | to_red
    seam = panel_height(n)
    col *= (0.7 + 0.3 * seam)[..., None]
    # Rivet heads: little dots on a grid (the card's armour is riveted all over), lighter on
    # black, darker on red.
    rv = ((xs * 32) % 1.0 - 0.5) ** 2 + ((ys * 32) % 1.0 - 0.5) ** 2 < 0.012
    rv &= value_noise(n, 32, 220) > 0.5
    col[rv & painted_red] *= 0.55
    col[rv & ~painted_red] += 0.07
    # Chips on the red down to dark metal, scuffs on the black.
    chip_n = value_noise(n, 90, 221) * 0.55 + value_noise(n, 300, 222) * 0.45
    chips = np.clip((chip_n - 0.83) / 0.04, 0, 1)[..., None]
    pr = painted_red[..., None]
    col = np.where(pr, col * (1 - chips * 0.7) + base * chips * 0.7, col)
    scuff = np.clip((value_noise(n, 300, 223) - 0.72) / 0.08, 0, 1)[..., None]
    col = np.where(pr, col, col + scuff * 0.05)
    # Rust / weld specks (the card's tiny orange dots).
    speck = value_noise(n, 400, 224) > 0.965
    col[speck] = col[speck] * 0.5 + np.array([0.45, 0.22, 0.08]) * 0.5
    grime = fbm(n, 225)
    dust = np.clip((value_noise(n, 12, 226) - 0.45) * 2.0, 0, 1)[..., None]
    col = col * (0.8 + 0.28 * grime)[..., None]
    col = col * (1 - dust * 0.14) + np.array([0.4, 0.37, 0.36]) * dust * 0.14
    save(col, "camo_relentless.jpg")
    # GSL in plain white bold italic for the turret sides (the card's lettering, no logo mark).
    w, h = 640, 200
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 170)
    bb = d.textbbox((0, 0), "GSL", font=font)
    d.text(((w - (bb[2] - bb[0])) / 2 - bb[0] + 20, (h - (bb[3] - bb[1])) / 2 - bb[1]), "GSL", font=font, fill=(244, 244, 242, 255))
    img = img.transform((w, h), Image.AFFINE, (1, 0.22, -22, 0, 1, 0), resample=Image.BICUBIC)  # italic lean
    img.save(os.path.join(OUT, "emblem_gsl_white.png"))
    print("wrote emblem_gsl_white.png")


def mirage_textures(n=1024):
    """Mirage (APC light, Daniel's doc 2026-12-08, looks from his reference card): sky blue, white
    and black digital-block camo. Big slanted blocks (bands on 2x + y = c, so it tiles) in
    azure, off-white and near-black, cut across where the colour changes, axis-aligned panels
    laid over them, a fringe of small square "digital" pixels along the block borders, a
    charcoal shade on some black plates; rivets, chips, grime and dust like the others."""
    r = np.random.default_rng(307)
    ys, xs = np.mgrid[0:n, 0:n] / n
    base = np.array([0.045, 0.048, 0.055])
    blue = np.array([0.37, 0.78, 1.0])  # sky blue #5EC8FF (Daniel 2026-12-08; was royal 0.1, 0.42, 0.86)
    white = np.array([0.82, 0.83, 0.85])
    pal = [base, blue, white, np.array([0.11, 0.115, 0.125])]
    u = (2 * xs + ys) % 1.0
    wid = r.uniform(0.7, 1.4, 7)
    edges = np.cumsum(wid / wid.sum()) - wid[0] / wid.sum() * 0.5
    band = np.searchsorted(edges, u) % 7
    seq = [1, 2, 0, 1, 2, 1, 2]
    out = np.array(seq)[band]
    for k in range(7):
        c1, c2 = np.sort(r.uniform(0, 1, 2))
        m = (band == k) & (ys > c1) & (ys < c2)
        out[m] = (out[m] + 1 + (k % 2)) % 3
    for k in range(16):
        x0, y0 = r.uniform(0, 1, 2)
        w, h = r.uniform(0.1, 0.28), r.uniform(0.08, 0.22)
        m = (((xs - x0) % 1.0) < w) & (((ys - y0) % 1.0) < h)
        out[m] = [2, 1, 0, 2][k % 4]
    pan = (((xs * 8).astype(int) + (ys * 8).astype(int) * 3) % 7 == 0) & (out == 0)
    out[pan] = 3
    # Digital fringe: 1/64-tile squares on the block borders take a neighbour's colour.
    cell = 16
    oc = out[cell // 2::cell, cell // 2::cell]
    edge = np.zeros_like(oc, dtype=bool)
    nb = oc.copy()
    for sh in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        rolled = np.roll(oc, sh, axis=(0, 1))
        d = rolled != oc
        nb = np.where(d & ~edge, rolled, nb)
        edge |= d
    flip = edge & (r.random(oc.shape) < 0.08)
    newc = np.where(flip, nb, oc)
    big = np.kron(newc, np.ones((cell, cell), dtype=int))
    fb = np.kron(flip, np.ones((cell, cell), dtype=bool))
    out = np.where(fb, big, out)
    col = np.zeros((n, n, 3))
    for i, c in enumerate(pal):
        col[out == i] = c
    painted = ((out == 1) | (out == 2))[..., None]
    seam = panel_height(n)
    col *= (0.72 + 0.28 * seam)[..., None]
    rv = ((xs * 32) % 1.0 - 0.5) ** 2 + ((ys * 32) % 1.0 - 0.5) ** 2 < 0.012
    rv &= value_noise(n, 32, 320) > 0.5
    col[rv & painted[..., 0]] *= 0.6
    col[rv & ~painted[..., 0]] += 0.07
    chip_n = value_noise(n, 90, 321) * 0.55 + value_noise(n, 300, 322) * 0.45
    chips = np.clip((chip_n - 0.83) / 0.04, 0, 1)[..., None]
    col = np.where(painted, col * (1 - chips * 0.7) + base * chips * 0.7, col)
    scuff = np.clip((value_noise(n, 300, 323) - 0.72) / 0.08, 0, 1)[..., None]
    col = np.where(painted, col, col + scuff * 0.05)
    speck = value_noise(n, 400, 324) > 0.968
    col[speck] = col[speck] * 0.5 + np.array([0.45, 0.25, 0.1]) * 0.5
    grime = fbm(n, 325)
    dust = np.clip((value_noise(n, 12, 326) - 0.45) * 2.0, 0, 1)[..., None]
    col = col * (0.82 + 0.24 * grime)[..., None]
    col = col * (1 - dust * 0.12) + np.array([0.4, 0.38, 0.38]) * dust * 0.12
    save(col, "camo_mirage.jpg")


def lockdown_textures(n=1024):
    """Lockdown (support/sniper, Daniel's doc 2026-12-08, looks from his reference card): red and
    black digital block camo, like camo_relentless but brighter red with more of it, and blocks
    snapped to a 1/32 tile grid so the edges step like the card's pixel camo. Big stepped red and
    black blocks, a charcoal shade on some black plates, a fringe of small square pixels on the
    red edges, panel seams, rivets, chips, rust specks, grime and dust like the others."""
    r = np.random.default_rng(311)
    ys, xs = np.mgrid[0:n, 0:n] / n
    base = np.array([0.038, 0.034, 0.033])
    red = np.array([0.78, 0.05, 0.035])
    col = np.broadcast_to(base, (n, n, 3)).copy()
    g = 32  # grid cells per tile
    gx = (xs * g).astype(int)
    gy = (ys * g).astype(int)
    # Slanted bands on 2x + y = c (tiles), stepped on the grid, red and black in turn.
    u = ((2 * gx + gy) / g) % 1.0
    wid = r.uniform(0.7, 1.4, 6)
    edges = np.cumsum(wid / wid.sum()) - wid[0] / wid.sum() * 0.5
    band = np.searchsorted(edges, u) % 6
    out = (band % 2 == 0).astype(int)  # 1 red (more red than Relentless)
    # Axis-aligned grid-snapped blocks over it, wrapping at the tile edges.
    for k in range(16):
        x0, y0 = r.integers(0, g, 2)
        w, h = r.integers(3, 10), r.integers(3, 8)
        m = (((gx - x0) % g) < w) & (((gy - y0) % g) < h)
        out[m] = 0 if k % 3 != 2 else 1
    pan = ((gx // 4 + (gy // 4) * 3) % 7 == 0) & (out == 0)
    out[pan] = 2
    is_red = out == 1
    col[out == 2] = np.array([0.1, 0.098, 0.104])
    col[is_red] = red
    # Digital fringe: half-cell squares near the red borders flip colour at random.
    cell = n // (g * 2)
    redc = is_red[cell // 2::cell, cell // 2::cell]
    edge = np.zeros_like(redc)
    for sh in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        edge |= np.roll(redc, sh, axis=(0, 1)) != redc
    flip = edge & (r.random(redc.shape) < 0.22)
    flip_big = np.kron(flip, np.ones((cell, cell), dtype=bool))
    to_red = flip_big & ~is_red
    to_blk = flip_big & is_red
    col[to_red] = red * 0.9
    col[to_blk] = base
    painted_red = (is_red & ~to_blk) | to_red
    seam = panel_height(n)
    col *= (0.7 + 0.3 * seam)[..., None]
    rv = ((xs * 32) % 1.0 - 0.5) ** 2 + ((ys * 32) % 1.0 - 0.5) ** 2 < 0.012
    rv &= value_noise(n, 32, 320) > 0.5
    col[rv & painted_red] *= 0.55
    col[rv & ~painted_red] += 0.07
    chip_n = value_noise(n, 90, 321) * 0.55 + value_noise(n, 300, 322) * 0.45
    chips = np.clip((chip_n - 0.84) / 0.04, 0, 1)[..., None]
    pr = painted_red[..., None]
    col = np.where(pr, col * (1 - chips * 0.7) + base * chips * 0.7, col)
    scuff = np.clip((value_noise(n, 300, 323) - 0.72) / 0.08, 0, 1)[..., None]
    col = np.where(pr, col, col + scuff * 0.05)
    speck = value_noise(n, 400, 324) > 0.962
    col[speck] = col[speck] * 0.5 + np.array([0.5, 0.25, 0.08]) * 0.5
    grime = fbm(n, 325)
    dust = np.clip((value_noise(n, 12, 326) - 0.45) * 2.0, 0, 1)[..., None]
    col = col * (0.8 + 0.28 * grime)[..., None]
    col = col * (1 - dust * 0.12) + np.array([0.4, 0.37, 0.36]) * dust * 0.12
    save(col, "camo_lockdown.jpg")


def scatter_textures(n=1024):
    """Scatter (suppressor, Daniel's doc 2026-12-09; looks from his reference card): black, white
    and yellow-gold angular camo. Big slanted bands (edges on 2x + y = c, so it tiles) in black,
    off-white and gold, cut across at random heights where the colour changes, boxy black and
    charcoal panels laid over them, a pale grey shade on some white plates; rivets, chips, grime
    and dust like the others."""
    r = np.random.default_rng(907)
    ys, xs = np.mgrid[0:n, 0:n] / n
    black = np.array([0.045, 0.045, 0.05])
    char = np.array([0.12, 0.12, 0.13])
    white = np.array([0.8, 0.8, 0.78])
    grey = np.array([0.6, 0.61, 0.6])
    gold = np.array([0.86, 0.6, 0.09])
    u = (2 * xs + ys) % 1.0
    wid = r.uniform(0.7, 1.4, 6)
    edges = np.cumsum(wid / wid.sum()) - wid[0] / wid.sum() * 0.5
    band = np.searchsorted(edges, u) % 6
    order = np.array([0, 1, 0, 2, 1, 0])  # 0 black, 1 white, 2 gold (the card: mostly black and white)
    out = order[band]
    for k in range(6):
        c1, c2 = np.sort(r.uniform(0, 1, 2))
        m = (band == k) & (ys > c1) & (ys < c2) & (r.random() < 0.7)
        out[m] = np.where(out[m] == 0, 1 + (k % 3 == 2), 0)
    for k in range(12):
        x0, y0 = r.uniform(0, 1, 2)
        w, h = r.uniform(0.12, 0.32), r.uniform(0.1, 0.24)
        m = (((xs - x0) % 1.0) < w) & (((ys - y0) % 1.0) < h)
        out[m] = 0 if k % 2 == 0 else (1 if k % 4 != 3 else 2)
    col = np.broadcast_to(black, (n, n, 3)).copy()
    pan = (((xs * 8).astype(int) + (ys * 8).astype(int) * 3) % 5 == 0)
    col[(out == 0) & pan] = char
    col[out == 1] = white
    col[(out == 1) & pan] = grey
    col[out == 2] = gold
    light = out != 0
    seam = panel_height(n)
    col *= (0.7 + 0.3 * seam)[..., None]
    rv = ((xs * 32) % 1.0 - 0.5) ** 2 + ((ys * 32) % 1.0 - 0.5) ** 2 < 0.012
    rv &= value_noise(n, 32, 920) > 0.5
    col[rv & light] *= 0.6
    col[rv & ~light] += 0.07
    chip_n = value_noise(n, 90, 921) * 0.55 + value_noise(n, 300, 922) * 0.45
    chips = np.clip((chip_n - 0.83) / 0.04, 0, 1)[..., None]
    lt = light[..., None]
    col = np.where(lt, col * (1 - chips * 0.7) + black * chips * 0.7, col)
    scuff = np.clip((value_noise(n, 300, 923) - 0.72) / 0.08, 0, 1)[..., None]
    col = np.where(lt, col, col + scuff * 0.05)
    grime = fbm(n, 925)
    dust = np.clip((value_noise(n, 12, 926) - 0.45) * 2.0, 0, 1)[..., None]
    col = col * (0.82 + 0.24 * grime)[..., None]
    col = col * (1 - dust * 0.12) + np.array([0.4, 0.37, 0.36]) * dust * 0.12
    save(col, "camo_scatter.jpg")


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == "scatter":
        scatter_textures()
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "lockdown":
        lockdown_textures()
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "mirage":
        mirage_textures()
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "relentless":
        relentless_textures()
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "ghost":
        ghost_textures()
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "vehement":
        vehement_textures()
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "enforcer":
        enforcer_textures()
        numbers()
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "pulse":
        pulse_textures()
        sys.exit(0)
    camo(np.array([0.09, 0.23, 0.62]), "camo_blue.jpg")
    camo(np.array([0.7, 0.1, 0.08]), "camo_red.jpg")
    panel_normal()
    metal()
    track()
    camo(np.array([0.95, 0.68, 0.06]), "camo_wasp.jpg", base=(0.06, 0.06, 0.07), wide=True, seed=19)
    emblem()
    wasp_emblem()
    camo(np.array([0.86, 0.2, 0.1]), "camo_hamr.jpg", base=(0.12, 0.12, 0.13), white=(0.84, 0.84, 0.82), seed=31)
    hamr_emblem()
    camo(np.array([0.95, 0.5, 0.08]), "camo_commander.jpg", base=(0.2, 0.22, 0.14), white=(0.82, 0.82, 0.78), seed=53,
         blotch=((0.07, 0.075, 0.06), (0.3, 0.31, 0.25)))
    commander_emblem()
    numbers()
