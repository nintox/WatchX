# The Enemies list's title: buttons (the PvP planner, the Killboard, your page, the settings) where ping and fps
# were – as many as there's room for – or ping and fps, or nothing (Settings > Enemies list: In the list's title).
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

check(ev('NS.NearbyTitleMode()') == "buttons", "to start: buttons")
ex('NS.db.nearbyStats = false')
check(ev('NS.NearbyTitleMode()') == "none", "ping and fps switched off before there was a choice: nothing there")
ex('NS.db.nearbyStats = nil')

ex('NS.db.nearby = true; NS.db.nearbyShowEmpty = true; NS.RefreshUI(); tick(1.5)')
# room in the title (the stand-in game puts every frame at the same spot): the title ends at 160, the list at 400
ex('WatchXNearby.title.GetRight = function() return 160 end; WatchXNearby.GetRight = function() return 400 end; tick(1.5)')
SHOWN = '(function() local t = {} for i, b in ipairs(WatchXNearby.tbtns) do if b:IsShown() then t[#t + 1] = i end end return table.concat(t, ",") end)()'
check(ev(SHOWN) == "1,2,3,4", "all four buttons in the title (%s)" % ev(SHOWN))
check(ev('WatchXNearby.stats:GetText()') == "", "no ping and fps then")
PT = '(function(i) local p, rel, rp, x, y = WatchXNearby.tbtns[i]:GetPoint(1) return table.concat({ p, rel == WatchXNearby and "list" or "?", rp, x, y }, " ") end)'
# at the line's end, on the list itself; how many are near right after the title ("Enemies 3"), the coin after it
check(ev(PT + '(4)') == "RIGHT list TOPRIGHT -8 -12", "the last: at the line's end (%s)" % ev(PT + '(4)'))
check(ev(PT + '(1)') == "RIGHT list TOPRIGHT -59 -12", "the first: three steps further left (%s)" % ev(PT + '(1)'))
CP = '(function(fs) local p, rel, rp, x, y = fs:GetPoint(1) return table.concat({ p, rel == WatchXNearby.title and "title" or rel == WatchXNearby.count and "count" or rel == WatchXNearby and "list" or "?", rp, x, y }, " ") end)'
check(ev(CP + '(WatchXNearby.count)') == "TOPLEFT title TOPRIGHT 6 0", "the count right after the title, on its line (%s)" % ev(CP + '(WatchXNearby.count)'))
check(ev(CP + '(WatchXNearby.news)') == "TOPLEFT count TOPRIGHT 6 2", "the bounty coin after the count (%s)" % ev(CP + '(WatchXNearby.news)'))
# the bounty coin shows: the buttons stay at the end
ex('WatchXNearby.news:Show(); tick(1.5)')
check(ev(PT + '(4)') == "RIGHT list TOPRIGHT -8 -12", "the coin shows: the buttons stay at the end (%s)" % ev(PT + '(4)'))
ex('WatchXNearby.news:Hide(); tick(1.5)')
# a narrow list: the first ones only (the settings go first)
ex('WatchXNearby.GetRight = function() return 245 end; tick(1.5)')
check(ev(SHOWN) == "1,2", "narrow: the planner and the Killboard (%s)" % ev(SHOWN))
ex('WatchXNearby.news:Show(); tick(1.5)')
check(ev(SHOWN) == "1", "narrow, the coin after the count too: one button – they never run into it (%s)" % ev(SHOWN))
ex('WatchXNearby.news:Hide(); tick(1.5)')
ex('NS.db.nearbyTitle = "stats"; tick(1.5)')
check(ev(CP + '(WatchXNearby.count)') == "TOPRIGHT list TOPRIGHT -8 -6", "ping and fps there: the count back at the end (%s)" % ev(CP + '(WatchXNearby.count)'))
ex('NS.db.nearbyTitle = nil; tick(1.5)')
check(ev(CP + '(WatchXNearby.count)') == "TOPLEFT title TOPRIGHT 6 0", "buttons again: after the title")
ex('WatchXNearby.GetRight = function() return 400 end; tick(1.5)')

# all four in WatchX's own icons (Media/Icons), the game's when you untick them
check(ev('(function() local t = {} for _, b in ipairs(WatchXNearby.tbtns) do t[#t + 1] = (b.icon:GetTexture() or ""):match("[^\\\\]+$") end return table.concat(t, ",") end)()')
      == "banner,crown,head,gear", "WatchX's own icons: banner, crown, head, gear")
ex('NS.db.gameIcons = true; NS.UseIcons(); tick(1.5)')
check(str(ev('WatchXNearby.tbtns[4].icon:GetTexture()')).endswith("INV_Misc_Gear_01"), "the game's icons when you untick them")
ex('NS.db.gameIcons = nil; NS.UseIcons(); tick(1.5)')

# they do what they say
ex('WatchXNearby.tbtns[1]:GetScript("OnClick")(WatchXNearby.tbtns[1])')
check(ev('WatchXPlanner ~= nil and WatchXPlanner:IsShown()'), "the first: the PvP planner")
ex('WatchXPlanner:Hide(); WatchXNearby.tbtns[4]:GetScript("OnClick")(WatchXNearby.tbtns[4])')
check(ev('NS.SettingsShown()') == "main", "the last: the settings")
ex('NS.CloseWindow()')

# ping and fps instead, or nothing
ex('WatchXNearby.stats.GetWidth = function() return 1000 end; NS.db.nearbyTitle = "stats"; tick(1.5)')   # (room for it)
check(ev(SHOWN) == "", "ping and fps: no buttons")
check(ev('WatchXNearby.stats:GetText()') != "", "ping and fps: shown (%s)" % ev('WatchXNearby.stats:GetText()'))
ex('NS.db.nearbyTitle = "none"; tick(1.5)')
check(ev(SHOWN) == "" and ev('WatchXNearby.stats:GetText()') == "", "nothing: neither")

# the settings: a click goes to the next one
ex('NS.OpenWindow("enemies")')
ex('for _, f in ipairs(FRAMES) do if f.get == NS.NearbyTitleMode then TITLEBTN = f end end')
check(ev('TITLEBTN ~= nil'), "Settings > Enemies list: In the list's title")
ex('NS.RefreshPvPOptions()')
check(ev('TITLEBTN:GetText()') == "Nothing", "it says what's chosen (%s)" % ev('TITLEBTN:GetText()'))
ex('TITLEBTN:GetScript("OnClick")(TITLEBTN)')
check(ev('NS.db.nearbyTitle') == "buttons" and ev('TITLEBTN:GetText()') == "Buttons", "a click: buttons again")
ex('TITLEBTN:GetScript("OnClick")(TITLEBTN)')
check(ev('NS.db.nearbyTitle') == "stats" and ev('TITLEBTN:GetText()') == "Ping & fps", "and again: ping and fps")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("title buttons:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
