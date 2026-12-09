#!/usr/bin/env python3
"""Collection page art (Daniel, 2026-12-09): keys the generated arcade cel-shaded tank pictures
(flat magenta #FF00FF or chroma green #00FF00 background) to transparency, trims them and writes
  textures/ui/collection/<key>.webp       detail art, 860 px wide max, webp q85 with alpha
  textures/ui/collection/icon_<key>.webp  list tile, 168 px max
Usage (repo root): python3 tools/make_collection_art.py <dir with <key>.png> [key ...]
Needs numpy + scipy (pip install --target /workspace/work/pylib2 numpy scipy; PYTHONPATH)."""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = sys.argv[1]
KEYS = sys.argv[2:] or sorted(f[:-4] for f in os.listdir(SRC) if f.endswith(".png"))
OUT = "textures/ui/collection"
ART_W, ICON = 860, 168
os.makedirs(OUT, exist_ok=True)


def key_out(im):
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    h, w, _ = a.shape
    border = np.concatenate([a[:6].reshape(-1, 3), a[-6:].reshape(-1, 3), a[:, :6].reshape(-1, 3), a[:, -6:].reshape(-1, 3)])
    bg = np.median(border, axis=0)
    # Distance along the background's own dominant channels: magenta -> R+B high, G low.
    d = np.sqrt(((a - bg) ** 2).sum(-1))
    # Hard background: near the key colour and connected to the border, plus any big enclosed
    # pockets of pure key colour (gaps between wheels, antenna loops).
    near = d < 70
    lab, n = ndimage.label(near)
    keep_bg = np.zeros_like(near)
    edge_ids = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    sizes = ndimage.sum(near, lab, range(1, n + 1))
    for i in range(1, n + 1):
        if i in edge_ids or (sizes[i - 1] > 40 and d[lab == i].mean() < 35):
            keep_bg |= lab == i
    # Soft alpha on the edge band: 0 at the key colour, 1 at 150 away.
    alpha = np.clip((d - 40.0) / 110.0, 0.0, 1.0)
    alpha[keep_bg & (d < 45)] = 0.0
    # Only pixels next to the background get the soft ramp; the inside stays solid.
    grow = ndimage.binary_dilation(keep_bg, iterations=3)
    alpha = np.where(grow, alpha, 1.0)
    # Keep the tank: the largest solid blob plus anything touching it (antennas).
    solid = alpha > 0.5
    lab2, n2 = ndimage.label(solid)
    if n2 > 1:
        sizes2 = ndimage.sum(solid, lab2, range(1, n2 + 1))
        big = np.argmax(sizes2) + 1
        keepm = np.zeros_like(solid)
        for i in range(1, n2 + 1):
            if i == big or sizes2[i - 1] > 400:
                keepm |= lab2 == i
        keepm = ndimage.binary_dilation(keepm, iterations=2)
        alpha = np.where(keepm, alpha, 0.0)
    # Decontaminate the colour of the edge pixels (remove the key colour that bled in).
    am = np.maximum(alpha, 1e-3)[..., None]
    col = (a - (1.0 - am) * bg) / am
    col = np.where(alpha[..., None] < 1.0, col, a)
    col = np.clip(col, 0, 255)
    # Spill: pull any remaining key tint toward neutral on the edge band.
    if bg[1] > bg[0]:  # green key
        # These tanks have no green paint (cyan lights keep G <= B), so despill everywhere:
        # the glow halos picked up green inside the shape too.
        col[..., 1] = np.minimum(col[..., 1], np.maximum(col[..., 0], col[..., 2]))
    else:  # magenta key
        lim = np.maximum(col[..., 1], 0)
        rb = np.minimum(col[..., 0], col[..., 2])
        spill = np.clip(rb - lim - 40, 0, 255)
        col[..., 0] = np.where(grow, col[..., 0] - spill * 0.6, col[..., 0])
        col[..., 2] = np.where(grow, col[..., 2] - spill * 0.6, col[..., 2])
    out = np.dstack([col, alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


for k in KEYS:
    im = key_out(Image.open(os.path.join(SRC, k + ".png")))
    bb = im.split()[-1].point(lambda v: 255 if v > 24 else 0).getbbox()
    im = im.crop((max(0, bb[0] - 4), max(0, bb[1] - 4), min(im.width, bb[2] + 4), min(im.height, bb[3] + 4)))
    art = im.copy()
    if art.width > ART_W:
        art = art.resize((ART_W, round(art.height * ART_W / art.width)), Image.LANCZOS)
    art.save(os.path.join(OUT, k + ".webp"), "WEBP", quality=85, method=6)
    ic = im.copy()
    ic.thumbnail((ICON, ICON), Image.LANCZOS)
    ic.save(os.path.join(OUT, "icon_%s.webp" % k), "WEBP", quality=85, method=6)
    print(k, art.size, ic.size, os.path.getsize(os.path.join(OUT, k + ".webp")) // 1024, "KB")
