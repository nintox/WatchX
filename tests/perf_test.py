# Performance in a fight: the work a battleground brings (40 plates, every unit's auras, the same aura on several
# tokens) done once, and only where it shows – checked by counting the work, not by timing it.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.nearby = true; NS.db.plateIcons = true
ENEMY = { nameplate1 = { "Gorm", "WARRIOR" }, nameplate2 = { "Lissa", "DRUID" } }
local oN, oC, oE, oP, oA, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], nil end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitLevel = function() return 40 end
SPELLS = { [6615] = "Free Action" }
C_Spell.GetSpellName = function(id) return SPELLS[id] or ("Spell" .. id) end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
PLATES = {}
C_NamePlate.GetNamePlateForUnit = function(u) if ENEMY[u] then PLATES[u] = PLATES[u] or CreateFrame("Frame", nil, UIParent) return PLATES[u] end end
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
tick(0.5)
-- counters
N = { unit = 0, sweep = 0, timers = 0, safe = {}, combo = 0 }
local up, ups = NS.UpdatePlateUnit, NS.UpdatePlates
NS.UpdatePlateUnit = function(...) N.unit = N.unit + 1 return up(...) end
NS.UpdatePlates = function(...) N.sweep = N.sweep + 1 return ups(...) end
local after = C_Timer.After
C_Timer.After = function(...) N.timers = N.timers + 1 return after(...) end
local safe = NS.Safe
NS.Safe = function(label, ...) N.safe[label] = (N.safe[label] or 0) + 1 return safe(label, ...) end
local uc = NS.UpdateCombo
NS.UpdateCombo = function(...) N.combo = N.combo + 1 if uc then return uc(...) end end
function reset() N.unit, N.sweep, N.timers, N.safe, N.combo = 0, 0, 0, {}, 0 end
''')

# 1) a potion: the plate once – the same one again on every token: nothing more
ex('reset(); fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-1", 6615)')
check(ev('N.unit') == 1, "a potion drunk: his plate painted (%s)" % ev('N.unit'))
ex('reset(); for i = 1, 3 do fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-1", 6615) end')
check(ev('N.unit') == 0 and ev('N.timers') == 0, "…the same one again on other tokens: no repaint, no timer (%s, %s)" % (ev('N.unit'), ev('N.timers')))

# 2) all the plates again: asked many times in one frame – done once
ex('reset(); for i = 1, 6 do NS.PlatesSoon() end')
check(ev('N.sweep') == 0, "plates again: not at once")
ex('tick(0.1)')
check(ev('N.sweep') == 1, "…once on the next frame for six asks (%s)" % ev('N.sweep'))

# 3) UNIT_AURA for a unit no one reads (a boss, an arena enemy, the pet): not even into ns.Safe
ex('reset(); fire("UNIT_AURA", "boss1", {}); fire("UNIT_AURA", "arena2", {}); fire("UNIT_AURA", "pet", {})')
check((ev('N.safe["nameplate icons"]') or 0) == 0, "auras of units no one reads: dropped at the door")
ex('reset(); fire("UNIT_AURA", "nameplate1", {})')
check((ev('N.safe["nameplate icons"]') or 0) == 1, "…a plate's: read")
ex('reset(); IsInRaid = function() return true end; fire("UNIT_AURA", "party2", {}); fire("UNIT_AURA", "raid7", {}); IsInRaid = function() return false end')
check((ev('N.safe["nameplate icons"]') or 0) == 1, "…in a raid the party's not again (they come as raidN too)")

# 4) combo points: anyone's plate coming or going – only your target's matters
ex('reset(); TGT = nil; UnitIsUnit = function(a, b) return a == b or (TGT and ((a == TGT and b == "target") or (b == TGT and a == "target"))) or false end')
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")')
check(ev('N.combo') == 0, "combo points: someone else's plate – nothing laid out (%s)" % ev('N.combo'))
ex('TGT = "nameplate1"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('N.combo') == 1, "…your target's plate: laid out")

errs = errors(ev)
check(not errs, "no Lua errors " + str(errs))
print("perf:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
