# +Combat / -Combat just once: while WatchX's is on, the game's own +Combat / -Combat (its combat text's "combat
# state", floatingCombatTextCombatState, "_v2" on Forever) is off. What the game had is kept and put back when ours
# goes off; set at login (the game reads it as its combat text loads), not in a fight, and the settings' sync leaves
# it alone while ours has it. Switched mid-session with the game's combat text loaded: a line says it takes a /reload.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
CVARS = { floatingCombatTextCombatState_v2 = "1", enableFloatingCombatText = "1" }
SETS = 0
function GetCVar(k) return CVARS[k] end
function SetCVar(k, v) if CVARS[k] == nil then error("no such cvar " .. k) end CVARS[k] = tostring(v); SETS = SETS + 1 end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def state(): return ev('CVARS.floatingCombatTextCombatState_v2')
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end')
def said(): return str(ev('PRINTS[#PRINTS] or ""'))

check(state() == "1" and ev('NS.db.combatStateWas') is None, "ours off (the normal): the game's own +Combat left on")
# switched on (the settings' switch): the game's off, what it had kept
ex('NS.db.combatText = true; NS.GameCombatState(true)')
check(state() == "0" and ev('NS.db.combatStateWas.floatingCombatTextCombatState_v2') == "1", "ours on: the game's own off, its 1 kept")
check(ev('CVARS.floatingCombatTextCombatState') is None and ev('CVARS.enableFloatingCombatText') == "1",
      "…only that one: a name the client hasn't got left alone, the rest of the game's combat text too")
check(ev('#PRINTS') == 0, "…the game's combat text not loaded yet: nothing to say")
# the settings' sync from another PC: it leaves this one alone while ours has it
check(ev('NS.GameSync.Kept("floatingCombatTextCombatState_v2")') == True, "the game's settings sync leaves it alone while ours is on")
# something set it back on (the game, another PC): off again at the next login
ex('CVARS.floatingCombatTextCombatState_v2 = "1"; fire("PLAYER_ENTERING_WORLD")')   # (the harness's PLAYER_LOGIN loads a fresh profile)
check(state() == "0", "set back on somewhere: off again at login / a reload")
# in a fight: after it
ex('CVARS.floatingCombatTextCombatState_v2 = "1"; COMBAT = true; fire("PLAYER_ENTERING_WORLD")')
check(state() == "1", "in a fight: not touched")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(state() == "0", "…the fight over: off")
# the game's combat text loaded: a /reload needed, it says
ex('CombatText = CreateFrame("Frame", "CombatText", UIParent); NS.db.combatText = false; NS.GameCombatState(true)')
check(state() == "1" and ev('NS.db.combatStateWas') is None, "ours off: the game's own back as it was, nothing kept")
check("come back after a /reload" in said(), "…the game's combat text loaded: says a /reload brings it back (%s)" % said())
check(ev('NS.GameSync.Kept("floatingCombatTextCombatState_v2")') == False, "…the sync looks after it again")
ex('NS.db.combatText = true; NS.GameCombatState(true)')
check(state() == "0" and "go off after a /reload" in said(), "on again: off, and a /reload to see it (%s)" % said())
# nothing to change: nothing said, nothing set
ex('PRINTS = {}; SETS = 0; NS.GameCombatState(true)')
check(ev('#PRINTS') == 0 and ev('SETS') == 0, "already off: nothing set, nothing said")
# it was off in the game already: nothing kept, ours off leaves it off
ex('NS.db.combatText = false; NS.GameCombatState(); CVARS.floatingCombatTextCombatState_v2 = "0"; NS.db.combatText = true; NS.GameCombatState()')
check(ev('NS.db.combatStateWas') is None, "the game's own off already: nothing kept")
ex('NS.db.combatText = false; NS.GameCombatState()')
check(state() == "0", "…ours off: the game's stays as you had it, off")
# +Combat itself still shows
ex('CVARS.floatingCombatTextCombatState_v2 = "1"; NS.db.combatText = true; NS.GameCombatState(); fire("PLAYER_REGEN_DISABLED")')
check(ev('WatchXCombatText:IsShown()') and ev('WatchXCombatText.text:GetText()') == "+Combat", "ours still shows +Combat")

flow = open(ROOT + "CombatFlow.lua", encoding="utf-8").read()
check("in place of the game's own\", \"combatText\", false,\n        function() if ns.GameCombatState then ns.GameCombatState(true) end end)" in flow, "the settings' switch does it")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check("db().combatText = v; if ns.GameCombatState then ns.GameCombatState(true) end" in sg, "the setup guide's tick too")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.17"')[0]
check('{ "+Combat / -Combat: just once",' in news, "What's new under 2.52.18")
check("The game's own +Combat and -Combat go off while it's on." in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("the game's +Combat off:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
