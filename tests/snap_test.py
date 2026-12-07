# Unlock bars: every WatchX element you move lines up with the others on screen (or the grid) when you let go. The
# teleports button let go by your action buttons takes their size and a place in their grid.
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
NS.db.shieldBar = true; NS.db.castBar = true; NS.db.gearOn = true; NS.db.bagMove = true
''')
# every movable one we can make here: its drag stop snaps
ex('NS.StartMove(); tick(0.3, 0.1)')
frames = ev('(function() local t = {} for _, n in ipairs({ "WatchXShield", "WatchXSwing", "WatchXCastBar", "WatchXCdPulse", "WatchXRange", "WatchXLowHP", "WatchXKillingBlow", "WatchXProc", "WatchXCombatText", "WatchXPorts", "WatchXDispels", "WatchXPlanBar", "WatchXResources", "WatchXGearBar", "WatchXGearTrinkets", "WatchXGearAll", "WatchXGearSetBar", "WatchXBags" }) do if _G[n] and _G[n]:GetScript("OnDragStop") then t[#t + 1] = n end end return table.concat(t, ",") end)()')
print("    movable here: " + str(frames))
for n in str(frames).split(","):
    if not n: continue
    ex('SNAPPED = {}; drop(%s)' % n)
    check(ev('SNAPPED[1]') == n, n + ": lines up when you let go")

# the teleports button by your action buttons: their size, in their grid. A bar at 80 % (its buttons 45 = 36 on
# screen, 5 = 4 apart): a column at x 800 (buttons 1–3 from the top) and one beside it at x 840.
ex(r'''
local bar = CreateFrame("Frame", "FakeBar", UIParent); bar:SetScale(0.8); bar:Show()
local function button(name, l, t)
  local b = CreateFrame("Button", name, bar); b:SetScale(0.8); b:Show()
  b.GetLeft = function() return l end; b.GetRight = function() return l + 45 end
  b.GetTop = function() return t end; b.GetBottom = function() return t - 45 end
end
button("MultiBarRightButton1", 1000, 600); button("MultiBarRightButton2", 1000, 550); button("MultiBarRightButton3", 1000, 500)
button("MultiBarLeftButton1", 1050, 600); button("MultiBarLeftButton2", 1050, 550)
P = WatchXPorts
function at(cx, cy)   -- the teleports button (scale 1, 44 wide) with its middle there
  P:SetScale(1)
  P.GetLeft = function(self) return (cx - 22 * self:GetScale()) / self:GetScale() end
  P.GetRight = function(self) return (cx + 22 * self:GetScale()) / self:GetScale() end
  P.GetTop = function(self) return (cy + 22 * self:GetScale()) / self:GetScale() end
  P.GetBottom = function(self) return (cy - 22 * self:GetScale()) / self:GetScale() end
end
function where() local p, _, _, x, y = P:GetPoint(1); local s = P:GetScale(); return p, x * s, y * s, s end
''')
check(ev('UIParent:GetEffectiveScale()') == 1, "(the screen at scale 1)")
def snapped(cx, cy):
    ex('at(%s, %s); SNAPOK = NS.SnapToButtons(P, "portsScale")' % (cx, cy))
    p, x, y, s = ev('where()')
    return ev('SNAPOK'), p, x, y, s
ok, p, x, y, s = snapped(790, 425)
print("    left of button 2: %s %s, %.2f, %.2f · scale %.2f" % (ok, p, x, y, s))
check(ok and abs(s - 0.82) < 1e-9 and ev('NS.db.portsScale') == s, "near an action button: it takes its size (36 on screen: 82 %)")
check(p == "TOPLEFT" and abs(y - 440) < 0.01 and abs(x - (800 - 4 - 44 * s)) < 0.01, "…beside it, top lined up, as far off as the bar's buttons (4)")
ok, p, x, y, s = snapped(818, 382)
check(ok and abs(x - 800) < 0.01 and abs(y - 400) < 0.01, "let go on a button (an empty slot): right onto it")
ok, p, x, y, s = snapped(818, 340)
check(ok and abs(x - 800) < 0.01 and abs(y - 360) < 0.01, "under the column: lined up, 4 under its last button")
ok, p, x, y, s = snapped(900, 480)
check(ok and abs(x - (840 + 36 + 4)) < 0.01 and abs(y - 480) < 0.01, "right of the second column: in its row")
ex('at(500, 300); SNAPOK = NS.SnapToButtons(P, "portsScale")')
check(ev('SNAPOK') == False, "far from every action button: not this (WatchX's own lining up then)")
ex('SNAPPED = {}; local s2 = NS.SnapToButtons; TOB = 0; NS.SnapToButtons = function(...) TOB = TOB + 1; return s2(...) end')
ex('at(790, 425); drop(P)')
check(ev('TOB') == 1 and ev('#SNAPPED') == 0 and ev('NS.db.portsPoint ~= nil'), "let go by the bar: its grid (not the other lining up), saved")
ex('MultiBarRightButton1:Hide(); MultiBarRightButton2:Hide(); MultiBarRightButton3:Hide(); MultiBarLeftButton1:Hide(); MultiBarLeftButton2:Hide()')
ex('at(790, 425); SNAPOK = NS.SnapToButtons(P, "portsScale")')
check(ev('SNAPOK') == False, "a hidden bar's buttons: not lined up with")
ex('NS.StopMove()')
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("snap:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
