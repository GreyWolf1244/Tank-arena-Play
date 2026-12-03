"""Bakes the arena's textures to image files, so the game needs no custom shaders.

    pip install numpy pillow
    python3 tools/gen_textures.py

Writes textures/ground.jpg (whole field, markings included), concrete.jpg, container.jpg,
crowd_blue.jpg, crowd_red.jpg, star.png, banner_blue.jpg, banner_red.jpg and screen.jpg. The field layout constants must match scripts/world/arena.gd.
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1944)

HALF = 120.0
ZONE_R = 12.0
SLAB = 4.0
CONCRETE = np.array([0.42, 0.41, 0.39])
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


YELLOW = np.array([0.92, 0.74, 0.16])
DARK = np.array([0.1, 0.1, 0.11])


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    h = np.clip(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(px - ax - dx * h, py - ay - dy * h)


def rect(px, pz, x0, x1, z0, z1):
    return ((px >= min(x0, x1)) & (px <= max(x0, x1)) & (pz >= min(z0, z1)) & (pz <= max(z0, z1))).astype(float)


def ground(n=2048):
    """Whole field. Layout (blue half, +Z; red is the same rotated 180 degrees) must match
    scripts/world/arena.gd: plaza 60 m square, bastion at (34, 62), skybridge x 20..30,
    hangar at (-50, 48), side deck at (88, 0), ramps as listed in hazard_pads."""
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
    shade = (0.9 + 0.12 * slab_h) * (0.78 + 0.3 * stain) * (0.93 + 0.1 * grain) * (1 - seam * 0.3)
    col = CONCRETE[None, None, :] * shade[..., None]
    edge = HALF - np.maximum(np.abs(p_x), np.abs(p_z))
    gut = 1 - np.clip((edge - 1.2) / 0.2, 0, 1)
    col = col * (1 - gut[..., None] * 0.45)
    team = np.where((p_z > 0)[..., None], BLUE, RED)
    px = m_per_px
    wear_n = value_noise((n, n), 230, 4)
    wear = np.clip((wear_n * 0.7 + grain * 0.3 - 0.55) / 0.3, 0, 1)
    paint_shade = (0.85 + 0.15 * stain)[..., None]

    def sym(m):
        # Point symmetry: the red half is the blue half rotated 180 degrees.
        return np.maximum(m, m[::-1, ::-1])

    def layer(mask, color, w=0.65):
        nonlocal col
        m = (np.clip(mask, 0, 1) * (1 - wear * w))[..., None]
        c = team if color is None else color
        col = col * (1 - m) + c * paint_shade * m

    X, Z = p_x, p_z
    # Perimeter band, spawn boxes, centre line.
    layer(band(edge - 2.6, 0.3, px), None)
    layer(sym(band(sd_box(X, Z - 100.0, 34.0, 10.0), 0.3, px)), None)
    layer(band(Z, 0.25, px) * (np.abs(X) > 31) * (np.abs(X) < HALF - 2.6), WHITE)
    # Main lane edges in front of the plaza ramp, and white chevrons pointing at the plaza.
    lane = band(np.abs(X) - 12.0, 0.35, px) * (Z > 50) * (Z < 92)
    layer(sym(lane), None)
    chev = np.zeros_like(X)
    for cx, cz in [(0, 58), (0, 66), (0, 74), (100, 66), (100, 74), (-100, 62), (-100, 70)]:
        d = np.minimum(seg_dist(X, Z, cx - 4, cz + 2.5, cx, cz - 1.5), seg_dist(X, Z, cx + 4, cz + 2.5, cx, cz - 1.5))
        chev = np.maximum(chev, band(d, 0.45, px))
    layer(sym(chev), WHITE)
    # Hazard pads at ramp feet and tunnel mouths.
    hz = np.zeros_like(X)
    for r in [(-10, 10, 46, 48.5), (46, 48.5, 0, 10), (34, 46, 88, 90.5), (64, 66.5, 57, 67),
              (-56, -44, 74, 76.5), (-56, -44, 21.5, 24), (-61, -58.5, 43, 53), (-41.5, -39, 43, 53),
              (83, 93, 32, 34.5), (109, 119, 25.5, 28), (-119, -109, 25.5, 28)]:
        hz = np.maximum(hz, rect(X, Z, *r))
    hz = sym(hz)
    stripe = (((X + Z) / 0.9) % 1.0) < 0.5
    layer(hz * stripe, YELLOW, 0.4)
    layer(hz * (1 - stripe), DARK, 0.4)
    # Plaza top: team band inside the edge, corner ticks, and the star emblem.
    plaza = (np.abs(X) < 30) & (np.abs(Z) < 30)
    layer(band(sd_box(X, Z, 28.0, 28.0), 0.35, px) * plaza, None)
    r = np.hypot(X, Z)
    disc = 1 - np.clip((r - 12.0) / 0.05, 0, 1)
    layer(disc * 0.92, None, 0.35)
    ring = band(r - 12.4, 0.35, px) + band(r - 10.6, 0.18, px)
    layer(np.clip(ring, 0, 1), WHITE, 0.35)
    sd = sd_star5(X, -Z, 7.5, 0.45)
    star = 1 - np.clip((sd + 0.05) / 0.1, 0, 1)
    layer(star, WHITE, 0.3)
    layer(band(Z, 0.12, px) * disc * (1 - star), WHITE, 0.3)
    # Bastion tops: star pad and edge line.
    pad = sym((np.abs(X - 34) < 6) & (np.abs(Z - 62) < 6))
    layer(pad.astype(float), None, 0.4)
    bst = sym(1 - np.clip((sd_star5(X - 34, -(Z - 62), 4.2, 0.45) + 0.05) / 0.1, 0, 1))
    layer(bst, WHITE, 0.4)
    layer(sym(band(sd_box(X - 34, Z - 62, 12.6, 8.6), 0.22, px)), WHITE)
    # Skybridge dashed centre line; side deck and hangar edge lines.
    dash = band(X - 25, 0.15, px) * (Z > 31) * (Z < 51) * ((Z % 3.0) < 1.6)
    layer(sym(dash), WHITE)
    layer(sym(band(sd_box(X - 88, Z, 9.0, 17.0), 0.2, px)), WHITE)
    layer(sym(band(sd_box(X + 50, Z - 48, 7.0, 9.0), 0.2, px)), None)
    ground_shadows(col, n)


def _hull(pts):
    pts = sorted(set(pts))
    if len(pts) < 3:
        return pts
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def ground_shadows(col, n):
    """Bakes the sun's static shadows and soft contact shading into the floor, using the
    collider dump from tests/dump_casters.tscn (tools/shadow_casters.json). Writes
    ground.jpg (the field) and ground_top.jpg (tops of decks and platforms, which show the
    same markings but only the shadows of things standing on them)."""
    import json
    from PIL import ImageDraw, ImageFilter
    path = os.path.join(os.path.dirname(__file__), "shadow_casters.json")
    if not os.path.exists(path):
        save(col, "ground.jpg", 90)
        save(col, "ground_top.jpg", 90)
        return
    data = json.load(open(path))
    sun = data["sun"]
    k = n / (HALF * 2)

    def pix(x, z):
        return ((x + HALF) * k, (z + HALF) * k)

    shadow = Image.new("L", (n, n), 0)
    ao = Image.new("L", (n, n), 0)
    tops = Image.new("L", (n, n), 0)
    ds, da, dt = ImageDraw.Draw(shadow), ImageDraw.Draw(ao), ImageDraw.Draw(tops)
    for pts in data["casters"]:
        ys = [p[1] for p in pts]
        y0, y1 = min(ys), max(ys)
        xs = [p[0] for p in pts]
        zs = [p[2] for p in pts]
        area = (max(xs) - min(xs)) * (max(zs) - min(zs))
        slab = (y1 - y0) <= 1.0 and area > 40.0
        proj = [(p[0] - sun[0] * p[1] / sun[1], p[2] - sun[2] * p[1] / sun[1]) for p in pts]
        hull = _hull([(round(a, 2), round(b, 2)) for a, b in proj])
        if len(hull) >= 3:
            ds.polygon([pix(a, b) for a, b in hull], fill=255)
        if y0 < 0.3:
            foot = _hull([(round(p[0], 2), round(p[2], 2)) for p in pts if p[1] < 1.0])
            if len(foot) >= 3:
                da.polygon([pix(a, b) for a, b in foot], fill=255)
        elif not slab:
            # Standing on a deck: shadow on the deck's own plane.
            pt = [(p[0] - sun[0] * (p[1] - y0) / sun[1], p[2] - sun[2] * (p[1] - y0) / sun[1]) for p in pts]
            h2 = _hull([(round(a, 2), round(b, 2)) for a, b in pt])
            if len(h2) >= 3:
                dt.polygon([pix(a, b) for a, b in h2], fill=255)
            foot = _hull([(round(p[0], 2), round(p[2], 2)) for p in pts])
            if len(foot) >= 3:
                dt.polygon([pix(a, b) for a, b in foot], fill=255)
    sh = np.asarray(shadow.filter(ImageFilter.GaussianBlur(1.6)), dtype=float) / 255.0
    aom = np.asarray(ao.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(9)), dtype=float) / 255.0
    tp = np.asarray(tops.filter(ImageFilter.GaussianBlur(1.6)), dtype=float) / 255.0
    field = col * (1 - 0.48 * sh)[..., None] * (1 - 0.28 * aom)[..., None]
    top = col * (1 - 0.48 * tp)[..., None]
    save(field, "ground.jpg", 90)
    save(top, "ground_top.jpg", 90)


def star_png(n=256):
    ys, xs = np.mgrid[0:n, 0:n]
    u = (xs + 0.5) / n * 2 - 1
    v = (ys + 0.5) / n * 2 - 1
    sd = sd_star5(u, -v, 0.9, 0.45)
    a = 1 - np.clip((sd + 0.01) / 0.02, 0, 1)
    img = np.ones((n, n, 4))
    img[..., 3] = a
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "star.png"))
    print("wrote star.png")


def banner(team, name, w=256, h=768):
    ys, xs = np.mgrid[0:h, 0:w]
    col = np.broadcast_to(team * 0.92, (h, w, 3)).copy()
    shade = 0.85 + 0.15 * value_noise((h, w), 6, 31)
    col *= shade[..., None]
    trim = (xs < 10) | (xs > w - 11) | (ys < 14) | ((xs > 18) & (xs < 24)) | ((xs > w - 25) & (xs < w - 19))
    col[trim] = WHITE
    u = (xs - w / 2) / (w * 0.34)
    v = (ys - h * 0.36) / (w * 0.34)
    rr = np.hypot(u, v)
    ring = np.abs(rr - 1.12) < 0.06
    col[ring] = WHITE
    st = sd_star5(u, -v, 0.92, 0.45) < 0
    col[st] = WHITE
    # Swallowtail hem: darker V at the bottom.
    hem = ys > h - 70 + np.abs(xs - w / 2) * 0.5
    col[hem] *= 0.55
    save(col, name)


def screen(w=1024, h=384):
    ys, xs = np.mgrid[0:h, 0:w]
    col = np.broadcast_to(np.array([0.05, 0.06, 0.1]), (h, w, 3)).copy()
    yy = (ys - h / 2) / (h / 2)
    for k in range(4):
        # Red chevrons on the left pointing left, blue on the right pointing right.
        xl = 70 + k * 85 + np.abs(yy) * 70
        col[np.abs(xs - xl) < 22] = RED * (1.15 - k * 0.15)
        xr = w - 70 - k * 85 - np.abs(yy) * 70
        col[np.abs(xs - xr) < 22] = BLUE * (1.25 - k * 0.15)
    cx = w / 2
    u = (xs - cx) / (h * 0.4)
    v = (ys - h / 2) / (h * 0.4)
    rr = np.hypot(u, v)
    col[rr < 1.0] = np.array([0.92, 0.92, 0.95])
    col[(rr < 0.86)] = np.array([0.1, 0.18, 0.5])
    col[sd_star5(u, -v, 0.75, 0.45) < 0] = WHITE
    col[(ys < 8) | (ys > h - 9)] = np.array([0.3, 0.32, 0.36])
    save(np.clip(col, 0, 1), name="screen.jpg")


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
    star_png()
    banner(BLUE, "banner_blue.jpg")
    banner(RED, "banner_red.jpg")
    screen()
