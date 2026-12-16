# An enemy's class in the Enemies list (its row's colour and "60 Rogue") when the game hides it, as it can in a
# battleground: the other ways to ask it, then the battleground's scoreboard by name. Asked for at most every 15
# seconds while a class isn't known, and only in a battleground.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

STUBS = r'''
ENEMY = { nameplate1 = { "Srbin", "Kosmet", "WARRIOR", "Player-1-01" }, nameplate2 = { "Varakk", "Ironclaw", "ROGUE", "Player-1-02" } }
HIDDEN = true   -- the game hides their class
local oN, oC, oE, oP, oA, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], ENEMY[u][2] end return oN(u) end
UnitClass = function(u)
  if ENEMY[u] then
    if HIDDEN then local s1, s2 = {}, {}; SECRET[s1] = true; SECRET[s2] = true; return s1, s2 end
    return ENEMY[u][3], ENEMY[u][3]
  end
  return oC(u)
end
UnitGUID = function(u) if ENEMY[u] then local g = {}; SECRET[g] = true; return g end return oG and oG(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, b) return ENEMY[b] ~= nil end
UnitIsEnemy = function(a, b) return ENEMY[b] ~= nil end
UnitLevel = function(u) return 60 end
UnitIsDead = function(u) return false end
SECRET = SECRET or setmetatable({}, { __mode = "k" })
function issecretvalue(v) return v ~= nil and SECRET[v] == true end
INSIDE = "pvp"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
ASKED = 0
RequestBattlefieldScoreData = function() ASKED = ASKED + 1 end
SCORES = {}
GetNumBattlefieldScores = function() return #SCORES end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SCORES[i] end
'''

lua, ex, ev = load(STUBS)
# (the scoreboard asked for every 20 s in a battleground: off here, bgplates_test tests it – this one's ClassOf alone)
ex('if NS.score.ticker then NS.score.ticker:Cancel(); NS.score.ticker = nil end; NS.score.Watch = function() end; ASKED = 0')
ex('NS.db.nearby = true; NS.db.nearbyNoBG = false')
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
e = 'NS.nearby["Srbin-Kosmet"]'
check(ev('%s ~= nil' % e), "the enemy is in the list though the game hides his class")
check(ev('%s and %s.class == nil' % (e, e)), "  no class yet: the game gives none")
check(ev('ASKED') == 1, "  in a battleground: the scoreboard asked for (%s)" % ev('ASKED'))
ex('tick(5, 1); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('ASKED') == 1, "  not asked again within 15 seconds (%s)" % ev('ASKED'))

# the scoreboard comes in: their classes from it, by name
ex('SCORES = { { name = "Srbin-Kosmet", classToken = "WARRIOR" }, { name = "Varakk-Ironclaw", classToken = "ROGUE" }, '
   '{ name = "Tovald-Brann", classToken = "MAGE" } }; fire("UPDATE_BATTLEFIELD_SCORE")')
check(ev('%s.class' % e) == "WARRIOR", "scoreboard: his class from it, so his row gets its colour (%s)" % ev('%s.class' % e))
check(ev('NS.nearby["Varakk-Ironclaw"].class') == "ROGUE", "  every one without a class in the list")
check(ev('NS.db.enemies["Srbin-Kosmet"] == nil or NS.db.enemies["Srbin-Kosmet"].class == "WARRIOR"'), "  kept in his record too")
check(ev('select(1, NS.ClassColor(NS.nearby["Srbin-Kosmet"].class)) ~= 0.55'), "  his colour, not the grey of a class not known")

# seen again: the scoreboard's answer at once, nothing asked
ex('NS.nearby = {}; ASKED = 0; tick(20, 1); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('NS.nearby["Srbin-Kosmet"].class') == "WARRIOR" and ev('ASKED') == 0, "seen again: his class at once from the scoreboard, nothing asked")

# the game hands it out again: its own answer, nothing asked
ex('HIDDEN = false; NS.score.names, NS.score.firsts = {}, {}; NS.nearby = {}; ASKED = 0; tick(20, 1); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('NS.nearby["Varakk-Ironclaw"].class') == "ROGUE" and ev('ASKED') == 0, "the game gives it: its own answer, the scoreboard not asked")

# outside a battleground: the scoreboard isn't asked for
ex('HIDDEN = true; INSIDE = "none"; NS.nearby = {}; ASKED = 0; tick(20, 1); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('ASKED') == 0, "out in the world: no scoreboard to ask")

# a new place: the old battleground's names forgotten
ex('fire("PLAYER_ENTERING_WORLD")')
check(ev('next(NS.score.names) == nil'), "a new place: the old scoreboard forgotten")

errs = errors(ev)
check(not errs, "no errors " + str(errs[:2]))
print("FAILS:", len(fails))
sys.exit(1 if fails else 0)
