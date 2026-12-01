# Unlock bars: every WatchX element you move lines up with the others on screen (or the grid) when you let go.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SNAPPED = {}
local s = NS.Snap
NS.Snap = function(f) SNAPPED[#SNAPPED + 1] = f:GetName() or "?" return s(f) end
function drop(f) f.dragging = true; f:GetScript("OnDragStop")(f) end
NS.db.shieldBar = true; NS.db.castBar = true
''')
# every movable one we can make here: its drag stop snaps
ex('NS.StartMove(); tick(0.3, 0.1)')
frames = ev('(function() local t = {} for _, n in ipairs({ "WatchXShield", "WatchXSwing", "WatchXCastBar", "WatchXCdPulse", "WatchXRange", "WatchXLowHP", "WatchXKillingBlow", "WatchXProc", "WatchXCombatText", "WatchXPorts", "WatchXDispels", "WatchXPlanBar", "WatchXResources" }) do if _G[n] and _G[n]:GetScript("OnDragStop") then t[#t + 1] = n end end return table.concat(t, ",") end)()')
print("    movable here: " + str(frames))
for n in str(frames).split(","):
    if not n: continue
    ex('SNAPPED = {}; drop(%s)' % n)
    check(ev('SNAPPED[1]') == n, n + ": lines up when you let go")
ex('NS.StopMove()')
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("snap:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
