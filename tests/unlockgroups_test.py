# Unlock bars, one group at a time: Show on the Lock bar lists the groups with bars up (the settings pages they belong
# to, how many each). Picking one leaves its bars bright and grabbable, the rest fade right down and let the mouse
# through (their names over them too). A light ticker keeps it so while one group shows; Lock brings them all back.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
function methods:EnableMouse(v) self.__mouse = v end
function methods:IsMouseEnabled() return self.__mouse end
function methods:EnableMouseWheel(v) self.__wheel = v end
function methods:IsMouseWheelEnabled() return self.__wheel end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.StartMove(); tick(0.5)')
opts = ev('(function() local t = {} for _, o in ipairs(NS.MoveLayers()) do t[#t + 1] = o[1] .. "=" .. o[2] .. "=" .. tostring(o[3]) end return table.concat(t, "|") end)()')
check(ev('WatchXLockBar.show ~= nil and WatchXLockBar.show:IsShown()'), "the Lock bar has Show")
check(opts.startswith("all=Everything") and "bg=Battlegrounds=" in opts and "enemies=Enemies list=" in opts, "its list: everything, then each group with bars up (%s…)" % opts[:120])
before = (ev('WatchXNearby:GetAlpha()'), ev('WatchXNearby:IsMouseEnabled()'), ev('WatchXMini:GetAlpha()'))
check(ev('NS.MoveLayer()') == "all" and before[0] == 1 and before[1], "at first: all of them")
bars = 'WatchXBGEnemies'
check(ev('%s:IsShown()' % bars), "(the battleground bars are up, unlocked)")
ok = ev('PICK(WatchXLockBar.show, "Battlegrounds")')
ex('tick(0.5)')
check(ok and ev('NS.MoveLayer()') == "bg", "picked Battlegrounds")
check(ev('WatchXBGEnemies:GetAlpha()') == 1 and ev('WatchXBGEnemies:IsMouseEnabled()') and ev('WatchXWSGFlags:GetAlpha()') == 1,
      "…its bars bright and grabbable")
check(ev('WatchXMini:GetAlpha()') == 0.12 and not ev('WatchXMini:IsMouseEnabled()') and ev('WatchXNearby:GetAlpha()') == 0.12
      and not ev('WatchXNearby:IsMouseEnabled()'), "…the rest faded right down, the mouse let through")
check(ev('NS.MoveLayerTicking()'), "…a light ticker keeps it so")
# a bar that sets its own look again (a refresh): faded again
ex('WatchXMini:SetAlpha(1); WatchXMini:EnableMouse(true); tick(0.5)')
check(ev('WatchXMini:GetAlpha()') == 0.12 and not ev('WatchXMini:IsMouseEnabled()'), "a bar that redraws itself: faded again")
# names over the bars: theirs fade with them
ex('NS.db.moveLabels = true; NS.ApplyMoveLayer()')
lab = ev('(function() for _, l in ipairs(NS.moveLabels) do local _, rel = l:GetPoint() if rel == WatchXNearby then return l:GetAlpha() end end end)()')
check(lab is None or lab == 0.12, "…its name over it fades too (%s)" % lab)
ex('NS.db.moveLabels = nil; NS.ApplyMoveLayer()')
# back to all
ex('PICK(WatchXLockBar.show, "Everything"); tick(0.5)')
after = (ev('WatchXNearby:GetAlpha()'), ev('WatchXNearby:IsMouseEnabled()'), ev('WatchXMini:GetAlpha()'))
check(after == before and not ev('NS.MoveLayerTicking()'), "Everything: all back as they were, no ticker (%s)" % (after,))
# Lock: all back as before
ex('PICK(WatchXLockBar.show, "Enemies list"); tick(0.5)')
check(ev('WatchXBGEnemies:GetAlpha()') == 0.12, "Enemies list: the battleground bars fade")
ex('NS.StopMove(); tick(0.5)')
check(ev('NS.MoveLayer()') == "all" and not ev('NS.MoveLayerTicking()'), "Lock: back to all, no ticker")
ex('NS.StartMove(); tick(0.5)')
check(ev('WatchXBGEnemies:GetAlpha()') == 1, "unlocked again: everything as it was")
ex('NS.StopMove(); tick(0.3)')

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.16"')[0]
check('"Unlock bars: one group at a time"' in news, "What's new under 2.52.17")
check("Show list" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
check("(Show picks one group)" in open(ROOT + "SetupGuide.lua", encoding="utf-8").read(), "the setup guide says so")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("unlock groups:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
