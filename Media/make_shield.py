# The curved shield's two shapes, as white TGAs the code tints (no Pillow needed).
#   python3 Media/make_shield.py Media/UI
# - shield_block: one block, its corners a little rounded
# - shield_arc: the thin line beside the blocks, on the same curve as Shield.lua's Bulge (drawn 1:8, shown at that shape)
import struct, sys

out = sys.argv[1] if len(sys.argv) > 1 else "Media/UI"
BULGE = 0.09   # (how far the middle stands out, of its height: the same in Shield.lua)


def save(name, w, h, alpha):
    """alpha(x, y): 0..1 at a point (y down); each pixel the mean of 4 x 4 points in it."""
    rows = []
    for y in range(h - 1, -1, -1):   # (a TGA's rows go from the bottom up)
        row = bytearray()
        for x in range(w):
            a = sum(alpha(x + (i + 0.5) / 4, y + (j + 0.5) / 4) for i in range(4) for j in range(4)) / 16
            row += bytes((255, 255, 255, int(a * 255 + 0.5)))
        rows.append(bytes(row))
    with open("%s/%s.tga" % (out, name), "wb") as f:
        f.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8) + b"".join(rows))


def block(x, y, w=64, h=16, r=5):
    dx, dy = max(r - x, x - (w - r), 0), max(r - y, y - (h - r), 0)
    return 1.0 if dx * dx + dy * dy <= r * r else 0.0


def arc(x, y, w=64, h=512, thick=8):
    t = 2 * y / h - 1
    left = 1 + BULGE * h * (1 - t * t)
    return 1.0 if left <= x <= left + thick else 0.0


save("shield_block", 64, 16, block)
save("shield_arc", 64, 512, arc)
