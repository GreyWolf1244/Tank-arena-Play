"""Team intro name banner (Daniel's 'Futuristic Gold Tech HUD Banner', 2000x667 RGBA, blank).
Crops it to its alpha, scales it to 1400 px wide and cuts it into horizontal strips so
scripts/intro/team_banner.gd can glitch-build it (strips flicker in at random offsets, then the
whole banner slams together). Writes textures/banners/team/strip_<i>.png, whole.png and
parts.json: size, strip rects, and the black text box (where the gamer tag goes) in banner px.

    python3 tools/split_hud_banner.py <image> [strips=6]
"""
import json, os, sys
import numpy as np
from PIL import Image

src = sys.argv[1]
n = int(sys.argv[2]) if len(sys.argv) > 2 else 6
im = Image.open(src).convert("RGBA")
a = np.asarray(im)
ys, xs = np.nonzero(a[..., 3] > 8)
x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
crop = im.crop((x0, y0, x1, y1))
W = 1400
H = int(round(crop.height * W / crop.width))
crop = crop.resize((W, H), Image.LANCZOS)
c = np.asarray(crop).astype(np.float32)
# Text box: the big dark area. Rows/cols where the pixel is opaque and dark.
dark = (c[..., 3] > 200) & (c[..., :3].max(-1) < 40)
rows = np.nonzero(dark.mean(1) > 0.45)[0]
cols = np.nonzero(dark[rows.min():rows.max() + 1].mean(0) > 0.6)[0]
box = [int(cols.min()), int(rows.min()), int(cols.max() - cols.min() + 1), int(rows.max() - rows.min() + 1)]
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "banners", "team")
os.makedirs(out, exist_ok=True)
for f in os.listdir(out):
    if f.endswith(".png") or f.endswith(".json"):
        os.remove(os.path.join(out, f))
crop.save(os.path.join(out, "whole.png"))
meta = {"size": [W, H], "text_box": box, "strips": []}
edges = [int(round(i * H / n)) for i in range(n + 1)]
for i in range(n):
    s = crop.crop((0, edges[i], W, edges[i + 1]))
    fn = "strip_%d.png" % i
    s.save(os.path.join(out, fn))
    meta["strips"].append({"file": fn, "rect": [0, edges[i], W, edges[i + 1] - edges[i]]})
json.dump(meta, open(os.path.join(out, "parts.json"), "w"), indent=1)
print("team banner", meta["size"], "text box", box, "strips", n)
