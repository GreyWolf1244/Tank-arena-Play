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

HALF = 170.0
ZONE_R = 14.0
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
    scripts/world/arena.gd (SIZE 340, 2026-12-23): star pad r 14 at the centre, skyways at
    x = +-46 (deck x +-11, z +-34, tunnel |z| < 11, balcony 7 m toward the centre), team deck
    at (47, 112) half (21, 14), hangar at (-112, 100), side deck at (112, 0) half (9, 26).
    Hazard pads at every ramp foot come from the ramps list in tools/shadow_casters.json."""
    import json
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
    seam = 1 - np.clip((e - 0.04) / 0.08, 0, 1)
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

    def chevrons(spots, size=4.0, w=0.5):
        # White chevrons pointing toward -Z (the centre, seen from the blue half).
        ch = np.zeros_like(X)
        for cx, cz in spots:
            d = np.minimum(seg_dist(X, Z, cx - size, cz + size * 0.62, cx, cz - size * 0.38),
                           seg_dist(X, Z, cx + size, cz + size * 0.62, cx, cz - size * 0.38))
            ch = np.maximum(ch, band(d, w, px))
        return ch

    X, Z = p_x, p_z
    # Perimeter band, spawn box, centre line, lane lines.
    layer(band(edge - 2.6, 0.3, px), None)
    layer(sym(band(sd_box(X, Z - 146.0, 34.0, 10.0), 0.3, px)), None)
    layer(band(Z, 0.25, px) * (np.abs(X) > 60) * (np.abs(X) < HALF - 2.6), WHITE)
    lanes = (band(np.abs(X) - 22.0, 0.35, px) * (Z > 26) * (Z < 136))
    lanes = lanes + band(np.abs(X) - 96.0, 0.3, px) * (Z > 44) * (Z < 156) * ((Z % 6.0) < 3.6)
    layer(sym(np.clip(lanes, 0, 1)), None)
    # Red/white lane edge strips beside the team deck ramp (like the reference's painted kerbs).
    kerb = (band(np.abs(X - 46.0) - 9.6, 0.5, px) * (Z > 60) * (Z < 80)) * (((Z) % 2.0) < 1.0)
    layer(sym(kerb), None)
    # Big white arrows and chevrons pointing at the centre.
    layer(sym(chevrons([(0, 58), (0, 66), (0, 74), (96, 62), (96, 70), (-96, 62), (-96, 70), (46, 66), (46, 73),
                        (-46, 66), (-46, 73), (138, 120), (138, 127), (-136, 30)])), WHITE)
    shaft = sym(band(np.abs(X) - 0.0, 0.5, px) * (Z > 76) * (Z < 90))
    layer(shaft, WHITE)
    # Hazard pads at every ramp foot (from the dump) and at the tunnel mouths.
    hz = np.zeros_like(X)
    ramps = []
    path = os.path.join(os.path.dirname(__file__), "shadow_casters.json")
    if os.path.exists(path):
        ramps = json.load(open(path)).get("ramps", [])
    for r in ramps:
        tx, tz = r["top"][0], r["top"][2]
        dx, dz = r["down"][0], r["down"][2]
        L, W = r["length"], r["width"]
        fxp, fzp = tx + dx * L, tz + dz * L
        # 2.4 m strip just past the foot, as wide as the ramp.
        along = (X - fxp) * dx + (Z - fzp) * dz
        across = np.abs((X - fxp) * -dz + (Z - fzp) * dx)
        hz = np.maximum(hz, ((along > 0.2) & (along < 2.6) & (across < W * 0.5)).astype(float))
    for cx, hx, hzw in [(46, 11, 11), (-46, 11, 11)]:
        for s in (-1, 1):
            x_m = cx + s * (hx + 1.4)
            hz = np.maximum(hz, rect(X, Z, x_m - 1.2, x_m + 1.2, -hzw, hzw))
    for s in (-1, 1):
        x_m = -112 + s * 12.4
        hz = np.maximum(hz, sym(rect(X, Z, x_m - 1.2, x_m + 1.2, 91, 109)))
    stripe = (((X + Z) / 0.9) % 1.0) < 0.5
    layer(hz * stripe, YELLOW, 0.4)
    layer(hz * (1 - stripe), DARK, 0.4)
    # Centre star pad: red/blue disc split across the middle, white rings and star.
    r = np.hypot(X, Z)
    disc = 1 - np.clip((r - 14.0) / 0.05, 0, 1)
    layer(disc * 0.92, None, 0.35)
    ring = band(r - 14.5, 0.4, px) + band(r - 12.3, 0.2, px)
    layer(np.clip(ring, 0, 1), WHITE, 0.35)
    sdc = sd_star5(X, -Z, 9.0, 0.45)
    star = 1 - np.clip((sdc + 0.05) / 0.1, 0, 1)
    layer(star, WHITE, 0.3)
    layer(band(Z, 0.14, px) * disc * (1 - star), WHITE, 0.3)
    layer(band(r - 18.0, 0.25, px) * ((np.arctan2(Z, X) * 12 / np.pi) % 2.0 < 1.0), WHITE, 0.4)
    # Team deck top: star pad, edge line.
    pad = sym(((np.abs(X - 47) < 7) & (np.abs(Z - 112) < 7)).astype(float))
    layer(pad, None, 0.4)
    layer(sym(1 - np.clip((sd_star5(X - 47, -(Z - 112), 5.0, 0.45) + 0.05) / 0.1, 0, 1)), WHITE, 0.4)
    layer(sym(band(sd_box(X - 47, Z - 112, 20.0, 13.0), 0.22, px)), WHITE)
    # Skyway decks: dashed centre line, edge lines, hazard edge at the balcony drop.
    for cx in (46.0, -46.0):
        dash = band(X - cx, 0.18, px) * (np.abs(Z) < 33) * ((Z % 4.0) < 2.2)
        layer(dash, WHITE)
        layer(band(sd_box(X - cx, Z, 10.2, 33.2), 0.18, px), None)
        s = np.sign(cx)
        xe = cx - s * 18.0
        layer(rect(X, Z, xe - 0.0, xe + s * 1.2, -4, 4) * stripe, YELLOW, 0.3)
        layer(band(sd_box(X - (cx - s * 14.5), Z, 3.2, 13.2), 0.15, px), WHITE)
    # Side deck and hangar edge lines.
    layer(sym(band(sd_box(X - 112, Z, 8.0, 25.0), 0.2, px)), WHITE)
    layer(sym(band(sd_box(X + 112, Z - 100, 10.0, 14.0), 0.2, px)), None)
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


def ground_shadows(col, n, casters=None, names=("ground.jpg", "ground_top.jpg"), strength=0.48, blur=1.6, ao_k=0.28):
    """Bakes the sun's static shadows and soft contact shading into the floor, using the
    collider dump from tests/dump_casters.tscn (tools/shadow_casters.json). Writes
    ground.jpg (the field) and ground_top.jpg (tops of decks and platforms, which show the
    same markings but only the shadows of things standing on them)."""
    import json
    from PIL import ImageDraw, ImageFilter
    path = casters or os.path.join(os.path.dirname(__file__), "shadow_casters.json")
    if not os.path.exists(path):
        save(col, names[0], 90)
        save(col, names[1], 90)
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
    sh = np.asarray(shadow.filter(ImageFilter.GaussianBlur(blur)), dtype=float) / 255.0
    aom = np.asarray(ao.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(9)), dtype=float) / 255.0
    tp = np.asarray(tops.filter(ImageFilter.GaussianBlur(1.6)), dtype=float) / 255.0
    field = col * (1 - strength * sh)[..., None] * (1 - ao_k * aom)[..., None]
    top = col * (1 - strength * tp)[..., None]
    save(field, names[0], 90)
    save(top, names[1], 90)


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


def ground_for_map(map_id, n=2048):
    """Floor for any map other than the stadium: concrete slabs, a team-coloured edge line,
    the centre star pad at the zone, hazard pads at every ramp foot, then the baked shadows.
    Reads tools/maps/<id>_casters.json (tests/dump_casters.tscn with MAP=<id>) and writes
    textures/maps/<id>/ground.jpg + ground_top.jpg. Paint more in a copy of this function
    when a map wants its own markings."""
    import json
    global HALF
    casters = os.path.join(os.path.dirname(__file__), "maps", map_id + "_casters.json")
    data = json.load(open(casters))
    HALF = float(data.get("size", 340.0)) * 0.5
    zx, zz, zr = data.get("zone", [0.0, 0.0, ZONE_R])
    os.makedirs(os.path.join(OUT, "maps", map_id), exist_ok=True)
    m_per_px = HALF * 2 / n
    ys, xs = np.mgrid[0:n, 0:n]
    X = -HALF + (xs + 0.5) * m_per_px
    Z = -HALF + (ys + 0.5) * m_per_px
    fx = (X / SLAB) % 1.0
    fz = (Z / SLAB) % 1.0
    e = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fz, 1 - fz)) * SLAB
    seam = 1 - np.clip((e - 0.04) / 0.08, 0, 1)
    slab_h = (np.sin(np.floor(X / SLAB) * 12.9898 + np.floor(Z / SLAB) * 78.233) * 43758.5453) % 1.0
    stain = value_noise((n, n), 12, 1) * 0.6 + value_noise((n, n), 56, 2) * 0.4
    shade = (0.9 + 0.12 * slab_h) * (0.78 + 0.3 * stain) * (1 - seam * 0.3)
    col = CONCRETE[None, None, :] * shade[..., None]
    team = np.where((Z > 0)[..., None], BLUE, RED)

    def layer(mask, color):
        nonlocal col
        m = np.clip(mask, 0, 1)[..., None]
        col = col * (1 - m) + (team if color is None else color) * m

    edge = HALF - np.maximum(np.abs(X), np.abs(Z))
    layer(band(edge - 2.6, 0.3, m_per_px), None)
    for r in data.get("ramps", []):
        tx, tz, dx, dz = r["top"][0], r["top"][2], r["down"][0], r["down"][2]
        fxp, fzp = tx + dx * r["length"], tz + dz * r["length"]
        along = (X - fxp) * dx + (Z - fzp) * dz
        across = np.abs((X - fxp) * -dz + (Z - fzp) * dx)
        pad = ((along > 0.2) & (along < 2.6) & (across < r["width"] * 0.5)).astype(float)
        stripe = (((X + Z) / 0.9) % 1.0) < 0.5
        layer(pad * stripe, YELLOW)
        layer(pad * (1 - stripe), DARK)
    rr = np.hypot(X - zx, Z - zz)
    layer((1 - np.clip((rr - zr) / 0.05, 0, 1)) * 0.92, None)
    layer(np.clip(band(rr - zr - 0.5, 0.4, m_per_px), 0, 1), WHITE)
    layer(1 - np.clip((sd_star5(X - zx, -(Z - zz), zr * 0.64, 0.45) + 0.05) / 0.1, 0, 1), WHITE)
    ground_shadows(col, n, casters, ("maps/%s/ground.jpg" % map_id, "maps/%s/ground_top.jpg" % map_id))


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 2 and sys.argv[1] == "--map":
        # python3 tools/gen_textures.py --map <id>: one map's floor only (stadium = ground()).
        if sys.argv[2] == "stadium":
            ground()
        elif sys.argv[2] == "frostgate":
            import gen_frostgate
            gen_frostgate.main()
        else:
            ground_for_map(sys.argv[2])
        sys.exit(0)
    ground()
    concrete()
    container()
    crowd(BLUE, "crowd_blue.jpg", 5)
    crowd(RED, "crowd_red.jpg", 6)
    star_png()
    banner(BLUE, "banner_blue.jpg")
    banner(RED, "banner_red.jpg")
    screen()
