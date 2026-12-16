# Warsong Gulch's flag carriers by the game's own flags: until you move it, each name sits right after the game's flag on
# its team's line at the top of the screen (the Alliance's on top), in class colour with their health, "(66.0%)", and
# no background, no words when nobody carries it. The game's flags come up late: by them as soon as they show. Moved,
# it stays where you put it, our small flag before the name and still no box (a right-click puts it back). A carrier
# the game's slots don't show is named from the battleground's message, and a click targets them by that name.
# /wx bg check says where they sit and why.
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
function UnitHealth(u) if SLOTS[u] then return SLOTS[u].hp or 100 end return 3000 end
function UnitHealthMax(u) if SLOTS[u] then return 100 end return 3000 end
-- the game's flags at the top of the screen: its widget container, and the flags in it
UIWidgetTopCenterContainerFrame = CreateFrame("Frame", "UIWidgetTopCenterContainerFrame", UIParent)
local W = UIWidgetTopCenterContainerFrame
W.GetLeft = function() return 800 end; W.GetTop = function() return 1060 end
-- (a line for each team: the crest, 0/3 and the flag when it's carried)
local flag1 = CreateFrame("Frame", nil, W); flag1.GetTop = function() return 1055 end; flag1.GetBottom = function() return 1030 end; flag1.GetRight = function() return 960 end
local flag2 = CreateFrame("Frame", nil, W); flag2.GetTop = function() return 1028 end; flag2.GetBottom = function() return 1003 end; flag2.GetRight = function() return 965 end
W.GetChildren = function() return flag1, flag2 end
W:Hide()   -- (not up yet when you come in)
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def pt():
    return ev('(function() local p, rel, rp, x, y = WatchXWSGFlags:GetPoint(1) return p .. " " .. tostring(rp) .. " " .. math.floor(x + 0.5) .. " " .. math.floor(y + 0.5) end)()')
def rowy(i): return ev('(select(5, NS.BG.flags.rows[%d]:GetPoint(1)))' % i)

ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end')
def said(): return str(ev('PRINTS[#PRINTS] or ""'))
ex('SlashCmdList.WATCHX("bg check")')
check("only show in Warsong Gulch" in said(), "/wx bg check outside: only in Warsong Gulch (%s)" % said())
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; fire("PLAYER_ENTERING_WORLD"); tick(3.5)')
check(ev('WatchXWSGFlags:IsShown()'), "Warsong Gulch: the flag carriers")
check(pt() != "TOPLEFT BOTTOMLEFT 969 1055", "the game's flags not up yet: at their own place for now (%s)" % pt())
ex('SlashCmdList.WATCHX("bg check")')
check("weren't found" in said(), "…/wx bg check says the game's flags weren't found (%s)" % said())
ex('UIWidgetTopCenterContainerFrame:Show(); tick(2.5)')
check(pt() == "TOPLEFT BOTTOMLEFT 969 1055", "not moved: right after the game's flags, from their top (%s)" % pt())
check(not ev('NS.BG.flags.rows[1].icon:IsShown()') and not ev('NS.BG.flags.rows[1].tag:IsShown()')
      and ev('(select(2, NS.BG.flags.rows[1].name:GetPoint(1))) == NS.BG.flags.rows[1]'), "…just the name (the game shows the flag)")
check(ev('WatchXWSGFlags.wxBgA') == 0, "…no background")
check(rowy(2) == -2.5 and rowy(1) == -29.5, "as Alliance: your carrier (an Alliance one) on the top line, each on its line's middle (%s, %s)" % (rowy(2), rowy(1)))
ex('UnitFactionGroup = function() return "Horde" end; NS.BG.Refresh(); tick(0.3)')
check(rowy(1) == -2.5 and rowy(2) == -29.5, "as Horde: the enemy carrier (an Alliance one) on the top line")
check(ev('NS.BG.flags.rows[1].name:GetText()') == "", "nobody carries it: no words by the game's flag")
# a carrier in the game's slot: the name in class colour, their health after it
ex('SLOTS.arena1 = { name = "Nearly", realm = "Swift", enemy = true, hp = 66 }; tick(0.3)')
check(ev('NS.BG.flags.rows[1].name:GetText()') == "Nearly Swift" and ev('NS.BG.flags.rows[1].hp:GetText()') == "(66.0%)",
      "a carrier: their name and health, like Nearly (66.0%%) (%s %s)" % (ev('NS.BG.flags.rows[1].name:GetText()'), ev('NS.BG.flags.rows[1].hp:GetText()')))
check(ev('(select(2, NS.BG.flags.rows[1].hp:GetPoint(1))) == NS.BG.flags.rows[1].name'), "…the health right after the name")
ex('SLOTS.arena1 = nil; tick(0.3)')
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
check(ev('NS.db.bgFlagsPoint ~= nil') and pt() != "TOPLEFT BOTTOMLEFT 969 1055", "moved: it stays where you put it (%s)" % pt())
check(ev('NS.BG.flags.rows[1].icon:IsShown()') and not ev('NS.BG.flags.rows[1].tag:IsShown()') and ev('WatchXWSGFlags.wxBgA') == 0,
      "…our small flag before the name, no EFC, still no box")
ex('NS.BG.ResetFlags("base"); tick(0.3)')
check(ev('NS.BG.flags.rows[1].name:GetText()') == "" and ev('NS.BG.flags.rows[2].name:GetText()') == "", "…nobody carries them: no words there either")
ex('SlashCmdList.WATCHX("bg check")')
check("where you moved them" in said(), "…/wx bg check says you moved them (%s)" % said())
m = ev('NS.MOVE_MENUS.WatchXWSGFlags')
check(m is not None and "Back by the game's flags" in str(m.extra[1]), "its right-click menu: back by the game's flags")
ex('NS.MOVE_MENUS.WatchXWSGFlags.extra[2](); tick(0.3)')
check(ev('NS.db.bgFlagsPoint == nil') and pt() == "TOPLEFT BOTTOMLEFT 969 1055", "…picked: by the game's flags again (%s)" % pt())
ex('SlashCmdList.WATCHX("bg check")')
check("beside the game's flags at the top (2 lines found)" in said(), "…/wx bg check says so (%s)" % said())
# moved in the old look (2.52.17 and before): by the game's flags once
ex('NS.db.bgFlagsPoint = { "TOP", "TOP", 0, -110 }; NS.db.bgFlagsByGame = nil; NS.BG.Refresh(); tick(0.3)')
check(ev('NS.db.bgFlagsPoint == nil') and pt() == "TOPLEFT BOTTOMLEFT 969 1055", "a place saved in the old look: by the game's flags now (%s)" % pt())

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.16"')[0]
check('"Flag carriers by the game\'s flags"' in news, "What's new under 2.52.17")
check('{ "Flag carriers: just the names",' in news.split('v = "2.52.17"')[0] and "/wx bg check" in news, "What's new under 2.52.18: just the names")
check("ns.BGCheck" in open(ROOT + "WatchX.lua", encoding="utf-8").read(), "/wx bg check")
check("right after the game's own flags" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("flags by the game's:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
