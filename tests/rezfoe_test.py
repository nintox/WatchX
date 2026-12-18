# The enemies' resurrection wave: the game says only yours, so WatchX learns theirs from the enemy team's list. One of
# them seen dead, then alive again at full health within 30 seconds: their graveyard's wave came in between. Each of
# the wave's 30 seconds gets a weight (older sightings 70%), the seconds most agree on are theirs: grey after one,
# sure (red) when two agree within 5 seconds. A sighting over 29 seconds says nothing; one at low health (a player's
# resurrection) neither. Another graveyard takes over with the newest sightings. A small number in the rez icon's
# corner, and the enemy list's "back at the wave" uses it.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, ROGUE = { r = 1, g = 0.96, b = 0.41 }, MAGE = { r = 0.41, g = 0.8, b = 0.94 },
  PRIEST = { r = 1, g = 1, b = 1 }, DRUID = { r = 1, g = 0.49, b = 0.04 }, HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
  WARLOCK = { r = 0.58, g = 0.51, b = 0.79 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, SHAMAN = { r = 0, g = 0.44, b = 0.87 } }
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
SCORES = {}
GetNumBattlefieldScores = function() return #SCORES end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SCORES[i] end
ASKED = 0
RequestBattlefieldScoreData = function() ASKED = ASKED + 1 end
U = {}
local oN, oC = UnitName, UnitClass
UnitName = function(u) if U[u] then return U[u][1], U[u][2] end return oN(u) end
UnitClass = function(u) if U[u] then return U[u][3], U[u][3] end return oC(u) end
UnitExists = function(u) return U[u] ~= nil end
UnitIsPlayer = function(u) return U[u] ~= nil end
UnitIsEnemy = function(a, u) return U[u] ~= nil and U[u].enemy == true end
UnitCanAttack = function(a, u) return U[u] ~= nil and U[u].enemy == true end
UnitHealth = function(u) if U[u] then return U[u].hp or 100 end return 3000 end
UnitHealthMax = function(u) if U[u] then return U[u].max or 100 end return 3000 end
UnitIsDeadOrGhost = function(u) return U[u] ~= nil and U[u].dead == true end
UnitPowerType = function(u) return 0 end
GROUP = 0
GetNumGroupMembers = function() return GROUP end
IsInRaid = function() return GROUP > 5 end
CurveConstants = { ScaleTo100 = "scale" }
UnitHealthPercent = function(u, p, c) local s = {}; SECRET[s] = true; return s end
function methods:SetValue(v) self.__v = v end
function methods:GetValue() return self.__v or 0 end
function methods:SetMinMaxValues(a, b) self.__mm = { a, b } end
function methods:SetFormattedText(fmt, v) if issecretvalue(v) then self.__text = "SECRET%" else self.__text = fmt:format(v) end end
function methods:EnableMouse(v) self.__mouse = v end
function methods:IsMouseEnabled() return self.__mouse end
-- the game's scoreboard: names as FontStrings in it
WorldStateScoreFrame = CreateFrame("Frame", "WorldStateScoreFrame", UIParent)
WorldStateScoreFrame:Hide()
BOARD = {}
WorldStateScoreFrame.GetRegions = function() return unpack(BOARD) end

DEAD = false; HEALER = 0
local oDead = UnitIsDeadOrGhost
UnitIsDeadOrGhost = function(u) if u == "player" then return DEAD end return oDead(u) end
GetAreaSpiritHealerTime = function() return HEALER end
RUNSTART = nil
GetBattlefieldInstanceRunTime = function() if RUNSTART then return (GetTime() - RUNSTART) * 1000 end return 0 end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
R = 'NS.Rez'
def nxt(now): return ev('(function() local l, s = NS.Rez.FoeNext(%s) return l and (math.floor(l * 10 + 0.5) / 10) or false, s end)()' % now)
def sure(now): return ev('(select(2, NS.Rez.FoeNext(%s)))' % now)

# nothing seen: no wave of theirs
ex('NS.Rez.FoeReset()')
check(ev('(NS.Rez.FoeNext(100))') is None, "nothing seen: theirs not known")
# one sighting: dead at 100.2, alive at 104.6: their wave in 100..104 (each 30 s) – a guess, grey
ex('NS.Rez.FoeSaw(100.2, 104.6)')
l = ev('(NS.Rez.FoeNext(110))')
check(l is not None and abs(l - 22.5) < 0.01 and not sure(110), "one sighting: their wave in the middle of it, 22.5 s from 110, a guess (%s)" % l)
# a second that agrees (130.0 to 133.5): sure, its middle where both meet
ex('NS.Rez.FoeSaw(130.0, 133.5)')
l = ev('(NS.Rez.FoeNext(140))')
check(abs(l - 22) < 0.01 and sure(140), "two that agree: sure, at 12 s past each half minute, 22 s from 140 (%s)" % l)
# too long between (40 s): says nothing
n = ev('NS.Rez.foeN')
ex('NS.Rez.FoeSaw(200, 240)')
check(ev('NS.Rez.foeN') == n and abs(ev('(NS.Rez.FoeNext(140))') - 22) < 0.01, "dead 40 s before seen alive: says nothing")
# another graveyard (Arathi Basin): the newest sightings take over
ex('NS.Rez.FoeSaw(155.0, 158.4)')
check(not sure(160), "another graveyard, once: not sure any more")
ex('NS.Rez.FoeSaw(185.0, 187.9)')
l = ev('(NS.Rez.FoeNext(190))')
check(abs(l - 26.5) < 0.01 and sure(190), "…twice: theirs now, sure, 26.5 s from 190 (%s)" % l)
# a new battleground: forgotten
ex('fire("PLAYER_ENTERING_WORLD"); tick(0.2)')
check(ev('(NS.Rez.FoeNext(100))') is None, "a new battleground: theirs forgotten")

# from the enemy team's list: in Warsong Gulch, an enemy your target, dead, then alive at full health
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; INSIDE = "pvp"; RUNSTART = GetTime() - 95; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
# none of theirs seen yet: a grey "?" in the corner (there from the start), not your own wave: their graveyard keeps
# its own time (seen in game: yours there was wrong for theirs)
check(ev('WatchXRezTimer:IsShown()') and ev('WatchXRezTimer.foe:GetText()') == "?"
      and ev('(function() local r, g, b = WatchXRezTimer.foe:GetTextColor() return r < 0.7 and math.abs(r - g) < 0.01 end)()'),
      "none of theirs seen yet: a grey ? in the corner, not your wave (%s)" % ev('WatchXRezTimer.foe:GetText()'))
check(ev('WatchXRezTimer.wxFoeSure') == False, "…not sure")
ex('U.target = { "Ilyra", "Dawnmere", "MAGE", enemy = true, dead = true }; fire("PLAYER_TARGET_CHANGED"); tick(0.5)')
check(ev('NS.BGE.Find("Ilyra-Dawnmere", "Ilyra") ~= nil and NS.BGE.Find("Ilyra-Dawnmere", "Ilyra").dead == true'), "the list: dead")
back = ev('(function() local e = NS.BGE.Find("Ilyra-Dawnmere", "Ilyra") return e.backAt - GetTime() end)()')
check(abs(back - 32) < 0.6, "…theirs not learnt: dead for a whole wave, not till yours (%.1f s)" % back)
ex('tick(3); U.target.dead = false; tick(0.5)')
check(ev('NS.Rez.foeN') == 1 and ev('NS.Rez.FoeNext(GetTime())') is not None, "…alive again at full health 3 s on: their wave learnt")
# a player's resurrection (not at full health): not their wave
ex('U.target.dead = true; tick(0.5); tick(2); U.target.dead = false; U.target.hp = 35; tick(0.5)')
check(ev('NS.Rez.foeN') == 1, "…brought back at 35%: a player's resurrection, not their wave")
# the icon: the enemies' number in its corner, grey after one sighting
def foe(): return ev('WatchXRezTimer and WatchXRezTimer.foe:GetText()')
def foe_red(): return ev('(function() local r, g, b = WatchXRezTimer.foe:GetTextColor() return r == 1 and g < 0.5 end)()')
ex('tick(0.3)')
check(ev('WatchXRezTimer:IsShown()') and foe() not in (None, "") and not foe_red(), "the icon: their number in the corner, grey for now (%s)" % foe())
# a second sighting that agrees: red
ex('U.target.hp = 100; U.target.dead = true; tick(0.5)')
ex('local w = NS.Rez.FoeNext(GetTime()); tick(w + 0.3)')
ex('U.target.dead = false; tick(0.5)')
check(ev('NS.Rez.foeN') == 2 and foe_red(), "…a second that agrees: red, sure (%s)" % foe())
# the list: back at their wave, not yours
ex('U.target.dead = true; tick(0.5)')
back = ev('(function() local e = NS.BGE.Find("Ilyra-Dawnmere", "Ilyra") return e.backAt - GetTime() end)()')
theirs = ev('(NS.Rez.FoeNext(GetTime()))')
check(abs(back - (theirs + 2)) < 0.6, "the enemy list: back at their wave (%.1f, theirs %.1f)" % (back, theirs))
# out of the battleground: none of it; /wx rez shows the corner too
ex('INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; INSIDE = "none"; U = {}; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not ev('WatchXRezTimer:IsShown()'), "out of the battleground: no icon")
ex('SlashCmdList.WATCHX("rez"); tick(0.3)')
check(ev('WatchXRezTimer:IsShown()') and foe() not in (None, "") and foe_red(), "/wx rez: their number in the corner too (%s)" % foe())
ex('tick(11)')

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check("and in red the enemies' once WatchX has seen it" in ui, "Settings > Battlegrounds says it")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check("the enemies' in red" in sg, "the setup guide says it")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.17"')[0]
check('{ "The enemies\' resurrection wave",' in news and "ns.RezTest()" in news, "What's new under 2.52.18")
check("red\n  number counts down to the enemies' wave" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("the enemies' wave:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
