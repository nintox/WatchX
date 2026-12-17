# Darkspear Islands call-outs, and pings with every call-out. Darkspear Islands: a row for each of its four bases
# (Shipwreck Cove, Abandoned Tower, Camp, Ruins) with 1, 2-3, BIG and SAFE, each with its short name and its icon as the
# game's map has it (none until the map has one), and a row for the flag in the middle (pick up, help our carrier, kill
# theirs). Only there (or /wx bg, or unlocked); its own switch, the setup guide, Unlock. Pings: the game's /ping in the
# same macro as the line, never at the mouse (the button is no place in the world): a warning on you with an INC, the
# enemy carrier (arena1/arena2, else an enemy target) with a call about them, yours with help. A switch for them too.
import sys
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
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def shown(n): return bool(ev('%s ~= nil and %s:IsShown()' % (n, n)))
MACROS = '''(function(bar) local t = {} for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == bar then
    t[#t + 1] = b:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "=" .. tostring(b:GetAttribute("macrotext1")) end end
    return table.concat(t, "#") end)(BAR)'''
def macros(bar): return ev(MACROS.replace("BAR", bar)).split("#")

ex('fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
check(not shown("WatchXDICalls"), "out in the world: no Darkspear Islands bar")

# Darkspear Islands
ex('INST = { "Darkspear Islands", "pvp", 0, "", 15, 0, false, 2900 }; MAP = 2900; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(ev('NS.BG.Kind()') == "di", "Darkspear Islands known as its own battleground (%s)" % ev('NS.BG.Kind()'))
check(shown("WatchXDICalls") and not shown("WatchXABCalls") and not shown("WatchXWSGCalls"), "Darkspear Islands: its call-outs only")
ex('INST = { "Dunkelspeerinseln", "pvp", 0, "", 15, 0, false, 2997 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(ev('NS.BG.Kind()') == "di" and shown("WatchXDICalls"), "…known by its map's number too, in a game in another language (%s)" % ev('NS.BG.Kind()'))
rows = [ev('WatchXDICalls.nodes[%d].node' % i) for i in range(1, 5)]
names = [ev('WatchXDICalls.nodes[%d].name:GetText()' % i) for i in range(1, 5)]
check(rows == ["Shipwreck Cove", "Abandoned Tower", "Camp", "Ruins"] and names == ["Cove", "Tower", "Camp", "Ruins"],
      "a row for each base, its short name on the bar (%s / %s)" % (rows, names))
m = macros("WatchXDICalls")
check(len(m) == 19, "4 calls for each base and 3 for the flag (%d)" % len(m))
check("BIG=/i BIG INC Abandoned Tower\n/ping [@player] warning" in m and "1=/i 1 INC Shipwreck Cove\n/ping [@player] warning" in m
      and "2-3=/i 2-3 INC Camp\n/ping [@player] warning" in m,
      "an INC: its line to battleground chat, then a warning ping on you (%s)" % m[:3])
check("SAFE=/i Ruins SAFE" in m, "SAFE: its line, no ping")
check("Pick up=/i Pick up the flag!" in m, "the flag: pick up, no ping")
check("Help FC=/i Help our flag carrier!\n/ping [@arena1,help,exists] assist; [@arena2,help,exists] assist" in m,
      "…help our carrier: pings yours")
check("Kill EFC=/i Kill their flag carrier!\n/ping [@arena1,harm,exists] attack; [@arena2,harm,exists] attack; [@target,harm,exists] attack" in m,
      "…kill theirs: pings their carrier, else an enemy you target")
allm = [ev('tostring(b:GetAttribute("macrotext1"))'.replace('b:', 'NS.BG.buttons[%d]:' % i)) for i in range(1, int(ev('#NS.BG.buttons')) + 1)]
check(all(("/ping" not in x) or ("[@" in x.split("/ping", 1)[1]) for x in allm),
      "no ping without a unit (a ping at the mouse would land on the button, nowhere in the world)")
check(ev('NS.BG.wantWin') == True, "the win timer there too (a game of points)")

# the map's icons: by name, as the map has it, none before
check(all(not ev('WatchXDICalls.nodes[%d].icon:IsShown()' % i) for i in range(1, 5)), "no pins on the map yet: no icons, the short names")
ex('POIS = { [1] = { name = "Camp", textureIndex = 26, description = "Horde Controlled" }, [2] = { name = "Ruins", atlasName = "dicamp-horde" }, [3] = { name = "Somewhere" } }; fire("AREA_POIS_UPDATED")')
check(ev('WatchXDICalls.nodes[3].icon:IsShown()') and abs(float(ev('WatchXDICalls.nodes[3].icon.__tc4[1]')) - 0.26) < 1e-6
      and ev('WatchXDICalls.nodes[3].icon:GetTexture()') == "Interface\\Minimap\\POIIcons",
      "a pin by its name: its icon from the map's sheet, new as the map's pins change")
check(ev('WatchXDICalls.nodes[4].icon:IsShown()') and ev('WatchXDICalls.nodes[4].icon:GetAtlas()') == "dicamp-horde", "…or the map's own picture for it")
check(not ev('WatchXDICalls.nodes[1].icon:IsShown()'), "…one the map hasn't: still none")
ex('GT = {}; local o = GameTooltip.AddLine; GameTooltip.AddLine = function(self, s) GT[#GT + 1] = s end; local n = WatchXDICalls.nodes[3]; n:GetScript("OnEnter")(n); GameTooltip.AddLine = o')
check(ev('GT[1]') == "Camp" and ev('GT[2]') == "Horde Controlled", "the mouse on a base: its full name and who holds it, as the map says")
ex('POIS = {}; fire("AREA_POIS_UPDATED")')
check(not ev('WatchXDICalls.nodes[3].icon:IsShown()'), "the pin gone: the icon too")

# a call's tooltip says it pings
ex('GT = {}; local o = GameTooltip.AddLine; GameTooltip.AddLine = function(self, s) GT[#GT + 1] = s end; for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == WatchXDICalls then b:GetScript("OnEnter")(b) break end end; GameTooltip.AddLine = o')
check(ev('GT[2]') == "1 INC Shipwreck Cove" and ev('GT[3]') == "Pings a warning on you too", "a call's tooltip: its line, and that it pings (%s)" % ev('GT[3]'))

# /wx bg check there: which bases the map has by name
ex('PRINTS = {}; local oP = NS.Print; NS.Print = function(s) PRINTS[#PRINTS + 1] = s end; POIS = { [1] = { name = "Camp", textureIndex = 26 }, [2] = { name = "Old Pier" } }; SlashCmdList.WATCHX("bg check"); NS.Print = oP')
pr = " ".join(str(v) for v in ev('PRINTS').values())
check("1 of its 4 bases" in pr and "map 2997" in pr and "Old Pier" in pr, "/wx bg check: the bases the map has, and its pins when one's missing (%s)" % pr[:140])

# pings off: just the lines
ex('NS.db.bgPing = false; NS.BG.Refresh()')
m = macros("WatchXDICalls")
check(all("/ping" not in x for x in m) and "BIG=/i BIG INC Abandoned Tower" in m, "pings off: the lines only")
ex('GT = {}; local o = GameTooltip.AddLine; GameTooltip.AddLine = function(self, s) GT[#GT + 1] = s end; for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == WatchXDICalls then b:GetScript("OnEnter")(b) break end end; GameTooltip.AddLine = o')
check(ev('GT[3]') is None, "…no ping in the tooltip either")
ex('NS.db.bgPing = nil; NS.BG.Refresh()')
# in a fight: left as it was, put right after
ex('local oIC = InCombatLockdown; InCombatLockdown = function() return true end; NS.db.bgPing = false; NS.BG.Refresh(); InCombatLockdown = oIC')
check(any("/ping" in x for x in macros("WatchXDICalls")), "switched in a fight: the macros as they were (secure buttons)")
ex('fire("PLAYER_REGEN_ENABLED"); tick(0.2)')
check(all("/ping" not in x for x in macros("WatchXDICalls")), "…after it: put right")
ex('NS.db.bgPing = nil; NS.BG.Refresh()')

# its switch
ex('NS.db.bgDiCalls = false; NS.BG.Refresh()')
check(not shown("WatchXDICalls"), "Darkspear Islands call-outs off: gone")
ex('NS.db.bgDiCalls = nil; NS.BG.Refresh()')
check(shown("WatchXDICalls"), "…on: back")

# Warsong Gulch: the enemy carrier pinged with a call about them
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(not shown("WatchXDICalls"), "Warsong Gulch: no Darkspear Islands bar")
w = macros("WatchXWSGCalls")
efc = "\n/ping [@arena1,harm,exists] attack; [@arena2,harm,exists] attack; [@target,harm,exists] attack"
check(any(x.startswith("Flag room=/i EFC in ") and x.endswith(efc) for x in w) and ("Midfield=/i EFC midfield" + efc) in w
      and ("EFC low=/i EFC is low, kill!" + efc) in w, "Warsong Gulch: where the EFC is, midfield and EFC low ping them")
check("Cap now=/i Cap now!" in w and "Pick up=/i Pick up the flag!" in w, "…cap now and pick up: no ping")
# Arathi Basin: an INC pings you, SAFE doesn't
ex('INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
a = macros("WatchXABCalls")
check("BIG=/i BIG INC Stables\n/ping [@player] warning" in a and "SAFE=/i Farm SAFE" in a, "Arathi Basin: an INC pings a warning on you, SAFE doesn't")
# outside: empty macros, a click says what it would send
ex('INST = { "Orgrimmar", "none", 0, "", 0, 0, false, 1 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(all(ev('NS.BG.buttons[%d]:GetAttribute("macrotext1")' % i) == "" for i in range(1, int(ev('#NS.BG.buttons')) + 1)),
      "out of a battleground: no line or ping in any macro")
ex('SlashCmdList.WATCHX("bg"); tick(0.3)')
check(shown("WatchXBGCalls") and shown("WatchXABCalls") and not shown("WatchXDICalls"), "/wx bg outside: the shared bar, Arathi Basin's in it")
ex('tick(31)')
ex('NS.db.bgAbCalls = false; NS.db.bgWsgCalls = false; NS.StartMove(); tick(0.2)')
check(shown("WatchXBGCalls") and shown("WatchXDICalls"), "Unlock bars with only Darkspear Islands' on: its layout in the bar to move")
ex('NS.StopMove(); NS.db.bgAbCalls = nil; NS.db.bgWsgCalls = nil; tick(0.2)')
check(not shown("WatchXBGCalls"), "locked: gone again outside")

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('check("Darkspear Islands call-outs"' in ui and 'check("Ping with the call-outs"' in ui, "a switch for each in Settings > Battlegrounds")
check('"WatchXBGCalls", "WatchXBGWin",' in ui and 'WatchXBGCalls = { "Battleground call-outs", "bg"' in ui and "WatchXDICalls" not in ui,
      "in Unlock: the shared bar snaps with the others, one line for it")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("Darkspear Islands call-outs"' in sg and 'Tick("Ping with the call-outs"' in sg, "…and in the setup guide")
wn = open(ROOT + "WhatsNew.lua", encoding="utf-8").read()
check('"Darkspear Islands call-outs"' in wn and '"Pings with the call-outs"' in wn, "in What's new")

e = errors(ev)
check(e == [], "no Lua errors (%s)" % e[:2])
print("Darkspear Islands call-outs and pings: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
