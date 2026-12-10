# The chat's icon on screen (Media/Icons/chat.tga, 128 x 128): WatchX's own logo with a speech bubble on its lower
# right – three dots in it. Run: python3 tools/make_chat_icon.py   (needs Pillow; reads Media/logo.png)
import os
from PIL import Image, ImageDraw
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(here)
S = 512
logo = Image.open(os.path.join(root, "Media", "logo.png")).convert("RGBA").resize((S, S), Image.LANCZOS)
k = 2   # drawn at twice the size, then scaled down (smooth edges)
layer = Image.new("RGBA", (S * k, S * k), (0, 0, 0, 0))
d = ImageDraw.Draw(layer)
def box(x0, y0, x1, y1, grow=0):
    return ((x0 - grow) * k, (y0 - grow) * k, (x1 + grow) * k, (y1 + grow) * k)
def tail(grow=0):
    return [((280 - grow) * k, (482 + grow) * k), ((330 + grow * 0.3) * k, (414 - grow) * k), ((370 + grow) * k, (440 - grow) * k)]
EDGE, GOLD, FILL, DOT = (34, 8, 8, 255), (214, 170, 72, 255), (250, 242, 222, 255), (150, 28, 22, 255)
# the bubble: a dark edge, a gold rim, a cream face
for grow, col in ((22, EDGE), (13, GOLD), (0, FILL)):
    d.rounded_rectangle(box(282, 302, 484, 444, grow), radius=(56 + grow) * k, fill=col)
    d.polygon(tail(grow), fill=col)
for cx in (333, 383, 433):   # three dots
    d.ellipse(box(cx - 16, 357, cx + 16, 389), fill=DOT)
layer = layer.resize((S, S), Image.LANCZOS)
out = Image.alpha_composite(logo, layer).resize((128, 128), Image.LANCZOS)
out.save(os.path.join(root, "Media", "Icons", "chat.tga"))
out.resize((256, 256), Image.LANCZOS).save("/private/tmp/claude-501/s/230143104650/scratchpad/chat_preview.png")
print("ok")
