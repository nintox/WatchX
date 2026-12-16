# Unlock bars: the bar with Lock at the top of the screen drags out of the way, and stays where you put it (the next
# unlock and the next login too). "To the middle" leaves it be: it's not one of the bars.
import sys
from harness import load, errors, REAL_RECTS, ROOT

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
ex(REAL_RECTS)
def pt(): return ev('(function() local p, rel, rp, x, y = WatchXLockBar:GetPoint(1) return p .. " " .. rp .. " " .. math.floor(x + 0.5) .. " " .. math.floor(y + 0.5) end)()')

# a login with a place saved: there the first time it shows
ex('NS.db.lockBarPoint = { "TOPLEFT", "TOPLEFT", 40, -300, 1 }; NS.StartMove(); tick(0.3, 0.1)')
check(ev('WatchXLockBar:IsShown()') and pt() == "TOPLEFT TOPLEFT 40 -300", "a place saved: there the first time (%s)" % pt())
check(ev('WatchXLockBar:GetScript("OnDragStart") ~= nil') and ev('WatchXLockBar:GetScript("OnDragStop") ~= nil'), "it drags")
# dragged and let go: kept
ex('WatchXLockBar:ClearAllPoints(); WatchXLockBar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 200, 160); WatchXLockBar.dragging = true; WatchXLockBar:GetScript("OnDragStop")(WatchXLockBar)')
saved = ev('NS.db.lockBarPoint')
check(saved is not None and saved[5] == 1 and ev('WatchXLockBar:GetBottom()') > 120, "dragged low on the screen: its place kept (%s)" % pt())
p0 = pt()
# To the middle: not moved
ex('WatchXLockBar.center:GetScript("OnClick")(WatchXLockBar.center)')
check(pt() == p0, "To the middle: it stays (%s)" % pt())
# locked and unlocked again: still there
ex('NS.StopMove(); tick(0.2); NS.StartMove(); tick(0.2)')
check(ev('WatchXLockBar:IsShown()') and pt() == p0, "unlocked again: where you put it")
ex('NS.StopMove(); tick(0.2)')
check(not ev('WatchXLockBar:IsShown()'), "locked: gone")

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.14"')[0]
check('"Unlock bars: move the Lock bar"' in news, "What's new under 2.52.15")
check("Lock bar at the top drags out of the way" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
check("drag anything, its Lock bar too" in open(ROOT + "SetupGuide.lua", encoding="utf-8").read(), "the setup guide says so")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("lock bar:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
