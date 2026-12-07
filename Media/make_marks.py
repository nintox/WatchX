# WatchX's marks for ranged mobs on their nameplates – Media/Icons/ranged.tga (shoots or throws: an amber sight, a
# red dot in it) and caster.tga (casts: a violet spark) – in the look of the rest of Media/Icons: a flat symbol on a
# dark rounded tile, 64 x 64 TGA, drawn at 4x and scaled down. Bold: they're seen at 14 px.
#   python3 Media/make_marks.py Media/Icons   (needs Pillow)
import sys, math
from PIL import Image, ImageDraw

out = sys.argv[1]
S = 256
C = S / 2


def tile(color):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle((0, 0, S - 1, S - 1), radius=40, fill=color)
    return im


def save(im, name):
    im.resize((64, 64), Image.LANCZOS).save(out + "/" + name + ".tga")


# shoots or throws: a sight – a ring, four ticks across it, a red dot in the middle – amber on a dark brown tile
im = tile((46, 28, 14, 255))
d = ImageDraw.Draw(im)
AMBER, AMBER_D = (255, 184, 40, 255), (196, 120, 16, 255)
r, w = 70, 24
d.ellipse((C - r - w / 2, C - r - w / 2, C + r + w / 2, C + r + w / 2), fill=AMBER_D)
d.ellipse((C - r - w / 2 + 4, C - r - w / 2 + 4, C + r + w / 2 - 4, C + r + w / 2 - 4), fill=AMBER)
d.ellipse((C - r + w / 2, C - r + w / 2, C + r - w / 2, C + r - w / 2), fill=(46, 28, 14, 255))
t = 22
for a in range(4):   # the ticks: from inside the ring out past it
    ang = a * math.pi / 2
    for (r0, r1, col) in ((40, 114, AMBER_D), (44, 110, AMBER)):
        x0, y0 = C + math.cos(ang) * r0, C + math.sin(ang) * r0
        x1, y1 = C + math.cos(ang) * r1, C + math.sin(ang) * r1
        tw = t if col == AMBER_D else t - 8
        d.line((x0, y0, x1, y1), fill=col, width=tw)
d.ellipse((C - 20, C - 20, C + 20, C + 20), fill=(150, 20, 16, 255))
d.ellipse((C - 15, C - 15, C + 15, C + 15), fill=(255, 64, 48, 255))
d.ellipse((C - 9, C - 11, C + 1, C - 1), fill=(255, 170, 150, 255))
save(im, "ranged")

# casts: a four-pointed spark, violet, a light heart – on a dark indigo tile
im = tile((30, 20, 56, 255))
d = ImageDraw.Draw(im)


def star(rad, inner, col, cx=C, cy=C):
    pts = []
    for i in range(8):
        ang = -math.pi / 2 + i * math.pi / 4
        rr = rad if i % 2 == 0 else inner
        pts.append((cx + math.cos(ang) * rr, cy + math.sin(ang) * rr))
    d.polygon(pts, fill=col)


star(112, 34, (120, 60, 200, 255))
star(100, 28, (196, 130, 255, 255))
star(52, 16, (238, 214, 255, 255))
d.ellipse((C - 14, C - 14, C + 14, C + 14), fill=(255, 255, 255, 255))
star(30, 9, (220, 180, 255, 255), cx=C + 72, cy=C - 72)   # a small one, top right
save(im, "caster")
print("ok (ranged, caster)")
