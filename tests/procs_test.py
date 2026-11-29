# Class procs: big text and the spell's icon when a proc is up – reactive abilities (only usable now) and proc buffs
# (asked by spell ID, works in a fight); once per time it comes up, not at login, not with no enemy targeted.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
USABLE, BUFF, KNOWN = {}, {}, { Overpower = true, Revenge = true, Execute = true }
UnitClass = function() return "Warrior", "WARRIOR" end
C_Spell.GetSpellInfo = function(n) if type(n) == "number" or KNOWN[n] then return { name = n } end end
C_Spell.IsSpellUsable = function(n) return USABLE[n] == true, false end
C_UnitAuras.GetPlayerAuraBySpellID = function(id) if BUFF[id] then return { spellId = id } end end
FOE = true
UnitExists = function(u) return u == "target" and FOE end
UnitCanAttack = function(a, b) return b == "target" and FOE end
UnitIsDead = function() return false end
UnitIsDeadOrGhost = function() return false end
function shown() return WatchXProc and WatchXProc:IsShown() and WatchXProc.text:GetText() or "" end
NS.db.procText = true   -- (the name on: what these checks read; the default is just the icon – tested at the end)
''')
ex('USABLE.Execute = true; fire("PLAYER_ENTERING_WORLD"); tick(0.2, 0.1)')
check(ev('shown()') == "", "at login: what's already usable isn't shouted")
ex('USABLE.Execute = false; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1); USABLE.Revenge = true; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
check(ev('shown()') == "REVENGE!", "Revenge usable: REVENGE! " + str(ev('shown()')))
check(ev('WatchXProc.fade:IsPlaying()'), "and fades by itself (the game's animation)")
check(ev('WatchXProc.glowPulse[1]:IsPlaying()') and ev('#WatchXProc.rim') == 4, "a gold frame and a pulsing glow round the icon (like a lit button)")
ex('tick(2.5, 0.25)')
ex('WatchXProc:Hide(); fire("SPELL_UPDATE_USABLE"); tick(0.3, 0.1)')
check(ev('shown()') == "", "still usable: not again")
# in a fight, asked 4 times a second (Execute: the target dropping under 20% may not say so)
ex('fire("PLAYER_REGEN_DISABLED"); USABLE.Execute = true; tick(0.4, 0.1)')
check(ev('shown()') == "EXECUTE!", "a fight: Execute found by the ticker: " + str(ev('shown()')))
ex('WatchXProc:Hide(); FOE = false; USABLE.Overpower = true; fire("PLAYER_TARGET_CHANGED"); tick(0.4, 0.1)')
check(ev('shown()') == "", "no enemy targeted: nothing")
ex('FOE = true; fire("PLAYER_TARGET_CHANGED"); tick(0.4, 0.1)')
check(ev('shown()') == "OVERPOWER!", "an enemy again: OVERPOWER! " + str(ev('shown()')))
ex('fire("PLAYER_REGEN_ENABLED")')
# a mage: Clearcasting by its spell ID (the buff is hidden in a fight, but the game says it's there)
ex('WatchXProc:Hide(); UnitClass = function() return "Mage", "MAGE" end; fire("SPELLS_CHANGED"); tick(0.2, 0.1); BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('shown()') == "CLEARCASTING!", "mage: CLEARCASTING! " + str(ev('shown()')))
ex('WatchXProc:Hide(); BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(2.5, 0.1); BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('shown()') == "CLEARCASTING!", "it comes up again: shown again")
# Forever's mage procs: Fingers of Frost with what to press; Heating Up only at 3 stacks; Freeze on the target
ex('WatchXProc:Hide(); BUFF[400670] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('shown()') == "FINGERS OF FROST!" and "Ice Lance" in str(ev('WatchXProc.press:GetText()')), "Fingers of Frost, → Ice Lance under it: " + str(ev('shown()')) + " / " + str(ev('WatchXProc.press:GetText()')))
ex('WatchXProc:Hide(); local o = C_UnitAuras.GetPlayerAuraBySpellID; HEAT = 1; C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 400625 then return { spellId = id, applications = HEAT } end return o(id) end; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('shown()') == "", "Heating Up, 1 stack: not yet")
ex('HEAT = 3; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('shown()') == "HEATING UP!", "Heating Up at 3: shown: " + str(ev('shown()')))
ex('WatchXProc:Hide(); FROZEN = false; C_UnitAuras.GetUnitAuraInstanceIDs = function(u, f, id) if u == "target" and FROZEN and id == 122 then return { 7 } end return {} end; fire("UNIT_AURA", "target"); tick(0.2, 0.1); FROZEN = true; fire("UNIT_AURA", "target"); tick(0.2, 0.1)')
check(ev('shown()') == "FREEZE!" and "Ice Lance" in str(ev('WatchXProc.press:GetText()')), "Frost Nova on the target: FREEZE! → Ice Lance: " + str(ev('shown()')))
ex('C_UnitAuras.GetUnitAuraInstanceIDs = nil')
# the game's own proc glow, any class
ex('WatchXProc:Hide(); C_Spell.GetSpellName = function(id) return id == 99 and "Arcane Surge" or nil end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('shown()') == "ARCANE SURGE!", "the game's proc glow: shown too: " + str(ev('shown()')))
# one taken off on its page: not that one; the game's own glows can be off too
ex('WatchXProc:Hide(); NS.db.procOff = { Clearcasting = true }; BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(2.5, 0.1); BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('shown()') == "", "Clearcasting unticked: not shown")
ex('NS.db.procOff = nil; NS.db.procGame = false; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('shown()') == "", "the game's own off: not shown")
ex('NS.db.procGame = nil')
# its page under General, a tick per proc of your class
ex('NS.OpenProcSettings()')
check(ev('WatchXProcOptions and WatchXProcOptions:IsShown()'), "its page opens (General > Class procs)")
ex('if WatchXSettings then WatchXSettings:Hide() end')
# off
ex('WatchXProc:Hide(); NS.db.procs = false; BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(2.5, 0.1); BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('shown()') == "", "switched off: nothing")
ex('NS.db.procs = nil; CHATLINES = {}; SlashCmdList.WATCHX("procs"); tick(0.1, 0.1)')
check(ev('shown()') == "MISSILE BARRAGE!" and any("Class procs" in str(l) for l in ev('CHATLINES').values()), "/wx procs: a test")
ex('tick(3, 0.25); NS.StartMove(true)')
check(ev('WatchXProc:IsShown()'), "unlocked: an example to place")
ex('NS.StopMove()')
check(ev('not WatchXProc:IsShown()'), "locked: gone")
# the default: just the glowing icon, no text
ex('NS.db.procText = nil; WatchXProc:Hide(); BUFF[400670] = nil; fire("UNIT_AURA", "player"); tick(2.5, 0.1); BUFF[400670] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('WatchXProc:IsShown()') and not ev('WatchXProc.text:IsShown()') and not ev('WatchXProc.press:IsShown()'), "default: just the icon (no name, no 'Ice Lance')")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("procs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
