# Herbs and ores near you: the herb, ore or quest thing the game picks near you (its interact target) gets a mark over its
# nameplate, in your skill's colour or gold – none on what you can't use; the game's settings it needs kept
# and put back. (Asked first as colours on the minimap's dots: the game hides what those are.)
import sys
from harness import load, errors

STUBS = r'''
local isLoaded = C_AddOns.IsAddOnLoaded
LUEUR = false
C_AddOns.IsAddOnLoaded = function(n) if n == "Lueur" then return LUEUR end return isLoaded(n) end
-- the game's settings (only these; the rest as the harness has them)
CV = { SoftTargetInteract = "1", SoftTargetIconGameObject = "0", SoftTargetInteractRange = "10", SoftTargetInteractArc = "0",
  SoftTargetInteractOnlyInRange = "1", nameplateGameObjectMaxDistance = "40", SoftTargetIconInteract = "1",
  SoftTargetNameplateInteract = "1" }
local getcv, setcv = GetCVar, SetCVar
GetCVar = function(k) if CV[k] ~= nil then return CV[k] end return getcv(k) end
SetCVar = function(k, v) if CV[k] ~= nil then CV[k] = tostring(v) return end return setcv(k, v) end
-- the thing the game picks near you
OBJ, NAME, CURSOR, INRANGE, QUEST, FILEIDS = false, nil, nil, nil, false, nil
PLATE = CreateFrame("Frame", "NamePlate1")
UnitIsGameObject = function(u) return u == "softinteract" and OBJ end
local un = UnitName
UnitName = function(u, ...) if u == "softinteract" then return NAME end return un(u, ...) end
C_NamePlate.GetNamePlateForUnit = function(u) if u == "softinteract" and OBJ then return PLATE end end
SetUnitCursorTexture = function(tex, u) if not CURSOR then return false end tex:SetTexture(FILEIDS and FILEIDS[CURSOR] or CURSOR) return true end
GetFileIDFromPath = function(p) return FILEIDS and FILEIDS[p] end
UnitIsInInteractRange = function(u) return INRANGE end
C_QuestLog.UnitIsRelatedToActiveQuest = function(u) return QUEST end
PROFS = {}
function GetProfessions() local t = {} for i = 1, #PROFS do t[i] = i end return unpack(t) end
function GetProfessionInfo(i) local p = PROFS[i]; return p.name, 136246, p.rank, 300 end
'''

lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

G = 'NS.GameSync'
F = 'NS.GameSync.nearFrame'
def tick():
    ex(G + '.NearTick()')
    return ev(F + ' ~= nil and ' + F + ':IsShown()')
def colour():
    c = ev('{ ' + F + '.mark:GetVertexColor() }')
    return tuple(round(c[i], 2) for i in (1, 2, 3))
def skills(herb=None, mining=None):
    p = []
    if herb is not None: p.append('{ name = "Herbalism", rank = %d }' % herb)
    if mining is not None: p.append('{ name = "Mining", rank = %d }' % mining)
    ex('PROFS = { %s }; T = T + 6' % ", ".join(p))   # (the skills are read again after 5 s)
GOLD, ORANGE, YELLOW, GREEN, GREY = (1, 0.78, 0.2), (1, 0.5, 0.25), (1, 0.95, 0.2), (0.3, 0.9, 0.3), (0.75, 0.75, 0.75)

# on as it comes (asked in game: no glow, it hadn't been switched on) – set at login; a new install: off (the guide's tick)
check(ev('NS.db.nearGlow') is None and ev(G + '.NearOn()') and ev(G + '.nearTicker:IsShown()'), "on as it comes: the looks run from login")

# on: the game's interact target for mouse and keys, all round, 15 yards; its icons off on NPCs
ex(G + '.SetNear(true)')
want = {"SoftTargetInteract": "3", "SoftTargetIconGameObject": "1", "SoftTargetInteractRange": "15", "SoftTargetInteractArc": "2",
        "SoftTargetInteractOnlyInRange": "0", "nameplateGameObjectMaxDistance": "40", "SoftTargetIconInteract": "0", "SoftTargetNameplateInteract": "0"}
got = {k: ev('CV.' + k) for k in want}
check(got == want, "on: the game's interact target for mouse and keys, all round, 15 yards, no icon on NPCs (a farther plate distance kept) %s" % got)
check(ev('NS.db.nearWas.SoftTargetInteract') == "1" and ev('NS.db.nearWas.nameplateGameObjectMaxDistance') is None and ev(G + '.Kept("SoftTargetIconInteract")'),
      "…each one's own value kept (not the one left as it was); the settings sync leaves them")
check(ev(G + '.nearTicker:IsShown()'), "…the looks start")

# nothing picked: no glow
check(not tick(), "nothing near you: no glow")

# a herb: on its nameplate, by your skill
ex('OBJ, CURSOR, NAME, INRANGE = true, "Interface\\\\Cursor\\\\GatherHerbs", "Briarthorn", false')
skills(herb=60)
check(not tick(), "Briarthorn (70) at Herbalism 60: no glow")
skills(herb=100)
check(tick(), "a herb near you: it glows")
check(ev(F + ':GetParent() == PLATE') and ev('({ ' + F + ':GetPoint(1) })[2] == PLATE'), "…on its nameplate")
check(colour() == YELLOW, "…at 100: yellow, as the game colours it %s" % (colour(),))
skills(herb=80)
tick()
check(colour() == ORANGE, "…at 80: orange %s" % (colour(),))
skills(herb=150)
tick()
check(colour() == GREEN, "…at 150: green %s" % (colour(),))
skills(herb=300)
tick()
check(colour() == GREY, "…at 300: grey %s" % (colour(),))
check(ev(G + '.nearShown') == "herb", "…a herb")
ex('NAME = nil')
tick()
check(colour() == GOLD, "its name not told: gold %s" % (colour(),))
ex('SECRET = SECRET or {}; SECRET["Briarthorn"] = true; NAME = "Briarthorn"')
tick()
check(colour() == GOLD, "its name hidden by the game: gold %s" % (colour(),))
ex('SECRET["Briarthorn"] = nil')

# no Herbalism at all (your skills read, it not among them): none, whatever its name
ex('NAME = nil')
skills(mining=50)
check(not tick(), "no Herbalism: no glow on a herb")
skills(herb=300)
logs = [v for v in ev('NS.db.log or {}').values() if "glow near you" in v]
check(any("a herb near you" in v and "Herbalism" in v for v in logs), "/wx log: what the game picked, once " + str(logs[:1]))

# the game says you can't yet: none once you're there, nor when you step back from it
ex('CURSOR = "Interface\\\\Cursor\\\\UnableGatherHerbs"; NAME = nil; INRANGE = false')
tick()
check(colour() == GOLD, "the game's 'unable' cursor out of reach (it says so for far too): gold %s" % (colour(),))
ex('INRANGE = true')
check(not tick(), "…in reach: none, you can't pick it")
ex('INRANGE = false')
check(not tick(), "…a step back: still none")
ex('fire("PLAYER_SOFT_INTERACT_CHANGED")')
check(tick(), "…another thing picked: asked anew")
ex('CURSOR = "Interface\\\\Cursor\\\\GatherHerbs"; INRANGE = true')
tick()
check(ev(F + '.near') and ev(F + '.popAt') is not None, "…near enough to use: brighter, the mark pops once")
check(ev(F + '.mark:GetTexture()') == "Interface\\AddOns\\WatchX\\Media\\Icons\\arrow", "…WatchX's own arrow over it, not a ring")
check('tex:SetTexCoord(0, 1, 1, 0)' in open(__file__.replace("tests/nearglow_test.py", "GameSync.lua").replace("nearglow_test.py", "../GameSync.lua"), encoding="utf-8").read(), "…turned to point down")
ex('T = T + 1')   # (faded in)
ys = []
for _ in range(4):
    ev(F + ':GetScript("OnUpdate")(' + F + ', 0.1)')
    ys.append(ev(F + '.y'))
check(all(ys[i] > ys[i + 1] for i in range(3)), "…it flows down onto the thing %s" % (ys,))
check(ev('#' + F + '.parts') == 3 and all(ev('select(1, %s.parts[%d]:GetVertexColor()) == select(1, %s.mark:GetVertexColor()) and select(2, %s.parts[%d]:GetVertexColor()) == select(2, %s.mark:GetVertexColor())' % (F, i, F, F, i, F)) for i in (2, 3)),
      "…a faint trail behind it, the same colour")
ev(F + ':GetScript("OnUpdate")(' + F + ', 0.8)')
check(ev(F + '.y') > ys[-1], "…and starts again from above")
check(ev(F + '.pool:GetTexture()') == "Interface\\AddOns\\WatchX\\Media\\near_light" and ev('select(1, ' + F + '.pool:GetVertexColor())') == ev('select(1, ' + F + '.mark:GetVertexColor())'),
      "…a soft light on the thing, in the same colour")
fl = []
for _ in range(14):
    ev(F + ':GetScript("OnUpdate")(' + F + ', 0.07)')
    fl.append(round(ev(F + '.flare'), 2))
check(max(fl) > 0.5 and min(fl) == 0, "…it flares as each drop lands %s" % (fl,))
check(ev(F + '.pool:GetAlpha()') > 0 and ev(F + '.aura:GetAlpha()') is not None, "…and shows")

# an ore by Mining
ex('CURSOR, NAME, INRANGE = "Interface\\\\Cursor\\\\Mine", "Copper Vein", true')
skills(herb=300, mining=50)
tick()
check(ev(G + '.nearShown') == "ore" and colour() == YELLOW, "an ore: Copper Vein at Mining 50 yellow %s" % (colour(),))
skills(herb=300)
check(not tick(), "…no Mining (Herbalism only): no glow")

# quest things, chests; not chairs
ex('CURSOR, NAME, QUEST = "Interface\\\\Cursor\\\\Interact", nil, true')
check(tick() and ev(G + '.nearShown') == "quest" and colour() == GOLD, "a quest thing (the game says so): gold")
ex('QUEST = false')
check(not tick(), "a chair or a door: no glow")
ex('CURSOR = "Interface\\\\Cursor\\\\Pickup"')
check(tick() and ev(G + '.nearShown') == "chest", "a thing to loot: it glows")
skills(herb=300, mining=50)
ex('CURSOR = "Interface\\\\Cursor\\\\Mine"; FILEIDS = { ["Interface\\\\Cursor\\\\Mine"] = 136001, ["Interface\\\\Cursor\\\\UnableMine"] = 136002 }; NAME = nil; ' + G + '.NearForget()')
check(tick() and ev(G + '.nearShown') == "ore", "the cursor as the game's file number: an ore")
ex('FILEIDS = nil')

# not a thing (an NPC), no nameplate, in a fight: none
ex('OBJ = false')
check(not tick(), "an NPC or nothing: no glow")
ex('OBJ = true; COMBAT = true')
check(not tick(), "in a fight: no glow")
ex('COMBAT = false')
check(tick(), "…after it: back")

# the game's settings set back by something else: WatchX's again within 5 s
ex('CV.SoftTargetInteract = "1"; ' + G + '.nearTicker:GetScript("OnUpdate")(' + G + '.nearTicker, 5)')
check(ev('CV.SoftTargetInteract') == "3" and ev('NS.db.nearWas.SoftTargetInteract') == "1", "set back by another addon: WatchX's again, the player's own still kept")

# Lueur on: left to it
ex('LUEUR = true')
check(not ev(G + '.NearOn()') and not tick(), "Lueur on: WatchX's glow left to Lueur")
ex('CV.SoftTargetInteract = "2"; ' + G + '.Near()')
check(ev('CV.SoftTargetInteract') == "2", "…its settings not fought over")
ex('LUEUR = false; CV.SoftTargetInteract = "3"')

# quest mobs: the same arrow over each mob your quests want, on its nameplate, gold, no light on the ground; not on the
# one you're fighting; gone when your quest has had enough, or its nameplate goes; off: none
ex(r'''
QPLATES, RELATED, FIGHTQ, TARGETQ = {}, {}, false, nil
local gp = C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlateForUnit = function(u) if QPLATES[u] then return QPLATES[u] end return gp(u) end
local rel = C_QuestLog.UnitIsRelatedToActiveQuest
C_QuestLog.UnitIsRelatedToActiveQuest = function(u) if RELATED[u] ~= nil then return RELATED[u] end return rel(u) end
local uac, uiu = UnitAffectingCombat, UnitIsUnit
UnitAffectingCombat = function(u) if u == "player" and FIGHTQ then return true end return uac(u) end
UnitIsUnit = function(a, b) if b == "target" and TARGETQ then return a == TARGETQ end return uiu(a, b) end
RELATED = { nameplate2 = true, nameplate3 = false, nameplate4 = true }
for i = 2, 4 do local u = "nameplate" .. i; QPLATES[u] = CreateFrame("Frame", "NamePlate" .. i); fire("NAME_PLATE_UNIT_ADDED", u) end
''')
ex(G + '.SetQuestMobs(true)')
A = G + '.questArrows.nameplate2'
check(ev(G + '.QuestTick()') == 2 and ev(G + '.questArrows.nameplate3') is None, "quest mobs: an arrow over each one your quests want, none on the others")
check(ev(A + ':IsShown()') and ev('select(2, %s:GetPoint()) == QPLATES.nameplate2' % A), "…over its nameplate")
check(abs(ev('(select(2, %s.mark:GetVertexColor()))' % A) - 0.78) < 0.01 and not ev(A + '.pool:IsShown()'), "…gold, no light on the ground")
ex('FIGHTQ, TARGETQ = true, "nameplate2"')
check(ev(G + '.QuestTick()') == 1 and ev(G + '.questArrows.nameplate2') is None, "…not on the one you're fighting")
ex('FIGHTQ, TARGETQ = false, nil; RELATED.nameplate4 = false')
check(ev(G + '.QuestTick()') == 1 and ev(G + '.questArrows.nameplate4') is None, "…gone when your quest has had enough of them")
ex('fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")')
check(ev(G + '.QuestTick()') == 0 and ev('next(%s.questArrows)' % G) is None, "…gone with its nameplate")
ex('RELATED.nameplate3 = true; OBJQ = true; local uig = UnitIsGameObject; UnitIsGameObject = function(u) if u == "nameplate3" and OBJQ then return true end return uig(u) end')
check(ev(G + '.QuestTick()') == 0, "…not on a quest thing (it has the near arrow)")
ex('OBJQ = false; RELATED.nameplate3 = false')
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); ' + G + '.QuestTick(); ' + G + '.SetQuestMobs(false)')
check(ev('next(%s.questArrows)' % G) is None and ev('NS.db.questMobMarks') == False, "switched off: none")

# off: each put back (the quest mobs' off too: no looks at all)
ex(G + '.SetNear(false)')
back = {k: ev('CV.' + k) for k in want}
check(back == {"SoftTargetInteract": "1", "SoftTargetIconGameObject": "0", "SoftTargetInteractRange": "10", "SoftTargetInteractArc": "0",
               "SoftTargetInteractOnlyInRange": "1", "nameplateGameObjectMaxDistance": "40", "SoftTargetIconInteract": "1", "SoftTargetNameplateInteract": "1"},
      "off: each of the game's settings put back %s" % back)
check(ev('NS.db.nearWas') is None and ev('NS.db.nearGlow') == False and not ev(G + '.nearTicker:IsShown()') and not ev(F + ':IsShown()'), "…no glow, no looks; off kept as off")

# the settings
import os
here = os.path.dirname(os.path.abspath(__file__))
ui = open(os.path.join(here, "..", "UI.lua"), encoding="utf-8").read()
guide = open(os.path.join(here, "..", "SetupGuide.lua"), encoding="utf-8").read()
check('module("Herbs and ores near you"' in ui and 'Tick("Herbs and ores near you"' in guide, "the settings: in Modules and the setup guide")
check('module("Arrows over quest mobs"' in ui and 'Tick("Arrows over quest mobs"' in guide, "…and Arrows over quest mobs")
check("Herbs and ores on the minimap" not in ui and "mapNodeColours" not in ui + guide, "no minimap colours left (the game hides its dots)")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("near glow:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
