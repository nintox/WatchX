# The settings open where you left them: the page you were on, as far down as you were – after a reload too – from /wx,
# the gear, the minimap button. A link to a page still opens that page. Off: the first page, at the top.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# scroll frames that scroll (the harness's are stuck at 0): the bar moves the frame, as in the game
ex('''
methods.GetVerticalScrollRange = function() return 2000 end
methods.SetVerticalScroll = function(self, v) self.__vs = v end
methods.GetVerticalScroll = function(self) return self.__vs or 0 end
methods.SetValue = function(self, v) self.__val = v; if self.__sf then self.__sf.__vs = v end end
methods.GetValue = function(self) return self.__val or 0 end
local cf = CreateFrame
CreateFrame = function(...) local f = cf(...) local b = rawget(f, "ScrollBar") if b then b.__sf = f end return f end
function SF(page) local p = _G[page]:GetParent() if p and p:GetObjectType() == "ScrollFrame" then return p end end
function DOWN(page) local sf = SF(page) return sf and sf:GetVerticalScroll() end
''')
check(ev('NS.db.settingsResume') is None, "on from the start")
ex('NS.OpenWindow("level")')
check(ev('SF("WatchXLevelOptions") ~= nil'), "XP boosts: a page that scrolls in the window")
ex('local sf = SF("WatchXLevelOptions"); sf.ScrollBar:SetValue(340); NS.CloseWindow()')
check(ev('NS.db.settingsLast') == "level" and ev('NS.db.settingsScroll.level') == 340, "shut: the page and how far down kept (level, 340)")

# every way in with nothing named: there again
ex('SF("WatchXLevelOptions").ScrollBar:SetValue(0)')
ex('NS.ToggleSettings()')
check(ev('NS.SettingsShown()') == "level", "the gear / minimap button: opens on XP boosts (%s)" % ev('NS.SettingsShown()'))
check(ev('DOWN("WatchXLevelOptions")') == 340, "…as far down as you were (%s)" % ev('DOWN("WatchXLevelOptions")'))
ex('NS.ToggleSettings()')
check(not ev('WatchXSettings:IsShown()'), "…the gear again: shut")
ex('SlashCmdList.WATCHX("")')
check(ev('NS.SettingsShown()') == "level", "/wx: XP boosts")
ex('NS.CloseWindow(); SlashCmdList.WATCHX("settings")')
check(ev('NS.SettingsShown()') == "level", "/wx settings: XP boosts")
ex('NS.CloseWindow(); WatchXLanding.wxOpen = nil; NS.OpenSettingsLast()')
check(ev('NS.SettingsShown()') == "level", "the Settings buttons: XP boosts")

# a page you go to: kept as you leave the other one, and the one you went to opened next
ex('SF("WatchXLevelOptions").ScrollBar:SetValue(500); NS.OpenWindow("rebuff")')
check(ev('NS.db.settingsScroll.level') == 500, "to another page: how far down XP boosts was, kept (500)")
check(ev('DOWN("WatchXRebuffOptions")') == 0, "…the new one at the top (never seen)")
ex('SF("WatchXRebuffOptions").ScrollBar:SetValue(120); NS.CloseWindow(); NS.ToggleSettings()')
check(ev('NS.SettingsShown()') == "rebuff" and ev('DOWN("WatchXRebuffOptions")') == 120, "…shut and opened: Rebuff icons, 120 down")
ex('NS.OpenWindow("level")')
check(ev('DOWN("WatchXLevelOptions")') == 500, "back to XP boosts: 500 down, as you left it")
ex('tick(0.2)')
check(ev('DOWN("WatchXLevelOptions")') == 500, "…a moment later too (once the page has its height)")

# a link to a page: that page
ex('NS.CloseWindow(); NS.OpenSettings()')
check(ev('NS.SettingsShown()') == "main", "a link to the first page (What's new): the first page")
ex('NS.CloseWindow(); NS.ToggleSettings("plates")')
check(ev('NS.SettingsShown()') == "plates", "a link to Nameplates: Nameplates")
ex('NS.CloseWindow(); NS.ToggleSettings()')
check(ev('NS.SettingsShown()') == "plates", "…and that's where you were, next time")

# after a reload: what's kept is in the saved settings – a page that's gone (a class's) opens the first
ex('NS.CloseWindow(); NS.db.settingsLast = "level"; NS.db.settingsScroll.level = 260; SF("WatchXLevelOptions").ScrollBar:SetValue(0); NS.ToggleSettings()')
check(ev('NS.SettingsShown()') == "level" and ev('DOWN("WatchXLevelOptions")') == 260, "after a reload (kept: level, 260): there")
ex('NS.CloseWindow(); NS.db.settingsLast = "combo"; NS.ToggleSettings()')
check(ev('NS.SettingsShown()') == "main", "a page a mage hasn't (Combo points): the first page")

# a search's jump to a line: not undone by the moment-later scroll back
ex('''NS.CloseWindow(); NS.db.settingsScroll.level = 700
local line = WatchXLevelOptions:CreateFontString(); line:SetParent(WatchXLevelOptions)
local child = WatchXLevelOptions
child.GetTop = function() return 1000 end; line.GetTop = function() return 1000 - 400 end
SF("WatchXLevelOptions").GetScrollChild = function() return child end
NS.SettingsGo({ key = "level", obj = line }); tick(0.2)''')
check(ev('DOWN("WatchXLevelOptions")') == 320, "a search's jump to a line: at the line (320), not where you were (%s)" % ev('DOWN("WatchXLevelOptions")'))

# off: the first page, at the top
ex('NS.CloseWindow(); NS.db.settingsResume = false; NS.db.settingsLast = "level"; NS.ToggleSettings()')
check(ev('NS.SettingsShown()') == "main", "off: the first page")
ex('NS.OpenWindow("level")')
check(ev('DOWN("WatchXLevelOptions")') == 0, "…a page at the top")
ex('NS.CloseWindow(); NS.db.settingsResume = nil')

# a switch for it, in Settings and in the setup
ex('NS.OpenWindow("main")')
labels = [str(f.GetText(f)) for f in ev('(function() local t = {} for _, f in ipairs(FRAMES) do if f.__kind == "FontString" and type(f.__text) == "string" then t[#t + 1] = f end end return t end)()').values()]
check("Settings open where you left them" in labels, "Settings: a switch for it")
import re
src = open("../UI.lua").read()
check('Tick("Settings open where you left them"' in src, "…and a tick in the setup")
check('{ "Settings open where you left them",' in src, "…and in What's new")

errs = errors(ev)
check(not errs, "no Lua errors " + str(errs))
print("FAILS:", len(fails))
sys.exit(1 if fails else 0)
