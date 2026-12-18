# Warsong Gulch's flag carriers, only added to the game's own flags: each name right after the game's flag on its
# team's line at the top of the screen (the Alliance's on top), in class colour with their health, "(66.0%)". No box,
# no flag of our own, no words when nobody carries it, never moved (not in Unlock bars). The game's flags come up late:
# the names as soon as they show, nothing till then. A carrier the game's slots don't show is named from the
# battleground's message, and a click targets them by that name. /wx bg check says where they sit and why.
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
def said(): return str(ev('table.concat(PRINTS, " ")'))
ex('PRINTS = {}; SlashCmdList.WATCHX("bg check")')
check("only show in Warsong Gulch" in said(), "/wx bg check outside: only in Warsong Gulch (%s)" % said())
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; fire("PLAYER_ENTERING_WORLD"); tick(3.5)')
check(ev('WatchXWSGFlags:IsShown()'), "Warsong Gulch: the flag carriers")
check(not ev('NS.BG.flags.rows[1]:IsShown()') and not ev('NS.BG.flags.rows[2]:IsShown()'), "the game's flags not up yet: nothing of ours")
ex('PRINTS = {}; SlashCmdList.WATCHX("bg check")')
check("weren't found" in said(), "…/wx bg check says the game's flags weren't found (%s)" % said())
ex('UIWidgetTopCenterContainerFrame:Show(); tick(2.5)')
check(pt() == "TOPLEFT BOTTOMLEFT 969 1055", "not moved: right after the game's flags, from their top (%s)" % pt())
check(ev('NS.BG.flags.rows[1]:IsShown() and NS.BG.flags.rows[2]:IsShown()'), "…up: the rows there")
check(ev('NS.BG.flags.rows[1].icon == nil and NS.BG.flags.rows[1].tag == nil')
      and ev('(select(2, NS.BG.flags.rows[1].name:GetPoint(1))) == NS.BG.flags.rows[1]'), "…just the name (the game shows the flag)")
check(ev('WatchXWSGFlags.wxBox == nil and WatchXWSGFlags.wxBgA == nil'), "…no box of our own")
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
# both carried, the game keeping the enemy's side hidden (seen in game: only your carrier's name came): the other
# side from the slot it does tell; alone, their team on the scoreboard
ex('''OLDSIDE = { UnitIsEnemy, UnitIsFriend, UnitCanAttack, UnitFactionGroup }
UnitIsEnemy = function(a, u) if SLOTS[u] and SLOTS[u].hidden then return nil end return OLDSIDE[1](a, u) end
UnitIsFriend = function(a, u) if SLOTS[u] and SLOTS[u].hidden then return nil end return OLDSIDE[2](a, u) end
UnitCanAttack = function(a, u) if SLOTS[u] and SLOTS[u].hidden then return nil end return OLDSIDE[3](a, u) end
UnitFactionGroup = function(u) if SLOTS[u] and SLOTS[u].hidden then return nil end return OLDSIDE[4](u) end
SLOTS.arena1 = { name = "Trauma", realm = "Loop", enemy = false, hp = 98 }
SLOTS.arena2 = { name = "Nay", realm = "Ro", enemy = true, hidden = true, hp = 60 }
tick(0.3)''')
check(ev('NS.BG.flags.rows[1].name:GetText()') == "Nay Ro" and ev('NS.BG.flags.rows[2].name:GetText()') == "Trauma Loop",
      "both carried, the enemy's side hidden: theirs from the other slot (%s / %s)" % (ev('NS.BG.flags.rows[1].name:GetText()'), ev('NS.BG.flags.rows[2].name:GetText()')))
ex('SLOTS.arena1 = nil; NS.score.rows = { { key = "Nay-Ro", name = "Nay Ro", fac = 1 } }; tick(0.3)')
check(ev('NS.BG.flags.rows[1].name:GetText()') == "Nay Ro", "…alone: their team on the scoreboard (%s)" % ev('NS.BG.flags.rows[1].name:GetText()'))
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("bg check")')
slots = " ".join(str(ev('PRINTS[%d]' % i)) for i in range(1, int(ev('#PRINTS')) + 1))
check("arena1 is empty, arena2 has Nay Ro (an enemy)" in slots and "the Horde flag" in slots, "/wx bg check: the game's carrier slots (%s)" % slots)
ex('SLOTS.arena2 = nil; NS.score.rows = {}; UnitIsEnemy, UnitIsFriend, UnitCanAttack, UnitFactionGroup = OLDSIDE[1], OLDSIDE[2], OLDSIDE[3], OLDSIDE[4]; tick(0.3)')
# no slot shows the carrier: the message names them, a click targets by name
ex('NS.BG.OnMessage("The Horde Flag was picked up by Vexmora Ashgrave!"); tick(0.3)')
name = ev('NS.BG.flags.rows[1].name:GetText()')
mac = str(ev('NS.BG.flags.rows[1]:GetAttribute("macrotext1")'))
check(name == "Vexmora Ashgrave", "no slot shows them: the name from the battleground's message (%s)" % name)
check("@arena1,harm,exists" in mac and "/targetexact [noexists] Vexmora Ashgrave" in mac and mac.startswith("/cleartarget"),
      "…a click: the game's slot, else them by name (%s)" % mac.replace("\n", " | "))
# a /reload in the game: the message that named them doesn't come again, so the flags' state is kept (seen in game:
# the enemy carrier's name gone till the next pickup). Only in the same game: the time it has run fits the clock
ex('''RUN, TNOW = 300, 1000000; GetBattlefieldInstanceRunTime = function() return RUN * 1000 end; OLDTIME = time; time = function() return TNOW end
NS.BG.OnMessage("The Horde Flag was picked up by Vexmora Ashgrave!")
NS.BG.ResetFlags(nil); RUN, TNOW = 320, 1000020; fire("PLAYER_ENTERING_WORLD"); tick(0.3)''')
check(ev('NS.BG.flags.rows[1].name:GetText()') == "Vexmora Ashgrave", "a /reload in the same game: the carrier's name back (%s)" % ev('NS.BG.flags.rows[1].name:GetText()'))
ex('NS.BG.ResetFlags(nil); RUN, TNOW = 30, 1000500; fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
check(ev('NS.BG.flags.rows[1].name:GetText()') == "", "another game: the old carrier not brought back (%s)" % ev('NS.BG.flags.rows[1].name:GetText()'))
ex('time = OLDTIME; GetBattlefieldInstanceRunTime = nil; NS.BG.OnMessage("The Horde Flag was picked up by Vexmora Ashgrave!"); tick(0.3)')
ex('NS.BG.OnMessage("The Horde flag was dropped by Vexmora Ashgrave!"); tick(0.3)')
mac = str(ev('NS.BG.flags.rows[1]:GetAttribute("macrotext1")'))
check(ev('NS.BG.flags.rows[1].name:GetText()') == "" and "Vexmora" not in mac, "dropped: no words, the click back to the slot only")
# Unlock: not there to move, nothing to drag, still on the game's flags
ex('NS.StartMove(); tick(0.3)')
check(pt() == "TOPLEFT BOTTOMLEFT 969 1055" and ev('WatchXWSGFlags:GetScript("OnDragStart") == nil'), "Unlock bars: nothing to drag, still on the game's flags (%s)" % pt())
ex('NS.StopMove(); tick(0.3)')
check("WatchXWSGFlags" not in open(ROOT + "UI.lua", encoding="utf-8").read(), "not in Unlock: no snap, no right-click menu")
ex('PRINTS = {}; SlashCmdList.WATCHX("bg check")')
check("right after the game's flags at the top (2 lines found)" in said(), "/wx bg check says so (%s)" % said())
# Forever has Warsong Gulch's flags in the game's frame under the minimap (seen in game: the names never came). The
# lines there with the score on them ("1/3"): the names right after those, not by a timer at the top
ex(r"""
UIWidgetBelowMinimapContainerFrame = CreateFrame("Frame", "UIWidgetBelowMinimapContainerFrame", UIParent)
local M = UIWidgetBelowMinimapContainerFrame
local function line(parent, top, right, txt)
  local c = CreateFrame("Frame", nil, parent); c.GetTop = function() return top end; c.GetBottom = function() return top - 25 end; c.GetRight = function() return right end
  local t = c:CreateFontString(nil, "OVERLAY"); t:SetText(txt); c.GetRegions = function() return t end
  return c
end
local m1, m2 = line(M, 1000, 1700, "1/3"), line(M, 972, 1702, "0/3")
M.GetChildren = function() return m1, m2 end
OLDKIDS = UIWidgetTopCenterContainerFrame.GetChildren
local timer = line(UIWidgetTopCenterContainerFrame, 1060, 1000, "12:01")
UIWidgetTopCenterContainerFrame.GetChildren = function() return timer end
""")
ex('tick(2.5)')
check(pt() == "TOPLEFT BOTTOMLEFT 1706 1000", "the game's flags under the minimap: the names right after them (%s)" % pt())
check(ev('NS.BG.flags.rows[1]:IsShown() and NS.BG.flags.rows[2]:IsShown()'), "…the rows there")
ex('PRINTS = {}; SlashCmdList.WATCHX("bg check")')
check("right after the game's flags under the minimap (2 lines found)" in said(), "/wx bg check says so (%s)" % said())
# the game's flag on a line (32 wide, just right of the score) is outside the line's width: the names after it, not
# over it (seen in game). One laid out (its right told), one not yet (its width)
ex(r"""
local m1, m2 = UIWidgetBelowMinimapContainerFrame:GetChildren()
m1.DynamicIconButton = CreateFrame("Frame", nil, m1); m1.DynamicIconButton.GetRight = function() return 1732 end
m2.DynamicIconButton = CreateFrame("Frame", nil, m2); m2.DynamicIconButton.GetRight = function() return nil end
m2.DynamicIconButton.GetWidth = function() return 32 end
""")
ex('tick(2.5)')
check(pt() == "TOPLEFT BOTTOMLEFT 1738 1000", "the game's flag on its line: the names after it, not over it (%s)" % pt())
ex('local m1, m2 = UIWidgetBelowMinimapContainerFrame:GetChildren(); m1.DynamicIconButton, m2.DynamicIconButton = nil, nil')
ex('UIWidgetBelowMinimapContainerFrame:Hide(); UIWidgetTopCenterContainerFrame.GetChildren = OLDKIDS; tick(2.5)')
check(pt() == "TOPLEFT BOTTOMLEFT 969 1055", "back at the top when the game has them there (%s)" % pt())
# the game's flags gone (left the game): nothing of ours either
ex('UIWidgetTopCenterContainerFrame:Hide(); tick(2.5)')
check(not ev('NS.BG.flags.rows[1]:IsShown()'), "the game's flags gone: the names gone too")
# out of Warsong Gulch, a test: nothing (it's only added to the game's own flags)
ex('UIWidgetTopCenterContainerFrame:Show(); INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3); SlashCmdList.WATCHX("bg"); tick(0.3)')
check(not ev('WatchXWSGFlags:IsShown()'), "/wx bg out of Warsong Gulch: no flag carriers of our own")
ex('tick(31)')

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.16"')[0]
check('"Flag carriers by the game\'s flags"' in news, "What's new under 2.52.17")
check('{ "Flag carriers: just the names",' in news.split('v = "2.52.17"')[0] and "/wx bg check" in news and "nothing to move" in news, "What's new under 2.52.18: just the names")
check("ns.BGCheck" in open(ROOT + "WatchX.lua", encoding="utf-8").read(), "/wx bg check")
check("right after the game's own flags" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("flags by the game's:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
