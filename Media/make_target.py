# The target mark's shapes (TargetMark.lua): white with a black edge, so the code's colour tints the inside and the
# edge stays black on any ground.
#   python3 Media/make_target.py Media      (needs Pillow)
# - target_arrow: a filled arrow pointing right (the right one is the same, turned round by its texture coords)
# - target_mark: a filled triangle pointing down, over the name
# - target_glow: a soft light round a box, clear in the middle – stretched round the health bar
import sys
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1] if len(sys.argv) > 1 else "Media"
SS = 8


def save(im, name, w, h):
    im.resize((w, h), Image.LANCZOS).save("%s/%s.tga" % (out, name))


def shape(w, h, pts, edge):
    """A filled polygon (points in 0..1 of w, h): black, then white inside it by edge px."""
    W, H = w * SS, h * SS
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    p = [(x * W, y * H) for x, y in pts]
    d.polygon(p, fill=(0, 0, 0, 255))
    d.line(p + [p[0]], fill=(0, 0, 0, 255), width=int(edge * 2 * SS), joint="curve")
    inner = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(inner).polygon(p, fill=(255, 255, 255, 255))
    return Image.alpha_composite(im, inner)


# the arrow: a chevron with a filled body, its point at the right
arrow = shape(64, 64, [(0.16, 0.12), (0.84, 0.5), (0.16, 0.88), (0.34, 0.5)], 3.5)
save(arrow, "target_arrow", 64, 64)
# the mark: a triangle, its point down
mark = shape(64, 48, [(0.1, 0.12), (0.9, 0.12), (0.5, 0.88)], 3.5)
save(mark, "target_mark", 64, 48)
# the glow: a box's edge blurred, the middle cleared (the bar shows through)
W, H, PAD = 256, 64, 18
im = Image.new("L", (W * 2, H * 2), 0)
ImageDraw.Draw(im).rectangle((PAD * 2, PAD * 2, (W - PAD) * 2, (H - PAD) * 2), outline=255, width=10)
im = im.filter(ImageFilter.GaussianBlur(14)).resize((W, H), Image.LANCZOS)
im = im.point(lambda v: min(255, int(v * 2.2)))
glow = Image.merge("RGBA", (Image.new("L", (W, H), 255),) * 3 + (im,))
glow.save("%s/target_glow.tga" % out)
