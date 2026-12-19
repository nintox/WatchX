# WatchX's pictures named after a talent spec – Media/Spec/s<spec>.tga – for the enemy list in a battleground. The
# game hides a healing class's spec there till the game ends, so WatchX hands it on unread and the game picks the
# picture by its name (BGEnemies.lua, E.SpecPlus): the green + with a black edge (the nameplates' one) for the healing
# specs, nothing for the rest, and nothing for an empty spec (s.tga) or one named after the class. 32 x 32 TGA.
#   python3 Media/make_spec.py Media/Spec   (needs Pillow)
import os, sys
from PIL import Image, ImageDraw

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
HEAL = ["Holy", "Discipline", "Restoration"]
NONE = ["", "Shadow", "Protection", "Retribution", "Elemental", "Enhancement", "Balance", "Feral Combat", "Feral",
        "Guardian", "Priest", "Paladin", "Shaman", "Druid"]


def plus():
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((4, 10, 27, 21), fill=(0, 0, 0, 255))   # the black edge: 24 x 12 and 12 x 24
    d.rectangle((10, 4, 21, 27), fill=(0, 0, 0, 255))
    d.rectangle((6, 13, 25, 18), fill=(51, 255, 77, 255))   # the green: 20 x 6 and 6 x 20
    d.rectangle((13, 6, 18, 25), fill=(51, 255, 77, 255))
    return im


for name in HEAL:
    plus().save(os.path.join(out, "s" + name + ".tga"))
for name in NONE:
    Image.new("RGBA", (32, 32), (0, 0, 0, 0)).save(os.path.join(out, "s" + name + ".tga"))
