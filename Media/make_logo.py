# WatchX logo in the 2026 look: a rounded square on the look's ground with a thin edge, two crossed swords, a scope
# ring and a hunter's eye (slit pupil) in the look's accent. One for each look: gold, silver and blue (Dark) on black,
# blue on the blue-grey slate (Slate). And the chat's icon: the logo with a speech bubble. Drawn big and scaled down.
#   python3 Media/make_logo.py Media [preview]
#   -> logo.png (512, gold: the README), logo.tga, logo_silver.tga, logo_blue.tga, logo_slate.tga (128, the game:
#      ns.Logo() picks one), Icons/chat.tga, chat_silver.tga, chat_blue.tga, chat_slate.tga, and with "preview": each at 256…20 in <dir>/preview (not shipped)
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

N = 1024
# each look: its accent and its ground (UI.lua: THEMES and ns.BASES) – the ground's top and bottom (lit from the top),
# its edge, the outline between the ring and the blades, the blades' two tones and the grips
BLACK = {"top": (38, 38, 38), "bot": (16, 16, 16), "edge": (70, 70, 70), "outline": (20, 20, 20), "bubble": (30, 30, 30),
         "hi": (235, 235, 235), "lo": (160, 160, 160), "grip": (54, 54, 54), "lid": (12, 12, 12), "lid2": (28, 28, 28)}
SLATE = {"top": (31, 37, 46), "bot": (13, 17, 22), "edge": (58, 68, 82), "outline": (16, 20, 26), "bubble": (24, 30, 38),
         "hi": (232, 235, 239), "lo": (152, 161, 172), "grip": (43, 51, 61), "lid": (10, 13, 17), "lid2": (22, 27, 34)}
LOOKS = {"": ((233, 185, 73), BLACK), "_silver": ((195, 204, 214), BLACK), "_blue": ((111, 183, 232), BLACK),
         "_slate": ((111, 183, 232), SLATE)}


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def tint(c, t):   # towards white
    return lerp(c, (255, 255, 255), t)


def radial(size, inner, outer, power=1.2):
    g = Image.new("RGBA", (size, size))
    px = g.load()
    for y in range(size):
        for x in range(size):
            t = min(1.0, (math.hypot(x / size - 0.5, y / size - 0.5) / 0.5) ** power)
            px[x, y] = lerp(inner, outer, t) + (255,)
    return g


def sword(length, width, accent, g):
    """One sword pointing up (the layer's middle: where the swords cross). Flat, two tones on the blade."""
    L = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(L)
    cx, top = N / 2, N / 2 - length * 0.62
    guard_y = N / 2 + length * 0.18
    d.polygon([(cx, top), (cx - width / 2, top + width * 1.1), (cx - width / 2, guard_y), (cx, guard_y)], fill=g["hi"])
    d.polygon([(cx, top), (cx + width / 2, top + width * 1.1), (cx + width / 2, guard_y), (cx, guard_y)], fill=g["lo"])
    gw, gh = width * 3.0, width * 0.5
    d.rounded_rectangle([cx - gw / 2, guard_y, cx + gw / 2, guard_y + gh], radius=gh / 2, fill=accent)
    grip_end = guard_y + gh + length * 0.2
    d.rounded_rectangle([cx - width * 0.26, guard_y + gh - 4, cx + width * 0.26, grip_end], radius=8, fill=g["grip"])
    pr = width * 0.42
    d.ellipse([cx - pr, grip_end - pr * 0.2, cx + pr, grip_end + pr * 1.64], fill=accent)
    return L


def almond(cx, cy, half_w, half_h, steps=300):
    R = (half_w ** 2 + half_h ** 2) / (2 * half_h)
    a = math.asin(half_w / R)
    top = [(cx + R * math.sin(t), cy - (R * math.cos(t) - (R - half_h))) for t in [(-a + 2 * a * i / steps) for i in range(steps + 1)]]
    bot = [(x, 2 * cy - y) for (x, y) in reversed(top)]
    return top + bot


def logo(accent, g):
    # the ground, lit from the top, a soft light of the accent behind the eye
    bg = Image.new("RGBA", (N, N))
    px = bg.load()
    for y in range(N):
        c = lerp(g["top"], g["bot"], y / N) + (255,)
        for x in range(N):
            px[x, y] = c
    glow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([N * 0.2, N * 0.2, N * 0.8, N * 0.8], fill=accent + (60,))
    bg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(110)))

    # crossed swords, a soft shadow under them
    swords = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    s = sword(680, 70, accent, g)
    swords.alpha_composite(s.rotate(42, resample=Image.BICUBIC, center=(N / 2, N / 2)))
    swords.alpha_composite(s.rotate(-42, resample=Image.BICUBIC, center=(N / 2, N / 2)))
    shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    shadow.putalpha(swords.getchannel("A").point(lambda a: int(a * 0.55)))
    bg.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(16)), (0, 14))
    bg.alpha_composite(swords)

    cx, cy = N / 2, N / 2 - 10
    # the scope ring and its four ticks in the accent, a slate outline where they cross the blades
    ring = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    R0 = 248
    ticks = [(cx, cy - R0 - 66, cx, cy - R0 + 36), (cx, cy + R0 - 36, cx, cy + R0 + 66),
             (cx - R0 - 66, cy, cx - R0 + 36, cy), (cx + R0 - 36, cy, cx + R0 + 66, cy)]
    rd.ellipse([cx - R0 - 11, cy - R0 - 11, cx + R0 + 11, cy + R0 + 11], outline=g["outline"], width=46)
    for (x0, y0, x1, y1) in ticks:
        rd.line([x0, y0, x1, y1], fill=g["outline"], width=46)
        for (qx, qy) in ((x0, y0), (x1, y1)):
            rd.ellipse([qx - 23, qy - 23, qx + 23, qy + 23], fill=g["outline"])
    rd.ellipse([cx - R0, cy - R0, cx + R0, cy + R0], outline=accent, width=24)
    for (x0, y0, x1, y1) in ticks:
        rd.line([x0, y0, x1, y1], fill=accent, width=24)
        for (qx, qy) in ((x0, y0), (x1, y1)):   # round ends
            rd.ellipse([qx - 12, qy - 12, qx + 12, qy + 12], fill=accent)
    bg.alpha_composite(ring)

    # the eye: slate lids, the iris in the accent (light in the middle), a slit pupil and a glint
    eye = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ed = ImageDraw.Draw(eye)
    ed.polygon(almond(cx, cy, 222, 132), fill=g["lid"])
    ed.polygon(almond(cx, cy, 200, 112), fill=g["lid2"])
    iris = radial(236, tint(accent, 0.55), shade(accent, 0.72), power=1.1)
    im = Image.new("L", (236, 236), 0)
    ImageDraw.Draw(im).ellipse([0, 0, 235, 235], fill=255)
    iris.putalpha(im)
    eye.alpha_composite(iris, (int(cx - 118), int(cy - 118)))
    ed = ImageDraw.Draw(eye)
    ed.ellipse([cx - 118, cy - 118, cx + 118, cy + 118], outline=shade(accent, 0.5), width=9)
    ed.polygon([(cx, cy - 96), (cx + 24, cy), (cx, cy + 96), (cx - 24, cy)], fill=g["lid"])
    ed.ellipse([cx + 34, cy - 72, cx + 68, cy - 38], fill=(255, 255, 255, 235))
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).polygon(almond(cx, cy, 222, 132), fill=255)
    eye.putalpha(ImageChops.multiply(eye.getchannel("A"), mask))
    eglow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(eglow).polygon(almond(cx, cy, 236, 146), fill=accent + (120,))
    bg.alpha_composite(eglow.filter(ImageFilter.GaussianBlur(26)))
    bg.alpha_composite(eye)

    # the square: rounded like the windows, a thin edge, a faint light along the top
    outer = Image.new("L", (N, N), 0)
    ImageDraw.Draw(outer).rounded_rectangle([8, 8, N - 8, N - 8], radius=200, fill=255)
    final = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    final.paste(bg, (0, 0), outer)
    ImageDraw.Draw(final).rounded_rectangle([8, 8, N - 8, N - 8], radius=200, outline=g["edge"], width=14)
    hi = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(hi).rounded_rectangle([22, 22, N - 22, N - 22], radius=186, outline=(255, 255, 255, 40), width=5)
    fade = Image.new("L", (N, N), 0)
    ImageDraw.Draw(fade).rectangle([0, 0, N, N * 0.4], fill=255)
    hi.putalpha(ImageChops.multiply(hi.getchannel("A"), fade.filter(ImageFilter.GaussianBlur(120))))
    final.alpha_composite(hi)
    return final


def chat(final, accent, g):
    """The logo with a speech bubble on its lower right: dark like the windows, its edge and three dots in the accent."""
    im = final.copy()
    def bubble(d, grow, fill):
        x0, y0, x1, y1 = 520 - grow, 560 - grow, 1004 + grow, 900 + grow
        d.rounded_rectangle([x0, y0, x1, y1], radius=110 + grow, fill=fill)
        d.polygon([(600 - grow * 0.6, 870), (548 - grow * 1.4, 1004 + grow), (720 + grow * 0.6, 880)], fill=fill)
    sh = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    bubble(ImageDraw.Draw(sh), 6, (0, 0, 0, 150))
    im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(18)), (0, 10))
    d = ImageDraw.Draw(im)
    bubble(d, 34, g["outline"] + (255,))
    bubble(d, 20, accent + (255,))
    bubble(d, 0, g["bubble"] + (255,))
    for x in (652, 762, 872):
        d.ellipse([x - 36, 694, x + 36, 766], fill=accent + (255,))
    return im


out = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(os.path.join(out, "Icons"), exist_ok=True)
for suffix, (accent, g) in LOOKS.items():
    final = logo(accent, g)
    talk = chat(final, accent, g)
    if suffix == "":
        final.resize((512, 512), Image.LANCZOS).save(os.path.join(out, "logo.png"))
    final.resize((128, 128), Image.LANCZOS).save(os.path.join(out, "logo%s.tga" % suffix))
    talk.resize((128, 128), Image.LANCZOS).save(os.path.join(out, "Icons", "chat%s.tga" % suffix))
    if len(sys.argv) > 2 and sys.argv[2] == "preview":
        prev = os.path.join(out, "preview")
        os.makedirs(prev, exist_ok=True)
        for s in (256, 128, 64, 32, 20):
            final.resize((s, s), Image.LANCZOS).save(os.path.join(prev, "logo%s_%d.png" % (suffix, s)))
            talk.resize((s, s), Image.LANCZOS).save(os.path.join(prev, "chat%s_%d.png" % (suffix, s)))
