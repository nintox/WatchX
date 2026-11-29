# Class procs: one glowing icon per proc that's up, side by side (two at once both show), each staying while it's up,
# with its stacks; reactive abilities (only usable now), proc buffs (by spell ID, works in a fight), Freeze on the
# target; not shouted at login; no enemy targeted: reactive ones off the screen.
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
C_UnitAuras.GetPlayerAuraBySpellID = function(id) local b = BUFF[id]; if b then return { spellId = id, applications = type(b) == "number" and b or 0 } end end
FOE = true
UnitExists = function(u) return u == "target" and FOE end
UnitCanAttack = function(a, b) return b == "target" and FOE end
UnitIsDead = function() return false end
UnitIsDeadOrGhost = function() return false end
PLAYED = 0
NS.PlayChoice = function() PLAYED = PLAYED + 1; return true end
function up() if not (WatchXProc and WatchXProc:IsShown()) then return "" end return table.concat(NS.ProcActive(), " + ") end
''')
ex('USABLE.Execute = true; fire("PLAYER_ENTERING_WORLD"); tick(0.2, 0.1)')
check(ev('up()') == "Execute", "at login: what's up shows: " + str(ev('up()')))
ex('NS.db.sounds = { proc = "raid" }; PLAYED = 0; USABLE.Revenge = true; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
check(ev('up()') == "Execute + Revenge", "Revenge too: both, side by side: " + str(ev('up()')))
check(ev('PLAYED') == 1, "the sound once, for the new one")
ex('tick(3, 0.25)')
check(ev('up()') == "Execute + Revenge", "they stay while they're up")
ex('USABLE.Execute = false; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
check(ev('up()') == "Revenge", "Execute gone: just Revenge")
ex('PLAYED = 0; FOE = false; fire("PLAYER_TARGET_CHANGED"); tick(0.2, 0.1)')
check(ev('up()') == "", "no enemy targeted: off the screen")
ex('FOE = true; fire("PLAYER_TARGET_CHANGED"); tick(0.2, 0.1)')
check(ev('up()') == "Revenge" and ev('PLAYED') == 0, "an enemy again: back, not shouted again")
ex('USABLE.Revenge = false; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
# in a fight, asked 4 times a second
ex('fire("PLAYER_REGEN_DISABLED"); USABLE.Execute = true; tick(0.4, 0.1)')
check(ev('up()') == "Execute", "a fight: Execute found by the ticker")
ex('USABLE.Execute = false; tick(0.4, 0.1); fire("PLAYER_REGEN_ENABLED")')
# a mage: two procs at once, and stacks
ex('UnitClass = function() return "Mage", "MAGE" end; fire("SPELLS_CHANGED"); tick(0.2, 0.1)')
ex('BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1); BUFF[400589] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Fingers of Frost + Missile Barrage", "a double proc: both icons: " + str(ev('up()')))
ex('BUFF[400670] = 2; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('NS.ProcCount("Fingers of Frost")') == 2, "Fingers of Frost x2: its stacks on the icon")
ex('BUFF[400670] = nil; BUFF[400589] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "used up: gone")
# Heating Up only at 3; Freeze on the target
ex('BUFF[400625] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "Heating Up, 1 stack: not yet")
ex('BUFF[400625] = 3; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Heating Up", "Heating Up at 3")
ex('BUFF[400625] = nil; FROZEN = false; C_UnitAuras.GetUnitAuraInstanceIDs = function(u, f, id) if u == "target" and FROZEN and id == 122 then return { 7 } end return {} end; fire("UNIT_AURA", "target"); tick(0.2, 0.1); FROZEN = true; fire("UNIT_AURA", "target"); tick(0.2, 0.1)')
check(ev('up()') == "Freeze", "Frost Nova on the target: Freeze: " + str(ev('up()')))
ex('FROZEN = false; fire("UNIT_AURA", "target"); tick(0.2, 0.1); C_UnitAuras.GetUnitAuraInstanceIDs = nil')
# one unticked on its page; the game's own glows (until the game puts them out), can be off
ex('NS.db.procOff = { Clearcasting = true }; BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "Clearcasting unticked: not shown")
ex('NS.db.procOff = nil; BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
ex('C_Spell.GetSpellName = function(id) return id == 99 and "Arcane Surge" or nil end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('up()') == "Arcane Surge", "the game's proc glow: shown")
ex('fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 99)')
check(ev('up()') == "", "and gone when the game puts it out")
ex('NS.db.procGame = false; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('up()') == "", "the game's own off: not shown")
ex('NS.db.procGame = nil')
# the look: just the glowing icon by default; the name beside it is a tick
ex('BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('WatchXProc:IsShown()') and not ev('NS.ProcSlot(1).name:IsShown()'), "default: just the icon, no name")
check(ev('NS.ProcSlot(1).pulses[1]:IsPlaying()'), "with a pulsing glow")
ex('NS.db.procText = true; NS.ProcLayout()')
check(ev('NS.ProcSlot(1).press:GetText()') == "→ Ice Lance", "name on: what to press under it")
ex('NS.db.procText = nil; BUFF[400670] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
# off
ex('NS.db.procs = false; BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "switched off: nothing")
ex('NS.db.procs = nil; BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
ex('CHATLINES = {}; SlashCmdList.WATCHX("procs"); tick(1, 0.1)')
check(ev('up()') == "Missile Barrage + Clearcasting" and any("Class procs" in str(l) for l in ev('CHATLINES').values()), "/wx procs: two at once: " + str(ev('up()')))
ex('tick(5, 0.25)')
check(ev('up()') == "", "the test ends")
ex('NS.StartMove(true)')
check(ev('WatchXProc:IsShown()') and ev('#NS.ProcActive()') == 2, "unlocked: two examples to place")
ex('NS.StopMove()')
check(ev('not WatchXProc:IsShown()'), "locked: gone")
ex('NS.OpenProcSettings()')
check(ev('WatchXProcOptions and WatchXProcOptions:IsShown()'), "its page opens (General > Class procs)")
ex('if WatchXSettings then WatchXSettings:Hide() end')
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("procs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
