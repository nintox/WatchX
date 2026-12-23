# In a battleground with the Enemies list hidden there ("Hide in battlegrounds", on as standard): the list stays
# hidden, but enemies are still noted as their nameplates come – a KOS player's card, a stealth card, your killing
# blow (also on one never seen on a nameplate: the game names them from the kill). No card or sound for each of the
# 40 new enemies, no chat line for each of your team's kills, and once you're out the battleground's players are
# off the list.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

STUBS = r'''
ENEMY = { nameplate1 = { "Srbin", "Kosmet", "WARRIOR", "Player-1-01" }, nameplate2 = { "Varakk", "Ironclaw", "ROGUE", "Player-1-02" },
          nameplate3 = { "Tovald", "Brann", "MAGE", "Player-1-03" } }
local oN, oC, oE, oP, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], ENEMY[u][2] end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][3], ENEMY[u][3] end return oC(u) end
UnitGUID = function(u) if ENEMY[u] then return ENEMY[u][4] end return oG and oG(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, b) return ENEMY[b] ~= nil end
UnitIsEnemy = function(a, b) return ENEMY[b] ~= nil end
UnitLevel = function(u) return 60 end
UnitIsDead = function(u) return false end
INSIDE = "pvp"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
RequestBattlefieldScoreData = function() end
GetPlayerInfoByGUID = function(g)
    if g == "Player-1-99" then return "Priest", "PRIEST", "Human", "Human", 2, "Ilyra Dawnmere", "" end
end
'''

lua, ex, ev = load(STUBS)
ex('if NS.score.ticker then NS.score.ticker:Cancel(); NS.score.ticker = nil end; NS.score.Watch = function() end')
ex('NS.db.nearby = true; NS.db.nearbyNoBG = true; NS.db.kosAlert = true; NS.db.stealthWarn = true; NS.db.kbSplash = true')
ex('''KOSCARDS, NEWCARDS, STEALTHCARDS, KBS = 0, 0, 0, {}
local oK, oNew, oS, oKB = NS.OnKOS, NS.OnNewEnemy, NS.ShowStealthToast, NS.ShowKillingBlow
NS.OnKOS = function(...) KOSCARDS = KOSCARDS + 1 end
NS.OnNewEnemy = function(...) NEWCARDS = NEWCARDS + 1 end
NS.ShowStealthToast = function(...) STEALTHCARDS = STEALTHCARDS + 1 end
oKB_REAL = oKB
NS.ShowKillingBlow = function(key) KBS[#KBS + 1] = key end
NS.SetKOS("Srbin-Kosmet", true)''')

check(ev('NS.NearbyZoneMode()') == "hide", "a battleground with Hide in battlegrounds ticked: the list hidden there")

# a KOS player's nameplate: the card
ex('CHATLINES = {}; fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); tick(0.5, 0.1)')
check(ev('KOSCARDS') == 1, "a KOS player in the enemy team: the KOS card, though the list is hidden (%s)" % ev('KOSCARDS'))
check(ev('not (WatchXNearby and WatchXNearby:IsShown())'), "…the list itself still hidden")

# another enemy: no card or sound for each new one
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); tick(0.5, 0.1)')
check(ev('NEWCARDS') == 0, "a plain enemy: no new-enemy card or sound for each of the 40 (%s)" % ev('NEWCARDS'))

# a rogue stealthing: the stealth card
ex('NS.StealthAura("nameplate2", 1784, "Stealth"); tick(0.5, 0.1)')
check(ev('STEALTHCARDS') == 1, "a rogue stealthing in the battleground: the stealth card (%s)" % ev('STEALTHCARDS'))

# your killing blow on one seen on a nameplate
ex('CHATLINES = {}; KBN = tonumber(NS.db.killingBlows) or 0; fire("PARTY_KILL", "Player-1-0001", "Player-1-03"); tick(0.5, 0.1)')
check(ev('KBS[1]') == "Tovald-Brann", "your killing blow in the battleground: the big KILLING BLOW (%s)" % ev('KBS[1]'))
check(ev('(tonumber(NS.db.killingBlows) or 0) == KBN + 1'), "…counted")

# a teammate's kill: no chat line for each one in a battleground
ex('CHATLINES = {}; fire("PARTY_KILL", "Player-1-0777", "Player-1-01"); tick(0.5, 0.1)')
said = " ".join(str(l) for l in ev('CHATLINES').values())
check("killed" not in said, "your team's kill in the battleground: no chat line for each one (%s)" % said[:120])
check(ev('NS.db.enemies["Srbin-Kosmet"] and NS.db.enemies["Srbin-Kosmet"].kills') == 1, "…a KOS one's kill by your team still counted (for KOS kills and bounties)")
ex('fire("PARTY_KILL", "Player-1-0777", "Player-1-02"); tick(0.2, 0.1)')
check(not ev('NS.db.enemies["Varakk-Ironclaw"] and NS.db.enemies["Varakk-Ironclaw"].kills'), "…anyone else's: not kept for good (else 20 more each game)")

# your killing blow on one never seen on a nameplate: named by the game from the kill
ex('fire("PARTY_KILL", "Player-1-0001", "Player-1-99"); tick(0.5, 0.1)')
check(ev('KBS[2]') == "Ilyra-Dawnmere", "your killing blow on one never on a nameplate: named from the kill (%s)" % ev('KBS[2]'))
check(ev('NS.db.enemies["Ilyra-Dawnmere"] and NS.db.enemies["Ilyra-Dawnmere"].class') == "PRIEST", "…their class kept")

# the game hides who killed whom: the scoreboard asked for, and your killing blows on it tell
ex('''HIDDEN = {}; issecretvalue = function(v) return v == HIDDEN end
NS.ShowKillingBlow = oKB_REAL
ASKS = 0; RequestBattlefieldScoreData = function() ASKS = ASKS + 1 end
CUR = { t = time() }; NS.Plan.Store().cur = CUR
MYKB = 0; GetNumBattlefieldScores = function() return 1 end
C_PvP = C_PvP or {}; C_PvP.GetScoreInfo = function() return { name = "Rikerud", guid = UnitGUID("player"), killingBlows = MYKB, honorableKills = 1, deaths = 0 } end
tick(5, 0.1); ASKS = 0; KBN = NS.db.killingBlows
if WatchXKillingBlow then WatchXKillingBlow:Hide() end
fire("PARTY_KILL", HIDDEN, HIDDEN); fire("PARTY_KILL", HIDDEN, HIDDEN); fire("CHAT_MSG_COMBAT_HONOR_GAIN", HIDDEN); tick(1, 0.1)''')
check(ev('ASKS') == 1, "hidden kills: the scoreboard asked for once, not for each (%s)" % ev('ASKS'))
ex('NS.Plan.MyScore()')
check(ev('NS.db.killingBlows') == ev('KBN') and not ev('WatchXKillingBlow and WatchXKillingBlow:IsShown()'), "…none of them yours: nothing shown")
ex('MYKB = 1; NS.Plan.MyScore()')
check(ev('WatchXKillingBlow and WatchXKillingBlow:IsShown()') and "1 this game" in ev('WatchXKillingBlow.count:GetText()'), "…one yours: KILLING BLOW")
check(ev('NS.db.killingBlows') == ev('KBN') + 1, "…counted")
ex('WatchXKillingBlow:Hide(); NS.Plan.MyScore()')
check(not ev('WatchXKillingBlow:IsShown()') and ev('NS.db.killingBlows') == ev('KBN') + 1, "…only once")
ex('fire("PARTY_KILL", "Player-1-0001", "Player-1-03"); WatchXKillingBlow:Hide(); MYKB = 2; NS.Plan.MyScore()')
check(not ev('WatchXKillingBlow:IsShown()') and ev('NS.db.killingBlows') == ev('KBN') + 2, "one the game did tell: not again from the scoreboard")
ex('NS.db.kbSplash = false; MYKB = 3; NS.Plan.MyScore()')
check(not ev('WatchXKillingBlow:IsShown()') and ev('NS.db.killingBlows') == ev('KBN') + 3, "switched off: counted, not shown")
ex('NS.db.kbSplash = true; issecretvalue = nil; NS.Plan.Store().cur = nil')

# the enemy flag carrier, and where WatchX had it from: in the log (to tell in game why a flag is missing)
ex('''NS.db.log = {}; NS.db.bgEnemies = true; if NS.BGE.Test then NS.BGE.Test() end
local oK, oC = NS.BG.Kind, NS.BG.Carriers
NS.BG.Kind = function() return "wsg" end
NS.BG.Carriers = function() return { harm = "nameplate1" } end
if NS.BGE.fr then NS.BGE.fr:Show() end
NS.BGE.Paint(GetTime())
NS.BG.Kind, NS.BG.Carriers = oK, oC
if NS.BGE.Test then NS.BGE.Test() end''')
log = " ".join(str(l) for l in ev('NS.db.log').values())
check("enemy flag carrier Srbin-Kosmet slot" in log, "the enemy flag carrier and where it came from: in the log (%s)" % log[-160:])

# out of the battleground: its players off the list
ex('INSIDE = "none"; fire("PLAYER_ENTERING_WORLD"); tick(0.5, 0.1); LIST = NS.NearbyList()')
check(ev('#LIST') == 0, "out of the battleground: its players off the Enemies list (%s)" % ev('#LIST'))

# out in the world: the list and its new-enemy card as before
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); tick(0.5, 0.1)')
check(ev('NEWCARDS') == 1 and ev('NS.nearby["Tovald-Brann"] ~= nil'), "in the world: on the list, and the new-enemy card as before (%s)" % ev('NEWCARDS'))

# the setting says what it does now
hint = open("../UI.lua").read()
check("KOS and stealth warnings still come" in hint, "the setting's hint: the warnings still come in battlegrounds")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("bgwarn:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
