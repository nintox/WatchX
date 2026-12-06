# Every new enemy player brings the "Enemy player detected!" card at once (on by default now – and once for
# an install that had it off), and enemies are seen sooner: enemy nameplates out as far as the game allows (each value
# asked is read back – the game keeps its own limit), put back when it's switched off; never changed in a fight.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

CVARS = r'''
CV = { nameplateMaxDistance = "41", nameplateShowEnemies = "1" }
MAXD = 60
function GetCVar(k) return CV[k] end
function SetCVar(k, v)
    if k == "nameplateMaxDistance" then
        if InCombatLockdown() then error("nameplate settings can't change in a fight") end
        v = tostring(math.min(tonumber(v), MAXD))
    end
    CV[k] = tostring(v)
    return true
end
'''

# an install of before, the card off (saved as the old default): on once
lua, ex, ev = load(CVARS + 'WatchXDB = { newEnemyCard = false }')
check(ev('NS.db.newEnemyCard') is True and ev('NS.db.spyCards') is True, "an install that had it off: the new enemy card on, once")
ex('tick(2, 0.5)')
check(ev('CV.nameplateMaxDistance') == "60" and ev('NS.db.plateFarWas') == 41, "nameplates out to the farthest the game takes (60), 41 kept: " + str(ev('CV.nameplateMaxDistance')))
ex('NS.db.plateFar = false; NS.FarPlates()')
check(ev('CV.nameplateMaxDistance') == "41" and ev('NS.db.plateFarWas') is None, "switched off: back to 41")
ex('NS.db.plateFar = true; COMBAT = true; NS.FarPlates()')
check(ev('CV.nameplateMaxDistance') == "41", "in a fight: not touched")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('CV.nameplateMaxDistance') == "60", "after the fight: out to 60")
ex('MAXD = 41; NS.db.plateFar = false; NS.FarPlates(); NS.db.plateFar = true; NS.FarPlates()')
check(ev('CV.nameplateMaxDistance') == "41", "a game whose limit is 41: stays 41")
ex('MAXD = 1000; NS.FarPlates()')
check(ev('CV.nameplateMaxDistance') == "100", "one that takes anything: 100")
ex('NS.OpenWindow("enemies")')
check(ev('NS.cardsForBtns ~= nil'), "Cards for: a choice on the Enemies list page")
ex('NS.cardsForBtns.few:GetScript("OnClick")(NS.cardsForBtns.few)')
check(ev('NS.db.newEnemyCard') == False, "…KOS, WANTED & stealth: no card for the others")
ex('NS.cardsForBtns.all:GetScript("OnClick")(NS.cardsForBtns.all)')
check(ev('NS.db.newEnemyCard') == True, "…Every enemy: a card for each")
check(errors(ev) == [], "no errors: " + str(errors(ev)))

# turned off by you after that: stays off
lua, ex, ev = load(CVARS + 'WatchXDB = { newEnemyCard = false, spyCards = true }')
check(ev('NS.db.newEnemyCard') is False, "you switched it off after: stays off")

# a new install: on; a new enemy's nameplate: the card at once
lua, ex, ev = load(CVARS)
check(ev('NS.db.newEnemyCard') is True and ev('NS.db.plateFar') is True, "a new install: both on")
ex(r'''
ENEMY = { nameplate1 = { "Riot", "ROGUE" }, nameplate2 = { "Brute", "WARRIOR" } }
local oN, oC, oE, oP, oA = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], "Shadow" end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitIsDead = function() return false end
UnitLevel = function() return 52 end
SOUNDS = {}
PlaySound = function(id) SOUNDS[#SOUNDS + 1] = id return true end
PlaySoundFile = function(f) SOUNDS[#SOUNDS + 1] = f return true end
function card() return WatchXStealthToast and WatchXStealthToast:IsShown() and WatchXStealthToast.head:GetText() or "" end
''')
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('card()') == "Enemy player detected!", "a new enemy's nameplate: the card at once – " + str(ev('card()')))
check("Riot Shadow" in str(ev('WatchXStealthToast.name:GetText()')) and "52" in str(ev('WatchXStealthToast.name:GetText()')), "name, level, class")
check(ev('#SOUNDS') >= 1, "and its sound")
check(ev('WatchXStealthToast.player and WatchXStealthToast.player.name') == "Riot Shadow", "click it: target them")
ex('SOUNDS = {}; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('#SOUNDS') == 0, "the same one again: no second card or sound")
ex('NS.db.newEnemyCard = false; WatchXStealthToast:Hide(); tick(4, 0.5); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('card()') == "", "the card switched off: none (the sound still)")

ui = open("../UI.lua", encoding="utf-8").read()
check('check("Nameplates from farther away"' in ui and 'Tick("Nameplates from farther away"' in ui and 'Tick("A card for every enemy"' in ui and '"Cards for"' in ui, "in the settings and the setup guide")
check('"Enemies: a card for each – and seen sooner"' in ui, "What's new")
check(errors(ev) == [], "no errors: " + str(errors(ev)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
