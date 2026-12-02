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


# ---- the setup guide's picture for the health & mana page (Media/Wizard/resources.tga, 512 x 256, like the others):
# the bars with the two sparks and the combo points, and a few words. Run with a second folder:
#   python3 Media/make_icons.py Media/Icons Media/Wizard
def wizard_picture(folder):
    import os
    from PIL import ImageFont
    W, H, k = 512, 256, 2
    im = Image.new("RGB", (W * k, H * k))
    px = im.load()
    for y in range(H * k):   # dark, a little lighter round the top middle (like the other pictures)
        for x in range(W * k):
            d = min(1.0, math.hypot((x - W * k / 2) / (W * k * 0.55), (y - 40 * k) / (H * k * 0.9)))
            t = d * d
            px[x, y] = (int(30 + (11 - 30) * t), int(37 + (14 - 37) * t), int(27 + (9 - 27) * t))
    d = ImageDraw.Draw(im)
    here = os.path.dirname(os.path.abspath(__file__))
    head = ImageFont.truetype(os.path.join(here, "Fonts", "Cinzel-Bold.ttf"), 13 * k)
    def sans(size, bold=False):
        for p in ("/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
                  "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
            if os.path.exists(p): return ImageFont.truetype(p, size * k)
        return ImageFont.load_default()
    GOLD_EDGE = (204, 163, 77)
    def bar(x0, y0, x1, y1, frac, dark, bright, text):
        d.rectangle((x0 * k, y0 * k, x1 * k, y1 * k), fill=(10, 9, 8), outline=GOLD_EDGE, width=2 * k)
        fx0, fx1 = (x0 + 3) * k, (x0 + 3 + (x1 - x0 - 6) * frac) * k
        for x in range(int(fx0), int(fx1)):   # dark at its start, bright at its edge
            t = (x - fx0) / max(1, fx1 - fx0)
            c = tuple(int(dark[i] + (bright[i] - dark[i]) * t) for i in range(3))
            d.line((x, (y0 + 3) * k, x, (y1 - 3) * k), fill=c)
        d.line((fx0, (y0 + 3) * k, fx1, (y0 + 3) * k), fill=tuple(min(255, c + 70) for c in bright), width=k)
        f = sans(11, True)
        tw = d.textlength(text, font=f)
        d.text(((x1 - 6) * k - tw, (y0 + (y1 - y0) / 2) * k), text, font=f, fill=(255, 255, 255), anchor="lm",
               stroke_width=k, stroke_fill=(0, 0, 0))
    X0, X1 = 36, 286
    bar(X0, 74, X1, 96, 0.78, (20, 80, 25), (70, 230, 80), "78%")
    bar(X0, 100, X1, 122, 0.55, (15, 40, 110), (60, 140, 255), "54%")
    def spark(frac, col, w):
        x = (X0 + 3 + (X1 - X0 - 6) * frac) * k
        d.rectangle((x - w * k / 2, 97 * k, x + w * k / 2, 125 * k), fill=col)
    spark(0.30, (255, 255, 255), 2)       # the next regen tick
    spark(0.72, (140, 215, 255), 3)       # the 5-second rule
    cols = [(255, 230, 60), (255, 190, 40), (255, 140, 30), (240, 80, 30), (220, 40, 40)]
    pw = (X1 - X0 - 4 * 3) / 5
    for i in range(5):
        a = X0 + i * (pw + 3)
        d.rectangle((a * k, 126 * k, (a + pw) * k, 138 * k), fill=(10, 9, 8), outline=GOLD_EDGE, width=2 * k)
        c = cols[i] if i < 3 else tuple(int(v * 0.25) for v in cols[i])
        d.rectangle(((a + 3) * k, 129 * k, (a + pw - 3) * k, 135 * k), fill=c)
    small = sans(11)
    d.text(((X0 + (X1 - X0) * 0.30 - 4) * k, 150 * k), "next tick", font=small, fill=(235, 235, 235), anchor="lm")
    d.text(((X0 + (X1 - X0) * 0.72 - 4) * k, 150 * k), "5-second rule", font=small, fill=(150, 210, 255), anchor="lm")
    d.text((X0 * k, 166 * k), "combo points on your target", font=small, fill=(205, 200, 185))
    # the words, right
    def para(x, y, text, width, font, fill, gap=15):
        words, line = text.split(), ""
        for w in words:
            t = (line + " " + w).strip()
            if d.textlength(t, font=font) > width * k and line:
                d.text((x * k, y * k), line, font=font, fill=fill); y += gap; line = w
            else:
                line = t
        if line: d.text((x * k, y * k), line, font=font, fill=fill); y += gap
        return y
    d.text((310 * k, 64 * k), "HEALTH & MANA", font=head, fill=(230, 190, 90))
    y = para(310, 86, "Mid-screen, where your eyes are in a fight. A white spark runs to the next mana or energy "
             "tick; a blue one counts down the 5-second rule after you spend mana.", 178, sans(11), (215, 212, 200))
    d.text((310 * k, (y + 10) * k), "COMBO POINTS", font=head, fill=(230, 190, 90))
    para(310, y + 32, "Pips under it for rogues and druids.", 178, sans(11), (215, 212, 200))
    im.resize((W, H), Image.LANCZOS).save(os.path.join(folder, "resources.tga"))


if len(sys.argv) > 2:
    wizard_picture(sys.argv[2])
    print("ok (wizard picture)")


# ---- the stripes for a shield on the health bar (Media/stripes.tga, 32 x 32, tiled): white diagonal stripes, half
# on half off, as close as Blizzard's absorb field's – drawn by WatchX so they show on any client (tinted in the game).
# Run with a third argument: the Media folder.
def stripes(folder):
    import os
    n, k = 32, 4
    im = Image.new("RGBA", (n * k, n * k), (0, 0, 0, 0))
    px = im.load()
    period, width = 8 * k, 4 * k
    for y in range(n * k):
        for x in range(n * k):
            if (x + y) % period < width:   # (45°: seamless when tiled, 32 a multiple of 8)
                px[x, y] = (255, 255, 255, 255)
    im.resize((n, n), Image.LANCZOS).save(os.path.join(folder, "stripes.tga"))


if len(sys.argv) > 3:
    stripes(sys.argv[3])
    print("ok (stripes)")


# ---- soft light (Media/glow.tga, 64 x 64): white, full along an inner square (16 – 48), fading out over 16 px –
# cut in nine (corners, sides) round a bar: low health's glow on the health & mana bar, tinted in the game. And
# Media/glow_end.tga (32 x 32): a light running up to its right edge – the shield's glow at the health bar's end.
# Run with a fourth argument: the Media folder.
def glows(folder):
    import os, math
    n, k = 64, 4
    im = Image.new("RGBA", (n * k, n * k), (0, 0, 0, 0))
    px = im.load()
    lo, hi, band = 16 * k, 48 * k, 16 * k
    for y in range(n * k):
        for x in range(n * k):
            dx = max(lo - x, 0, x - hi)
            dy = max(lo - y, 0, y - hi)
            d = math.hypot(dx, dy)
            a = max(0.0, 1 - d / band) ** 1.7
            px[x, y] = (255, 255, 255, int(255 * a + 0.5))
    im.resize((n, n), Image.LANCZOS).save(os.path.join(folder, "glow.tga"))
    e = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    ep = e.load()
    for x in range(32):
        a = (x / 31) ** 2
        for y in range(32):
            ep[x, y] = (255, 255, 255, int(255 * a + 0.5))
    e.save(os.path.join(folder, "glow_end.tga"))


if len(sys.argv) > 4:
    glows(sys.argv[4])
    print("ok (glows)")
