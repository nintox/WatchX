# WatchX's quest arrow – Media/Icons/arrow.tga – the chevron on the panel's "3 more quests" lines – chevron.tga – and
# its lock, shut and open – lock.tga, unlock.tga (white: the game tints them): a navigation arrow that turns on screen as you do (Quests on screen).
# Drawn in greys (its left face light, its right face a shade darker, as if lit from one side) so the game's tint
# colours it – gold on its way, green once you're there – with a dark edge and a soft dark halo round it, to read on
# snow as on a cave floor. Centred in the square with room round it: turned any way, nothing is cut off.
# 128 x 128 TGA, drawn at 4x and scaled down (smooth edges). Run: python3 Media/make_arrow.py Media/Icons  (needs Pillow)
import sys
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]
S = 512
C = S / 2

# the arrow: its tip up, two wings, a notch at its back – about its middle, so it turns about itself
TIP, NOTCH = (C, 70), (C, 330)
LEFT, RIGHT = (C - 150, 420), (C + 150, 420)


def grow(pts, k):
    # the shape pushed out from its middle by k (its edge, its halo)
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    out_pts = []
    for x, y in pts:
        dx, dy = x - cx, y - cy
        n = (dx * dx + dy * dy) ** 0.5 or 1
        out_pts.append((x + dx / n * k, y + dy / n * k))
    return out_pts


shape = [TIP, RIGHT, NOTCH, LEFT]
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))

# a soft dark halo under it
halo = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(halo).polygon(grow(shape, 26), fill=(0, 0, 0, 150))
halo = halo.filter(ImageFilter.GaussianBlur(14))
im = Image.alpha_composite(im, halo)

d = ImageDraw.Draw(im)
d.polygon(grow(shape, 12), fill=(18, 18, 22, 255))         # its dark edge
d.polygon([TIP, NOTCH, LEFT], fill=(255, 255, 255, 255))   # the lit face
d.polygon([TIP, RIGHT, NOTCH], fill=(168, 168, 168, 255))  # the face in shade
# a thin light line down its ridge, from the tip
d.line([TIP, NOTCH], fill=(220, 220, 220, 255), width=4)

im.resize((128, 128), Image.LANCZOS).save(out + "/arrow.tga")

# the chevron: a thick V pointing down, white (the game tints it), a dark edge – 64 x 64, drawn at 8x
S2 = 512
im = Image.new("RGBA", (S2, S2), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
V = [(96, 170), (256, 330), (416, 170)]
d.line(V, fill=(18, 18, 22, 255), width=124, joint="curve")   # its dark edge
for x, y in (V[0], V[2]):
    d.ellipse((x - 62, y - 62, x + 62, y + 62), fill=(18, 18, 22, 255))
d.line(V, fill=(255, 255, 255, 255), width=84, joint="curve")
for x, y in (V[0], V[2]):
    d.ellipse((x - 42, y - 42, x + 42, y + 42), fill=(255, 255, 255, 255))
im.resize((64, 64), Image.LANCZOS).save(out + "/chevron.tga")


# the lock: a body with a keyhole, its shackle shut – or swung open to the right – white with a dark edge, 64 x 64
def lock(name, open_):
    im = Image.new("RGBA", (S2, S2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    DARK, WHITE = (18, 18, 22, 255), (255, 255, 255, 255)
    body = (106, 236, 406, 452)
    # the shackle: an arch over the body (open: lifted and to the right)
    dx, dy = (96, -46) if open_ else (0, 0)
    arch = (156 + dx, 70 + dy, 356 + dx, 290 + dy)
    for w, c in ((70, DARK), (42, WHITE)):
        d.arc(arch, 180, 360, fill=c, width=w)
        lx, rx, top, bot = arch[0] + w / 2 - 1, arch[2] - w / 2 + 1, (arch[1] + arch[3]) / 2, 260
        d.line([(lx, top), (lx, bot if not open_ else top + 30)], fill=c, width=w)   # (open: its left leg out)
        d.line([(rx, top), (rx, bot)], fill=c, width=w)
    d.rounded_rectangle((body[0] - 14, body[1] - 14, body[2] + 14, body[3] + 14), radius=58, fill=DARK)
    d.rounded_rectangle(body, radius=44, fill=WHITE)
    # its keyhole
    d.ellipse((226, 300, 286, 360), fill=DARK)
    d.polygon([(238, 340), (274, 340), (284, 404), (228, 404)], fill=DARK)
    im.resize((64, 64), Image.LANCZOS).save(out + "/" + name + ".tga")


lock("lock", False)
lock("unlock", True)
print("ok")
