"""Bakes the arena's textures to image files, so the game needs no custom shaders.

    pip install numpy pillow
    python3 tools/gen_textures.py

Writes textures/ground.jpg (whole field, markings included), concrete.jpg, container.jpg,
crowd_blue.jpg and crowd_red.jpg. The field layout constants must match scripts/world/arena.gd.
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1944)

HALF = 90.0
ZONE_R = 12.0
SLAB = 6.0
CONCRETE = np.array([0.44, 0.435, 0.42])
BLUE = np.array([0.12, 0.32, 0.78])
RED = np.array([0.78, 0.13, 0.12])
WHITE = np.array([0.88, 0.88, 0.86])


def value_noise(shape, cells, seed):
    """Tileable smooth value noise in 0..1."""
    r = np.random.default_rng(seed)
    g = r.random((cells, cells))
    h, w = shape
    y = np.linspace(0, cells, h, endpoint=False)
    x = np.linspace(0, cells, w, endpoint=False)
    yi = np.floor(y).astype(int)
    xi = np.floor(x).astype(int)
    fy = y - yi
    fx = x - xi
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    a = g[yi[:, None] % cells, xi[None, :] % cells]
    b = g[yi[:, None] % cells, (xi[None, :] + 1) % cells]
    c = g[(yi[:, None] + 1) % cells, xi[None, :] % cells]
    d = g[(yi[:, None] + 1) % cells, (xi[None, :] + 1) % cells]
    top = a + (b - a) * fx[None, :]
    bot = c + (d - c) * fx[None, :]
    return top + (bot - top) * fy[:, None]


def band(d, w, px):
    return np.clip((w + px * 0.6 - np.abs(d)) / (px * 1.2), 0, 1)


def sd_box(px, py, bx, by):
    dx = np.abs(px) - bx
    dy = np.abs(py) - by
    outside = np.hypot(np.maximum(dx, 0), np.maximum(dy, 0))
    return outside + np.minimum(np.maximum(dx, dy), 0)


def sd_star5(px, py, r, rf):
    k1 = np.array([0.809016994375, -0.587785252292])
    k2 = np.array([-0.809016994375, -0.587785252292])
    x = np.abs(px)
    y = py.copy()
    d = np.maximum(k1[0] * x + k1[1] * y, 0)
    x, y = x - 2 * d * k1[0], y - 2 * d * k1[1]
    d = np.maximum(k2[0] * x + k2[1] * y, 0)
    x, y = x - 2 * d * k2[0], y - 2 * d * k2[1]
    x = np.abs(x)
    y = y - r
    ba = rf * np.array([-k1[1], k1[0]]) - np.array([0, 1])
    h = np.clip((x * ba[0] + y * ba[1]) / ba.dot(ba), 0, r)
    lx, ly = x - ba[0] * h, y - ba[1] * h
    return np.hypot(lx, ly) * np.sign(y * ba[0] - x * ba[1])


def save(arr, name, q=88):
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    img.save(os.path.join(OUT, name), quality=q)
    print("wrote", name, img.size)


def ground(n=2048):
    m_per_px = HALF * 2 / n
    ys, xs = np.mgrid[0:n, 0:n]
    # Image row 0 is world z = -HALF (Godot PlaneMesh: UV v grows toward +Z).
    p_x = -HALF + (xs + 0.5) * m_per_px
    p_z = -HALF + (ys + 0.5) * m_per_px
    sx = np.floor(p_x / SLAB)
    sz = np.floor(p_z / SLAB)
    slab_h = (np.sin(sx * 12.9898 + sz * 78.233) * 43758.5453) % 1.0
    fx = (p_x / SLAB) % 1.0
    fz = (p_z / SLAB) % 1.0
    e = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fz, 1 - fz)) * SLAB
    seam = 1 - np.clip((e - 0.03) / 0.06, 0, 1)
    stain = value_noise((n, n), 12, 1) * 0.6 + value_noise((n, n), 56, 2) * 0.4
    grain = value_noise((n, n), 600, 3)
    shade = (0.9 + 0.12 * slab_h) * (0.78 + 0.3 * stain) * (0.93 + 0.1 * grain) * (1 - seam * 0.4)
    col = CONCRETE[None, None, :] * shade[..., None]
    edge = HALF - np.maximum(np.abs(p_x), np.abs(p_z))
    gut = 1 - np.clip((edge - 1.2) / 0.2, 0, 1)
    col = col * (1 - gut[..., None] * 0.45)

    team = np.where((p_z > 0)[..., None], BLUE, RED)
    paint = np.zeros((n, n))
    pcol = np.broadcast_to(WHITE, (n, n, 3)).copy()

    def add(mask, color):
        nonlocal paint, pcol
        take = mask > paint
        if color is None:
            pcol[take] = team[take]
        else:
            pcol[take] = color
        paint = np.maximum(paint, mask)

    px = m_per_px
    add(band(edge - 2.6, 0.3, px), None)
    add(band(sd_box(p_x, np.abs(p_z) - 72.0, 32.0, 9.0), 0.3, px), None)
    lane = band(np.abs(p_x) - 55.5, 0.25, px) * (np.abs(p_z) > 36) * (np.abs(p_z) < 82)
    add(lane, None)
    mid = band(p_z, 0.25, px) * (np.abs(p_x) > 31) * (np.abs(p_x) < HALF - 2.6)
    add(mid, WHITE)
    # Pads in front of each bridge tunnel.
    pad = band(sd_box(np.abs(p_x) - 44.0, np.abs(p_z) - 28.0, 11.0, 4.0), 0.22, px) * (np.abs(np.abs(p_x) - 44.0) > 7.0)
    add(pad, None)

    r = np.hypot(p_x, p_z)
    disc = 1 - np.clip((r - (ZONE_R - 0.05)) / 0.05, 0, 1)
    col = col * (1 - disc[..., None] * 0.35) + team * 0.9 * disc[..., None] * 0.35
    ring = band(r - (ZONE_R - 0.4), 0.4, px) + band(r - (ZONE_R - 2.2), 0.15, px)
    sd = sd_star5(p_x, -p_z, 6.5, 0.45)
    star = 1 - np.clip((sd + 0.05) / 0.1, 0, 1)
    outline = band(sd, 0.25, px)
    add(np.clip(ring + star, 0, 1), WHITE)
    o = outline * (1 - star)
    pcol = pcol * (1 - o[..., None]) + team * 0.6 * o[..., None]
    paint = np.maximum(paint, outline)

    wear_n = value_noise((n, n), 230, 4)
    wear = np.clip((wear_n * 0.7 + grain * 0.3 - 0.55) / 0.3, 0, 1)
    paint = paint * (1 - wear * 0.65)
    col = col * (1 - paint[..., None]) + pcol * (0.85 + 0.15 * stain)[..., None] * paint[..., None]
    save(col, "ground.jpg", 90)


def concrete(n=512):
    nz = value_noise((n, n), 6, 11) * 0.5 + value_noise((n, n), 24, 12) * 0.3 + value_noise((n, n), 90, 13) * 0.2
    pits = (value_noise((n, n), 160, 14) > 0.82) * 0.08
    v = (0.8 + 0.32 * nz - pits)
    save(np.repeat(v[..., None], 3, axis=2) * 0.95, "concrete.jpg")


def container(n=256):
    # Vertical corrugation (repeats 8 times across one metre-ish tile) with rust spots.
    ys, xs = np.mgrid[0:n, 0:n]
    ridge = 0.5 + 0.5 * np.sin(xs / n * 8 * 2 * np.pi)
    rust = np.clip((value_noise((n, n), 8, 21) * 0.6 + value_noise((n, n), 32, 22) * 0.4 - 0.62) / 0.23, 0, 1)
    base = (0.78 + 0.22 * ridge)
    col = np.repeat(base[..., None], 3, axis=2)
    rust_col = np.array([0.55, 0.38, 0.28])
    col = col * (1 - rust[..., None] * 0.5) + rust_col * rust[..., None] * 0.5
    save(col, "container.jpg")


def crowd(team, name, seed):
    # One tile: 96 m of stand (4 sections between aisles) by 8 rows of risers.
    sec = 24.0
    seat_w = 0.7
    width_m = sec * 4
    w, rows, row_px = 2048, 8, 40
    h = rows * row_px
    r = np.random.default_rng(seed)
    img = np.zeros((h, w, 3))
    seat_col = team * 0.45
    img[:] = seat_col
    px_per_m = w / width_m
    seats = int(width_m / seat_w)
    for row in range(rows):
        for s in range(seats):
            along = (s + 0.5) * seat_w
            aisle = abs(((along / sec + 0.5) % 1.0) - 0.5) * sec
            if aisle < 0.9:
                continue
            hh = r.random()
            h2 = r.random()
            if h2 > 0.87:
                continue
            if hh < 0.42:
                c = team * (0.8 + 0.4 * h2)
            elif hh < 0.58:
                c = np.array([0.9, 0.9, 0.9])
            elif hh < 0.72:
                c = np.array([0.12, 0.12, 0.14])
            elif hh < 0.82:
                c = np.array([0.95, 0.75, 0.2])
            else:
                c = np.array([0.25 + 0.5 * h2, 0.3 + 0.4 * ((h2 * 7) % 1), 0.3 + 0.5 * ((h2 * 13) % 1)])
            x0 = int((s + 0.2) * seat_w * px_per_m)
            x1 = int((s + 0.8) * seat_w * px_per_m)
            y_top = row * row_px
            # Body: lower 62% of the riser; head above it.
            img[y_top + int(row_px * 0.38): y_top + row_px, x0:x1] = c
            cx = int((s + 0.5) * seat_w * px_per_m)
            cy = y_top + int(row_px * 0.24)
            rad = max(2, int(row_px * 0.15))
            yy, xx = np.ogrid[-rad:rad + 1, -rad:rad + 1]
            disk = xx * xx + yy * yy <= rad * rad
            skin = np.array([0.55, 0.4, 0.3]) * (0.6 + 0.6 * hh)
            sub = img[cy - rad: cy + rad + 1, cx - rad: cx + rad + 1]
            if sub.shape[:2] == disk.shape:
                sub[disk] = skin
    save(img, name)


if __name__ == "__main__":
    ground()
    concrete()
    container()
    crowd(BLUE, "crowd_blue.jpg", 5)
    crowd(RED, "crowd_red.jpg", 6)
