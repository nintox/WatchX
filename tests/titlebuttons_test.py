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
# placed on the list (not the count, empty with nobody near): the title line's middle, the count's room kept free
check(ev(PT + '(4)') == "RIGHT list TOPRIGHT -32 -12", "the last: room for the count kept (%s)" % ev(PT + '(4)'))
check(ev(PT + '(1)') == "RIGHT list TOPRIGHT -83 -12", "the first: three steps further left (%s)" % ev(PT + '(1)'))
# the bounty coin shows: they move over for it
ex('WatchXNearby.news:Show(); tick(1.5)')
check(ev(PT + '(4)') == "RIGHT list TOPRIGHT -56 -12", "the coin's room kept too (%s)" % ev(PT + '(4)'))
ex('WatchXNearby.news:Hide(); tick(1.5)')
# the count's width (the list sets its text itself): two digits' room at least, more for a wider one
ex('WatchXNearby.count.GetStringWidth = function() return 12 end; tick(1.5)')
check(ev(PT + '(4)') == "RIGHT list TOPRIGHT -32 -12", "a short count: still two digits' room (%s)" % ev(PT + '(4)'))
ex('WatchXNearby.count.GetStringWidth = function() return 24 end; tick(1.5)')
check(ev(PT + '(4)') == "RIGHT list TOPRIGHT -38 -12", "a wider count: more room (%s)" % ev(PT + '(4)'))
ex('WatchXNearby.count.GetStringWidth = nil; tick(1.5)')
# a narrow list: the first ones only (the settings go first)
ex('WatchXNearby.GetRight = function() return 245 end; tick(1.5)')
check(ev(SHOWN) == "1,2", "narrow: the planner and the Killboard (%s)" % ev(SHOWN))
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
