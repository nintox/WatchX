# What's new: once after an update, a moment after logging in – what's new since the version you last saw, a line for
# each with a Show button; not on a first start (the setup guide then), not in a fight (after it), not twice.
# /wx new any time. The newest entry is this version's (every release says what's new).
import os, re, sys
from harness import load, errors, ROOT

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

toc = open(os.path.join(ROOT, "WatchX.toc"), encoding="utf-8").read()
ver = re.search(r"## Version: (\S+)", toc).group(1)
check(ev('NS.NEWS[1].v') == ver, "the newest What's new is this version's (" + ver + ")")
check(all(ev('NS.NEWS[%d].v' % i) for i in range(1, int(ev('#NS.NEWS')) + 1)), "every entry has its version")

ex('VER = "%s"; NS.GetVersion = function() return VER end' % ver)
ex('if _G.WatchXWizard then WatchXWizard:Hide() end')   # (the harness logged in for the first time: the guide's up)
ex('function shown() return _G.WatchXNews and WatchXNews:IsShown() or false end')
ex('''function names()
  local t = {}
  for _, f in ipairs(FRAMES) do if (f.__parent == _G.WatchXNews or f.__parent == (_G.WatchXNews and WatchXNews.body)) and f.name and f.try and f:IsShown() then t[#t + 1] = f.name:GetText() end end
  return table.concat(t, ", ")
end''')

# 1) an update (the guide seen before, this version not): shown, once
ex('NS.db.wizardSeen = true; NS.db.newsSeen = nil; NS.NewsAuto()')
check(ev('shown()'), "after an update: What's new shows")
newest = str(ev('NS.NEWS[1].items[1][1]'))
check(str(ev('names()')).startswith(newest), "a line for each new part, the newest first: " + str(ev('names()')))
check(ev('NS.db.newsSeen') == ver, "this version marked seen")
ex('WatchXNews:Hide(); NS.NewsAuto()')
check(not ev('shown()'), "logging in again: not again")

# 2) from an older version: shown; the same version: not
ex('NS.db.newsSeen = "2.37.0"; NS.NewsAuto()')
check(ev('shown()'), "from 2.37.0: shown")
ex('WatchXNews:Hide(); NS.db.newsSeen = "%s"; NS.NewsAuto()' % ver)
check(not ev('shown()'), "seen this version: not shown")

# 3) a first start: the setup guide instead
ex('NS.db.wizardSeen = nil; NS.db.newsSeen = nil; NS.NewsAuto()')
check(not ev('shown()') and ev('NS.db.newsSeen') == ver, "a first start: not shown (the guide is), marked seen")

# 4) in a fight: after it
ex('NS.db.wizardSeen = true; NS.db.newsSeen = "2.37.0"; COMBAT = true; NS.NewsAuto()')
check(not ev('shown()'), "in a fight: not yet")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('shown()'), "the fight over: shown")

# 5) Show on a line: that part (the newest line's own action runs)
ex('''CLICKED = false; local it = NS.NEWS[1].items[1]; it[4] = function() CLICKED = true end; NS.ShowNews()
for _, f in ipairs(FRAMES) do if f.__parent == WatchXNews.body and f.name and f.name:GetText() == it[1] then f.try:GetScript("OnClick")(f.try) end end; tick(1, 0.1)''')
check(ev('CLICKED') == True, "Show on a line: that part (the newest line's action)")
ex('''SHOWNAT = nil; local it = NS.NEWS[1].items[1]; it[4] = function() SHOWNAT = WatchXNews:IsShown() end; NS.ShowNews()
for _, f in ipairs(FRAMES) do if f.__parent == WatchXNews.body and f.name and f.name:GetText() == it[1] then f.try:GetScript("OnClick")(f.try) end end''')
check(ev('SHOWNAT') == False, "…What's new shut first (what it opens isn't under it)")
# long lines (six versions' worth: the newest can be short): the window no taller than the screen – the lines scroll
ex('''local gsh = methods.GetStringHeight; methods.GetStringHeight = function() return 160 end
NS.ShowNews({ NS.NEWS[1], NS.NEWS[2], NS.NEWS[3], NS.NEWS[4], NS.NEWS[5], NS.NEWS[6] }); methods.GetStringHeight = gsh''')
h, room = ev('WatchXNews:GetHeight()'), ev('UIParent:GetHeight()')
check(h <= room - 80 and ev('WatchXNews.body:GetHeight()') > h, "long: the window fits the screen (%s of %s), the lines scroll" % (h, room))

# 6) /wx new, and the settings button
ex('WatchXNews:Hide(); SlashCmdList.WATCHX("new")')
check(ev('shown()'), "/wx new: shown")
ex('WatchXNews:Hide(); NS.OpenSettings(); WatchXSettings.news:GetScript("OnClick")(WatchXSettings.news)')
check(ev('shown()'), "the settings' What's new button: shown")

# versions compare by number
check(ev('NS.VersionNewer("2.10.0", "2.9.1")') and not ev('NS.VersionNewer("2.9.1", "2.10.0")') and not ev('NS.VersionNewer("2.38.0", "2.38.0")'), "versions compared by number (2.10 after 2.9)")

err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("news:", "FAIL" if fails else "ALL PASSED")
sys.exit(1 if fails else 0)
