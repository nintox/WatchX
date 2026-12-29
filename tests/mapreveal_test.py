# The whole map: the parts of a zone you haven't explored drawn on the game's exploration pin, from the game's own
# data (Data/WorldMap.lua), a little darker if you like; the flight masters of your side on the world map, grey where
# you haven't found them (learnt when a flight master's map opens).
import sys
from harness import load, errors

STUBS = r'''
methods.SetTexCoord = function(self, a, b, c, d) self.__tc = { a, b, c, d } end
methods.SetDesaturated = function(self, v) self.__desat = v end
MAPID, ART = 1434, 9999
EXPLORED = {}
C_Map.GetMapArtID = function(m) if m == MAPID then return ART end end
C_MapExplorationInfo = { GetExploredMapTextures = function(m)
    local t = {} for _, e in ipairs(EXPLORED) do t[#t + 1] = { offsetX = e[1], offsetY = e[2] } end return t end }
PIN = CreateFrame("Frame")
PIN.GetMap = function() return { GetMapID = function() return MAPID end } end
FACTION = "Alliance"
UnitFactionGroup = function(u) return FACTION end
-- the map pins (HereBeDragons-Pins): what WatchX puts on the map
ADDED = {}
local P = { AddWorldMapIconWorld = function(self, ref, f, inst, x, y) ADDED[#ADDED + 1] = { f = f, inst = inst, x = x, y = y } return true end,
    RemoveAllWorldMapIcons = function(self, ref) ADDED = {} end }
local ls = LibStub
LibStub = setmetatable({}, { __call = function(self, name, silent) if name == "HereBeDragons-Pins-2.0" then return P end
    if ls then return ls(name, silent) end end })
-- a flight master's map: the game's word on each of its nodes
TAXI = {}
GetTaxiMapID = function() return 1415 end
C_TaxiMap = { GetAllTaxiNodes = function(m) return TAXI end }
Enum = Enum or {}
Enum.FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 }
'''
lua, ex, ev = load(extra_stubs=STUBS)
fails = 0
def check(cond, msg):
    global fails
    print(("PASS " if cond else "FAIL ") + msg)
    if not cond: fails += 1

check(ev('type(NS.MAP_OVERLAYS) == "table" and NS.MAP_OVERLAYS[1244] ~= nil'), "the game's map data loaded (Data/WorldMap.lua)")
check(ev('#NS.TAXI_NODES') > 60, "…and its flight masters (%s)" % ev('#NS.TAXI_NODES'))

# two parts: one 300 x 100 (two tiles, the second 44 wide in a 64-wide file), one 100 x 100
ex('NS.MAP_OVERLAYS[9999] = "300:100:10:20:11,12 100:100:500:400:13"')
check(ev('NS.MapReveal.Draw(PIN)') == 3, "nothing explored: every part drawn (3 tiles)")
T = 'PIN.wxReveal'
check(ev(T + '[1]:GetTexture()') == 11 and ev(T + '[1]:GetWidth()') == 256 and ev(T + '[1]:GetHeight()') == 100,
      "…the first tile: its file, 256 wide, 100 tall")
check(ev('(select(4, %s[1]:GetPoint()))' % T) == 10 and ev('(select(5, %s[1]:GetPoint()))' % T) == -20, "…where the game puts it (10, -20)")
check(ev('%s[1].__tc[4]' % T) == 100 / 128, "…its height of a 128 file")
check(ev(T + '[2]:GetTexture()') == 12 and ev(T + '[2]:GetWidth()') == 44 and ev('%s[2].__tc[2]' % T) == 44 / 64
      and ev('(select(4, %s[2]:GetPoint()))' % T) == 266, "…the second: 44 wide, of a 64 file, 256 to the right")
check(abs(ev('(select(1, %s[1]:GetVertexColor()))' % T) - 0.72) < 0.01, "…a little darker (as it starts)")
ex('EXPLORED = { { 500, 400 } }')
check(ev('NS.MapReveal.Draw(PIN)') == 2 and not ev(T + '[3]:IsShown()'), "one part explored: the game draws that one, WatchX the rest")
ex('PIN.RefreshOverlays = function() end; WorldMapFrame.EnumeratePinsByTemplate = function() return pairs({ [PIN] = true }) end')
ex('NS.MapReveal.SetDim(false)')
check(ev('(select(1, %s[1]:GetVertexColor()))' % T) == 1, "Like the rest: not darker")
ex('NS.MapReveal.SetDim(true)')
check(ev('NS.MapReveal.Dim()') and abs(ev('(select(1, %s[1]:GetVertexColor()))' % T) - 0.72) < 0.01, "a little darker again")
ex('NS.MapReveal.Set(false)')
check(ev('NS.MapReveal.Draw(PIN)') == 0 and not ev(T + '[1]:IsShown()'), "switched off: none")
ex('NS.MapReveal.Set(true)')
ex('ART = 1'); check(ev('NS.MapReveal.Draw(PIN)') == 0, "a map with no data: none, no error")
ex('ART = 9999')

# the flight masters: Alliance's and both sides'
n = ev('NS.MapReveal.Pins()')
ally = ev('(function() local n = 0 for _, t in ipairs(NS.TAXI_NODES) do if t[5] ~= "H" then n = n + 1 end end return n end)()')
check(n == ally and n > 30, "Alliance: its flight masters and the shared ones on the map (%s of %s)" % (n, ev('#NS.TAXI_NODES')))
check(not ev('ADDED[1].f.tex.__desat'), "…before any flight master's map: none grey (not known yet)")
# Stormwind (2) and Sentinel Hill (4) known, Lakeshire (5) not: on Eastern Kingdoms
ex('TAXI = { { nodeID = 2, state = 0 }, { nodeID = 4, state = 1 }, { nodeID = 5, state = 2 } }; NS.MapReveal.Learn()')
def pin(id): return 'NS.MapReveal.PinOf(%d)' % id
ex('function NS.MapReveal.PinOf(id) for _, a in ipairs(ADDED) do if a.f.node[1] == id then return a.f end end end')
check(not ev(pin(2) + '.tex.__desat') and not ev(pin(4) + '.tex.__desat'), "a flight master's map: the ones you know as they are")
check(ev(pin(5) + '.tex.__desat') is True, "…one you haven't found: grey")
check(not ev(pin(26) + '.tex.__desat'), "…Kalimdor's (its map not seen yet): not grey")
check(ev('NS.db.taxiKnown[NS.CharKey()].nodes[2]') is True and ev('NS.db.taxiKnown[NS.CharKey()].cont[0]') is True,
      "…kept for this character")
ex('NS.MapReveal.SetTaxi(false)')
check(ev('#ADDED') == 0, "switched off: none on the map")
ex('NS.MapReveal.SetTaxi(true); FACTION = "Horde"; NS.MapReveal.Pins()')
check(ev('(function() for _, a in ipairs(ADDED) do if a.f.node[5] == "A" then return false end end return true end)()'),
      "Horde: no Alliance flight masters")

src = open(__import__("os").path.join(__import__("os").path.dirname(__file__), "..", "UI.lua"), encoding="utf-8").read()
check('"The whole map"' in src and '"Flight masters on the map"' in src, "Settings > WatchX: The whole map, Flight masters on the map")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
sys.exit(1 if fails else 0)
