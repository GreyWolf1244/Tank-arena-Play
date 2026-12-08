"""Padlock icon for locked tanks in the garage -> textures/ui/lock.png (128x128, white on alpha)."""
from PIL import Image, ImageDraw
S = 4
W = 128 * S
im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
# shackle
d.rounded_rectangle([34 * S, 10 * S, 94 * S, 78 * S], radius=30 * S, outline=(235, 240, 250, 255), width=13 * S)
# body
d.rounded_rectangle([20 * S, 54 * S, 108 * S, 120 * S], radius=12 * S, fill=(235, 240, 250, 255))
# keyhole
d.ellipse([56 * S, 72 * S, 72 * S, 88 * S], fill=(0, 0, 0, 0))
d.rectangle([60 * S, 82 * S, 68 * S, 104 * S], fill=(0, 0, 0, 0))
im = im.resize((128, 128), Image.LANCZOS)
im.save("textures/ui/lock.png")
print("wrote textures/ui/lock.png")
