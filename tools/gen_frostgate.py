"""Map #2 "Frostgate" textures (no shaders: everything is baked into small images).

    python3 tools/gen_textures.py --map frostgate     (needs numpy + pillow)

Writes textures/maps/frostgate/:
  snow.jpg, ice.jpg, metal.jpg (corrugated), steel.jpg (plates), rock.jpg  - 256 px tileables
  ground.jpg + ground_top.jpg  - the whole 320 m floor: snow, the frozen river (x < -112),
      packed-snow roads, the Turbine Crown deck with the zone ring, spawn aprons, hazard pads
      at the ramp feet, then the baked shadows from tools/maps/frostgate_casters.json
      (MAP=frostgate tests/dump_casters.tscn). Layout numbers match scripts/world/maps/frostgate_map.gd.
Palette from the design spec (notes/map_design.md b.3).
"""
import os
import json
import numpy as np
import gen_textures as gt

OUTD = os.path.join(gt.OUT, "maps", "frostgate")


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


SNOW = hexc("E8EEF2")
SNOW_SH = hexc("B9C7D3")
ICE = hexc("9AD7E4")
ICE_DEEP = hexc("4AA6B8")
CONC = hexc("9A958C")
STEEL = hexc("3C434B")
YEL = hexc("F2C230")
ZONE = hexc("FFD23F")
RED = hexc("E0453A")
BLUE = hexc("3A8FE0")


def save(arr, name, q=88):
    gt.save(arr, os.path.join("maps", "frostgate", name), q)


def cracks(n, count, seed, length=(0.05, 0.25)):
    """Tileable thin crack lines (random walks) as a 0..1 mask."""
    from PIL import Image, ImageDraw, ImageFilter
    r = np.random.default_rng(seed)
    img = Image.new("L", (n * 3, n * 3), 0)
    d = ImageDraw.Draw(img)
    for _ in range(count):
        x, y = r.random() * n + n, r.random() * n + n
        a = r.random() * 6.283
        steps = int(r.uniform(*length) * n / 3)
        w = int(r.integers(1, 3))
        for _ in range(steps):
            a += r.normal(0, 0.35)
            nx, ny = x + np.cos(a) * 3, y + np.sin(a) * 3
            d.line([(x, y), (nx, ny)], fill=255, width=w)
            if r.random() < 0.04:
                a += r.choice([-1.2, 1.2])
            x, y = nx, ny
    m = np.asarray(img.filter(ImageFilter.GaussianBlur(0.7)), dtype=float) / 255.0
    # fold the 3x3 canvas back onto one tile so lines wrap
    out = np.zeros((n, n))
    for i in range(3):
        for j in range(3):
            out = np.maximum(out, m[i * n:(i + 1) * n, j * n:(j + 1) * n])
    return out


def tiles(n=256):
    nz = gt.value_noise((n, n), 8, 11) * 0.6 + gt.value_noise((n, n), 32, 12) * 0.4
    sparkle = (np.random.default_rng(3).random((n, n)) > 0.985).astype(float) * 0.06
    snow = SNOW[None, None] * (0.9 + 0.12 * nz)[..., None] + sparkle[..., None]
    save(snow, "snow.jpg")
    nz2 = gt.value_noise((n, n), 6, 21) * 0.7 + gt.value_noise((n, n), 24, 22) * 0.3
    ice = ICE[None, None] * (1 - nz2[..., None] * 0.45) + ICE_DEEP[None, None] * nz2[..., None] * 0.45
    c = cracks(n, 26, 5)
    ice = ice * (1 - 0.35 * c[..., None]) + np.array([0.95, 0.99, 1.0])[None, None] * 0.25 * c[..., None]
    save(ice, "ice.jpg")
    ys, xs = np.mgrid[0:n, 0:n]
    rib = 0.5 + 0.5 * np.cos(xs / n * 2 * np.pi * 16)
    nz3 = gt.value_noise((n, n), 16, 31)
    metal = np.ones((n, n, 3)) * (0.78 + 0.22 * rib - 0.08 * nz3)[..., None]
    save(metal, "metal.jpg")
    fx = (xs % (n // 2)) / (n // 2)
    fy = (ys % (n // 4)) / (n // 4)
    seam = ((np.minimum(fx, 1 - fx) < 0.02) | (np.minimum(fy, 1 - fy) < 0.04)).astype(float)
    rivet = (((xs % (n // 2)) - 8) ** 2 + ((ys % (n // 4)) - 8) ** 2 < 6).astype(float)
    steel = np.ones((n, n, 3)) * (0.82 + 0.12 * nz3 - 0.3 * seam - 0.2 * rivet)[..., None]
    save(steel, "steel.jpg")
    nz4 = gt.value_noise((n, n), 10, 41) * 0.5 + gt.value_noise((n, n), 40, 42) * 0.5
    strata = 0.5 + 0.5 * np.sin(ys / n * 2 * np.pi * 6 + nz4 * 4)
    rock = np.ones((n, n, 3)) * (0.62 + 0.25 * nz4 + 0.08 * strata)[..., None] * np.array([0.92, 0.95, 1.0])
    save(rock, "rock.jpg")


def main(n=2048):
    os.makedirs(OUTD, exist_ok=True)
    tiles()
    casters = os.path.join(os.path.dirname(__file__), "maps", "frostgate_casters.json")
    data = json.load(open(casters)) if os.path.exists(casters) else {"size": 320.0, "ramps": []}
    gt.HALF = float(data.get("size", 320.0)) * 0.5
    H = gt.HALF
    m = H * 2 / n
    ys, xs = np.mgrid[0:n, 0:n]
    X = -H + (xs + 0.5) * m
    Z = -H + (ys + 0.5) * m
    nz = gt.value_noise((n, n), 24, 1) * 0.55 + gt.value_noise((n, n), 96, 2) * 0.3 + gt.value_noise((n, n), 300, 3) * 0.15
    drift = gt.value_noise((n, n), 10, 4)
    col = SNOW[None, None] * (0.8 + 0.14 * nz)[..., None]
    col = col * (1 - 0.35 * np.clip(drift - 0.55, 0, 1)[..., None]) + SNOW_SH * 0.35 * np.clip(drift - 0.55, 0, 1)[..., None]

    def layer(mask, color):
        nonlocal col
        mm = np.clip(mask, 0, 1)[..., None]
        col = col * (1 - mm) + color * mm

    az = np.abs(Z)
    # packed-snow roads (darker, tyre-worn): Spillway Road, Crown Charge, the yard road
    road = SNOW_SH * 0.97
    layer(gt.rect(X, az, -100, 84, 64, 78) * 0.55, road)
    layer(gt.rect(X, az, -9, 9, 58, 124) * 0.5, road)
    layer(gt.rect(X, az, 84, 102, 30, 124) * 0.45, road)
    layer(gt.rect(X, az, 118, 140, 30, 60) * 0.45, road)
    for zc in (71.0,):
        dash = ((X / 6.0) % 1.0 < 0.5) & (np.abs(az - zc) < 0.18) & (X > -96) & (X < 84)
        layer(dash.astype(float) * 0.6, YEL)
    # spawn aprons (concrete), team edge line, pad squares
    team = np.where((Z > 0)[..., None], BLUE, RED)
    apron = gt.rect(X, az, -100, 160, 124, 160)
    layer(apron * 0.75, CONC * (0.95 + 0.06 * nz[..., None]))
    edge = gt.band(az - 122.6, 0.35, m) * (X > -100)
    col = col * (1 - edge[..., None]) + team * edge[..., None]
    for px, pz in [(-70, 148), (-40, 150), (0, 152), (30, 150), (88, 150)]:
        d = gt.sd_box(X - px, az - pz, 4.2, 5.2)
        ring = gt.band(d, 0.25, m)
        col = col * (1 - ring[..., None]) + team * ring[..., None]
    # frozen river: ice, cracks, snow drifting in along the quay and the canyon wall
    ice_m = (X < -112).astype(float)
    inz = gt.value_noise((n, n), 18, 7) * 0.6 + gt.value_noise((n, n), 70, 8) * 0.4
    icecol = ICE[None, None] * (1 - 0.5 * inz[..., None]) + ICE_DEEP[None, None] * 0.5 * inz[..., None]
    cr = np.tile(cracks(512, 60, 9, (0.1, 0.4)), (n // 512, n // 512))
    icecol = icecol * (1 - 0.3 * cr[..., None]) + 0.28 * cr[..., None]
    lane = np.clip(1 - np.abs(X + 128) / 6.0, 0, 1) * 0.15  # polished run down the middle
    icecol = icecol * (1 - lane[..., None]) + np.array([0.75, 0.92, 0.97]) * lane[..., None]
    snowedge = np.clip(1 - np.minimum(np.abs(X + 112), np.abs(X + 160)) / 5.0, 0, 1) * (0.5 + 0.5 * drift)
    icecol = icecol * (1 - snowedge[..., None]) + SNOW * snowedge[..., None]
    col = col * (1 - ice_m[..., None]) + icecol * ice_m[..., None]
    quay = gt.band(X + 112.3, 0.25, m)
    layer(quay * 0.8, STEEL)
    # Turbine Crown deck (seen on the deck top): concrete panels, yellow rim, the zone
    deck = gt.rect(X, Z, -22, 22, -22, 22)
    fxp = (X / 4.0) % 1.0
    fzp = (Z / 4.0) % 1.0
    seam = (np.minimum(np.minimum(fxp, 1 - fxp), np.minimum(fzp, 1 - fzp)) < 0.02).astype(float)
    layer(deck, CONC * (0.92 + 0.08 * nz[..., None]) * (1 - 0.15 * seam[..., None]))
    rim = deck * (np.maximum(np.abs(X), np.abs(Z)) > 20.8)
    stripe = (((X + Z) / 1.2) % 1.0) < 0.5
    layer(rim * stripe, YEL)
    layer(rim * (1 - stripe), gt.DARK)
    rr = np.hypot(X, Z)
    layer(gt.band(rr - 14.0, 0.45, m) * deck, ZONE)
    layer(gt.band(rr - 12.8, 0.12, m) * deck, ZONE)
    layer(np.clip(1 - np.clip((rr - 14.0) / 0.05, 0, 1), 0, 1) * deck * 0.12, ZONE)
    # Switchyard tunnel floors (grimy concrete) and the roof (snow is fine)
    layer(gt.rect(X, Z, 118, 140, -30, 30) * 0.7, CONC * 0.85)
    layer(gt.rect(X, Z, 102, 118, -11, 11) * 0.7, CONC * 0.85)
    # hazard pads at every ramp foot
    for r in data.get("ramps", []):
        tx, ty, tz = r["top"]
        dx, dz = r["down"][0], r["down"][2]
        fxp2, fzp2 = tx + dx * r["length"], tz + dz * r["length"]
        along = (X - fxp2) * dx + (Z - fzp2) * dz
        across = np.abs((X - fxp2) * -dz + (Z - fzp2) * dx)
        pad = ((along > 0.2) & (along < 2.4) & (across < r["width"] * 0.5)).astype(float)
        st = (((X + Z) / 0.9) % 1.0) < 0.5
        layer(pad * st, YEL)
        layer(pad * (1 - st), gt.DARK)
    if not os.path.exists(casters):
        save(col, "ground.jpg", 90)
        save(col, "ground_top.jpg", 90)
        return
    gt.ground_shadows(col, n, casters, ("maps/frostgate/ground.jpg", "maps/frostgate/ground_top.jpg"), strength=0.3, blur=3.0, ao_k=0.22)


if __name__ == "__main__":
    main()
