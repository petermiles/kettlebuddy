"""Puts the rendered kettlebell on the page grey with a soft floor shadow and writes a web image.

python3 support/render/compose.py bell.png docs/media/kettlebell.webp  (needs Pillow)
"""
import sys

from PIL import Image, ImageDraw, ImageFilter

GROUND = (237, 237, 235)
src, out = sys.argv[1], sys.argv[2]
bell = Image.open(src).convert("RGBA")
w, h = bell.size
box = bell.getbbox()
canvas = Image.new("RGBA", (w, h), GROUND + (255,))

# Contact shadow: a tight dark ellipse under the base, then a wide faint one, both blurred.
cx, base = (box[0] + box[2]) / 2, box[3]
span = (box[2] - box[0]) * 0.5
for scale, alpha, blur in ((0.62, 150, 18), (1.25, 60, 70)):
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse(
        (cx - span * scale, base - span * scale * 0.12, cx + span * scale, base + span * scale * 0.12),
        fill=(40, 38, 34, alpha),
    )
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))
canvas.alpha_composite(bell)
pad = 40
crop = canvas.crop((max(box[0] - pad * 4, 0), max(box[1] - pad, 0), min(box[2] + pad * 4, w), min(base + pad * 3, h)))
crop.convert("RGB").save(out, quality=88, method=6)
print(out, crop.size)
