#!/usr/bin/env python3
"""MATCH FOUND banner art from Daniel's reference (files/uploads/image-54a4798ad26b.webp, 2000x750:
black angular bar, yellow frame, blue side stripes, GSL hex badge with wings, white italic
MATCH FOUND, yellow light streaks, all on a flat light blue #68CDFD that is NOT part of it).

1. Un-mix the flat background: for each pixel the smallest alpha that explains it as some
   colour composited over the known blue (with a small noise floor), so glows and streaks come
   out as soft semi-transparent light instead of a blue fringe.
2. Split into three layers the banner animates separately:
     badge.webp  the hex + wings (hand polygons below, feathered) with the halo above the bar
     text.webp   the white MATCH FOUND letters, keyed off the dark bar by brightness
     bar.webp    everything else; the holes under the badge and the letters are filled row by
                 row (linear between the nearest kept pixels), which suits the horizontal frame
3. parts.json gives each layer's rect in the 2000x750 source, so the game lines them up.

Usage: PYTHONPATH=<numpy+scipy+PIL> python3 tools/make_match_found_art.py <ref.webp> [out_dir]
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

src = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "textures", "ui", "match_found")
os.makedirs(out, exist_ok=True)

C = np.asarray(Image.open(src).convert("RGB")).astype(np.float64) / 255.0
H, W, _ = C.shape
B = np.median(np.concatenate([C[:20, :].reshape(-1, 3), C[-20:, :].reshape(-1, 3)]), axis=0)

# ---- 1. un-mix
tol = 7.0 / 255.0
d = C - B
up = np.maximum(d - tol, 0.0) / np.maximum(1.0 - B, 0.30)
dn = np.maximum(-d - tol, 0.0) / np.maximum(B, 0.30)
alpha = np.clip(np.max(np.maximum(up, dn), axis=2), 0.0, 1.0)
alpha = np.where(alpha < 0.05, 0.0, np.clip((alpha - 0.05) / 0.75, 0.0, 1.0))
# solid parts: the un-mix reads dark paint as only ~85% opaque over the blue. Everything the
# frame encloses (the bar runs off both image edges, so those count as closed) is solid.
solid = alpha > 0.55
edge = np.zeros_like(solid)
edge[:, 0] = solid[:, 0]
edge[:, -1] = solid[:, -1]
pad = np.pad(solid, ((0, 0), (1, 1)))
pad[:, 0] = np.pad(solid[:, 0], 0)
pad[:, -1] = np.pad(solid[:, -1], 0)
filled = ndimage.binary_fill_holes(pad)[:, 1:-1]
filled = ndimage.binary_erosion(filled, iterations=2)
alpha = np.maximum(alpha, np.clip(ndimage.gaussian_filter(filled.astype(np.float64), 1.0) * 1.05, 0, 1))
a3 = np.maximum(alpha[..., None], 1e-4)
F = np.clip(B + d / a3, 0.0, 1.0)
F = np.where(alpha[..., None] > 0, F, 0.0)
# blue spill: light that was only a touch bluer than the bg keeps a cyan cast; pull it to white
spill = np.clip((F[..., 2] - np.maximum(F[..., 0], F[..., 1])) - 0.05, 0, 1) * (alpha < 0.6)
F[..., 0] += spill * 0.6
F[..., 1] += spill * 0.6
F = np.clip(F, 0, 1)
rgba = np.dstack([F, alpha])


def mask_poly(polys, feather):
    m = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(m)
    for p in polys:
        dr.polygon(p, fill=255)
    a = np.asarray(m).astype(np.float64) / 255.0
    if feather > 0:
        a = ndimage.gaussian_filter(a, feather)
    return a


def fill_rows(img, hole):
    """Fill hole pixels row by row, linear between the nearest kept pixels (premultiplied)."""
    pm = img.copy()
    pm[..., :3] *= pm[..., 3:4]
    res = pm.copy()
    ys = np.where(hole.any(axis=1))[0]
    xs = np.arange(W)
    for y in ys:
        h = hole[y]
        keep = ~h
        if keep.sum() < 2:
            continue
        for c in range(4):
            res[y, h, c] = np.interp(xs[h], xs[keep], pm[y, keep, c])
    a = np.maximum(res[..., 3:4], 1e-4)
    res[..., :3] = np.where(res[..., 3:4] > 0, res[..., :3] / a, 0)
    return np.clip(res, 0, 1)


# ---- 2a. badge: hex + both wings (source px), feathered
hexp = [(1000, 76), (1140, 136), (1140, 272), (1000, 342), (860, 272), (860, 136)]
lw = [(702, 160), (872, 160), (872, 302), (798, 302)]
rw = [(2000 - x, y) for (x, y) in lw]
badge_core = mask_poly([hexp, lw, rw], 0) > 0.5
badge_m = mask_poly([hexp, lw, rw], 1.2)
# the halo above the bar goes with the badge too (bar top is at ~y 240 under the badge)
halo = np.zeros((H, W))
yy, xx = np.mgrid[0:H, 0:W]
halo_zone = (yy < 238) & (np.abs(xx - 1000) < 230)
halo[halo_zone] = 1.0
halo = ndimage.gaussian_filter(halo, 14) * (yy < 245)
badge_a = np.clip(np.maximum(badge_m, halo), 0, 1)
badge = rgba.copy()
badge[..., 3] *= badge_a

# ---- 2b. letters: bright, unsaturated pixels on the dark bar
tb = (330, 296, 1712, 478) # text box x0, y0, x1, y1
mn = C.min(axis=2)
mx = C.max(axis=2)
sat = mx - mn
txt_a = np.clip((mn - 0.20) / (0.62 - 0.20), 0, 1) * np.clip(1.0 - (sat - 0.10) / 0.20, 0, 1)
box = np.zeros((H, W), bool)
box[tb[1]:tb[3], tb[0]:tb[2]] = True
txt_a *= box
txt_a[badge_core] = 0.0
# drop specks: keep only big connected letter blobs
lab, n = ndimage.label(txt_a > 0.35)
sizes = ndimage.sum(np.ones_like(txt_a), lab, range(1, n + 1))
big = np.isin(lab, 1 + np.where(sizes > 400)[0])
big = ndimage.binary_dilation(big, iterations=3)
txt_a *= big
text_hole = ndimage.binary_dilation(txt_a > 0.02, iterations=3)

# ---- 2c. bar = everything minus badge and letters, holes filled
hole = ndimage.binary_dilation(badge_core, iterations=3) | text_hole
BAR_TOP = 240 # under the badge the bar's top frame starts here; above it the hole is just sky
bar = fill_rows(rgba, hole & (yy >= BAR_TOP))
bar[hole & (yy < BAR_TOP), 3] = 0.0
# soften the row fill where the letters were (it leaves faint horizontal smears)
soft = np.dstack([ndimage.gaussian_filter(bar[..., c], 5) for c in range(4)])
th = ndimage.gaussian_filter(text_hole.astype(np.float64), 2)[..., None]
bar = bar * (1 - th) + soft * th
# remove the halo from the bar where it went to the badge layer
bar[..., 3] *= np.clip(1.0 - halo * (~ndimage.binary_dilation(badge_core, iterations=3)), 0, 1)

# letters' own colour, un-mixed off the filled dark bar under them
D = bar[..., :3]
ta = np.maximum(txt_a[..., None], 1e-4)
TF = np.clip((C - (1 - txt_a[..., None]) * D) / ta, 0, 1)
text = np.dstack([TF, txt_a])


def save(arr, rect, name):
    x0, y0, x1, y1 = rect
    a = (np.clip(arr[y0:y1, x0:x1], 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGBA").save(os.path.join(out, name), "WEBP", quality=88, alpha_quality=95, method=6)
    return {"file": name, "rect": [int(x0), int(y0), int(x1 - x0), int(y1 - y0)]}


def bbox(a, pad=4):
    ys, xs = np.where(a > 0.01)
    return (max(xs.min() - pad, 0), max(ys.min() - pad, 0), min(xs.max() + pad + 1, W), min(ys.max() + pad + 1, H))


parts = {"size": [W, H], "bg": [round(float(v) * 255) for v in B]}
parts["bar"] = save(bar, bbox(bar[..., 3], 0), "bar.webp")
parts["badge"] = save(badge, bbox(badge[..., 3]), "badge.webp")
parts["text"] = save(text, bbox(text[..., 3]), "text.webp")
json.dump(parts, open(os.path.join(out, "parts.json"), "w"), indent=1)
print(json.dumps(parts))
