# WatchX's masks for the proc art's count down – Media/drain_v.tga (a side picture's: soft at its top and bottom) and
# drain_h.tga (a top picture's: soft at its left and right). White, the alpha rising smoothly over the ends, so the
# edge glides between screen pixels as a proc runs out (a hard clip moves a whole pixel at a time, and stutters).
# Run: python3 Media/make_masks.py Media   (needs Pillow)
import sys
from PIL import Image
out = sys.argv[1]
LONG, SHORT, SOFT = 256, 32, 40

def ramp(i):
    d = min(i, LONG - 1 - i)
    if d >= SOFT:
        return 255
    x = d / SOFT
    return round(255 * x * x * (3 - 2 * x))   # (smoothstep)

v = Image.new("RGBA", (SHORT, LONG))
h = Image.new("RGBA", (LONG, SHORT))
for i in range(LONG):
    a = ramp(i)
    for j in range(SHORT):
        v.putpixel((j, i), (255, 255, 255, a))
        h.putpixel((i, j), (255, 255, 255, a))
v.save(out + "/drain_v.tga")
h.save(out + "/drain_h.tga")
