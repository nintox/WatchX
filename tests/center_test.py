# Unlocked: "To the middle" – after a new resolution or UI scale everything you moved sat off to one side by the
# same amount (kept against the bottom left corner). Now kept against the nearest part of the screen (the middle for
# the ones in the middle), so it stays there; and the button puts what's off back: the column in the middle, the ones
# beside it beside it. And the same settings on another screen: each frame by its own edge, corner or the middle.
import sys
from harness import load, errors, REAL_RECTS

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# where frames hung on the screen really are (the harness's rects are fixed otherwise)
ex(REAL_RECTS)
ex(r'''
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
check(not str(ev('NS.db.swingPoint[2]')).endswith(("LEFT", "RIGHT")) and ev('NS.db.swingPoint[5]') == 1 and ev('NS.db.shieldPoint[5]') == 1,
      "…the column kept by the middle from now on, the one beside it by its own part (%s, %s)" % (ev('NS.db.swingPoint[2]'), ev('NS.db.shieldPoint[2]')))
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
# The same settings on another screen (a laptop, another UI scale): each frame kept by its nearest part of the
# screen. A big screen: one in the top right corner, one at the left edge, one in the middle; then a small one.
ex(r"""
NS.StartMove()
UIParent.__w, UIParent.__h = 2560, 1440
NS.db.castBar, NS.db.shieldBar = true, true
NS.RefreshUI()
function put(f, x, y) f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y); drop(f) end
put(WatchXKillingBlow, 2170, 1400)   -- the top right corner (clear of the battleground bars, not lined up with them)
put(WatchXShield, 40, 760)           -- the left edge, half way up
put(WatchXSwing, 1200, 700)          -- the middle
function edges(f) return f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom() end
""")
kb = ev('NS.db.kbPoint')
check(kb[2] == "TOPRIGHT" and kb[5] == 1, "the top right corner: kept by that corner (%s)" % kb[2])
check(ev('NS.db.shieldPoint[2]') == "LEFT", "the left edge: kept by it (%s)" % ev('NS.db.shieldPoint[2]'))
check(ev('NS.db.swingPoint[2]') == "CENTER", "the middle: kept by it (%s)" % ev('NS.db.swingPoint[2]'))
k_l, k_r, k_t, k_b = ev('edges(WatchXKillingBlow)')
s_l, s_r, s_t, s_b = ev('edges(WatchXShield)')
w_l, w_r, w_t, w_b = ev('edges(WatchXSwing)')
check(abs(k_l - 2170) < 9 and abs(k_t - 1400) < 9 and abs(s_l - 40) < 9 and abs(w_l - 1200) < 9 and k_r < 2560, "let go: each where it was put (on the grid)")
ex('UIParent.__w, UIParent.__h = 1440, 900')
n_l, n_r, n_t, n_b = ev('edges(WatchXKillingBlow)')
check(abs((1440 - n_r) - (2560 - k_r)) < 0.6 and abs((900 - n_t) - (1440 - k_t)) < 0.6,
      "a smaller screen: the corner one as far from the right and the top as before (%s, %s)" % (1440 - n_r, 900 - n_t))
n_l, n_r, n_t, n_b = ev('edges(WatchXShield)')
check(abs(n_l - s_l) < 0.6 and abs((n_t + n_b) / 2 - 450 - ((s_t + s_b) / 2 - 720)) < 0.6, "…the left one at the left edge, as far from the middle in height")
n_l, n_r, n_t, n_b = ev('edges(WatchXSwing)')
check(abs((n_l + n_r) / 2 - 720 - ((w_l + w_r) / 2 - 1280)) < 0.6, "…the middle one by the middle")
ex('UIParent.__w, UIParent.__h = 2560, 1440')
check(abs(ev('WatchXKillingBlow:GetLeft()') - k_l) < 0.6 and abs(ev('WatchXKillingBlow:GetTop()') - k_t) < 0.6, "back on the big screen: where it was")
# one kept the old way (by the middle of a 2560 screen): moved over once as it loads, in the same spot
ex(r"""
NS.db.kbPoint = { "TOPLEFT", "CENTER", 880, 680 }
NS.Kit.LoadPoint(WatchXKillingBlow, "kbPoint")
""")
check(abs(ev('WatchXKillingBlow:GetLeft()') - 2160) < 0.6, "an old point: where it was")
ex('tick(1.5, 0.5)')
kb = ev('NS.db.kbPoint')
check(kb[2] == "TOPRIGHT" and kb[5] == 1 and abs(ev('WatchXKillingBlow:GetLeft()') - 2160) < 0.6, "…kept by its corner a moment after, not moved (%s)" % kb[2])
ex('UIParent.__w, UIParent.__h = 1920, 1080; NS.StopMove()')

err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("center:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
