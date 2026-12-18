# In a battleground or arena the game hides your auras from addons for the whole game, out of a fight too (its
# C_Secrets.ShouldAurasBeSecret says so). Then "no such aura" means "can't tell", never "it's gone": procs, the
# aura news, dispels and the buff checks keep what they heard, as in a fight. Outside one, as before.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

lua, ex, ev = load(r'''
COMBAT = false
function InCombatLockdown() return COMBAT end
SECRET_AURAS = false
C_Secrets = { ShouldAurasBeSecret = function() return SECRET_AURAS end, ShouldCooldownsBeSecret = function() return SECRET_AURAS end }
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end
C_UnitAuras.GetAuraDataByAuraInstanceID = function() return nil end
SECRET = setmetatable({}, { __mode = "k" })
function issecretvalue(v) return v ~= nil and SECRET[v] == true end
''')

# the game's word
check(ev('NS.AurasHidden()') is False, "out of a battleground, out of a fight: auras readable")
ex('SECRET_AURAS = true')
check(ev('NS.AurasHidden()') is True and ev('NS.CooldownsHidden()') is True, "a battleground (the game says auras are hidden): hidden, out of a fight too")
check(ev('NS.AurasUnsure()') is True, "…your buffs can't be trusted then (buff warnings, rebuff wait)")
ex('SECRET_AURAS = false; COMBAT = true')
check(ev('NS.AurasHidden()') is True, "a fight: hidden")
ex('COMBAT = false')
# no C_Secrets: the game's addon limits for a PvP game, else the battle itself
ex('C_Secrets = nil; Enum = Enum or {}; Enum.AddOnRestrictionType = { PvPMatch = 3 }; MATCH = true; '
   'C_RestrictedActions = { IsAddOnRestrictionActive = function(t) return t == 3 and MATCH end }')
check(ev('NS.AurasHidden()') is True and ev('NS.InPvPGame()') is True, "no C_Secrets: a PvP game on (the game's addon limits) counts")
ex('MATCH = false')
check(ev('NS.AurasHidden()') is False, "…the game over: readable again")
ex('C_RestrictedActions = nil; C_PvP = C_PvP or {}; C_PvP.IsActiveBattlefield = function() return true end')
check(ev('NS.InPvPGame()') is True, "…nor that: in a battle counts")
ex('C_PvP.IsActiveBattlefield = function() return false end')
ex('C_Secrets = { ShouldAurasBeSecret = function() return SECRET_AURAS end, ShouldCooldownsBeSecret = function() return SECRET_AURAS end }')

# the aura news: a full update in a battleground out of a fight keeps what was heard
ex('NS.AuraNews("player", { addedAuras = { { spellId = 48108, auraInstanceID = 501, applications = 1 } } })')
check(ev('NS.AuraHeld("player", 48108) ~= nil'), "a proc heard of (the game's news)")
ex('SECRET_AURAS = true; NS.AuraNews("player", { isFullUpdate = true })')
check(ev('NS.AuraHeld("player", 48108) ~= nil'), "a battleground, out of a fight: the game reads all again – the proc is kept")
ex('NS.AuraNews("player", { updatedAuraInstanceIDs = { 501 } })')
check(ev('NS.AuraHeld("player", 48108) ~= nil'), "…its update with no answer from the game: still kept")
ex('SECRET_AURAS = false; NS.AuraNews("player", { updatedAuraInstanceIDs = { 501 } })')
check(ev('NS.AuraHeld("player", 48108) == nil'), "outside: no answer means it's gone, as before")

# procs: asked "do you have it?" in a battleground the game says nil – nothing forgotten for that
ex('FORGOT = 0; local f = NS.AuraForget; NS.AuraForget = function(...) FORGOT = FORGOT + 1; return f(...) end')
ex('NS.db.procOn = true; SECRET_AURAS = true; fire("UNIT_AURA", "player", { addedAuras = {} }); tick(1, 0.1)')
check(ev('FORGOT') == 0, "procs in a battleground out of a fight: none forgotten for a nil answer (%s)" % ev('FORGOT'))
ex('SECRET_AURAS = false; fire("UNIT_AURA", "player", { addedAuras = {} }); tick(1, 0.1)')
check(ev('FORGOT') > 0, "…outside one: the nil answer is true, they're forgotten (%s)" % ev('FORGOT'))

# whispers: in a battleground the game hides them from addons – counted, told of once you're out
ex('PRINTS = {}; local p = NS.Print; NS.Print = function(m, ...) PRINTS[#PRINTS + 1] = tostring(m); return p(m, ...) end')
ex('NS.db.whispers = true; C_PvP.IsActiveBattlefield = function() return true end')
ex('for i = 1, 2 do local m, w = {}, {}; SECRET[m] = true; SECRET[w] = true; fire("CHAT_MSG_WHISPER", m, w) end')
ex('fire("PLAYER_ENTERING_WORLD", false, false)')
check(not any("whispers came" in str(l) for l in ev('PRINTS').values()), "a whisper hidden in the battleground: nothing said while still in it")
ex('C_PvP.IsActiveBattlefield = function() return false end; fire("PLAYER_ENTERING_WORLD", false, false)')
said = [str(l) for l in ev('PRINTS').values()]
check("2 whispers came in the battleground. The game hides whispers from addons there, so read them in your chat window." in said,
      "out of it: how many came, and where to read them (%s)" % said[-1:])
ex('fire("PLAYER_ENTERING_WORLD", false, false)')
check(len([l for l in ev('PRINTS').values() if "whispers came" in str(l)]) == 1, "…said once")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("bg hidden:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
