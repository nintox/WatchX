# Enemy cooldowns on nameplates: any spell an enemy player casts that has a cooldown (WatchX's PvP list, else the game's
# base cooldown) shows over their class icon until it's back – newest first, at most your max, none under your minimum.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.nearby = true; NS.db.plateIcons = true
ENEMY = { nameplate1 = { "Shixa", "ROGUE" } }
local oN, oC, oE, oP, oA, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], nil end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitLevel = function() return 40 end
SPELLS = { [2094] = "Blind", [1856] = "Vanish", [1769] = "Kick", [9001] = "Arcane Thing", [9002] = "Quick Jab", [116] = "Frostbolt",
    [6615] = "Free Action", [5277] = "Evasion", [2983] = "Sprint", [408] = "Kidney Shot", [14177] = "Cold Blood", [14185] = "Preparation", [13750] = "Adrenaline Rush" }
BASE = { [9001] = 45000, [9002] = 6000 }
C_Spell.GetSpellName = function(id) return SPELLS[id] or ("Spell" .. id) end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
GetSpellBaseCooldown = function(id) return BASE[id] or 0, 1500 end
PLATES = {}
C_NamePlate.GetNamePlateForUnit = function(u) if ENEMY[u] then PLATES[u] = PLATES[u] or CreateFrame("Frame", nil, UIParent) return PLATES[u] end end
local pe = NS.PaintPlateExtras; NS.PaintPlateExtras = function(f, u, ...) PF = PF or {}; PF[u] = f; return pe(f, u, ...) end
fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
function key(u) return (NS.PlayerKey(u)) end
function cast(u, id) fire("UNIT_SPELLCAST_SUCCEEDED", u, "Cast-" .. id, id) end
function E() return NS.nearby[key("nameplate1")] end
function icons() local n, first = 0, nil for _, b in ipairs(PF and PF.nameplate1 and PF.nameplate1.cds or {}) do if b:IsShown() then n = n + 1; first = first or b.spell end end return n, first end
function ncd() local n = 0 for _ in pairs(E() and E().cds or {}) do n = n + 1 end return n end
''')
ex('cast("nameplate1", 2094); tick(0.3)')
check(ev('E() and E().cds and E().cds.Blind ~= nil'), "Blind seen")
# the spell hidden (an enemy's on Forever, almost always): read from the cast's GUID – before, never seen
ex(r'''
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-3-4170-0-7-1856-0000ABCDEF", id); tick(0.3)
''')
check(ev('E().cds.Vanish ~= nil'), "the spell hidden, read from the cast's GUID: Vanish seen all the same")
ex('E().cds.Vanish = nil; E().cdLatest = E().cds.Blind; NS.UpdatePlates(); tick(0.2)')   # (as it was, for the rest)
check(abs(ev('E().cds.Blind.untilT - T') - 299.7) < 0.5, "back in 5 min (WatchX's list)")
check(ev('(icons())') == 1 and ev('select(2, icons())') == "Blind", "its icon over Shixa's class icon")
ex('cast("nameplate1", 9001); tick(0.3)')
check(ev('E().cds["Arcane Thing"] ~= nil') and abs(ev('E().cds["Arcane Thing"].dur') - 45) < 0.01, "not in the list: the game's own cooldown (45 s)")
check(ev('select(2, icons())') == "Arcane Thing", "newest first")
ex('cast("nameplate1", 9002); cast("nameplate1", 116); tick(0.3)')
check(ev('E().cds["Quick Jab"] == nil') and ev('E().cds.Frostbolt == nil'), "under 10 s, or no cooldown: not shown")
ex('NS.db.cdMin = 5; cast("nameplate1", 9002); tick(0.3); NS.db.cdMin = nil')
check(ev('E().cds["Quick Jab"] ~= nil'), "your minimum lower (5 s): shown")
ex('U0 = E().cds.Blind.untilT; tick(1); cast("nameplate1", 2094); tick(0.3)')
check(ev('E().cds.Blind.untilT') > ev('U0'), "used again later: its time starts over")
ex('U1 = E().cds.Blind.untilT; fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-2094b", 2094)')
check(ev('E().cds.Blind.untilT') == ev('U1'), "the same cast twice (another token): one")
ex('cast("nameplate1", 6615); tick(0.3)')
check(ev('E().cds["Free Action"] == nil') and ev('E().potion ~= nil'), "a potion: a potion, not a cooldown")
for sid in [1856, 1769, 5277, 2983, 408, 14177]:
    ex('cast("nameplate1", %d); tick(0.2)' % sid)
check(ev('(icons())') == 6, "at most 6 on a plate (normal)")
ex('NS.db.plateCdMax = 3; NS.UpdatePlates()')
check(ev('(icons())') == 3, "your max (3)")
ex('NS.db.plateCdMax = nil; tick(12, 1)')
check(ev('E().cds.Kick ~= nil') and ev('E().cds.Kick.untilT') <= ev('T'), "Kick back after 10 s")
ex('NS.UpdatePlates()')
ex('KICKSHOWN = false; for _, b in ipairs(PF.nameplate1.cds) do if b:IsShown() and b.spell == "Kick" then KICKSHOWN = true end end')
check(not ev('KICKSHOWN'), "back: its icon gone")
ex('NS.db.plateCooldowns = false; cast("nameplate1", 13750); tick(0.3)')
check(ev('E().cds["Adrenaline Rush"] ~= nil'), "off on the plates, the enemy cooldowns bar on: still tracked (for the bar)")
ex('E().cds["Adrenaline Rush"] = nil; NS.db.enemyCds = false; cast("nameplate1", 13750); tick(0.3)')
check(ev('E().cds["Adrenaline Rush"] == nil'), "both off: not tracked")
ex('NS.db.enemyCds = nil')
ex('NS.UpdatePlates()')
check(ev('(icons())') == 0, "switched off: no icons")
ex('NS.db.plateCooldowns = nil')
# /wx plates test: Kick, Blind, Vanish over your target's class icon
ex('local oG3 = UnitGUID; UnitGUID = function(u) if u == "target" then return "Player-1-Shixa" end return oG3(u) end; UnitIsUnit = function(a, b) return a == "nameplate1" and b == "target" end; local oE2 = UnitExists; UnitExists = function(u) return u == "target" or oE2(u) end; SlashCmdList.WATCHX("plates test"); tick(0.3); NS.UpdatePlates()')
ex('DEMO = {} for _, b in ipairs(PF.nameplate1.cds) do if b:IsShown() then DEMO[#DEMO + 1] = b.spell end end')
check(ev('#DEMO') == 3, "/wx plates test: three cooldowns on the plate: " + str(list(ev('DEMO').values())))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("cooldowns:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
