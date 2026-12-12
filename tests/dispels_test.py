# Dispels: a line mid-screen when you (or your pet) dispel something – what went, off whom – and when an enemy
# dispels a buff off you, and who. No combat log on Forever: pieced together from UNIT_AURA's news (what went) and
# who cast what at that moment. Not for a buff that ran out, a shield a hit broke, a warrior's cast or nobody's.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
UNITS = {}    -- unit -> { name, class, foe, player }
AU = {}       -- unit -> { HELPFUL = {...}, HARMFUL = {...} }
AIMS = {}     -- "nameplate1target" -> true: they have you targeted
local oE, oN, oC, oP = UnitExists, UnitName, UnitClass, UnitIsPlayer
UnitExists = function(u) return u == "player" or UNITS[u] ~= nil end
UnitName = function(u) if UNITS[u] then return UNITS[u].name end if u == "player" then return "Me" end return oN(u) end
UnitClass = function(u) if UNITS[u] then return UNITS[u].class, UNITS[u].class end if u == "player" then return "Mage", "MAGE" end return oC(u) end
UnitIsPlayer = function(u) if UNITS[u] then return UNITS[u].player ~= false end return u == "player" end
UnitCanAttack = function(a, u) return UNITS[u] ~= nil and UNITS[u].foe == true end
UnitIsEnemy = function(a, u) return UNITS[u] ~= nil and UNITS[u].foe == true end
UnitIsUnit = function(a, b) if a == b then return true end if b == "player" and AIMS[a] then return true end return false end
UnitCreatureFamily = function(u) return UNITS[u] and UNITS[u].family end
UnitIsDead = function() return false end
C_UnitAuras.GetAuraDataByIndex = function(u, i, f) local l = AU[u] and AU[u][f or "HELPFUL"]; return l and l[i] end
C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, inst)
  for _, f in ipairs({ "HELPFUL", "HARMFUL" }) do for _, a in ipairs((AU[u] or {})[f] or {}) do if a.auraInstanceID == inst then return a end end end
end
PLAYED = {}
NS.PlayChoice = function(k) PLAYED[#PLAYED + 1] = k; return true end
function aura(inst, name, id, left, help) return { auraInstanceID = inst, name = name, spellId = id, expirationTime = left and (T + left) or 0, duration = left and 1800 or 0, isHelpful = help ~= false, icon = 135000 + id } end
function lines()
  local t = {}
  for _, f in ipairs(FRAMES) do
    if f.__parent == _G.WatchXDispels and f.text and f:IsShown() then t[#t + 1] = f end
  end
  table.sort(t, function(a, b) return (a.t or 0) > (b.t or 0) end)
  local s = {}
  for _, f in ipairs(t) do s[#s + 1] = (f.text:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
  return table.concat(s, " / ")
end
function clear() for _, f in ipairs(FRAMES) do if _G.WatchXDispels and f.__parent == _G.WatchXDispels and f.text then f:Hide() end end end
-- you: Fortitude (half an hour left), Ice Barrier, Clearcasting
AU.player = { HELPFUL = { aura(77, "Power Word: Fortitude", 1243, 1500), aura(78, "Ice Barrier", 11426, 50), aura(79, "Arcane Intellect", 1459, 1500) } }
fire("PLAYER_ENTERING_WORLD")
-- your target: an enemy paladin with Blessing of Freedom
UNITS.target = { name = "Kessa", class = "PALADIN", foe = true }
AU.target = { HELPFUL = { aura(55, "Blessing of Freedom", 1044, 12), aura(56, "Devotion Aura", 465, nil) } }
fire("PLAYER_TARGET_CHANGED")
''')

# 1) your Dispel Magic takes Blessing of Freedom off your target
ex('fire("UNIT_SPELLCAST_SENT", "player", "Kessa", "Cast-1", 527); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 527)')
ex('table.remove(AU.target.HELPFUL, 1); fire("UNIT_AURA", "target", { removedAuraInstanceIDs = { 55 } }); tick(0.7, 0.1)')
check(ev('lines()') == "You dispelled Blessing of Freedom off Kessa", "your dispel: what went, off whom (" + str(ev('lines()')) + ")")
ex('clear(); tick(3)')

# 2) a buff that ran out just then isn't yours
ex('AU.target.HELPFUL = { aura(57, "Renew", 139, 0.2) }; fire("UNIT_AURA", "target", { addedAuras = { AU.target.HELPFUL[1] } })')
ex('fire("UNIT_SPELLCAST_SENT", "player", "Kessa", "Cast-2", 527); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 527)')
ex('AU.target.HELPFUL = {}; fire("UNIT_AURA", "target", { removedAuraInstanceIDs = { 57 } }); tick(0.7, 0.1)')
check(ev('lines()') == "", "a buff that ran out at that moment: not yours (" + str(ev('lines()')) + ")")
ex('clear(); tick(3)')

# 3) a friend's Polymorph, cleansed (clicked on the party frame)
ex(r'''
UNITS.party1 = { name = "Ann", class = "WARRIOR" }
AU.party1 = { HARMFUL = { aura(300, "Polymorph", 118, 40, false) } }
fire("UNIT_SPELLCAST_SENT", "player", "Ann", "Cast-3", 4987); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 4987)
AU.party1.HARMFUL = {}; fire("UNIT_AURA", "party1", { removedAuraInstanceIDs = { 300 } }); tick(0.7, 0.1)
''')
check(ev('lines()') == "You dispelled Polymorph from Ann", "Cleanse on a friend: the debuff, from them (" + str(ev('lines()')) + ")")
ex('clear(); tick(3)')

# 4) your felhunter's Devour Magic
ex('AU.target.HELPFUL = { aura(58, "Power Word: Shield", 10901, 25) }; fire("UNIT_AURA", "target", { addedAuras = { AU.target.HELPFUL[1] } })')
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "pet", "Cast-4", 19736); AU.target.HELPFUL = {}; fire("UNIT_AURA", "target", { removedAuraInstanceIDs = { 58 } }); tick(0.7, 0.1)')
check(ev('lines()') == "You dispelled Power Word: Shield off Kessa", "your pet's Devour Magic (" + str(ev('lines()')) + ")")
ex('clear(); tick(3)')

# 5) an enemy priest's Dispel Magic takes your Fortitude
ex(r'''
UNITS.nameplate1 = { name = "Grim", class = "PRIEST", foe = true }; AIMS.nameplate1target = true
PLAYED = {}
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-5", 527)
table.remove(AU.player.HELPFUL, 1); fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 77 } }); tick(0.7, 0.1)
''')
check(ev('lines()') == "Grim dispelled your Power Word: Fortitude", "an enemy's Dispel Magic: who, and which buff (" + str(ev('lines()')) + ")")
check(ev('PLAYED[1]') == "alarm1", "with its sound")
ex('clear(); tick(3)')

# 6) in a fight the spell's hidden: an enemy priest's instant at that moment, Arcane Intellect gone – shown
ex(r'''
COMBAT = true
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-6", id)
AU.player.HELPFUL = { AU.player.HELPFUL[1] }; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 79 } }); tick(0.7, 0.1)
''')
check(ev('lines()') == "Grim dispelled your Arcane Intellect", "spell hidden, a priest's instant: shown (" + str(ev('lines()')) + ")")
ex('clear(); tick(3)')
# 6b) ...but killed by it (or as it went off): every buff goes at death – none of them "dispelled"
ex(r'''
AU.player.HELPFUL[#AU.player.HELPFUL + 1] = aura(91, "Mark of the Wild", 1126, 1500)
fire("UNIT_AURA", "player", { addedAuras = { aura(91, "Mark of the Wild", 1126, 1500) } }); tick(3)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-6b", id)
local dg = UnitIsDeadOrGhost; UnitIsDeadOrGhost = function(u) return u == "player" end
AU.player.HELPFUL = {}; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 91 } }); tick(0.7, 0.1)
UnitIsDeadOrGhost = dg
''')
check(ev('lines()') == "", "spell hidden, a priest's instant, and you died: the buffs gone at death not shown (" + str(ev('lines()')) + ")")
ex('clear(); tick(3)')

# 7) ...but a shield gone then was broken by a hit (Smite, Shadow Word: Pain …)
ex(r'''
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-7", id)
AU.player.HELPFUL = {}; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 78 } }); tick(0.7, 0.1)
''')
check(ev('lines()') == "", "spell hidden, Ice Barrier gone: a hit broke it – nothing (" + str(ev('lines()')) + ")")
# ...yet the enemy's spell shown as Dispel Magic: the shield too
ex(r'''
AU.player.HELPFUL = { aura(80, "Ice Barrier", 11426, 55) }; fire("UNIT_AURA", "player", { addedAuras = { AU.player.HELPFUL[1] } }); tick(1)
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-8", 527)
AU.player.HELPFUL = {}; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 80 } }); tick(0.7, 0.1)
''')
check(ev('lines()') == "Grim dispelled your Ice Barrier", "Dispel Magic shown: the shield it took (" + str(ev('lines()')) + ")")
ex('clear(); tick(3)')

# 8) a warrior's instant (spell hidden) can't dispel; a buff gone with no enemy casting: nothing
ex(r'''
UNITS.nameplate2 = { name = "Brak", class = "WARRIOR", foe = true }; AIMS.nameplate2target = true
AU.player.HELPFUL = { aura(81, "Mark of the Wild", 9885, 1500), aura(82, "Thorns", 9910, 500) }
fire("UNIT_AURA", "player", { addedAuras = AU.player.HELPFUL }); tick(1)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate2", "Cast-9", id)
AU.player.HELPFUL = { AU.player.HELPFUL[2] }; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 81 } }); tick(3, 0.1)
AU.player.HELPFUL = {}; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 82 } }); tick(0.7, 0.1)
''')
check(ev('lines()') == "", "a warrior's hidden instant, or nobody casting: nothing (" + str(ev('lines()')) + ")")
# 9) a priest who has someone else targeted wasn't after you
ex(r'''
AU.player.HELPFUL = { aura(83, "Divine Spirit", 27841, 1500) }; fire("UNIT_AURA", "player", { addedAuras = AU.player.HELPFUL }); tick(1)
AIMS.nameplate1target = nil
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-10", 527)
AU.player.HELPFUL = {}; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 83 } }); tick(0.7, 0.1)
COMBAT = false
''')
check(ev('lines()') == "", "a priest's dispel at someone else: nothing (" + str(ev('lines()')) + ")")
why = "\n".join(str(ev('NS.DispelSeen()[%d]' % i)) for i in range(1, int(ev('#NS.DispelSeen()')) + 1))
print("    " + why.replace("\n", "\n    "))
check("a shield" in why and "no enemy dispel" in why, "/wx dispel why: why each one was or wasn't shown")

# 10) switched off: nothing
ex(r'''
NS.db.dispels = false
AU.player.HELPFUL = { aura(84, "Blessing of Kings", 20217, 500) }; fire("UNIT_AURA", "player", { addedAuras = AU.player.HELPFUL }); tick(1)
AIMS.nameplate1target = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-11", 527)
AU.player.HELPFUL = {}; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 84 } }); tick(0.7, 0.1)
NS.db.dispels = nil
''')
check(ev('lines()') == "", "switched off: nothing")

# 11) /wx dispel: a test of both; Unlock bars: both, to drag
ex('NS.DispelTest(); tick(1, 0.1)')
check(ev('lines()') == "Enemy 2 dispelled your Ice Barrier / You dispelled Blessing of Freedom off Enemy 3", "/wx dispel: both lines (" + str(ev('lines()')) + ")")
ex('clear(); NS.DispelMove(true)')
check(ev('lines()').count("dispelled") == 4, "Unlock bars: all four lines – the box you drag is what shows (" + str(ev('lines()')) + ")")
ex('NS.DispelMove(false)')
check(ev('lines()') == "", "locked: gone")
check(ev('NS.IsShieldAura(11426, "Ice Barrier")') and not ev('NS.IsShieldAura(1243, "Power Word: Fortitude")'), "Shield tells what a shield is")

err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("dispels_test:", "FAIL" if fails else "PASS")
sys.exit(1 if fails else 0)
