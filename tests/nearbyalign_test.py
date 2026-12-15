# The Enemies list lined up: how long since one was seen ("56s", "1m") in a column of its own at the right end, so
# level and class line up down the list (they moved with the time's width, and a row seen now had them at the edge).
# And the PvP planner bar on top of the list (Settings > PvP planner, off as standard): as wide as the list, its
# size, its edges on the list's, 1 px over it – the list under the mini bar makes room for it; dragged away it's free.
import sys
from harness import load, errors

lua, ex, ev = load('''
function UnitLevel(u) return 60 end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('''NS.db.nearby = true
local now = time()
local function add(key, name, class, lvl, ago) NS.nearby[key] = { key = key, name = name, first = name, class = class, level = lvl, last = now - ago } end
add("Neil-X", "Neil Goldman", "PRIEST", 55, 0)
add("Spet-X", "Spetalen", "WARRIOR", 60, 56)
add("Para-X", "Paracet Duo", "SHAMAN", 50, 70)
add("Aka-X", "Akama Ash", "ROGUE", 60, 75)
NS.RefreshNearby()''')
ROWS = 'WatchXNearby.rows'
def info_x(i): return ev('(select(4, %s[%d].info:GetPoint(1)))' % (ROWS, i))
xs = [info_x(i) for i in range(1, 5)]
print("    info right edges:", xs, " times:", [ev('%s[%d].ago:GetText()' % (ROWS, i)) for i in range(1, 5)])
check(len(set(xs)) == 1 and xs[0] < -5, "level and class: one right edge down the list, left of the time column (%s)" % xs)
check(ev('%s[1].ago:GetText()' % ROWS) == "" and "priest" in ev('%s[1].info:GetText()' % ROWS).lower(), "seen now: no time, its class in the same column")
check("56s" in ev('%s[2].ago:GetText()' % ROWS) and "56s" not in ev('%s[2].info:GetText()' % ROWS), "the time in its own column, not with the class")
check(ev('(select(4, %s[2].ago:GetPoint(1)))' % ROWS) == -5, "…at the row's right end")
# all seen now: no time column, the class at the edge
ex('local now = time() for _, e in pairs(NS.nearby) do e.last = now end; NS.RefreshNearby()')
check(info_x(1) == -5 and info_x(3) == -5, "all seen now: no time column (%s)" % info_x(1))

# the PvP planner bar on the list
ex('NS.db.planBar = true; NS.db.nearbyAttach = false; NS.RefreshPlanBar(); NS.RefreshUI()')
check(ev('WatchXPlanBar ~= nil and WatchXPlanBar:IsShown()'), "the PvP planner bar is up")
ex('WatchXNearby:SetScale(0.96); WatchXNearby:SetWidth(184); WatchXNearby.GetLeft = function() return 400 end; WatchXNearby.GetTop = function() return 600 end')
ex('NS.ProcLayout = NS.ProcLayout; local P = NS.Planner or {}; NS.db.planBarOnList = true; NS.PlacePlanBar()')
check(ev('WatchXPlanBar:GetScale()') == 0.96 and ev('WatchXPlanBar:GetWidth()') == 184, "on the list: its size and width (%s, %s)" % (ev('WatchXPlanBar:GetScale()'), ev('WatchXPlanBar:GetWidth()')))
p = ev('{ WatchXPlanBar:GetPoint(1) }')
check(p[1] == "BOTTOMLEFT" and p[3] == "BOTTOMLEFT" and abs(p[4] - 400) < 0.01 and abs(p[5] - 601) < 0.01,
      "…its left edge on the list's, 1 px over its top, put at that spot (not hung on the list) (%s, %s)" % (p[4], p[5]))
check(ev('select(2, WatchXPlanBar:GetPoint(1)) == UIParent'), "…not hung on the list (it holds the game's guarded buttons)")
ex('COMBATX = true; local oIC = InCombatLockdown; InCombatLockdown = function() return true end; WatchXNearby.GetLeft = function() return 10 end; NS.PlacePlanBar(); InCombatLockdown = oIC')
check(abs(ev('(select(4, WatchXPlanBar:GetPoint(1)))') - 400) < 0.01, "in a fight: left as it is (the list can't move then either)")
# the words whole, the bar between them and the number
check(ev('select(2, WatchXPlanBar.sb:GetPoint(2)) == WatchXPlanBar.right'), "its bar ends where the words start (they stay whole)")
# under the mini bar: the list goes down to make room for it
slot = ev('NS.PlanBarSlot()')
check(slot == 23, "the room it takes over a list under the mini bar: its height and 1 (%s)" % slot)
ex('NS.db.planBarOnList = false')
check(ev('NS.PlanBarSlot()') == 0, "…none when it's not on the list")
ex('NS.db.planBarOnList = true; NS.PlacePlanBar()')
# dragged away: free again, its own size
ex('WatchXPlanBar.dragging = true; WatchXPlanBar:GetScript("OnDragStop")(WatchXPlanBar)')
check(ev('NS.db.planBarOnList') is False and ev('WatchXPlanBar:GetWidth()') == 206, "dragged off the list: its own spot and size again")
src = open(__import__("harness").ROOT + "Planner.lua", encoding="utf-8").read()
check('"On top of the Enemies list"' in src, "its switch in Settings > PvP planner")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("nearby align:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
