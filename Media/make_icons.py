# WatchX's own icons for the PvP planner (a banner) and the settings (a cog) – Media/Icons/banner.tga and gear.tga –
# in the same look as the rest of Media/Icons: a flat symbol on a dark rounded tile, 64 x 64 TGA, drawn at 4x and
# scaled down (smooth edges). Run: python3 Media/make_icons.py Media/Icons   (needs Pillow)
import sys, math
from PIL import Image, ImageDraw
out = sys.argv[1]
S = 256
GOLD, GOLD_D = (255, 215, 0, 255), (183, 133, 11, 255)

def tile(color):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle((0, 0, S - 1, S - 1), radius=32, fill=color)
    return im

def save(im, name):
    im.resize((64, 64), Image.LANCZOS).save(out + "/" + name + ".tga")

# the planner: a red banner with a gold rank chevron, on a gold pole – dark maroon tile
im = tile((52, 20, 24, 255))
d = ImageDraw.Draw(im)
d.rectangle((62, 44, 80, 222), fill=GOLD_D)                 # the pole (its shade)
d.rectangle((62, 44, 74, 222), fill=GOLD)
d.ellipse((54, 26, 88, 60), fill=GOLD)                      # its knob
d.ellipse((64, 34, 76, 46), fill=(255, 240, 150, 255))
cloth = [(80, 58), (204, 58), (204, 196), (142, 160), (80, 196)]   # a swallow-tailed banner
d.polygon([(x + 6, y + 6) for x, y in cloth], fill=(30, 8, 10, 255))   # (a dark edge under it)
d.polygon(cloth, fill=(200, 52, 52, 255))
d.polygon([(80, 58), (204, 58), (204, 78), (80, 78)], fill=(225, 80, 70, 255))   # light along its top
def chevron(y):
    d.polygon([(110, y + 22), (142, y), (174, y + 22), (174, y + 40), (142, y + 18), (110, y + 40)], fill=GOLD)
chevron(92)
chevron(128)
save(im, "banner")

# the settings: a light cog with a hole, slate tile
im = tile((43, 43, 51, 255))
d = ImageDraw.Draw(im)
cx = cy = 128
def cog(rb, rt, w, color, grow=0):
    d.ellipse((cx - rb - grow, cy - rb - grow, cx + rb + grow, cy + rb + grow), fill=color)
    for k in range(8):
        a = k * math.pi / 4
        ux, uy = math.cos(a), math.sin(a)
        px, py = -uy, ux
        hw = w / 2 + grow
        r0, r1 = rb - 10, rt + grow
        pts = [(cx + ux * r0 + px * hw, cy + uy * r0 + py * hw), (cx + ux * r1 + px * hw * 0.8, cy + uy * r1 + py * hw * 0.8),
               (cx + ux * r1 - px * hw * 0.8, cy + uy * r1 - py * hw * 0.8), (cx + ux * r0 - px * hw, cy + uy * r0 - py * hw)]
        d.polygon(pts, fill=color)
cog(70, 100, 38, (30, 30, 38, 255), grow=6)                 # its dark edge
cog(70, 100, 38, (216, 220, 230, 255))
d.ellipse((cx - 56, cy - 56, cx + 56, cy + 56), fill=(184, 190, 204, 255))   # the face, a shade darker inside
d.ellipse((cx - 30, cy - 30, cx + 30, cy + 30), fill=(30, 30, 38, 255))      # the hole
d.ellipse((cx - 24, cy - 24, cx + 24, cy + 24), fill=(43, 43, 51, 255))
save(im, "gear")
print("ok")
