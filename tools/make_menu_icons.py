"""Retired 2026-12-09 (the rail uses Daniel's badges: tools/make_rail_icons.py). Garage menu icons (Daniel, 2026-12-08) -> textures/ui/icon_{collection,progression,shop,mode}.png.
256x256 RGBA, drawn 4x and scaled down. Run from the repo root: python3 tools/make_menu_icons.py"""
from PIL import Image, ImageDraw, ImageFilter

S = 4
N = 256
W = N * S
CYAN = (77, 230, 255, 255)
WHITE = (236, 244, 252, 255)
GOLD = (255, 205, 72, 255)
DARK = (10, 16, 26, 255)


def P(*pts):
    return [(x * S, y * S) for x, y in pts]


def finish(im, name, glow):
    # soft coloured glow behind the glyph so it reads on the dark button
    a = im.split()[3]
    halo = Image.new("RGBA", im.size, glow[:3] + (0,))
    halo.putalpha(a.filter(ImageFilter.GaussianBlur(10 * S)).point(lambda v: int(v * 0.55)))
    out = Image.alpha_composite(halo, im)
    out = out.resize((N, N), Image.LANCZOS)
    out.save("textures/ui/%s.png" % name)
    print("wrote textures/ui/%s.png" % name)


def tank_silhouette(d, ox, oy, sc, col):
    """Side view tank: tracks, hull, turret, barrel. Origin = track bottom centre."""
    def T(pts):
        return [((ox + x * sc) * S, (oy + y * sc) * S) for x, y in pts]
    d.rounded_rectangle([(ox - 62 * sc) * S, (oy - 24 * sc) * S, (ox + 62 * sc) * S, oy * S], radius=12 * sc * S, fill=col)
    d.polygon(T([(-70, -24), (66, -24), (58, -40), (-56, -40)]), fill=col)
    d.polygon(T([(-36, -40), (22, -40), (16, -60), (-26, -62)]), fill=col)
    d.rectangle([(ox + 18 * sc) * S, (oy - 55 * sc) * S, (ox + 86 * sc) * S, (oy - 49 * sc) * S], fill=col)
    for i in range(5):
        cx = ox + (-44 + i * 22) * sc
        d.ellipse([(cx - 7 * sc) * S, (oy - 19 * sc) * S, (cx + 7 * sc) * S, (oy - 5 * sc) * S], fill=DARK)


def collection():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # hangar: arched roof outline with ribs, floor line
    d.arc([22 * S, 34 * S, 234 * S, 250 * S], 180, 360, fill=CYAN, width=14 * S)
    d.line(P((22, 142), (22, 214)), fill=CYAN, width=14 * S)
    d.line(P((234, 142), (234, 214)), fill=CYAN, width=14 * S)
    d.line(P((10, 214), (246, 214)), fill=CYAN, width=12 * S)
    for x in (78, 128, 178):
        d.line(P((x, 48 if x == 128 else 58), (x, 84)), fill=CYAN, width=8 * S)
    tank_silhouette(d, 120, 202, 1.05, WHITE)
    finish(im, "icon_collection", CYAN)


def progression():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # a research path that branches: nodes linked bottom -> top, two chevrons pointing up
    d.line(P((128, 226), (128, 150)), fill=CYAN, width=12 * S)
    d.line(P((128, 150), (66, 96)), fill=CYAN, width=12 * S)
    d.line(P((128, 150), (190, 96)), fill=CYAN, width=12 * S)
    for (x, y, r, c) in [(128, 226, 18, WHITE), (128, 150, 18, WHITE), (66, 96, 16, CYAN), (190, 96, 16, CYAN)]:
        d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=c)
        d.ellipse([(x - r + 7) * S, (y - r + 7) * S, (x + r - 7) * S, (y + r - 7) * S], fill=DARK)
    for (cy, c) in [(58, WHITE), (24, CYAN)]:
        d.line(P((96, cy + 26), (128, cy), (160, cy + 26)), fill=c, width=13 * S, joint="curve")
    finish(im, "icon_progression", CYAN)


def shop():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # supply crate (isometric-ish) with planks and a GSL credit coin on top-right
    d.polygon(P((30, 96), (128, 60), (226, 96), (128, 132)), fill=GOLD)          # lid
    d.polygon(P((30, 96), (128, 132), (128, 236), (30, 198)), fill=(214, 158, 40, 255))  # left
    d.polygon(P((128, 132), (226, 96), (226, 198), (128, 236)), fill=(168, 118, 26, 255))  # right
    for (a, b) in [((30, 130), (128, 166)), ((30, 164), (128, 200)), ((128, 166), (226, 130)), ((128, 200), (226, 164))]:
        d.line(P(a, b), fill=(90, 58, 10, 255), width=5 * S)
    d.line(P((30, 96), (128, 132), (226, 96)), fill=(255, 236, 160, 255), width=5 * S)
    d.line(P((128, 132), (128, 236)), fill=(90, 58, 10, 255), width=6 * S)
    coin = Image.open("textures/ui/gsl_credit.png").convert("RGBA").resize((128 * S, 128 * S), Image.LANCZOS)
    im.alpha_composite(coin, (122 * S, 2 * S))
    finish(im, "icon_shop", GOLD)


def mode():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # crossed targets: a reticle with a flag
    d.ellipse([34 * S, 50 * S, 222 * S, 238 * S], outline=CYAN, width=14 * S)
    d.ellipse([90 * S, 106 * S, 166 * S, 182 * S], outline=WHITE, width=12 * S)
    for (a, b) in [((128, 30), (128, 92)), ((128, 196), (128, 252)), ((14, 144), (76, 144)), ((180, 144), (242, 144))]:
        d.line(P(a, b), fill=CYAN, width=12 * S)
    finish(im, "icon_mode", CYAN)


collection()
progression()
shop()
mode()
