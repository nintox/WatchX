# The Enemies list lined up: fixed columns, the same in every row and always there (nothing moves): their class's
# icon (the row's colour says the class too, the name of it took room) and their level in front of the name, so
# every name starts at one place, level 1 or 60; how long since one was seen ("56s", "1m") at the right end,
# the stealth / has-you-targeted icons left of that, the name in the room between. (Seen in game: level and class
# moved with the time's width, and a row seen now had them at the edge.) KOS, WANTED, AVOID, STEALTH and "> you" are
# icons, not words: the words pushed the name out of a narrow list.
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
local function add(key, name, class, lvl, ago) NS.nearby[key] = { key = key, name = name, first = name, class = class, level = lvl, last = now - ago, firstSeen = now - ago - 60 } end
add("Neil-X", "Neil Goldman", "PRIEST", 55, 0)
add("Spet-X", "Spetalen", "WARRIOR", 60, 56)
add("Para-X", "Paracet Duo", "SHAMAN", 5, 70)
add("Aka-X", "Akama Ash", "HUNTER", 60, 75)
NS.nearby["Neil-X"].stealth = now; NS.nearby["Neil-X"].targetingMe = now
NS.nearby["Spet-X"].kos = true
NS.Wanted = function(k) if k == "Spet-X" then return { copper = 10000 } end end
NS.RefreshNearby()''')
ROWS = 'WatchXNearby.rows'
# the count by the title: just how many, never how many don't fit (more than its rows: still the number alone)
ex('''local now = time()
NS.db.nearbyMax = 3
for i = 1, 3 do NS.nearby["Far" .. i] = { key = "Far" .. i, name = "Far " .. i, first = "Far", class = "MAGE", level = 60, last = now - 120, firstSeen = now - 200 } end
NS.RefreshNearby()''')
cnt = ev('WatchXNearby.count:GetText()')
check(cnt == "1", "the count: how many are near now, not how many don't fit in its rows (%s)" % cnt)
ex('''NS.nearby["Neil-X"].last = time() - 40; NS.RefreshNearby()''')
cnt = ev('WatchXNearby.count:GetText()')
check(cnt == "|cff999999" + "7|r", "…none near: all of them in grey, still no +more (%s)" % cnt)
ex('''for i = 1, 3 do NS.nearby["Far" .. i] = nil end NS.nearby["Neil-X"].last = time(); NS.db.nearbyMax = nil; NS.RefreshNearby()''')
def pt(i, what, n=1): return ev('(function() local p, rel, rp, x = %s[%d].%s:GetPoint(%d) return table.concat({ p, rel == %s[%d] and "row" or rel == %s[%d].ago and "ago" or rel == %s[%d].cls and "cls" or rel == %s[%d].info and "info" or rel == %s[%d].tags and "tags" or "?", rp, x }, " ") end)()' % (ROWS, i, what, n, ROWS, i, ROWS, i, ROWS, i, ROWS, i, ROWS, i))
check(all(pt(i, "cls") == "LEFT row LEFT 4" and pt(i, "info") == "LEFT cls RIGHT 3" and pt(i, "name") == "LEFT info RIGHT 6" for i in range(1, 5)),
      "every row: the class icon first, the level after it, then the name (%s / %s / %s)" % (pt(1, "cls"), pt(1, "info"), pt(1, "name")))
check(all(pt(i, "ago") == "RIGHT row RIGHT -5" and pt(i, "tags") == "RIGHT ago LEFT -6" and pt(i, "name", 2) == "RIGHT tags LEFT -4" for i in range(1, 5)),
      "…the time at the right end, STEALTH / > you left of it, the name ends where they start (%s / %s)" % (pt(1, "ago"), pt(1, "tags")))
aw = [ev('%s[%d].ago:GetWidth()' % (ROWS, i)) for i in range(1, 5)]
lw = [ev('%s[%d].info:GetWidth()' % (ROWS, i)) for i in range(1, 5)]
check(len(set(aw)) == 1 and aw[0] > 0 and len(set(lw)) == 1 and lw[0] > 0, "…each column one width in every row (time %s, level %s)" % (aw, lw))
check(ev('%s[1].ago:GetText()' % ROWS) == "" and ev('%s[1].ago:GetWidth()' % ROWS) == aw[1], "seen now: no time, its column still there (nothing moves)")
check("56s" == ev('%s[2].ago:GetText()' % ROWS) and ev('%s[2].info:GetText()' % ROWS) == "60", "the time and the level each in their own")
check(ev('%s[4].cls:IsShown()' % ROWS) and "UI-Classes-Circles" in str(ev('%s[4].cls:GetTexture()' % ROWS)), "the class's icon")
check(not any(c in str(ev('%s[%d].info:GetText()' % (ROWS, i))).upper() for i in range(1, 5) for c in ("PRIEST", "WARRIOR", "SHAMAN", "HUNTER")),
      "no class name (the icon and the row's colour say it)")
tags = ev('%s[1].tags:GetText()' % ROWS)
check("Icons\\stealth" in tags and "UI\\i_target" in tags and "STEALTH" not in tags and "> you" not in tags,
      "stealth and has-you-targeted as icons, in their own text (%s)" % tags)
nm = ev('%s[2].name:GetText()' % ROWS)
check("Icons\\skull" in nm and "Icons\\coin" in nm and "KOS" not in nm and "WANTED" not in nm and nm.endswith("Spetalen"),
      "KOS and WANTED as icons before the name, not words (%s)" % nm)
ui = open(__import__("harness").ROOT + "UI.lua", encoding="utf-8").read()
sec = ui[ui.index('heading("THE ICONS IN THE LIST")'):ui.index('heading("HOW IT WORKS")')] if 'heading("THE ICONS IN THE LIST")' in ui else ""
check(all(x in sec for x in ('{ ns.IT("skull", 14), "KOS', '{ ns.IT("coin", 14), "Wanted', '{ ns.IT("pass", 14), "Avoid', '{ ns.IT("stealth", 14), "They just used',
                             '{ ns.NearbyTargetIcon(14), "They have you targeted', "UI-Classes-Circles", "A proven healer", "a note on them", "How long since",
                             'm:SetWidth(26)', '"TOPLEFT", L + 34, y)'))
      and '|cffff5050> you|r means' not in ui, "Settings > Enemies list: each icon in the rows on its own line, in a column of its own, with what it means")
check(not ev('WatchXNearby.key'), "no key under the list itself (the settings explain the icons)")
tip = ev("""(function() local t = {} local oA = GameTooltip.AddLine
  GameTooltip.AddLine = function(self, s) t[#t + 1] = tostring(s) end
  WatchXNearby.rows[2]:GetScript("OnEnter")(WatchXNearby.rows[2])
  GameTooltip.AddLine = oA return table.concat(t, "|") end)()""")
check("WANTED" in tip, "the row's tooltip says WANTED in words (%s)" % tip[:160])
check(ev('%s[3].info:GetText()' % ROWS) == "5" and ev('%s[3].info:GetWidth()' % ROWS) == lw[1],
      "level 5 in a column as wide as level 60's: the name starts where every other name does")
check(ev('select(2, %s[1].name:GetPoint(2)) == %s[1].tags' % (ROWS, ROWS)), "the name in the room the rest leaves")
# all seen now: the columns stay where they are
ex('local now = time() for _, e in pairs(NS.nearby) do e.last = now end; NS.RefreshNearby()')
check(ev('%s[2].ago:GetWidth()' % ROWS) == aw[1] and ev('%s[2].info:GetWidth()' % ROWS) == lw[1], "all seen now: the columns stay put")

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
