# The Enemies list's title: buttons where ping and fps were – four of your choice (the PvP planner, the Killboard and
# your page unless you pick others: right-click one, or Settings > Enemies list: Its buttons) and the settings, always
# at the right end – as many as there's room for; or ping and fps, or nothing (Settings > Enemies list: In the list's title).
import sys
from harness import load, errors, ui_source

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
check(ev(SHOWN) == "1,2,3,5", "the three of the start and the settings in the title – the fourth place empty (%s)" % ev(SHOWN))
check(ev('WatchXNearby.stats:GetText()') == "", "no ping and fps then")
PT = '(function(i) local p, rel, rp, x, y = WatchXNearby.tbtns[i]:GetPoint(1) return table.concat({ p, rel == WatchXNearby and "list" or "?", rp, x, y }, " ") end)'
# at the line's end, on the list itself; how many are near right after the title ("Enemies 3"), the coin after it
check(ev(PT + '(5)') == "RIGHT list TOPRIGHT -8 -12", "the settings: at the line's end (%s)" % ev(PT + '(5)'))
check(ev(PT + '(1)') == "RIGHT list TOPRIGHT -71 -12", "the first: three steps further left (%s)" % ev(PT + '(1)'))
CP = '(function(fs) local p, rel, rp, x, y = fs:GetPoint(1) return table.concat({ p, rel == WatchXNearby.title and "title" or rel == WatchXNearby.count and "count" or rel == WatchXNearby and "list" or "?", rp, x, y }, " ") end)'
check(ev(CP + '(WatchXNearby.count)') == "TOPLEFT title TOPRIGHT 6 0", "the count right after the title, on its line (%s)" % ev(CP + '(WatchXNearby.count)'))
check(ev(CP + '(WatchXNearby.news)') == "TOPLEFT count TOPRIGHT 6 2", "the bounty coin after the count (%s)" % ev(CP + '(WatchXNearby.news)'))
# the bounty coin shows: the buttons stay at the end
ex('WatchXNearby.news:Show(); tick(1.5)')
check(ev(PT + '(5)') == "RIGHT list TOPRIGHT -8 -12", "the coin shows: the buttons stay at the end (%s)" % ev(PT + '(5)'))
ex('WatchXNearby.news:Hide(); tick(1.5)')
# a narrow list: the first ones only (the settings go first)
ex('WatchXNearby.GetRight = function() return 245 end; tick(1.5)')
check(ev(SHOWN) == "1,5", "narrow: the settings first, then yours from the first (%s)" % ev(SHOWN))
ex('WatchXNearby.news:Show(); tick(1.5)')
check(ev(SHOWN) == "5", "narrow, the coin after the count too: the settings only – they never run into it (%s)" % ev(SHOWN))
check(ev(PT + '(5)') == "RIGHT list TOPRIGHT -8 -12", "…at the right end (%s)" % ev(PT + '(5)'))
ex('WatchXNearby.news:Hide(); tick(1.5)')
ex('NS.db.nearbyTitle = "stats"; tick(1.5)')
check(ev(CP + '(WatchXNearby.count)') == "TOPRIGHT list TOPRIGHT -8 -6", "ping and fps there: the count back at the end (%s)" % ev(CP + '(WatchXNearby.count)'))
ex('NS.db.nearbyTitle = nil; tick(1.5)')
check(ev(CP + '(WatchXNearby.count)') == "TOPLEFT title TOPRIGHT 6 0", "buttons again: after the title")
ex('WatchXNearby.GetRight = function() return 400 end; tick(1.5)')

# all four as line icons in the look (Media/UI), grey on black, lit under the mouse; the game's when you untick WatchX's icons
ICONS = '(function() local t = {} for _, b in ipairs(WatchXNearby.tbtns) do if b:IsShown() then t[#t + 1] = (b.icon:GetTexture() or ""):match("[^\\\\]+$") end end return table.concat(t, ",") end)()'
check(ev(ICONS) == "i_clip,i_crown,i_user,i_gear", "line icons in the look: clipboard, crown, person, cog (%s)" % ev(ICONS))
check(abs(ev('(WatchXNearby.tbtns[5].icon:GetVertexColor())') - ev('NS.C.muted[1]')) < 0.01, "…grey")
ex('WatchXNearby.tbtns[5]:GetScript("OnEnter")(WatchXNearby.tbtns[5])')
check(abs(ev('(WatchXNearby.tbtns[5].icon:GetVertexColor())') - ev('NS.C.text[1]')) < 0.01, "…lit under the mouse")
ex('WatchXNearby.tbtns[5]:GetScript("OnLeave")(WatchXNearby.tbtns[5])')
check(abs(ev('(WatchXNearby.tbtns[5].icon:GetVertexColor())') - ev('NS.C.muted[1]')) < 0.01, "…grey again after")
ex('NS.db.gameIcons = true; NS.UseIcons(); tick(1.5)')
check(str(ev('WatchXNearby.tbtns[5].icon:GetTexture()')).endswith("INV_Misc_Gear_01"), "the game's icons when you untick them")
ex('NS.db.gameIcons = nil; NS.UseIcons(); tick(1.5)')

# they do what they say
ex('WatchXNearby.tbtns[1]:GetScript("OnClick")(WatchXNearby.tbtns[1], "LeftButton")')
check(ev('WatchXPlanner ~= nil and WatchXPlanner:IsShown()'), "the first: the PvP planner")
ex('WatchXPlanner:Hide(); WatchXNearby.tbtns[5]:GetScript("OnClick")(WatchXNearby.tbtns[5], "LeftButton")')
check(ev('NS.SettingsShown()') == "main", "the last: the settings")
ex('NS.CloseWindow()')

# your own: right-click one – what goes there (each once: one already in another place swaps), or nothing
ex(r'''
function plain(t) return (tostring(t):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", "")) end
function menuRow(words) for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() and plain(b:GetText()):sub(1, #words) == words then return b end end end
function pick(words) local b = menuRow(words); b:GetScript("OnClick")(b) end
function rclick(i) local b = WatchXNearby.tbtns[i]; b:GetScript("OnClick")(b, "RightButton") end
''')
ex('rclick(2)')
check(ev('WatchXMenu:IsShown()') and "Title button 2" in str(ev('WatchXMenu.title:GetText()')), "right-click the second: what goes there (%s)" % ev('WatchXMenu.title:GetText()'))
names = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, ev('#WatchXMenu.buttons') + 1)]
for want in ("PvP planner", "Killboard", "KOS", "Wanted", "Post a bounty", "Your last death", "Who's online", "Unlock bars", "Nothing here"):
    check(any(want in n for n in names), "…" + want)
check(not any("Settings" in n for n in names), "…not the settings (always there)")
check(str(ev('NS.AccentCode()')) + "Killboard" in str(ev('menuRow("Killboard"):GetText()')), "…the one there now marked (in the look's accent)")
ex('pick("Wanted")')
check(ev('NS.TitleBtns()[2]') == "wanted" and not ev('WatchXMenu:IsShown()'), "Wanted picked: in the second place")
check(ev(ICONS) == "i_clip,i_coins,i_user,i_gear", "…on the list at once (%s)" % ev(ICONS))
ex('rclick(1); pick("Me")')
check(ev('NS.TitleBtns()[1]') == "me" and ev('NS.TitleBtns()[3]') == "planner", "one from another place: they swap (%s)" % list(ev('NS.TitleBtns()').values()))
ex('rclick(1); pick("Nothing here")')
check(ev('NS.TitleBtns()[1]') == "none" and ev(SHOWN) == "2,3,5", "nothing there: it takes no room (%s)" % ev(SHOWN))
ex('rclick(4); pick("Unlock bars"); WatchXNearby.tbtns[4]:GetScript("OnClick")(WatchXNearby.tbtns[4], "LeftButton")')
check(ev('NS.IsMoving()'), "Unlock bars in the fourth: a click unlocks")
ex('WatchXNearby.tbtns[4]:GetScript("OnClick")(WatchXNearby.tbtns[4], "LeftButton")')
check(not ev('NS.IsMoving()'), "…again: locked")
ex('WatchXMenu:Hide(); rclick(5)')
check(not ev('WatchXMenu:IsShown()'), "right-click the settings: no menu – it always stays")
check(ev('NS.IsMoving()') and ev('NS.SettingsShown()') != "main", "…it unlocks the bars (like a right-click on the bar)")
ex('rclick(5)')
check(not ev('NS.IsMoving()'), "…again: locked")
ex('NS.db.titleBtns = { "gone", "kos" }; NS.TitleBtnsChanged()')
check(list(ev('NS.TitleBtns()').values()) == ["none", "kos", "none", "none"], "a button that's gone (an older WatchX): nothing there")
ex('NS.db.titleBtns = nil; NS.TitleBtnsChanged()')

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
check(str(ev('TITLEBTN:GetText()')).startswith("Nothing"), "it says what's chosen (%s)" % ev('TITLEBTN:GetText()'))
ex('PICK(TITLEBTN, "Buttons")')
check(ev('NS.db.nearbyTitle') == "buttons" and str(ev('TITLEBTN:GetText()')).startswith("Buttons"), "picked: buttons again")
ex('PICK(TITLEBTN, "Ping")')
check(ev('NS.db.nearbyTitle') == "stats" and str(ev('TITLEBTN:GetText()')).startswith("Ping & fps"), "and ping and fps")

# the settings: Its buttons – a click on a place, the same choice; picking one while ping and fps show: buttons
ex('NS.RefreshPvPOptions()')
ex('for _, f in ipairs(FRAMES) do if f.slot == 4 and f.get and f.SetChecked and f:GetParent() ~= WatchXNearby then SLOT4 = f end end')
check(ev('SLOT4 ~= nil') and ev('SLOT4.spec == nil'), "Settings > Enemies list: Its buttons – the fourth empty")
ex('NS.db.nearbyTitle = "stats"; SLOT4:GetScript("OnClick")(SLOT4); pick("Killboard")')
check(ev('NS.TitleBtns()[4]') == "standings" and ev('NS.TitleBtns()[2]') == "none" and ev('SLOT4.spec.key') == "standings",
      "…a click: the choice; the Killboard moved there (%s)" % list(ev('NS.TitleBtns()').values()))
check(ev('NS.db.nearbyTitle') == "buttons", "…picked while ping and fps showed: the buttons show")
ex('NS.db.titleBtns = nil')
# each in its own colour, so they're told apart at a glance; the settings in grey
ex('NS.db.titleBtns = { "planner", "standings", "kos", "journal" }; NS.TitleBtnsChanged(); tick(1.5)')
COLS = '(function() local t = {} for _, b in ipairs(WatchXNearby.tbtns) do if b:IsShown() then local r, g, bl = b.icon:GetVertexColor() t[#t + 1] = string.format("%.2f/%.2f/%.2f", r, g, bl) end end return table.concat(t, ",") end)()'
cols = str(ev(COLS)).split(",")
check(len(cols) == 5 and len(set(cols[:4])) == 4, "the four in colours of their own (%s)" % cols)
check(abs(ev('(WatchXNearby.tbtns[5].icon:GetVertexColor())') - ev('NS.C.muted[1]')) < 0.01, "…the settings in grey")
ex('WatchXNearby.tbtns[3]:GetScript("OnEnter")(WatchXNearby.tbtns[3])')
lit = ev('(function() local r, g, b = WatchXNearby.tbtns[3].icon:GetVertexColor() return string.format("%.2f/%.2f/%.2f", r, g, b) end)()')
ex('WatchXNearby.tbtns[3]:GetScript("OnLeave")(WatchXNearby.tbtns[3])')
back = ev('(function() local r, g, b = WatchXNearby.tbtns[3].icon:GetVertexColor() return string.format("%.2f/%.2f/%.2f", r, g, b) end)()')
check(lit != cols[2] and back == cols[2], "…lighter under the mouse, its colour again after (%s, %s)" % (lit, back))

# how many: fewer places shown, the picks kept for when you want more again
check(ev('NS.TitleCount()') == 4, "four places unless you say fewer")
ex('NS.db.titleCount = 2; NS.TitleBtnsChanged(); tick(1.5)')
check(list(ev('NS.TitleBtns()').values()) == ["planner", "standings", "none", "none"] and ev(SHOWN) == "1,2,5",
      "two: the first two and the settings (%s)" % ev(SHOWN))
check(list(ev('NS.TitlePicks()').values()) == ["planner", "standings", "kos", "journal"], "…the other two kept")
ex('NS.SetTitleBtn(1, "me")')
check(list(ev('NS.TitlePicks()').values())[2:] == ["kos", "journal"], "…a change in a place shown keeps them too")
ex('NS.db.titleCount = 0; NS.TitleBtnsChanged(); tick(1.5)')
check(ev(SHOWN) == "5", "none: only the settings (%s)" % ev(SHOWN))
ex('NS.OpenWindow("enemies"); for _, f in ipairs(FRAMES) do if f.slot == 1 and f.get and f.SetChecked and f:GetParent() ~= WatchXNearby then SLOT1 = f end end')
check(ev('SLOT1 ~= nil and not SLOT1:IsShown()'), "Settings: a place not wanted isn't shown there either")
check(ev('NS.FindSettingRow ~= nil') or "How many buttons" in ui_source(), "Settings: How many buttons, 0 to 4")
ex('NS.db.titleCount = 4; NS.TitleBtnsChanged(); NS.OpenWindow("enemies"); tick(1.5)')
check(ev('SLOT1:IsShown()') and ev(SHOWN) == "1,2,3,4,5", "four again: the ones kept come back (%s)" % ev(SHOWN))
ex('NS.db.titleBtns = nil; NS.db.titleCount = nil')

readme = open("../README.md", encoding="utf-8").read()
ui = ui_source()
check('"Your own buttons on the Enemies list"' in ui and "right-click one" in readme, "What's new and README")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("title buttons:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
