# Nameplates in a battleground: the game hides enemies' class there, so the class icon comes the Enemies list's way
# (ns.ClassOf: the other ways to ask, then the scoreboard by name). Healers from the scoreboard: a healing class
# whose healing is twice its damage (2000 or more) gets the green +, one whose damage is three times its healing
# loses it. In a battleground the scoreboard is asked for every 20 seconds. /wx plates check says what the game hides.
import re
import sys
from harness import load, errors, ROOT

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

lua, ex, ev = load(r'''
ENEMY = { nameplate1 = { "Srbin", "Kosmet", "WARRIOR" }, nameplate2 = { "Holy", "Moly", "PRIEST" }, nameplate3 = { "Shadow", "Pal", "PRIEST" } }
SECRET = SECRET or setmetatable({}, { __mode = "k" })
function issecretvalue(v) return v ~= nil and SECRET[v] == true end
HIDDEN = true
local oN, oC, oE, oP, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitGUID
UnitName = function(u) if u == "target" then u = TARGET end if ENEMY[u] then return ENEMY[u][1], ENEMY[u][2] end return oN(u) end
UnitClass = function(u)
  if u == "target" then u = TARGET end
  if ENEMY[u] then
    if HIDDEN then local s1, s2 = {}, {}; SECRET[s1] = true; SECRET[s2] = true; return s1, s2 end
    return ENEMY[u][3], ENEMY[u][3]
  end
  return oC(u)
end
UnitGUID = function(u) if u == "target" then u = TARGET end if ENEMY[u] then local g = {}; SECRET[g] = true; return g end return oG and oG(u) end
UnitExists = function(u) if u == "target" then u = TARGET end return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) if u == "target" then u = TARGET end return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, b) if b == "target" then b = TARGET end return ENEMY[b] ~= nil end
UnitIsEnemy = function(a, b) if b == "target" then b = TARGET end return ENEMY[b] ~= nil end
UnitLevel = function(u) return 60 end
UnitIsDead = function(u) return false end
INSIDE = "pvp"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
ASKED = 0
RequestBattlefieldScoreData = function() ASKED = ASKED + 1 end
SCORES = {}
GetNumBattlefieldScores = function() return #SCORES end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SCORES[i] end
PLATES = {}
C_NamePlate.GetNamePlateForUnit = function(u)
  if u == "target" then u = TARGET end
  if ENEMY[u] then PLATES[u] = PLATES[u] or CreateFrame("Frame", nil, UIParent); return PLATES[u] end
end
''')
ex(r'''
NS.db.nearby = true; NS.db.nearbyNoBG = false; NS.db.plateIcons = true
PF = {}
local rgb = NS.PlateLayout.ClassRGB
NS.PlateLayout.ClassRGB = function(c, ...) LASTCLS = c; return rgb(c, ...) end
local pe = NS.PaintPlateExtras
NS.PaintPlateExtras = function(f, u, ...) PF[u] = { f = f, cls = LASTCLS }; return pe(f, u, ...) end
PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = tostring(m) end
function SAID() local t = table.concat(PRINTS, " "); PRINTS = {} return t end
fire("PLAYER_ENTERING_WORLD")
''')
def icon(u): return bool(ev('PF["%s"] ~= nil and PF["%s"].f:IsShown()' % (u, u)))
def cls(u): return ev('PF["%s"] and PF["%s"].cls' % (u, u))
def heal(u): return bool(ev('PF["%s"] ~= nil and PF["%s"].f.heal:IsShown()' % (u, u)))

# in a battleground the game hides their class: no icon yet, the scoreboard asked for
ex('for u in pairs(ENEMY) do fire("NAME_PLATE_UNIT_ADDED", u) end; tick(0.1)')
check(not icon("nameplate1") and not icon("nameplate2"), "the game hides their class: no icon yet")
check(ev('ASKED') >= 1, "…the scoreboard asked for (%s)" % ev('ASKED'))
# the scoreboard comes: their classes and who heals, the icons at once
ex(r'''SCORES = {
  { name = "Srbin-Kosmet", classToken = "WARRIOR", damageDone = 9000, healingDone = 300 },
  { name = "Holy-Moly", classToken = "PRIEST", damageDone = 800, healingDone = 12000 },
  { name = "Shadow-Pal", classToken = "PRIEST", damageDone = 15000, healingDone = 1000 } }
fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.1)''')
check(icon("nameplate1") and cls("nameplate1") == "WARRIOR", "the scoreboard: the warrior's class icon on his plate (%s)" % cls("nameplate1"))
check(icon("nameplate2") and cls("nameplate2") == "PRIEST" and heal("nameplate2"), "…the priest who heals: her icon and the green +")
check(icon("nameplate3") and not heal("nameplate3"), "…the shadow priest (damage, little healing): no +")
check(not heal("nameplate1"), "…the warrior: no + (not a healing class)")
check(ev('(NS.Role("Holy-Moly"))') == "healer", "…kept as a healer (%s)" % ev('select(2, NS.Role("Holy-Moly"))'))
# a little healing early on: not yet
ex('SCORES[3] = { name = "Shadow-Pal", classToken = "PRIEST", damageDone = 200, healingDone = 1500 }; fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.1)')
check(not heal("nameplate3"), "a little healing (under 2000): not a healer yet")
# she goes to damage: the + gone
ex('SCORES[2] = { name = "Holy-Moly", classToken = "PRIEST", damageDone = 21000, healingDone = 5000 }; fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.1)')
check(not heal("nameplate2") and ev('(NS.Role("Holy-Moly"))') == "dps", "the healer turns to damage (3 times her healing): the + gone")

# damage and healing hidden till the game ends: the scoreboard's talent spec, or the healer's role queued as, from
# the start (a spec named after the class says nothing)
ex(r'''function H() local v = {}; SECRET[v] = true; return v end
SCORES[3] = { name = "Shadow-Pal", classToken = "PRIEST", className = "Priest", damageDone = H(), healingDone = H(), talentSpec = "Holy" }
fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.1)''')
check(heal("nameplate3"), "healing hidden, a Holy spec on the scoreboard: the green + at once")
ex('SCORES[3].talentSpec = "Shadow"; fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.1)')
check(not heal("nameplate3") and ev('(NS.Role("Shadow-Pal"))') == "dps", "…a Shadow spec: the + gone")
ex('SCORES[2] = { name = "Holy-Moly", classToken = "PRIEST", className = "Priest", damageDone = H(), healingDone = H(), talentSpec = "Priest", roleAssigned = 4 }; fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.1)')
check(heal("nameplate2"), "the healer's role she queued as (a spec named after the class says nothing): the +")
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("bg check")')
said = str(ev('PRINTS[#PRINTS] or ""'))
check("of the scoreboard's 3 players, the game tells the talent spec of 1, the role of 1 and the healing of 1" in said,
      "/wx bg check: what the scoreboard tells of who heals (%s)" % said)

# the game's older scoreboard (no C_PvP): damage and healing right after the class, in either order of the client
ex(r'''C_PvP.GetScoreInfo = nil
OLD = {
  { "Holy-Moly", 1, 2, 0, 100, 1, "Human", "Priest", "PRIEST", 600, 14000 },          -- (the newer order)
  { "Shadow-Pal", 1, 2, 0, 100, 1, 5, "Human", "Priest", "PRIEST", 300, 9000 },       -- (with a rank before the race)
}
GetNumBattlefieldScores = function() return #OLD end
GetBattlefieldScore = function(i) return unpack(OLD[i]) end
fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.1)''')
check(heal("nameplate2") and heal("nameplate3"), "the older scoreboard, either order: healers from it")

# asked for every 20 seconds in a battleground; outside one: never
ex('ASKED = 0; tick(41, 1)')
check(ev('ASKED') == 2, "in a battleground: the scoreboard asked for every 20 seconds (%s in 41 s)" % ev('ASKED'))
ex('INSIDE = "none"; fire("PLAYER_ENTERING_WORLD"); ASKED = 0; tick(41, 1)')
check(ev('ASKED') == 0, "out in the world: not asked for")
ex('INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD")')

# /wx plates check on your target
ex('TARGET = "nameplate1"; SCORES = { { name = "Srbin-Kosmet", classToken = "WARRIOR", damageDone = 9000, healingDone = 300 } }; C_PvP.GetScoreInfo = function(i) return SCORES[i] end; GetNumBattlefieldScores = function() return #SCORES end; fire("UPDATE_BATTLEFIELD_SCORE"); SAID(); SlashCmdList.WATCHX("plates check")')
said = ev('SAID()')
check("The game hides their class, and WatchX has it from the scoreboard (WARRIOR)." in said and "doesn't know them as a healer yet" in said,
      "/wx plates check: the class hidden, from the scoreboard; not a healer (%s)" % said)
ex('HIDDEN = false; SlashCmdList.WATCHX("plates check")')
check("The game tells their class (WARRIOR)." in ev('SAID()'), "…the game tells it: says so")
ex('TARGET = nil; SlashCmdList.WATCHX("plates check")')
check("Target an enemy player" in ev('SAID()'), "…no target: how to use it")

check("plates check" in open(ROOT + "WatchX.lua", encoding="utf-8").read(), "in /wx commands")
check("/wx plates check|r says what the game hides" in open(ROOT + "SetupGuide.lua", encoding="utf-8").read(), "the setup guide says so")
check("class comes from the scoreboard when the game hides it" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.15"')[0]
check('v = "2.52.16"' in news and '"Nameplates in battlegrounds"' in news, "What's new under 2.52.16")
check(tuple(int(x) for x in re.search(r"## Version: (\S+)", open(ROOT + "WatchX.toc", encoding="utf-8").read()).group(1).split(".")) >= (2, 52, 16), "the TOC says 2.52.16 or later")

errs = errors(ev)
check(not errs, "no errors " + str(errs[:2]))
print("battleground nameplates:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
