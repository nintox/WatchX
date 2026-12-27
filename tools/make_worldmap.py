#!/usr/bin/env python3
# Builds Data/WorldMap.lua from three of the game's tables (CSV from wago.tools, for the build the game runs):
#   WorldMapOverlay.csv, WorldMapOverlayTile.csv, TaxiNodes.csv
# Usage: python3 tools/make_worldmap.py <folder with the CSVs> "<product> <build>"
import csv, math, os, sys
from collections import defaultdict

src = sys.argv[1]
build = sys.argv[2] if len(sys.argv) > 2 else "?"
here = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(here, "..", "Data", "WorldMap.lua")

def rows(name):
    with open(os.path.join(src, name + ".csv"), newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))

# the overlays: per map art, each "width:height:x:y:fileID,fileID…" (its tiles row by row, 256 a side)
tiles = defaultdict(list)
for t in rows("WorldMapOverlayTile"):
    if t["LayerIndex"] == "0":
        tiles[t["WorldMapOverlayID"]].append((int(t["RowIndex"]), int(t["ColIndex"]), int(t["FileDataID"])))
arts = defaultdict(list)
for o in rows("WorldMapOverlay"):
    ts = sorted(tiles.get(o["ID"], []))
    w, h = int(o["TextureWidth"]), int(o["TextureHeight"])
    if not ts or len(ts) != math.ceil(w / 256) * math.ceil(h / 256):
        continue
    arts[int(o["UiMapArtID"])].append("%d:%d:%d:%d:%s" % (w, h, int(o["OffsetX"]), int(o["OffsetY"]),
                                                           ",".join(str(t[2]) for t in ts)))

# the flight masters: those a character learns (a bit of their own), on Eastern Kingdoms (0) or Kalimdor (1);
# their side from the game's flags (1 Alliance, 2 Horde) or else the mount they give you
nodes = []
for n in rows("TaxiNodes"):
    name = n["Name_lang"]
    if int(n["CharacterBitNumber"]) <= 0 or n["ContinentID"] not in ("0", "1"):
        continue
    if name.startswith("zzOLD") or name.startswith("Quest Path"):
        continue
    flags = int(n["Flags"])
    a, h = flags & 1, flags & 2
    if not (a or h):
        a, h = n["MountCreatureID_1"] != "0", n["MountCreatureID_0"] != "0"
    side = "B" if a and h else "A" if a else "H" if h else None
    if not side:
        continue
    # (the game's world position: Pos_0 north, Pos_1 west – HereBeDragons calls them y and x)
    nodes.append('{ %s, %s, %.1f, %.1f, "%s", "%s" }' % (n["ID"], n["ContinentID"], float(n["Pos_1"]),
                                                          float(n["Pos_0"]), side, name.replace('"', '\\"')))

lines = [
    "-- WatchX – the world map's data, made by tools/make_worldmap.py from the game's own tables (%s)." % build,
    "-- Not written by hand: run the tool again for a new build.",
    "local _, ns = ...",
    "-- per map art (C_Map.GetMapArtID): every part of it you can explore, \"width:height:x:y:its tiles' file IDs\"",
    "ns.MAP_OVERLAYS = {",
]
for art in sorted(arts):
    lines.append('    [%d] = "%s",' % (art, " ".join(arts[art])))
lines.append("}")
lines.append("-- the flight masters: { node ID, continent, x, y (the world's, as HereBeDragons has them), side (A, H, B: both), name }")
lines.append("ns.TAXI_NODES = {")
for n in nodes:
    lines.append("    " + n + ",")
lines.append("}")
open(out, "w", encoding="utf-8").write("\n".join(lines) + "\n")
print("arts", len(arts), "overlays", sum(len(v) for v in arts.values()), "flight masters", len(nodes), "->", out)
