# Unlocked: "To the middle" – after a new resolution or UI scale everything you moved sat off to one side by the
# same amount (kept against the bottom left corner). Now kept against the middle of the screen, so it stays there;
# and the button puts what's off back: the column in the middle, the ones beside it beside it.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# where frames hung on the screen really are (the harness's rects are fixed otherwise)
ex(r'''
local function px(pt, w) if pt:find("LEFT") then return 0 elseif pt:find("RIGHT") then return w end return w / 2 end
local function py(pt, h) if pt:find("TOP") then return h elseif pt:find("BOTTOM") then return 0 end return h / 2 end
local fixed = { GetLeft = methods.GetLeft, GetRight = methods.GetRight, GetTop = methods.GetTop, GetBottom = methods.GetBottom }
local function R(f)
  local p = f.__points and f.__points[1]
  if not (p and p[2] == UIParent) then return nil end
  local sc = f:GetScale() or 1
  local W, H = UIParent.__w / sc, UIParent.__h / sc
  local w, h = f.__w or 10, f.__h or 10
  local ax, ay = px(p[3] or p[1], W) + (p[4] or 0), py(p[3] or p[1], H) + (p[5] or 0)
  local l, b = ax - px(p[1], w), ay - py(p[1], h)
  return l, l + w, b + h, b
end
function methods:GetLeft() local l = R(self) if l then return l end return fixed.GetLeft(self) end
function methods:GetRight() local l, r = R(self) if r then return r end return fixed.GetRight(self) end
function methods:GetTop() local l, r, t = R(self) if t then return t end return fixed.GetTop(self) end
function methods:GetBottom() local l, r, t, b = R(self) if b then return b end return fixed.GetBottom(self) end
function cx(f) local l, r = f:GetLeft(), f:GetRight() return (l + r) / 2 * (f:GetScale() or 1) end
function drop(f) f.dragging = true; f:GetScript("OnDragStop")(f) end
NS.db.castBar = true; NS.db.shieldBar = true
''')
ex('NS.StartMove(); tick(0.3, 0.1)')
# 1) moved and let go: kept against the middle
ex('WatchXSwing:ClearAllPoints(); WatchXSwing:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 852, 400); drop(WatchXSwing)')
pt = ev('NS.db.swingPoint')
print("    saved: %s %s %s %s" % (pt[1], pt[2], pt[3], pt[4]))
check(pt[2] == "CENTER", "let go: kept against the middle of the screen")
c0 = ev('cx(WatchXSwing)')
check(abs(c0 - 960) < 5, "…lined up in the middle (%s)" % c0)
# 2) a new resolution (wider): it stays in the middle
ex('UIParent.__w = 2560')
check(abs(ev('cx(WatchXSwing)') - (c0 + 320)) < 0.6, "a new resolution (wider by 640): it moves with the middle (+320)")
ex('UIParent.__w = 1920')
# 3) the old way (against the bottom left corner) after the screen got wider: off to one side – the button
ex(r'''
NS.db.swingPoint = { "TOPLEFT", "BOTTOMLEFT", 850, 400 }      -- the middle of a 1920 screen
NS.db.castPoint = { "TOPLEFT", "BOTTOMLEFT", 840, 340 }       -- (its width 268: the middle too)
NS.db.shieldPoint = { "TOPLEFT", "BOTTOMLEFT", 1300, 300 }    -- off to the right of the column
for f, key in pairs(NS.pointFrames) do if key == "swingPoint" or key == "castPoint" or key == "shieldPoint" then
  local pt = NS.db[key]; f:ClearAllPoints(); f:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) end end
UIParent.__w = 2560
''')
sw0, cb0, sh0 = ev('cx(WatchXSwing)'), ev('cx(WatchXCastBar)'), ev('cx(WatchXShield)')
print("    before: swing %s, cast %s, shield %s (the middle: 1280)" % (sw0, cb0, sh0))
check(abs(sw0 - 1280) > 200, "the old way, a wider screen: off to one side")
ex('CHATLINES = {}; WatchXLockBar.center:GetScript("OnClick")(WatchXLockBar.center)')
sw, cb, sh = ev('cx(WatchXSwing)'), ev('cx(WatchXCastBar)'), ev('cx(WatchXShield)')
print("    after: swing %s, cast %s, shield %s" % (sw, cb, sh))
check(abs(sw - 1280) < 0.6 and abs(cb - 1280) < 0.6, "To the middle: the column in the middle")
check(abs((sh - sw) - (sh0 - sw0)) < 31, "…the one beside it still beside it (as far off as before)")
check(ev('NS.db.swingPoint[2]') == "CENTER" and ev('NS.db.shieldPoint[2]') == "CENTER", "…and kept against the middle from now on")
check("moved to the middle" in str(ev('table.concat(CHATLINES, " ")')), "it says what it did")
# never moved: where it always was
check(ev('NS.db.kbPoint') is None, "(the killing blow never moved: not saved)")
# right-click one while unlocked: its name, Hide (back from the settings), Settings…
ex('MENU = nil; local oM = NS.ShowMenu; NS.ShowMenu = function(a, title, items) MENU = { title = title, items = items } end; WatchXShield:GetScript("OnMouseUp")(WatchXShield, "RightButton")')
check(ev('MENU and MENU.title') == "Shield" and "Centre" in str(ev('MENU.items[1][1]')) and "Hide shield" in str(ev('MENU.items[2][1]')) and ev('MENU.items[3][1]') == "Settings…",
      "unlocked, right-click the shield: 'Shield' – Centre, Hide shield, Settings…")
# Center: its middle on the screen's – as high as it is
y0 = ev('WatchXShield:GetTop()')
ex('MENU.items[1][2]()')
check(abs(ev('cx(WatchXShield)') - ev('UIParent:GetWidth()') / 2) < 0.6 and abs(ev('WatchXShield:GetTop()') - y0) < 0.6, "Center: in the middle, left – right; as high as it was")
ex('OPENED = nil; local oO = NS.OpenWindow; NS.OpenWindow = function(k) OPENED = k end; MENU.items[3][2](); NS.OpenWindow = oO')
check(ev('OPENED') == "shield", "Settings…: its own page (Shield)")
ex('MENU.items[2][2]()')
check(ev('NS.db.shieldBar') is False and not ev('WatchXShield:IsShown()'), "Hide: switched off, gone")
ex('MENU = nil; WatchXKillingBlow:GetScript("OnMouseUp")(WatchXKillingBlow, "RightButton")')
check(ev('MENU and MENU.title') == "Killing blow", "every one has it (the killing blow too)")
# a click (no drag): its settings page
ex('OPENED = nil; local oO = NS.OpenWindow; NS.OpenWindow = function(k) OPENED = k end; WatchXKillingBlow:GetScript("OnMouseDown")(WatchXKillingBlow, "LeftButton"); WatchXKillingBlow:GetScript("OnMouseUp")(WatchXKillingBlow, "LeftButton"); NS.OpenWindow = oO')
check(ev('OPENED') == "flow", "unlocked, click the killing blow: its settings (Combat text: In a fight)")
ex('OPENED = nil; local oO = NS.OpenWindow; NS.OpenWindow = function(k) OPENED = k end; WatchXCastBar:GetScript("OnMouseDown")(WatchXCastBar, "LeftButton"); WatchXCastBar:GetScript("OnMouseUp")(WatchXCastBar, "LeftButton"); NS.OpenWindow = oO')
check(ev('OPENED') == "castbar", "…the cast bar: its page")
ex('OPENED = nil; local oO = NS.OpenWindow; NS.OpenWindow = function(k) OPENED = k end; local x = 0; GetCursorPosition = function() return x, 0 end; WatchXKillingBlow:GetScript("OnMouseDown")(WatchXKillingBlow, "LeftButton"); x = 80; WatchXKillingBlow:GetScript("OnMouseUp")(WatchXKillingBlow, "LeftButton"); NS.OpenWindow = oO; GetCursorPosition = function() return 0, 0 end')
check(ev('OPENED') is None, "…a drag isn't a click: no page")
ex('NS.StopMove(); MENU = nil; WatchXKillingBlow:GetScript("OnMouseUp")(WatchXKillingBlow, "RightButton")')
check(ev('MENU') is None, "locked: no menu")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("center:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
