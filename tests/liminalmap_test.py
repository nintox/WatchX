# Liminal Passage: the one you asked, in your group – Map on their row (where Ask was): the world map opened to their
# zone, a green ring with their name on their spot for a few seconds (then gone). Their spot not given: their zone;
# not even their map: the town's you're going to. Not in a fight. /wx liminal map: the same.
import sys
from harness import load, errors

STUBS = r'''
WHOS, WHOQ, WHISPERS, ACCEPTED, LEFT = {}, {}, {}, 0, 0
C_FriendList = C_FriendList or {}
C_FriendList.SendWho = function(q) WHOQ[#WHOQ + 1] = q end
C_FriendList.SetWhoToUi = function(v) WHOTOUI = v end
C_FriendList.GetNumWhoResults = function() return #WHOS, #WHOS end
C_FriendList.GetWhoInfo = function(i) return WHOS[i] end
C_ChatInfo.SendChatMessage = function(t, chan, _, to) WHISPERS[#WHISPERS + 1] = chan .. ">" .. tostring(to) .. ":" .. t end
function AcceptGroup() ACCEPTED = ACCEPTED + 1 end
C_PartyInfo = C_PartyInfo or {}
C_PartyInfo.LeaveParty = function() LEFT = LEFT + 1 end
RESTING = true
function IsResting() return RESTING end
PARTY = {}

MAPS = { party1 = 1446 }
POS = { x = 0.52, y = 0.31 }
C_Map.GetBestMapForUnit = function(u) return MAPS[u] end
C_Map.GetPlayerMapPosition = function(m, u) if POS and MAPS[u] == m then return { x = POS.x, y = POS.y, GetXY = function(s) return s.x, s.y end } end end
C_Map.GetMapInfo = function(m) return { name = ({ [1446] = "Tanaris", [1413] = "The Barrens" })[m] or ("Map " .. m) } end
WorldMapFrame = CreateFrame("Frame", "WorldMapFrame", UIParent); WorldMapFrame:Hide()
function WorldMapFrame:SetMapID(m) self.map = m end
OPENED = 0
function OpenWorldMap(m) OPENED = OPENED + 1; WorldMapFrame:Show(); if m then WorldMapFrame:SetMapID(m) end end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
PINS = {}
local P = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
HAVE_HBD = P ~= nil
if P then
  P.AddWorldMapIconMap = function(self, ref, f, m, x, y) if ref == "WatchX-liminal" then PINS[1] = { m = m, x = x, y = y, f = f } end return true end
  P.RemoveWorldMapIcon = function(self, ref, f) if ref == "WatchX-liminal" then PINS[1] = nil end end
end
local oE, oN = UnitExists, UnitName
UnitExists = function(u) if PARTY[u] then return true end return oE(u) end
UnitName = function(u) if PARTY[u] then return PARTY[u] end return oN(u) end
SCROLL = { id = 990001, name = "Scroll of Liminal Passage", count = 3, icon = 777 }
NS.PortScroll = function() return SCROLL end
L = NS.Liminal
function rowOf(name)
  for _, f in ipairs(FRAMES) do
    if f.e and f.e.name == name and f.map then return f end
  end
end
function click(b) b:GetScript("OnClick")(b, "LeftButton") end
''')
check(ev('HAVE_HBD'), "HereBeDragons is there (the ring is its pin)")

# you asked Anna (found in Gadgetzan), she's in your group
ex('''NS.db.liminalDest = "Gadgetzan"; L.Open()
L.found = { { name = "Anna", lvl = 60, cls = "MAGE", area = "Gadgetzan", inTown = true }, { name = "Bram", lvl = 50, cls = "WARRIOR", area = "Gadgetzan", inTown = true } }
L.asked["anna"] = { at = time(), name = "Anna" }
PARTY = { party1 = "Anna" }; fire("GROUP_ROSTER_UPDATE"); L.Paint()''')
check(ev('L.target and L.target.unit') == "party1", "Anna in your group: the one to go to")
check(ev('rowOf("Anna") ~= nil and rowOf("Anna").map:IsShown() and not rowOf("Anna").ask:IsShown()'), "her row: Map (where Ask was)")
check(ev('not rowOf("Bram").map:IsShown() and rowOf("Bram").ask:IsShown()'), "…another's row: Ask, no Map")

# Map: the world map opened to her zone, the ring on her spot with her name
ex('click(rowOf("Anna").map)')
check(ev('OPENED') == 1 and ev('WorldMapFrame:IsShown()') and ev('WorldMapFrame.map') == 1446, "Map: the world map opened, to her zone (Tanaris)")
check(ev('PINS[1] ~= nil') and ev('PINS[1].m') == 1446 and abs(ev('PINS[1].x') - 0.52) < 1e-6 and abs(ev('PINS[1].y') - 0.31) < 1e-6,
      "…a ring on her spot")
check(ev('PINS[1] and PINS[1].f.label:GetText()') == "Anna" and ev('PINS[1].f.ag and PINS[1].f.ag:IsPlaying()'), "…her name under it, pulsing")
check("Tanaris" in str(ev('WatchXLiminal.foot:GetText()')) and "ring" in str(ev('WatchXLiminal.foot:GetText()')), "…the window says so: " + str(ev('WatchXLiminal.foot:GetText()')))
ex('tick(13, 0.5)')
check(ev('PINS[1]') is None and not ev('L.MapShown()'), "a few seconds after: the ring gone")

# the map open already: not opened again, turned to her zone
ex('WorldMapFrame:SetMapID(1413); click(rowOf("Anna").map)')
check(ev('OPENED') == 1 and ev('WorldMapFrame.map') == 1446 and ev('PINS[1] ~= nil'), "the map open already: turned to her zone, the ring")

# her spot not given (another continent, an instance): her zone, no ring
ex('POS = nil; click(rowOf("Anna").map)')
check(ev('PINS[1]') is None and ev('WorldMapFrame.map') == 1446 and "somewhere in Tanaris" in str(ev('WatchXLiminal.foot:GetText()')),
      "her spot not given: her zone, no ring – " + str(ev('WatchXLiminal.foot:GetText()')))

# no map for her at all: the town's you're going to (Gadgetzan: Tanaris)
ex('MAPS.party1 = nil; NS.GuildMap.Who.ZoneMap = function(z) if z == "Tanaris" then return 1446 end end; WorldMapFrame:SetMapID(1413); click(rowOf("Anna").map)')
check(ev('WorldMapFrame.map') == 1446, "her map not given: the town's zone you're going to")
ex('MAPS.party1 = 1446; POS = { x = 0.52, y = 0.31 }')

# in a fight: nothing opened – after it
ex('WorldMapFrame:Hide(); COMBAT = true; click(rowOf("Anna").map); COMBAT = false')
check(ev('OPENED') == 1 and not ev('WorldMapFrame:IsShown()') and "after the fight" in str(ev('WatchXLiminal.foot:GetText()')), "in a fight: not opened – after it")

# /wx liminal map: the same
ex('CHATLINES = {}; L.Command("map")')
check(ev('OPENED') == 2 and ev('PINS[1] ~= nil'), "/wx liminal map: the same")
ex('PARTY = {}; fire("GROUP_ROSTER_UPDATE"); CHATLINES = {}; L.Command("map")')
check(ev('(function() for _, l in ipairs(CHATLINES) do if tostring(l):find("nobody you asked", 1, true) then return true end end end)()'), "…nobody in your group: says so")
check(ev('not rowOf("Anna").map:IsShown()'), "…out of the group: no Map on her row")

# What's new, README
ui = open("../UI.lua", encoding="utf-8").read()
check("Liminal Passage: where they are" in ui, "What's new")
check("liminal map" in open("../README.md", encoding="utf-8").read(), "README")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("liminal map:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
