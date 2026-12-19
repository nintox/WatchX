# Rebuff icons through a /reload in a battleground: the game hides your buffs there, so the ones WatchX saw (and
# cast) were only in its memory, and a reload forgot them (seen in game: Arcane Intellect and Ice Armor asked for
# right after one). Now they're saved as you log out (a reload too) and back after it, by the clock: with the time
# they had left, only within 10 minutes. A death before the reload took them: none saved then.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

SETUP = r'''
UnitClass = function(u) return "Mage", "MAGE" end
KNOWN = { ["Ice Armor"] = 101, ["Arcane Intellect"] = 103 }
IDS = { [101] = "Ice Armor", [103] = "Arcane Intellect" }
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(n) if KNOWN[n] then return { name = n, iconID = KNOWN[n] } end end
C_Spell.GetSpellTexture = function(n) return KNOWN[n] end
C_Spell.GetSpellName = function(id) return IDS[id] or ("Spell" .. tostring(id)) end
GetSpellInfo = function(n) if KNOWN[n] then return n end return IDS[n] end
C_Secrets = C_Secrets or {}
C_Secrets.ShouldAurasBeSecret = function() return HIDDEN end
IsInInstance = function() return INSIDE ~= "none", INSIDE end
DEAD = false
UnitIsDeadOrGhost = function(u) return u == "player" and DEAD end
INST = 0
function A(name) INST = INST + 1; return { name = name, spellId = KNOWN[name] or 1, auraInstanceID = INST, expirationTime = T + 1500, duration = 1800, applications = 0 } end
function VIS(b) while b do if not b:IsShown() then return false end b = b:GetParent() end return true end
function shown() local t = {} for _, b in ipairs(WatchXRebuff and WatchXRebuff.icons or {}) do if VIS(b) then t[#t + 1] = b.line end end return table.concat(t, ",") end
function SER(v)
  if type(v) == "table" then local p = {} for k, x in pairs(v) do p[#p + 1] = "[" .. SER(k) .. "]=" .. SER(x) end return "{" .. table.concat(p, ",") .. "}" end
  if type(v) == "string" then return string.format("%q", v) end
  return tostring(v)
end
'''

CLOCK = [1700000000]
def session(saved, inside):
    """A game session: WatchX loaded with what the last one saved (WatchXDB), in a battleground or out. The clock goes
    on from the last session (each starts its own T at 0)"""
    CLOCK[0] += 200
    lua, ex, ev = load(SETUP + 'HIDDEN = %s; INSIDE = "%s"' % ("true" if inside == "pvp" else "false", inside)
                       + "\nfunction time() return %d + math.floor(T) end" % CLOCK[0]
                       + ("\nWatchXDB = " + saved if saved else ""))
    return lua, ex, ev

# out in the world with both up, into a battleground (the read hides them now), then a /reload
lua, ex, ev = session(None, "none")
ex('AURAS = { A("Arcane Intellect"), A("Ice Armor") }; NS.AddRebuff("Ice Armor"); NS.AddRebuff("Arcane Intellect"); tick(12, 0.5)')
check(ev('shown()') == "", "out in the world, both up: no icons (%s)" % ev('shown()'))
ex('INSIDE = "pvp"; HIDDEN = true; AURAS = { A("Preparation") }; fire("PLAYER_ENTERING_WORLD"); NS.auraGen = (NS.auraGen or 0) + 1; tick(12, 0.5)')
check(ev('shown()') == "", "in a battleground, the read hiding them: no icons (%s)" % ev('shown()'))
ex('fire("PLAYER_LOGOUT")')
saved = ev('SER(WatchXDB)')
check(ev('WatchXDB.rebuffKeep and WatchXDB.rebuffKeep.kept["arcane intellect"] and WatchXDB.rebuffKeep.kept["ice armor"] and true'),
      "a /reload: both saved as you log out")

# after the reload, still in the battleground: both still on
lua, ex, ev = session(saved, "pvp")
ex('AURAS = { A("Preparation") }; NS.auraGen = (NS.auraGen or 0) + 1; tick(12, 0.5)')
check(ev('shown()') == "", "after the reload in the battleground: both still counted as on, no icons (%s)" % ev('shown()'))
check(ev('WatchXDB.rebuffKeep') is None, "…what was saved used up")

# you die there, then a /reload: nothing saved, both asked for after it
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "a death there: both icons (%s)" % ev('shown()'))
ex('fire("PLAYER_LOGOUT")')
saved2 = ev('SER(WatchXDB)')
lua, ex, ev = session(saved2, "pvp")
ex('AURAS = { A("Preparation") }; NS.auraGen = (NS.auraGen or 0) + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "…a reload after the death: both still asked for (%s)" % ev('shown()'))

# saved long ago (a login the next day): not brought back
lua, ex, ev = session(saved.replace('["t"]=', '["t"]=-3600+'), "pvp")
ex('AURAS = { A("Preparation") }; NS.auraGen = (NS.auraGen or 0) + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "saved an hour before: not brought back (%s)" % ev('shown()'))

# how long a buff lasts, kept always (seen in game: a 2 hour Arcane Brilliance given in a battleground counted as 30 min)
lua, ex, ev = session(None, "none")
ex('''AURAS = { A("Ice Armor"), { name = "Arcane Brilliance", spellId = 104, auraInstanceID = 99, expirationTime = T + 7000, duration = 7200, applications = 0 } }
NS.AddRebuff("Ice Armor"); NS.AddRebuff("Arcane Intellect"); tick(12, 0.5); fire("PLAYER_LOGOUT")''')
long = ev('SER(WatchXDB)').replace('["t"]=', '["t"]=-86400+')
lua, ex, ev = session(long, "pvp")
ex('AURAS = { A("Preparation") }; NS.auraGen = (NS.auraGen or 0) + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "a day later in a battleground: both asked for (%s)" % ev('shown()'))
ex('GetCurrentCombatTextEventInfo = function() return "Arcane Brilliance" end; fire("COMBAT_TEXT_UPDATE", "AURA_START"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor", "…another mage's Arcane Brilliance there: counts as Intellect (%s)" % ev('shown()'))
ex('tick(2400, 5); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor", "…40 minutes on: still on, it lasts 2 hours (%s)" % ev('shown()'))

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("rebuff reload:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
