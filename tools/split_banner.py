"""Split a banner image (transparent, or on a flat white background) into its pieces for the end-of-match
slam-in animation. Writes textures/banners/<name>/part_<i>.png plus parts.json with each
piece's rect (x, y, w, h) in the cropped banner and its kind (letter, band, stripe).

    python3 tools/split_banner.py <image> <name>

Background: near-white pixels flood-filled from the border become transparent (the white
letters sit inside coloured bands, so they survive). Pieces: connected regions of three
classes (white letters, dark band, bright stripes); specks are folded into the nearest piece.
"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

src, name = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGBA")
a = np.asarray(im).astype(np.float32)
rgb = a[..., :3]
mx = rgb.max(-1); mn = rgb.min(-1)
sat = (mx - mn) / np.maximum(mx, 1)
whiteish = (mn > 200) & (sat < 0.12)
if (a[..., 3] < 10).mean() > 0.2:
    # Already cut out: use its own alpha.
    alpha = a[..., 3].copy()
else:
    # Flat white background: near-white connected to the border becomes transparent.
    lab, n = ndimage.label(whiteish)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    alpha = np.where(bg, 0.0, 255.0)
fg = alpha > 40
cls = np.zeros(fg.shape, np.int32)
cls[fg & whiteish] = 1
cls[fg & ~whiteish & (mx < 175)] = 2  # dark band
cls[fg & ~whiteish & (mx >= 175)] = 3  # bright stripes / crown
labels = np.zeros(fg.shape, np.int32)
parts = []
nid = 0
for c in (1, 2, 3):
    l, k = ndimage.label(cls == c, structure=np.ones((3, 3)))
    sizes = ndimage.sum(np.ones_like(l), l, range(1, k + 1))
    for i, sz in enumerate(sizes, 1):
        if sz >= 400:
            nid += 1
            labels[l == i] = nid
            parts.append(c)
# Specks -> nearest real piece.
unassigned = fg & (labels == 0)
if unassigned.any():
    idx = ndimage.distance_transform_edt(labels == 0, return_distances=False, return_indices=True)
    near = labels[idx[0], idx[1]]
    labels[unassigned] = near[unassigned]

ys, xs = np.nonzero(fg)
x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
out = os.path.join(os.path.dirname(__file__), "..", "textures", "banners", name)
os.makedirs(out, exist_ok=True)
for f in os.listdir(out):
    os.remove(os.path.join(out, f))
kinds = {1: "letter", 2: "band", 3: "stripe"}
meta = {"size": [int(x1 - x0), int(y1 - y0)], "parts": []}
full = np.dstack([rgb, alpha]).astype(np.uint8)
for pid in range(1, nid + 1):
    m = labels == pid
    py, px = np.nonzero(m)
    bx0, bx1, by0, by1 = px.min(), px.max() + 1, py.min(), py.max() + 1
    crop = full[by0:by1, bx0:bx1].copy()
    crop[..., 3] = np.where(m[by0:by1, bx0:bx1], crop[..., 3], 0)
    fn = "part_%02d.png" % pid
    Image.fromarray(crop).save(os.path.join(out, fn))
    meta["parts"].append({"file": fn, "kind": kinds[parts[pid - 1]],
                          "rect": [int(bx0 - x0), int(by0 - y0), int(bx1 - bx0), int(by1 - by0)]})
whole = full[y0:y1, x0:x1]
pass
json.dump(meta, open(os.path.join(out, "parts.json"), "w"), indent=1)
print(name, "parts:", nid, {k: parts.count(c) for c, k in kinds.items()}, "size", meta["size"])
