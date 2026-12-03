# Attacked while idle or AFK: a fight that starts while you've done nothing for 20 s is something attacking you. Moving
# counts the whole time you move – a long road on a mount, the mouse still, is you at the keys (no alert when a mob
# dazes you off it); a flight path isn't you; standing still after the ride: idle again.
import sys
from harness import load, errors

STUBS = r'''
WatchXDB = { wizardSeen = true, attackAlert = true }
SPEED, TAXI = 0, false
function GetUnitSpeed(u) return SPEED end
function UnitOnTaxi(u) return TAXI end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function attacks() local n = 0 for _, l in ipairs(CHATLINES) do if tostring(l):find("being attacked", 1, true) then n = n + 1 end end return n end
function fight() fire("PLAYER_REGEN_DISABLED"); tick(1, 0.1); fire("PLAYER_REGEN_ENABLED") end
''')

ex('tick(25, 0.25); fight()')
check(ev('attacks()') == 1, "standing still 25 s, then a fight: 'You are being attacked!'")

ex('tick(65, 0.25); fire("PLAYER_STARTED_MOVING"); SPEED = 14; tick(40, 0.25); fight()')
check(ev('attacks()') == 1, "riding a mount 40 s, the mouse still: a mob dazes you – no alert")

ex('tick(65, 0.25); SPEED = 0; fire("PLAYER_STARTED_TURNING"); tick(5, 0.25); fight()')
check(ev('attacks()') == 1, "turning with the keys a moment ago: no alert")

ex('tick(65, 0.25); SPEED = 0; tick(25, 0.25); fight()')
check(ev('attacks()') == 2, "off the mount, standing still 25 s: idle again – the alert")

ex('tick(65, 0.25); SPEED, TAXI = 20, true; tick(25, 0.25); fight()')
check(ev('attacks()') == 3, "a flight path isn't you moving: away all the same")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("attacked: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
