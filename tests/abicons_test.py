# Arathi Basin's call-outs: each base's row starts with its icon from the game's map (the horse, the mine, the anvil,
# the logs, the farm) in place of its name – the name on the mouse, with who holds it. As the map has it now (grey,
# half the Alliance's or the Horde's while it's taken, theirs), new each time the map's pins change (in a fight too);
# grey outside it. The icon doesn't take the mouse in Unlock bars (the whole bar drags). The bar narrower for it.
from harness import load, errors, ROOT

lua, ex, ev = load('''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
LE_PARTY_CATEGORY_INSTANCE = 2; LE_PARTY_CATEGORY_HOME = 1
function IsInGroup(cat) return true end
MAP = nil
POIS = {}
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function(u) return MAP end
C_AreaPoiInfo = { GetAreaPOIForMap = function(m) local t = {} for id in pairs(POIS) do t[#t + 1] = id end table.sort(t) return t end,
  GetAreaPOIInfo = function(m, id) return POIS[id] end }
C_Minimap = C_Minimap or {}
C_Minimap.GetPOITextureCoords = function(i) return i / 100, i / 100 + 0.01, 0.5, 0.6 end
methods.SetTexCoord = function(self, a, b, c, d) self.__tc4 = { a, b, c, d } end
methods.EnableMouse = function(self, v) self.__mouse = v and true or false end
methods.IsMouseEnabled = function(self) return self.__mouse == true end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

def icon(i): return ev('WatchXABCalls.nodes[%d].icon.__tc4[1]' % i)
def node(i): return ev('WatchXABCalls.nodes[%d].node' % i)

ex('INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(ev('WatchXABCalls ~= nil and WatchXABCalls:IsShown()'), "Arathi Basin: the call-outs")
names = [node(i) for i in range(1, 6)]
check(names == ["Stables", "Gold Mine", "Blacksmith", "Lumber Mill", "Farm"], "a row for each base (%s)" % names)
check(all(ev('WatchXABCalls.nodes[%d].icon:GetTexture()' % i) == "Interface\\Minimap\\POIIcons" for i in range(1, 6)),
      "…each with its icon from the game's map")
check([round(icon(i) * 100) for i in range(1, 6)] == [36, 16, 26, 21, 31], "…the horse, the mine, the anvil, the logs, the farm – grey, the map not read yet (%s)" % [icon(i) for i in range(1, 6)])
txt = [ev('WatchXABCalls.nodes[%d].name' % i) for i in range(1, 6)]
check(all(t is None for t in txt), "…no names written by them any more")
check(ev('WatchXABCalls:GetWidth()') == 32 + 3 * 42 + 39 + 8, "the bar narrower for it (%s)" % ev('WatchXABCalls:GetWidth()'))
first = ev('(function() for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == WatchXABCalls then return (select(4, b:GetPoint())) end end end)()')
check(first == 32, "…the call buttons right after the icons (%s)" % first)

# the map: the Alliance holds the stables, the Horde is taking the mine
ex('MAP = 1461; POIS = { [10] = { name = "Stables", textureIndex = 38 }, [11] = { name = "Gold Mine", textureIndex = 19 }, [12] = { name = "Somewhere", textureIndex = 5 } }; fire("AREA_POIS_UPDATED")')
check(round(icon(1) * 100) == 38 and round(icon(2) * 100) == 19 and round(icon(3) * 100) == 26,
      "the map's pins change: the stables blue, the mine half red, the rest as they are (%s)" % [icon(i) for i in range(1, 4)])
# its name and who holds it, on the mouse
ex('GT = {}; local o = GameTooltip.AddLine; GameTooltip.AddLine = function(self, s) GT[#GT + 1] = s end; local n = WatchXABCalls.nodes[2]; n:GetScript("OnEnter")(n); GameTooltip.AddLine = o')
tip = [ev('GT[1]'), ev('GT[2]')]
check(tip == ["Gold Mine", "The Horde is taking it"], "the mouse on one: its name and who holds it (%s)" % tip)
# in a fight too: only pictures
ex('COMBAT = true; INFIGHT = true; POIS[10] = { name = "Stables", textureIndex = 40 }; fire("AREA_POIS_UPDATED")')
check(round(icon(1) * 100) == 40, "in a fight too (only pictures)")
ex('COMBAT = false; INFIGHT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.2)')
# a number not of that base: its grey
ex('POIS[10] = { name = "Stables", textureIndex = 3 }; fire("AREA_POIS_UPDATED")')
check(round(icon(1) * 100) == 36, "a number not of that base: its grey one")

# no C_Minimap's way: worked out from the sheet (14 to a row, 18 each, 256 x 512)
ex('C_Minimap.GetPOITextureCoords = nil; NS.BG.PaintNodes()')
tc = [round(float(v), 6) for v in str(ev('table.concat(WatchXABCalls.nodes[2].icon.__tc4, ",")')).split(",")]
check(tc == [round(v, 6) for v in [5 * 18 / 256, 6 * 18 / 256, 1 * 18 / 512, 2 * 18 / 512]],
      "without the game's way: its place in the sheet worked out (the mine half red, 19: %s)" % tc)

# Unlock bars: the icons don't take the mouse (the whole bar drags)
ex('NS.StartMove(); tick(0.3, 0.1)')
check(all(not ev('WatchXABCalls.nodes[%d]:IsMouseEnabled()' % i) for i in range(1, 6)), "Unlock bars: the icons let the bar drag")
ex('NS.StopMove(); tick(0.3, 0.1)')
check(all(ev('WatchXABCalls.nodes[%d]:IsMouseEnabled()' % i) for i in range(1, 6)), "…locked again: their names on the mouse")

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read()
v = news[news.find('"2.52.18"'):]
v = v[:v.find('{ v = "', 20)]
check("Arathi Basin call-outs: icons" in v, "What's new 2.52.18")
check("icon from the map" in " ".join(open(ROOT + "README.md", encoding="utf-8").read().split()), "README")

errs = errors(ev)
check(not errs, "no errors (%s)" % errs[:3])
if fails:
    print("\n%d FAILED" % len(fails))
    raise SystemExit(1)
print("\nall Arathi Basin icon checks passed")
