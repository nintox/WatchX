# WatchX's 2026 look: the shapes the game can't draw itself, as small white TGAs the code tints.
#   python3 Media/make_ui.py Media/UI      (needs Pillow)
# - corner: a 32 px circle, filled – a quarter of it is each rounded corner up to radius 6 (bigger: circle)
# - ring3 … ring12: a ring 1 unit thick for each corner radius (32 px up to 6, 64 px above), so a box's corners are as
#   thin and sharp as its straight edges on any screen (a ring made for one radius and stretched to another isn't)
# - circle: 64 px, filled (bigger corners, switch knobs, pills, dots)
# - the line icons (24 px grid, 1.8 px stroke) for the settings' page list and its buttons, drawn from SVG paths
import math, re, sys
from PIL import Image, ImageDraw

out = sys.argv[1] if len(sys.argv) > 1 else "Media/UI"
SS = 8   # drawn this many times bigger, then scaled down (smooth edges)


def save(im, name, size):
    im.resize((size, size), Image.LANCZOS).save("%s/%s.tga" % (out, name))


def disc(size, ring=0):
    """A filled circle, or (ring: its thickness in px at this size) a ring whose outer edge is the texture's edge."""
    n = size * SS
    im = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    d = ImageDraw.Draw(im)
    if ring:
        d.ellipse((0, 0, n - 1, n - 1), outline=(255, 255, 255, 255), width=max(1, int(round(ring * SS))))
    else:
        d.ellipse((0, 0, n - 1, n - 1), fill=(255, 255, 255, 255))
    return im


# ---------------------------------------------------------------- SVG path -> points (M L H V C S Q A Z, both cases)
def arc_points(x1, y1, rx, ry, phi, fa, fs, x2, y2):
    if rx == 0 or ry == 0:
        return [(x2, y2)]
    phi = math.radians(phi)
    c, s = math.cos(phi), math.sin(phi)
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    x1p, y1p = c * dx + s * dy, -s * dx + c * dy
    rx, ry = abs(rx), abs(ry)
    lam = (x1p ** 2) / rx ** 2 + (y1p ** 2) / ry ** 2
    if lam > 1:
        rx, ry = rx * math.sqrt(lam), ry * math.sqrt(lam)
    num = rx ** 2 * ry ** 2 - rx ** 2 * y1p ** 2 - ry ** 2 * x1p ** 2
    den = rx ** 2 * y1p ** 2 + ry ** 2 * x1p ** 2
    co = math.sqrt(max(0, num / den)) if den else 0
    if fa == fs:
        co = -co
    cxp, cyp = co * rx * y1p / ry, -co * ry * x1p / rx
    cx, cy = c * cxp - s * cyp + (x1 + x2) / 2, s * cxp + c * cyp + (y1 + y2) / 2

    def ang(ux, uy, vx, vy):
        a = math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        return a
    t1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
    dt = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
    if not fs and dt > 0:
        dt -= 2 * math.pi
    elif fs and dt < 0:
        dt += 2 * math.pi
    pts = []
    steps = max(8, int(abs(dt) * 12))
    for i in range(1, steps + 1):
        t = t1 + dt * i / steps
        x, y = rx * math.cos(t), ry * math.sin(t)
        pts.append((c * x - s * y + cx, s * x + c * y + cy))
    return pts


def path_to_polys(d):
    toks = re.findall(r"[MmLlHhVvCcSsQqAaZz]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?", d)
    i, cmd = 0, None
    x = y = sx = sy = 0.0
    lc = None   # last control point (S)
    polys, cur = [], []

    def num():
        nonlocal i
        v = float(toks[i]); i += 1
        return v
    while i < len(toks):
        if re.match(r"[A-Za-z]", toks[i]):
            cmd = toks[i]; i += 1
        rel = cmd.islower()
        C = cmd.upper()
        if C == "Z":
            if cur:
                cur.append((sx, sy)); polys.append(cur); cur = []
            x, y = sx, sy
            cmd = None
            continue
        if C == "M":
            nx, ny = num(), num()
            if rel: nx, ny = x + nx, y + ny
            if cur: polys.append(cur)
            cur = [(nx, ny)]; x, y, sx, sy = nx, ny, nx, ny
            cmd = "l" if rel else "L"
            lc = None
        elif C == "L":
            nx, ny = num(), num()
            if rel: nx, ny = x + nx, y + ny
            cur.append((nx, ny)); x, y = nx, ny; lc = None
        elif C == "H":
            nx = num(); nx = x + nx if rel else nx
            cur.append((nx, y)); x = nx; lc = None
        elif C == "V":
            ny = num(); ny = y + ny if rel else ny
            cur.append((x, ny)); y = ny; lc = None
        elif C in ("C", "S", "Q"):
            if C == "C":
                x1, y1, x2, y2, nx, ny = [num() for _ in range(6)]
                if rel: x1, y1, x2, y2, nx, ny = x + x1, y + y1, x + x2, y + y2, x + nx, y + ny
            elif C == "S":
                x2, y2, nx, ny = [num() for _ in range(4)]
                if rel: x2, y2, nx, ny = x + x2, y + y2, x + nx, y + ny
                x1, y1 = (2 * x - lc[0], 2 * y - lc[1]) if lc else (x, y)
            else:
                qx, qy, nx, ny = [num() for _ in range(4)]
                if rel: qx, qy, nx, ny = x + qx, y + qy, x + nx, y + ny
                x1, y1 = x + 2 / 3 * (qx - x), y + 2 / 3 * (qy - y)
                x2, y2 = nx + 2 / 3 * (qx - nx), ny + 2 / 3 * (qy - ny)
            for k in range(1, 17):
                t = k / 16
                mt = 1 - t
                cur.append((mt ** 3 * x + 3 * mt * mt * t * x1 + 3 * mt * t * t * x2 + t ** 3 * nx,
                            mt ** 3 * y + 3 * mt * mt * t * y1 + 3 * mt * t * t * y2 + t ** 3 * ny))
            lc = (x2, y2); x, y = nx, ny
        elif C == "A":
            rx, ry, phi, fa, fs, nx, ny = [num() for _ in range(7)]
            if rel: nx, ny = x + nx, y + ny
            cur.extend(arc_points(x, y, rx, ry, phi, int(fa), int(fs), nx, ny))
            x, y = nx, ny; lc = None
    if cur:
        polys.append(cur)
    return polys


def icon(d, size=32, stroke=1.9):
    n = size * SS
    k = n / 24.0
    im = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    dr = ImageDraw.Draw(im)
    w = max(1, int(round(stroke * k)))
    for poly in path_to_polys(d):
        pts = [(px * k, py * k) for px, py in poly]
        if len(pts) > 1:
            dr.line(pts, fill=(255, 255, 255, 255), width=w, joint="curve")
        r = w / 2
        for px, py in (pts[0], pts[-1]):
            dr.ellipse((px - r, py - r, px + r, py + r), fill=(255, 255, 255, 255))
    return im


ICONS = {
    # the settings' pages
    "eye": "M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6 3 3 0 1 0 0-6z",
    "eyeoff": "M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6 3 3 0 1 0 0-6zM3.5 3.5l17 17",
    "scan": "M11 4a7 7 0 1 0 0 14 7 7 0 1 0 0-14zM21 21l-5-5",
    "users": "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M9 3a4 4 0 1 0 0 8 4 4 0 1 0 0-8zM22 21v-2a4 4 0 0 0-3-3.9M16 3.1a4 4 0 0 1 0 7.8",
    "plate": "M3 8h18v8H3zM7 12h6",
    "clock": "M12 3a9 9 0 1 0 0 18 9 9 0 1 0 0-18zM12 7v5l3 2",
    "cross": "M12 3a9 9 0 1 0 0 18 9 9 0 1 0 0-18zM22 12h-4M6 12H2M12 6V2M12 22v-4",
    "clip": "M9 3h6v3H9zM7 4.5H5V21h14V4.5h-2M9 12h6M9 16h4",
    "ban": "M12 3a9 9 0 1 0 0 18 9 9 0 1 0 0-18zM5.6 5.6l12.8 12.8",
    "heart": "M20.8 4.6a5.5 5.5 0 0 0-7.8 0L12 5.7l-1-1.1a5.5 5.5 0 0 0-7.8 7.8l1 1L12 21l7.8-7.6 1-1a5.5 5.5 0 0 0 0-7.8z",
    "zap": "M13 2L3 14h9l-1 8 10-12h-9l1-8z",
    "sword": "M14.5 17.5L3 6V3h3l11.5 11.5M13 19l6-6M16 16l4 4M19 21l2-2",
    "shield": "M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z",
    "target": "M12 3a9 9 0 1 0 0 18 9 9 0 1 0 0-18zM12 8a4 4 0 1 0 0 8 4 4 0 1 0 0-8z",
    "up": "M12 19V5M5 12l7-7 7 7",
    "shirt": "M20.4 6.6L16 3c-.7 1.2-2.2 2-4 2s-3.3-.8-4-2L3.6 6.6l1.9 4.3L7 10v11h10V10l1.5.9z",
    "dots": "M5 10a2 2 0 1 0 0 4 2 2 0 1 0 0-4zM12 10a2 2 0 1 0 0 4 2 2 0 1 0 0-4zM19 10a2 2 0 1 0 0 4 2 2 0 1 0 0-4z",
    "spark": "M12 3l1.9 5.8L20 11l-6.1 2.2L12 19l-1.9-5.8L4 11l6.1-2.2z",
    "portal": "M12 3c4 0 7 4 7 9s-3 9-7 9-7-4-7-9 3-9 7-9zM12 7c2 0 3.5 2.2 3.5 5S14 17 12 17s-3.5-2.2-3.5-5S10 7 12 7z",
    "bag": "M6 2L3 6v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6l-3-4zM3 6h18M16 10a4 4 0 0 1-8 0",
    "trend": "M22 7l-8.5 8.5-5-5L2 17M16 7h6v6",
    "bell": "M18 8a6 6 0 0 0-12 0c0 7-3 9-3 9h18s-3-2-3-9M13.7 21a2 2 0 0 1-3.4 0",
    "refresh": "M21 12a9 9 0 0 1-15.5 6.2L3 16M3 12a9 9 0 0 1 15.5-6.2L21 8M21 3v5h-5M3 21v-5h5",
    "layers": "M12 2L2 7l10 5 10-5zM2 17l10 5 10-5M2 12l10 5 10-5",
    "book": "M4 19.5A2.5 2.5 0 0 1 6.5 17H20V2H6.5A2.5 2.5 0 0 0 4 4.5zM4 19.5A2.5 2.5 0 0 0 6.5 22H20v-5",
    "map": "M1 6v16l7-4 8 4 7-4V2l-7 4-8-4zM8 2v16M16 6v16",
    "msg": "M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z",
    # the window's buttons and fields
    "lock": "M5 11h14v10H5zM8 11V7a4 4 0 0 1 8 0v4",
    "unlock": "M5 11h14v10H5zM8 11V7a4 4 0 0 1 7.8-1.2",
    "compass": "M12 3a9 9 0 1 0 0 18 9 9 0 1 0 0-18zM16 8l-2 6-6 2 2-6z",
    "close": "M18 6L6 18M6 6l12 12",
    "minus": "M5 12h14",
    "plus": "M12 5v14M5 12h14",
    "search": "M11 4a7 7 0 1 0 0 14 7 7 0 1 0 0-14zM21 21l-5-5",
    "chevron": "M6 9l6 6 6-6",
    "check": "M5 12l5 5L20 7",
    "swap": "M7 4v13M3 13l4 4 4-4M17 20V7M21 11l-4-4-4 4",
    "user": "M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2M12 3a4 4 0 1 0 0 8 4 4 0 1 0 0-8z",
    "gift": "M20 12v9H4v-9M2 7h20v5H2zM12 22V7M12 7H7.5a2.5 2.5 0 0 1 0-5C11 2 12 7 12 7zM12 7h4.5a2.5 2.5 0 0 0 0-5C13 2 12 7 12 7z",
    "horn": "M3 11l18-6v13L3 14zM11.6 16.6a3 3 0 1 1-5.8-1.7",
    # the Enemies list's title buttons
    "crown": "M2.5 7l3 11h13l3-11-5.5 4.5L12 4l-4 7.5zM5.5 21h13",
    "skull": "M12 3a8 8 0 0 0-5 14.2V20.5h10v-3.3A8 8 0 0 0 12 3zM9 10.5a1.6 1.6 0 1 0 0 3.2 1.6 1.6 0 1 0 0-3.2zM15 10.5a1.6 1.6 0 1 0 0 3.2 1.6 1.6 0 1 0 0-3.2zM10.5 20.5v-2.5M13.5 20.5v-2.5",
    "coins": "M12 3c4.4 0 8 1.3 8 3s-3.6 3-8 3-8-1.3-8-3 3.6-3 8-3zM4 6v6c0 1.7 3.6 3 8 3s8-1.3 8-3V6M4 12v6c0 1.7 3.6 3 8 3s8-1.3 8-3v-6",
    "flag": "M5 22V3M5 4h13l-2.5 4.5L18 13H5",
    "pen": "M16.5 3.5l4 4L8 20H4v-4zM13.5 6.5l4 4",
}


def gear_path(teeth=8, ro=10, ri=7.6, hole=3.2):
    """A cog: teeth round the outside (straight sides), a hole in the middle."""
    pts = []
    step = 2 * math.pi / teeth
    for k in range(teeth):
        a = k * step - math.pi / 2
        for (da, r) in ((-0.30, ri), (-0.17, ro), (0.17, ro), (0.30, ri)):
            pts.append((12 + r * math.cos(a + da * step * 1.6), 12 + r * math.sin(a + da * step * 1.6)))
    d = "M" + " L".join("%.2f %.2f" % p for p in pts) + "z"
    return d + "M12 %.1fa%.1f %.1f 0 1 0 0 %.1f %.1f %.1f 0 1 0 0-%.1fz" % (12 - hole, hole, hole, 2 * hole, hole, hole, 2 * hole)


ICONS["gear"] = gear_path()

if __name__ == "__main__":
    import os
    os.makedirs(out, exist_ok=True)
    save(disc(32), "corner", 32)
    save(disc(64), "circle", 64)
    rings = range(3, 13)
    for r in rings:   # a quarter of the texture is r units: 1 unit thick is (size / 2) / r px
        size = 32 if r <= 6 else 64
        save(disc(size, (size / 2) / r), "ring%d" % r, size)
    for name, d in ICONS.items():
        big = icon(d, 32, 2.2 if name in ("check", "chevron", "close", "minus", "plus") else 1.9)
        big.resize((32, 32), Image.LANCZOS).save("%s/i_%s.tga" % (out, name))
    print("made", len(ICONS) + 2 + len(rings), "textures in", out)
