"""GAME MODE card art (2026-12-08): crops the renders from tests/mode_art.tscn into
textures/ui/mode_{zone,tdm,online}.jpg. ONLINE gets a signal glyph + LIVE chip drawn on top.
Run from the repo root: python3 tools/make_mode_art.py"""
import os
from PIL import Image, ImageDraw, ImageFont

D = os.path.expanduser("~/.local/share/godot/app_userdata/Overmatch")
CROPS = {"zone": (140, 40, 1140, 600), "tdm": (0, 170, 1280, 620), "online": (0, 60, 1280, 720)}
for k, box in CROPS.items():
    im = Image.open("%s/mode_%s.png" % (D, k)).convert("RGB").crop(box)
    w = 560
    im = im.resize((w, round(w * im.height / im.width)), Image.LANCZOS)
    if k == "online":
        S = 4
        ov = Image.new("RGBA", (im.width * S, im.height * S), (0, 0, 0, 0))
        d = ImageDraw.Draw(ov)
        cx, cy = 70 * S, 92 * S
        for i, r in enumerate((26, 46, 66)):
            d.arc([cx - r * S, cy - r * S, cx + r * S, cy + r * S], 225, 315, fill=(77, 230, 255, 255), width=10 * S)
        d.ellipse([cx - 9 * S, cy - 9 * S, cx + 9 * S, cy + 9 * S], fill=(77, 230, 255, 255))
        d.rounded_rectangle([118 * S, 22 * S, 196 * S, 58 * S], radius=10 * S, fill=(230, 40, 50, 235))
        try:
            f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 24 * S)
        except OSError:
            f = ImageFont.load_default()
        d.text((131 * S, 25 * S), "LIVE", font=f, fill=(255, 255, 255, 255))
        ov = ov.resize(im.size, Image.LANCZOS)
        im = Image.alpha_composite(im.convert("RGBA"), ov).convert("RGB")
    im.save("textures/ui/mode_%s.jpg" % k, quality=88)
    print("wrote textures/ui/mode_%s.jpg" % k, im.size)
