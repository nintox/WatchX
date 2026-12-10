# The chat window's emoji (Media/Emoji/<codepoint>.tga, 32 x 32): Twemoji's 72 x 72 PNGs, scaled down.
# Twemoji graphics: Copyright 2019 Twitter, Inc and other contributors, CC-BY 4.0 (Media/Emoji/LICENSE.txt).
# Run: python3 Media/make_emoji.py <folder with the PNGs> Media/Emoji   (needs Pillow)
import sys, os
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
for f in sorted(os.listdir(src)):
    if f.endswith(".png"):
        im = Image.open(os.path.join(src, f)).convert("RGBA").resize((32, 32), Image.LANCZOS)
        im.save(os.path.join(out, f[:-4] + ".tga"))
