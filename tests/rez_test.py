# Resurrection timer: dead in a battleground, a small bar counts down the seconds until the spirit healer brings you
# back (the game's GetAreaSpiritHealerTime), running down to each wave. Only while you're dead in a battleground:
# its ticker is off the rest of the time. /wx rez tests it, Unlock moves it (it lines up with the others), and it's
# a switch in Settings > Combat text and in the setup guide.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load('''
DEAD = false; KIND = "none"; HEALER = 0
function UnitIsDeadOrGhost() return DEAD end
function IsInInstance() return KIND ~= "none", KIND end
function GetAreaSpiritHealerTime() return HEALER end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

R = 'NS.Rez'
def shown(): return bool(ev('WatchXRezTimer ~= nil and WatchXRezTimer:IsShown()'))
def num(): return ev('WatchXRezTimer and WatchXRezTimer.num:GetText()')
def val(): return ev('WatchXRezTimer and WatchXRezTimer.sb.__v')   # (the harness's bars keep no value: caught as it's set)

# alive, out in the world: nothing, no ticker
ex('fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown() and not ev('%s.Ticking()' % R), "alive in the world: no bar, no ticker")
# dead out in the world: still nothing (no spirit healer waves there)
ex('DEAD = true; fire("PLAYER_DEAD"); tick(0.5)')
check(not shown() and not ev('%s.Ticking()' % R), "dead outside a battleground: nothing")

# dead in a battleground, not yet in the spirit healer's queue (lying there): ticking, no bar yet
ex('KIND = "pvp"; fire("PLAYER_ENTERING_WORLD"); fire("PLAYER_DEAD"); tick(0.5)')
check(ev('%s.Ticking()' % R) and not shown(), "dead in a battleground, not in the queue yet: no bar (the ticker waits)")
# a ghost by the spirit healer: 17 seconds to go
ex('HEALER = 17; fire("PLAYER_ALIVE"); fire("AREA_SPIRIT_HEALER_IN_RANGE"); tick(0.1)')
check(shown() and num() == "17s", "a ghost in the queue: the bar, 17s (%s)" % num())
ex('WatchXRezTimer.sb.SetValue = function(self, v) self.__v = v end; NS.Rez.Tick()')
v1 = val()
check(abs(v1 - 17 / 30) < 0.03, "…its bar a wave long, 17 of 30 seconds left (%.2f)" % v1)
# it runs down smoothly between the game's whole seconds
ex('tick(0.5)')
check(val() < v1, "…runs down between the game's whole numbers (%.3f -> %.3f)" % (v1, val()))
ex('HEALER = 16; tick(0.5)')
check(num() == "16s", "a second on: 16s (%s)" % num())
ex('HEALER = 3; tick(1.2)')
check(num() in ("3s", "2s"), "the game's count moved on more: ours follows it (%s)" % num())
# the wave: alive again, the bar gone and the ticker off
ex('DEAD = false; HEALER = 0; fire("PLAYER_UNGHOST"); fire("PLAYER_ALIVE"); tick(0.3)')
check(not shown() and not ev('%s.Ticking()' % R), "brought back: the bar gone, the ticker off")
# left the queue (walked off): the bar goes, still dead
ex('DEAD = true; HEALER = 25; fire("PLAYER_DEAD"); tick(0.2)')
check(shown(), "dead again: the bar")
ex('HEALER = 0; fire("AREA_SPIRIT_HEALER_OUT_OF_RANGE"); tick(0.2)')
check(not shown(), "out of the queue: no bar")
# a hidden value from the game: no bar, no error
ex('HEALER = setmetatable({}, { __secret = true }); local oP = NS.Plain; NS.Plain = function(v) if type(v) == "table" then return nil end return v end; tick(0.3); NS.Plain = oP; HEALER = 0')
check(not shown(), "a hidden value: no bar")
# switched off: nothing while dead in a battleground
ex('DEAD = true; HEALER = 20; NS.db.rezTimer = false; NS.Rez.Check(); tick(0.3)')
check(not shown() and not ev('%s.Ticking()' % R), "switched off: nothing")
ex('NS.db.rezTimer = nil; NS.Rez.Check(); tick(0.2)')
check(shown(), "on again (standard): there")
# out of the battleground: off
ex('KIND = "none"; DEAD = false; HEALER = 0; fire("PLAYER_ENTERING_WORLD"); tick(0.2)')
check(not shown() and not ev('%s.Ticking()' % R), "back in the world: nothing")

# /wx rez: a test wave of 10 seconds, then gone
ex('SlashCmdList.WATCHX("rez"); tick(0.2)')
check(shown() and num() in ("10s", "9s"), "/wx rez: a test, from 10 seconds (%s)" % num())
ex('tick(10.5)')
check(not shown() and not ev('%s.Ticking()' % R), "…gone when it's over, its ticker off")

# Unlock: there to move, lined up with the others; right-click hides it or opens its settings
ex('NS.StartMove(); tick(0.2)')
check(shown() and ev('WatchXRezTimer:GetScript("OnDragStop") ~= nil'), "Unlock bars: there to drag")
ex('WatchXRezTimer.dragging = true; WatchXRezTimer:GetScript("OnDragStop")(WatchXRezTimer)')
check(ev('NS.db.rezPoint ~= nil'), "…dragged: its place kept")
ex('NS.StopMove(); tick(0.2)')
check(not shown(), "locked again: gone (alive, in the world)")

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"WatchXRezTimer" }' in ui and 'WatchXRezTimer = { "Resurrection timer", "flow"' in ui and "ns.RezMove(true)" in ui and "ns.RezMove(false)" in ui,
      "in Unlock: snaps with the others, its right-click menu")
cf = open(ROOT + "CombatFlow.lua", encoding="utf-8").read()
check('own("Resurrection timer"' in cf, "its switch in Settings > Combat text")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("Resurrection timer"' in sg, "a tick in the setup guide")
toc = open(ROOT + "WatchX.toc", encoding="utf-8").read()
check("Rez.lua" in toc, "in the TOC")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("rez:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
