# Enemy cooldowns (EnemyCds.lua): a bar of the cooldowns enemy players have used, each until it's back – from a buff on
# them (the game's news of their buffs), a stun / fear / silence on you (loss of control: the one of that class in sight,
# else the class alone), an interrupt on you (the game names who); only those in sight; Unlock, the settings, /wx cds.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.nearby = true; NS.db.plateIcons = true
ENEMY = { nameplate1 = { "Shixa", "ROGUE" }, nameplate2 = { "Vel", "MAGE" } }
local oN, oC, oE, oP, oA, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], nil end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) if u:find("^nameplate") or u == "target" or u == "focus" then return ENEMY[u] ~= nil end return oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitLevel = function() return 60 end
SPELLS = { [45438] = "Ice Block", [408] = "Kidney Shot", [2139] = "Counterspell", [1766] = "Kick", [116] = "Frostbolt" }
C_Spell.GetSpellName = function(id) return SPELLS[id] or ("Spell" .. id) end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
GetSpellBaseCooldown = function(id) return 0, 1500 end
C_NamePlate.GetNamePlateForUnit = function(u) if ENEMY[u] then return CreateFrame("Frame", nil, UIParent) end end
GetPlayerInfoByGUID = function(g) local n = g:match("Player%-1%-(.+)") for _, v in pairs(ENEMY) do if v[1] == n then return v[2], v[2], "Human", "Human", 2, n, "" end end end
LOC = {}
rawset(LOCALIZED_CLASS_NAMES_MALE, "ROGUE", "Rogue")
C_LossOfControl = { GetActiveLossOfControlDataCount = function() return #LOC end, GetActiveLossOfControlData = function(i) return LOC[i] end }
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
B = NS.EnemyCds
function key(u) return (NS.PlayerKey(u)) end
function E(u) return NS.nearby[key(u)] or (NS.plateOnly and NS.plateOnly[key(u)]) end
function shown()
    local out = {}
    for _, b in ipairs(B.Icons()) do if b:IsShown() and b.c then out[#out + 1] = b.c.label .. "/" .. tostring(b.e.first or b.e.name) end end
    return table.concat(out, ",")
end
''')
check(ev('B ~= nil and B.On()'), "on to begin with")
check(ev('B.Frame() == nil or not B.Frame():IsShown()'), "nothing used: no bar")

# a buff on him (the game's news of his buffs): Ice Block – its time run back to when it came
ex('''fire("UNIT_AURA", "nameplate2", { addedAuras = { { spellId = 45438, name = "Ice Block", isHelpful = true,
    expirationTime = GetTime() + 8, duration = 10, auraInstanceID = 7, sourceUnit = "nameplate2" } } }); tick(0.2)''')
check(ev('E("nameplate2") and E("nameplate2").cds and E("nameplate2").cds["Ice Block"] ~= nil'), "Ice Block seen on Vel (a buff)")
check(ev('B.Frame():IsShown()') and ev('shown()') == "Ice Block/Vel", "on the bar, his name over it: " + str(ev('shown()')))
check(abs(ev('E("nameplate2").cds["Ice Block"].at - (T - 2)')) < 0.3, "its start: when the buff came (2 s ago)")
check(ev('B.Icons()[1].time:GetText()') in ("5m",), "the time left: " + str(ev('B.Icons()[1].time:GetText()')))

# a stun on you: Kidney Shot – the one rogue in sight
ex('LOC = { { spellID = 408, startTime = GetTime(), locType = "STUN_MECHANIC" } }; fire("LOSS_OF_CONTROL_ADDED"); tick(0.2)')
check(ev('E("nameplate1").cds and E("nameplate1").cds["Kidney Shot"] ~= nil'), "Kidney Shot on you: Shixa's, the one rogue in sight")
check(ev('shown()') == "Kidney Shot/Shixa,Ice Block/Vel", "the soonest back first: " + ev('shown()'))
ex('fire("LOSS_OF_CONTROL_UPDATE"); tick(0.2)')
check(ev('NS.cardSeen.tricksBy.cc') == 1, "the same effect again: once")

# two rogues in sight: the class alone
ex('ENEMY.nameplate3 = { "Nox", "ROGUE" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); T = T + 30')
ex('LOC = { { spellID = 408, startTime = GetTime(), locType = "STUN_MECHANIC" } }; fire("LOSS_OF_CONTROL_ADDED"); tick(0.2)')
check(ev('B.anon.ROGUE and B.anon.ROGUE.cds["Kidney Shot"] ~= nil'), "two rogues in sight: the class alone")
check("Kidney Shot/Rogue" in ev('shown()'), "shown as \"Rogue\": " + ev('shown()'))

# an interrupt on you: the game names who
ex('''fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116, "Player-1-Vel")
LOC = { { spellID = 2139, startTime = GetTime(), locType = "SCHOOL_INTERRUPT" } }; fire("LOSS_OF_CONTROL_ADDED"); tick(0.2)''')
check(ev('E("nameplate2").cds.Counterspell ~= nil'), "Counterspell on you: Vel's, as the game says")
ex('''fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116, "Player-1-Vel"); fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116, "Player-1-Vel")''')
check(ev('NS.cardSeen.tricksBy.interrupt') == 1, "the game's repeats of one interrupt: once")
# the loss of control first, the name a moment after
ex('''T = T + 40; ENEMY.nameplate4 = { "Ann", "ROGUE" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
LOC = { { spellID = 1766, startTime = GetTime(), locType = "SCHOOL_INTERRUPT" } }; fire("LOSS_OF_CONTROL_ADDED"); tick(0.2)
fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-2", 116, "Player-1-Ann"); tick(0.2)''')
check(ev('E("nameplate4") and E("nameplate4").cds.Kick ~= nil'),
      "a Kick named after its loss of control: Ann's")
check(not ev('B.anon.ROGUE.cds.Kick ~= nil and B.anon.ROGUE.cds.Kick.untilT > GetTime()'), "…not left as \"Rogue\" too")

# out of sight: gone from the bar after 10 s; everyone's with that off
ex('ENEMY = {}; tick(11, 1)')
check(not ev('B.Frame():IsShown()'), "nobody in sight for 10 s: the bar empty")
ex('NS.db.enemyCdsNear = false; B.Paint()')
check(ev('B.Frame():IsShown()') and "Ice Block/Vel" in ev('shown()'), "Only in sight off: everyone's, until they're back")
ex('NS.db.enemyCdsNear = nil')

# Unlock: made-up ones, mouse on; locked again: as it was
ex('NS.StartMove()')
check(ev('B.Frame():IsShown()') and "Kick/Shixa" in ev('shown()') and ev('WatchXEnemyCdsLabel ~= nil'), "Unlock: made-up ones to move, its label")
ex('NS.StopMove(); NS.db.enemyCdsNear = nil; ENEMY = {}; B.Paint()')
check("Shixa" not in ev('shown()'), "locked again: the made-up ones gone")
# /wx cds: a test for 20 s
ex('SlashCmdList.WATCHX("cds")')
check(ev('B.Frame():IsShown()') and ev('shown()').count(",") == 5, "/wx cds: six made-up ones")
ex('tick(21, 1)')
check(not ev('B.Frame():IsShown()'), "…gone after 20 s")
# off: none; the cooldowns still kept for the plates
ex('SlashCmdList.WATCHX("cds off")')
check(ev('NS.db.enemyCds') is False and not ev('B.Frame():IsShown()'), "/wx cds off")
ex('SlashCmdList.WATCHX("cds on")')
check(ev('NS.db.enemyCds') is True, "/wx cds on")

# the settings: its page, the main page, the setup guide, Unlock's menu and snapping, What's new, /wx commands
ex('NS.OpenWindow("enemycds")')
check(ev('WatchXEnemyCdsOptions ~= nil and WatchXEnemyCdsOptions:IsShown()'), "Settings > Enemy cooldowns")
ex('WatchXEnemyCdsOptions.test:GetScript("OnClick")(WatchXEnemyCdsOptions.test)')
check(ev('B.Frame():IsShown()'), "its Test")
ui = open("../UI.lua", encoding="utf-8").read()
check('module("Enemy cooldowns"' in ui, "on the main page")
check('Tick("Enemy cooldowns bar"' in ui, "a tick in the setup guide")
check('"WatchXEnemyCds" }' in ui and 'WatchXEnemyCds = { "Enemy cooldowns", "enemycds"' in ui, "snaps, and its Unlock menu")
check('{ "Enemy cooldowns", "A bar of the cooldowns' in ui, "What's new")
check("cds [on|off]" in open("../WatchX.lua", encoding="utf-8").read(), "/wx commands names it")
check("EnemyCds.lua" in open("../WatchX.toc", encoding="utf-8").read(), "in the toc")
check("**Enemy cooldowns**" in open("../README.md", encoding="utf-8").read(), "README")

check(errors(ev) == [], "no errors: " + str(errors(ev)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
