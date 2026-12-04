"""Draws the GSL NEWS side decal (hex G logo + wordmark) for the intro helicopter."""
from PIL import Image, ImageDraw, ImageFont
import math
W, H = 1024, 384
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
GOLD = (226, 170, 40, 255); WHITE = (240, 240, 236, 255)
# Hex G: thick gold hexagon outline with a gap on the right, plus an inner white bar.
cx, cy, r = 170, 192, 140
pts = [(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a in range(-30, 330, 60)]
for i in range(6):
    if i == 0:  # gap on the right side (between -30 and 30 deg)
        continue
    d.line([pts[i - 1], pts[i]], fill=GOLD, width=46, joint="curve")
for p in pts[1:6]:
    d.ellipse([p[0] - 23, p[1] - 23, p[0] + 23, p[1] + 23], fill=GOLD)
d.polygon([(cx - 10, cy - 22), (cx + 120, cy - 22), (cx + 120, cy + 70), (cx + 70, cy + 70), (cx + 70, cy + 24), (cx - 10, cy + 24)], fill=WHITE)
font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 190)
small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 110)
d.text((350, 10), "GSL", font=font, fill=WHITE)
d.text((420, 215), "NEWS", font=small, fill=WHITE)
img.save("textures/intro/gsl_news.png")
# Square logo only, for the tail fin.
img.crop((0, 0, 384, 384)).save("textures/intro/gsl_logo.png")
print("ok")
