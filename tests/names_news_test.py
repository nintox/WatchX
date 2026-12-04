# Names typed in small letters find the player; bounty news shows a coin in the Nearby header; header clicks.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

P = lambda s: ev('NS.ProperName(%r)' % s)
check(P("bob smith") == "Bob Smith" and P("BOB-SMITH") == "Bob-Smith", "bob smith -> Bob Smith, BOB-SMITH -> Bob-Smith")
check(P("ørjan åsheim") == "Ørjan Åsheim" and P("ÉLISE") == "Élise", "æøå é: " + P("ørjan åsheim") + " " + P("ÉLISE"))
check(ev('NS.KeyFromName("bob smith")') == "Bob-Smith", "the key of a typed name: " + str(ev('NS.KeyFromName("bob smith")')))
ex('NS.SetWanted(NS.KeyFromName("ola nordmann"), "ola nordmann", 50000, "ninja")')
check(ev('NS.db.enemies["Ola-Nordmann"] ~= nil and NS.db.enemies["Ola-Nordmann"].wanted ~= nil'), "a bounty typed in small letters is on Ola-Nordmann")
check(ev('NS.Wanted("Ola-Nordmann") ~= nil'), "and the real player (as the game names him) is wanted")

# bounty news: the coin comes with a count, click opens the Wanted list, and it's gone once seen
ex('NS.db.nearby = true; NS.RefreshUI(); tick(1)')
check(not ev('WatchXNearby.news:IsShown()'), "no news: no coin")
ex('NS.AddBountyNews("bountyKill", "Ola Nordmann", "5g", "Kari", "Kari claimed the bounty on Ola Nordmann"); NS.AddBountyNews("bountyPaid", "X", "1g", "Y", "Y paid"); tick(1)')
check(ev('WatchXNearby:IsShown()') and ev('WatchXNearby.news:IsShown()') and ev('WatchXNearby.news.num:GetText()') == 2, "news: the coin with 2, the list shown for it")
ex('WatchXNearby.news.__scripts.OnClick(WatchXNearby.news, "LeftButton"); tick(1)')
check(ev('WatchXHistory ~= nil and WatchXHistory:IsShown()') or ev('NS.bountyUnread') == 0, "click: the Wanted list, news seen")
check(not ev('WatchXNearby.news:IsShown()'), "seen: the coin goes")
# the header: click = History, right-click = Unlock bars (unlocked, right-click again: its menu, with Settings…)
ex('OPENED = nil; NS.OpenNearbySettings = function() OPENED = "settings" end; local old = NS.ShowHistory; NS.ShowHistory = function(...) OPENED = "history"; return old(...) end')
ex('WatchXNearby.__scripts.OnMouseUp(WatchXNearby, "LeftButton")'); check(ev('OPENED') == "history", "click on Nearby: the list")
ex('OPENED = nil; WatchXNearby.__scripts.OnMouseUp(WatchXNearby, "RightButton")')
check(ev('NS.IsMoving()') == True and ev('OPENED') is None, "right-click: Unlock bars (not the settings)")
ex('MENU = nil; NS.ShowMenu = function(a, title, items) MENU = { title = title, items = items } end; WatchXNearby.__scripts.OnMouseUp(WatchXNearby, "RightButton")')
items = [ev('MENU.items[%d][1]' % i) for i in range(1, (ev('MENU and #MENU.items') or 0) + 1)]
check(ev('NS.IsMoving()') == True and any(str(t).startswith("Settings") for t in items), "…unlocked, right-click again: its menu, Settings… in it (%s)" % items)
ex('NS.OpenWindow = function(k) OPENED = k end; for _, it in ipairs(MENU.items) do if tostring(it[1]):find("^Settings") then it[2]() end end')
check(ev('OPENED') == "enemies", "…Settings…: the Enemies page")
ex('NS.StopMove()')
ui = open("../UI.lua", encoding="utf-8").read()
check('"Right-click the Enemies bar: Unlock bars"' in ui, "What's new")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("names & news:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
