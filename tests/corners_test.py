# Round corners and ticks: in the game, frames on the same level are drawn layer by layer together, so a plain
# strip on that level covers the round corners of a button beside it (the black marks round the settings buttons),
# and a texture on a check button sits under its box on the child frame above (checked boxes gold with no tick).
# Fixed by putting the header buttons on the header strip (a level up), the close X over it, and the tick and the
# hover light on the box's own frame.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.OpenSettings(); tick(0.3, 0.1)')
check(ev('WatchXSettings.head ~= nil'), "the settings have a header strip")
check(ev('WatchXSettings.lock:GetParent() == WatchXSettings.head'), "Unlock bars sits on the header strip, not beside it")
check(ev('WatchXSettings.prof:GetParent() == WatchXSettings.head'), "Profile sits on the header strip")
X = '''(function() for _, f in ipairs(FRAMES) do
  if f:GetParent() == WatchXSettings and f.__kind == "Button" then
    local p, rel, rp, x, y = f:GetPoint(1)
    if p == "TOPRIGHT" and rel == WatchXSettings and x == -11 and y == -12 then return f end
  end end end)()'''
check(ev(X + ' ~= nil'), "the close X found")
check(ev('(' + X + '):GetFrameLevel() > WatchXSettings.head:GetFrameLevel()'), "the close X a level over the header strip")

ex('CB = NS.CheckBox(UIParent)')
check(ev('CB.tick:GetParent() ~= CB and CB.tick:GetParent():GetParent() == CB'), "the tick on the box's own frame, over the button")
ex('CB:SetChecked(true)')
check(ev('CB.tick:IsShown()'), "ticked: the tick shows")
ex('CB:SetChecked(false)')
check(ev('not CB.tick:IsShown()'), "unticked: no tick")

errs = errors(ev)
check(not errs, "no errors (%s)" % (errs[:1] if errs else ""))
print("corners: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
