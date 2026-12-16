# Warsong Gulch's flag carriers by the game's own flags: each row ends in the flag with the name right on its left, the
# Alliance's carrier on top (as the game's flags at the top of the screen). Until you move it, it sits on the left of
# the game's flags; moved, it stays where you put it (a right-click puts it back). A carrier the game's slots don't
# show is named from the battleground's message, and a click targets them by that name (set out of a fight).
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
SLOTS = {}
function UnitExists(u) return SLOTS[u] ~= nil end
local oName = UnitName
function UnitName(u) if SLOTS[u] then return SLOTS[u].name, SLOTS[u].realm end return oName(u) end
function UnitIsEnemy(a, u) return SLOTS[u] ~= nil and SLOTS[u].enemy == true end
function UnitIsFriend(a, u) return SLOTS[u] ~= nil and not SLOTS[u].enemy end
-- the game's flags at the top of the screen: its widget container, and the flags in it
UIWidgetTopCenterContainerFrame = CreateFrame("Frame", "UIWidgetTopCenterContainerFrame", UIParent)
local W = UIWidgetTopCenterContainerFrame
W.GetLeft = function() return 800 end; W.GetTop = function() return 1060 end
local flag1 = CreateFrame("Frame", nil, W); flag1.GetLeft = function() return 900 end; flag1.GetTop = function() return 1055 end
local flag2 = CreateFrame("Frame", nil, W); flag2.GetLeft = function() return 905 end; flag2.GetTop = function() return 1030 end
W.GetChildren = function() return flag1, flag2 end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def pt():
    return ev('(function() local p, rel, rp, x, y = WatchXWSGFlags:GetPoint(1) return p .. " " .. tostring(rp) .. " " .. math.floor(x + 0.5) .. " " .. math.floor(y + 0.5) end)()')
def rowy(i): return ev('(select(5, NS.BG.flags.rows[%d]:GetPoint(1)))' % i)

ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; fire("PLAYER_ENTERING_WORLD"); tick(3.5)')
check(ev('WatchXWSGFlags:IsShown()'), "Warsong Gulch: the flag carriers")
check(pt() == "TOPRIGHT BOTTOMLEFT 896 1057", "not moved: on the left of the game's flags, lined up with their top (%s)" % pt())
# each row: the flag at its right end, the name right on its left
check(ev('(select(3, NS.BG.flags.rows[1].icon:GetPoint(1)))') == "RIGHT" and ev('(select(2, NS.BG.flags.rows[1].name:GetPoint(1))) == NS.BG.flags.rows[1].icon'),
      "each row ends in its flag, the name right on its left")
check(rowy(2) == -4 and rowy(1) == -25, "as Alliance: your carrier (an Alliance one) on top, as in the game's flags (%s, %s)" % (rowy(2), rowy(1)))
ex('UnitFactionGroup = function() return "Horde" end; NS.BG.Refresh(); tick(0.3)')
check(rowy(1) == -4 and rowy(2) == -25, "as Horde: the enemy carrier (an Alliance one) on top")
# no slot shows the carrier: the message names them, a click targets by name
ex('NS.BG.OnMessage("The Horde Flag was picked up by Vexmora Ashgrave!"); tick(0.3)')
name = ev('NS.BG.flags.rows[1].name:GetText()')
mac = str(ev('NS.BG.flags.rows[1]:GetAttribute("macrotext1")'))
check(name == "Vexmora Ashgrave", "no slot shows them: the name from the battleground's message (%s)" % name)
check("@arena1,harm,exists" in mac and "/targetexact [noexists] Vexmora Ashgrave" in mac and mac.startswith("/cleartarget"),
      "…a click: the game's slot, else them by name (%s)" % mac.replace("\n", " | "))
ex('NS.BG.OnMessage("The Horde flag was dropped by Vexmora Ashgrave!"); tick(0.3)')
mac = str(ev('NS.BG.flags.rows[1]:GetAttribute("macrotext1")'))
check(ev('NS.BG.flags.rows[1].name:GetText()') == "Dropped" and "Vexmora" not in mac, "dropped: no name, the click back to the slot only")
# moved: stays put; the right-click puts it back
ex('NS.StartMove(); tick(0.3); WatchXWSGFlags:ClearAllPoints(); WatchXWSGFlags:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 100, 700); WatchXWSGFlags.dragging = true; WatchXWSGFlags:GetScript("OnDragStop")(WatchXWSGFlags); NS.StopMove(); tick(0.3)')
ex('fire("PLAYER_ENTERING_WORLD"); tick(3.5)')
check(ev('NS.db.bgFlagsPoint ~= nil') and pt() != "TOPRIGHT BOTTOMLEFT 896 1057", "moved: it stays where you put it (%s)" % pt())
m = ev('NS.MOVE_MENUS.WatchXWSGFlags')
check(m is not None and "Back by the game's flags" in str(m.extra[1]), "its right-click menu: back by the game's flags")
ex('NS.MOVE_MENUS.WatchXWSGFlags.extra[2](); tick(0.3)')
check(ev('NS.db.bgFlagsPoint == nil') and pt() == "TOPRIGHT BOTTOMLEFT 896 1057", "…picked: by the game's flags again (%s)" % pt())

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.16"')[0]
check('"Flag carriers by the game\'s flags"' in news, "What's new under 2.52.17")
check("right on the left of the game's own flags" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("flags by the game's:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
