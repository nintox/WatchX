# The light under the mark on what's near you (GameSync.lua, Herbs and ores near you): Media/near_light.tga, a soft
# round light, white (the code tints it and squashes it flat, as if it lay on the ground), brightest in its middle and
# fading to nothing well inside its edge, so it has no rim at any size.
# 128 x 128 TGA, written by hand: no Pillow needed. Run: python3 Media/make_near.py Media
import math
import struct
import sys

out = sys.argv[1] if len(sys.argv) > 1 else "Media"
N = 128
FALL = 4.2                      # how quickly it fades from its middle
FLOOR = math.exp(-FALL)         # what's left at its edge, taken off so the edge is 0

px = bytearray()
for y in range(N):
    for x in range(N):
        dx = (x + 0.5) / N * 2 - 1
        dy = (y + 0.5) / N * 2 - 1
        r2 = dx * dx + dy * dy
        a = 0.0 if r2 >= 1 else (math.exp(-FALL * r2) - FLOOR) / (1 - FLOOR)
        px += bytes((255, 255, 255, int(round(255 * a))))   # B, G, R, A

# uncompressed true-colour TGA, 32 bits, its first row at the top (descriptor: 8 alpha bits, top-left origin)
head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, N, N, 32, 0x28)
with open(out + "/near_light.tga", "wb") as f:
    f.write(head + bytes(px))
