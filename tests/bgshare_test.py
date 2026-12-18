# One bar for the battleground call-outs: Arathi Basin's, Warsong Gulch's and Darkspear Islands' share one place on
# screen and one thing to move in Unlock bars, each battleground's own layout in it (same look, the bar as big as the
# one shown). Its place and size taken over from where Arathi Basin's was before, the old places gone. Unlock bars'
# Hide on it: all three off. Nothing changed in a fight (it holds the game's secure buttons): put right after.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load('''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
LE_PARTY_CATEGORY_INSTANCE = 2; LE_PARTY_CATEGORY_HOME = 1
function IsInGroup(cat) return true end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def shown(n): return bool(ev('%s ~= nil and %s:IsShown()' % (n, n)))
def size(n): return (round(ev('%s:GetWidth()' % n)), round(ev('%s:GetHeight()' % n)))
def go(name, iid): ex('INST = { "%s", "pvp", 0, "", 15, 0, false, %d }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)' % (name, iid))

# from before: Arathi Basin's bar placed and sized, Warsong Gulch's elsewhere
ex('NS.db.bgAbPoint = { "LEFT", "LEFT", 120, 40, 1 }; NS.db.bgAbScale = 1.2; NS.db.bgWsgPoint = { "RIGHT", "RIGHT", -60, -80, 1 }; NS.db.bgWsgScale = 0.9')
ex('fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
go("Arathi Basin", 529)
check(shown("WatchXBGCalls") and shown("WatchXABCalls"), "Arathi Basin: the call-outs' bar, its layout in it")
check(ev('WatchXABCalls:GetParent() == WatchXBGCalls'), "…the layout inside the shared bar")
pt = ev('table.concat({ WatchXBGCalls:GetPoint() }, ",", 1, 1) .. "," .. tostring(select(4, WatchXBGCalls:GetPoint()))')
check(ev('NS.db.bgCallPoint[1]') == "LEFT" and ev('NS.db.bgCallPoint[3]') == 120 and pt.startswith("LEFT") and abs(float(ev('WatchXBGCalls:GetScale()')) - 1.2) < 0.001,
      "where Arathi Basin's bar was, its size too (%s, %s)" % (pt, ev('WatchXBGCalls:GetScale()')))
check(all(ev('NS.db.%s' % k) is None for k in ("bgAbPoint", "bgAbScale", "bgWsgPoint", "bgWsgScale", "bgDiPoint", "bgDiScale")),
      "…the old places gone")
check(size("WatchXBGCalls") == size("WatchXABCalls"), "as big as Arathi Basin's layout (%s)" % (size("WatchXBGCalls"),))

go("Warsong Gulch", 489)
check(shown("WatchXBGCalls") and shown("WatchXWSGCalls") and not shown("WatchXABCalls"), "Warsong Gulch: its layout in the same bar, Arathi Basin's not")
check(ev('WatchXWSGCalls:GetParent() == WatchXBGCalls') and size("WatchXBGCalls") == size("WatchXWSGCalls"), "…the bar as big as it (%s)" % (size("WatchXBGCalls"),))
check(ev("(WatchXBGCalls:GetPoint())") == "LEFT" and ev("(select(4, WatchXBGCalls:GetPoint()))") == 120, "…in the same place")

go("Darkspear Islands", 2997)
check(shown("WatchXBGCalls") and shown("WatchXDICalls") and not shown("WatchXWSGCalls"), "Darkspear Islands: its layout in the same bar")
check(ev('WatchXDICalls:GetParent() == WatchXBGCalls') and size("WatchXBGCalls") == size("WatchXDICalls"), "…the bar as big as it")

movable = ev('(function() local t = {} for _, f in ipairs(NS.BG.frames) do t[#t + 1] = f:GetName() end return table.concat(t, ",") end)()')
check("WatchXBGCalls" in movable and not any(n in movable for n in ("WatchXABCalls", "WatchXWSGCalls", "WatchXDICalls")),
      "one bar to move for the call-outs, not three (%s)" % movable)
check(ev('WatchXABCalls.wxBox') is None and ev('WatchXDICalls.wxBox') is None and ev('WatchXBGCalls.wxBox') is not None,
      "…one background, the bar's (the same look in each battleground)")

# in a fight: as it was (the game's secure buttons), put right after
ex('local oIC = InCombatLockdown; InCombatLockdown = function() return true end; INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; fire("ZONE_CHANGED_NEW_AREA"); InCombatLockdown = oIC')
check(shown("WatchXDICalls") and not shown("WatchXABCalls"), "a new battleground in a fight: left as it was")
ex('fire("PLAYER_REGEN_ENABLED"); tick(0.2)')
check(shown("WatchXABCalls") and not shown("WatchXDICalls") and size("WatchXBGCalls") == size("WatchXABCalls"), "…after it: Arathi Basin's, the bar its size")

# a battleground's switch off: nothing there, the others' still theirs
ex('NS.db.bgAbCalls = false; NS.BG.Refresh()')
check(not shown("WatchXBGCalls"), "Arathi Basin's call-outs off: no bar there")
ex('NS.db.bgAbCalls = nil; NS.BG.Refresh()')

# Unlock bars: its Hide turns all three off
ex('PICKED = nil; NS.StartMove(); tick(0.2)')
hide = ev('(function() return NS.BG.CallsOff ~= nil end)()')
ex('NS.BG.CallsOff(); tick(0.2)')
check(hide and all(ev('NS.db.%s' % k) == False for k in ("bgAbCalls", "bgWsgCalls", "bgDiCalls")) and not shown("WatchXBGCalls"),
      "Unlock bars, Hide on the bar: all three call-outs off, the bar gone")
ex('NS.StopMove(); NS.db.bgAbCalls = nil; NS.db.bgWsgCalls = nil; NS.db.bgDiCalls = nil; tick(0.2)')

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('WatchXBGCalls = { "Battleground call-outs", "bg", function() if ns.BG then ns.BG.CallsOff() end end }' in ui,
      "Unlock bars: one line for it, its Hide all three")
wn = open(ROOT + "WhatsNew.lua", encoding="utf-8").read()
check('"One bar for the call-outs"' in wn, "in What's new")

e = errors(ev)
check(e == [], "no Lua errors (%s)" % e[:2])
print("one bar for the call-outs: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
