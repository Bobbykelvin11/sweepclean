"""Draws the SweepClean icon (sky-blue gradient, white bin with a check and a sparkle) -> AppIcon-1024.png."""
import os
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "SweepClean", "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png")
S = 2048
top, bot = (14, 165, 233), (37, 99, 235)
grad = Image.linear_gradient("L").resize((S, S))
img = Image.composite(Image.new("RGB", (S, S), bot), Image.new("RGB", (S, S), top), grad).convert("RGBA")
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([S * .05, -S * .25, S * .95, S * .45], fill=(255, 255, 255, 70))
img = Image.alpha_composite(img, glow.filter(ImageFilter.GaussianBlur(200)))

layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(layer)
w = (255, 255, 255, 255)
d.rounded_rectangle([S * .43, S * .22, S * .57, S * .30], int(S * .02), fill=w)          # handle
d.rounded_rectangle([S * .28, S * .27, S * .72, S * .34], int(S * .025), fill=w)         # lid
d.polygon([(S * .31, S * .38), (S * .69, S * .38), (S * .655, S * .78), (S * .345, S * .78)], fill=w)  # body
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
shadow.paste((10, 30, 80, 120), mask=layer.split()[3])
img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(50)))
img = Image.alpha_composite(img, layer)
d = ImageDraw.Draw(img)
d.line([(S * .40, S * .58), (S * .48, S * .66), (S * .62, S * .50)], fill=(14, 165, 233, 255), width=int(S * .04), joint="curve")
cx, cy, r = S * .76, S * .22, S * .09
d.polygon([(cx, cy - r), (cx + r * .25, cy - r * .25), (cx + r, cy), (cx + r * .25, cy + r * .25),
           (cx, cy + r), (cx - r * .25, cy + r * .25), (cx - r, cy), (cx - r * .25, cy - r * .25)], fill=(253, 224, 71, 255))
img = img.convert("RGB").resize((1024, 1024), Image.LANCZOS)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT, "PNG")
print("wrote", OUT)
