# Quest log: untrack all – a button in the search box beside the ?, collapse and expand: a click takes every quest
# off the tracker (never in a fight: after it), a right-click turns the game's automatic tracking off or on. Its own
# switch in Settings > XP boosts and the setup guide; in What's new and the README.
import sys
from harness import load, errors, ui_source, ROOT

STUBS = r'''
LOG = {
    { isHeader = true, title = "Elwynn Forest" },
    { questID = 11 }, { questID = 12 },
    { isHeader = true, title = "Westfall" },
    { questID = 21 },
}
WATCHED = { [11] = 0, [21] = 0 }
C_QuestLog = {
    GetNumQuestLogEntries = function() return #LOG end,
    GetInfo = function(i) local e = LOG[i]; if not e then return nil end
        return { isHeader = e.isHeader or false, title = e.title or ("Quest " .. tostring(e.questID)), questID = e.questID or 0,
                 isCollapsed = false, isHidden = false } end,
    GetMaxNumQuestsCanAccept = function() return 25 end,
    IsComplete = function() return false end, IsFailed = function() return false end,
    GetNumQuestObjectives = function() return 1 end,
    GetQuestWatchType = function(id) return WATCHED[id] end,
    RemoveQuestWatch = function(id) WATCHED[id] = nil end,
}
CVARS = { autoQuestWatch = "1" }
C_CVar = C_CVar or {}
C_CVar.GetCVar = function(k) return CVARS[k] end
C_CVar.SetCVar = function(k, v) CVARS[k] = v end
QuestScrollFrame = CreateFrame("Frame", "QuestScrollFrame", UIParent)
QuestScrollFrame.headerFramePool = { EnumerateActive = function() return function() return nil end end }
function QuestLogQuests_Update() end
QuestScrollFrame.SearchBox = CreateFrame("EditBox", nil, QuestScrollFrame)
QuestScrollFrame.SearchBox:SetPoint("TOPLEFT", QuestScrollFrame, "TOPLEFT", 4, -4)
COMBAT = false
function InCombatLockdown() return COMBAT end
SAID = {}
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('local p = NS.Print; NS.Print = function(t, ...) SAID[#SAID + 1] = t; return p(t, ...) end')
ex('NS.QuestZones.ReadyShow()')
check(ev('WatchXQuestUntrack ~= nil and WatchXQuestUntrack:IsShown()'), "the quest log: an untrack all button")
check(ev('WatchXQuestUntrack:GetParent() == WatchXQuestTools and WatchXQuestTools:GetParent() == QuestScrollFrame.SearchBox'),
      "…in the search box, with the ?, collapse and expand")
PT = '(function(b) local p, rel, rp, x = b:GetPoint(1) return table.concat({ p, rel == WatchXQuestTools and "tools" or "?", rp, x }, " ") end)'
check(ev(PT + '(WatchXQuestExpand)') == "RIGHT tools RIGHT 0" and ev(PT + '(WatchXQuestUntrack)') == "RIGHT tools RIGHT -60",
      "…left of the ? (the others keep their place): %s" % ev(PT + '(WatchXQuestUntrack)'))
check(ev('(select(2, QuestScrollFrame.SearchBox:GetTextInsets()))') >= 78, "…what you type stops left of all four")
# a click: every quest off the tracker
ex('WatchXQuestUntrack:GetScript("OnClick")(WatchXQuestUntrack, "LeftButton")')
check(ev('next(WATCHED) == nil'), "a click: every quest off the tracker")
check(ev('SAID[#SAID]') == "2 quests are untracked.", "…and it says how many (%s)" % ev('SAID[#SAID]'))
ex('WatchXQuestUntrack:GetScript("OnClick")(WatchXQuestUntrack, "LeftButton")')
check(ev('SAID[#SAID]') == "No quests were tracked.", "…none tracked: says so")
# in a fight: after it
ex('WATCHED = { [12] = 0 }; COMBAT = true; WatchXQuestUntrack:GetScript("OnClick")(WatchXQuestUntrack, "LeftButton")')
check(ev('WATCHED[12] == 0') and "after the fight" in ev('SAID[#SAID]'), "in a fight: not yet, it says after the fight")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('next(WATCHED) == nil') and ev('SAID[#SAID]') == "1 quest is untracked.", "…the fight over: done")
# right-click: the game's automatic tracking off, then on
ex('WatchXQuestUntrack:GetScript("OnClick")(WatchXQuestUntrack, "RightButton")')
check(ev('CVARS.autoQuestWatch') == "0" and "off" in ev('SAID[#SAID]'), "a right-click: automatic tracking off")
check(ev('WATCHED[11] == nil'), "…nothing untracked by it")
ex('WatchXQuestUntrack:GetScript("OnClick")(WatchXQuestUntrack, "RightButton")')
check(ev('CVARS.autoQuestWatch') == "1" and "on" in ev('SAID[#SAID]'), "…again: on")
ex('TIPL = {}; GameTooltip.SetText = function(_, t) TIPL = { t } end; GameTooltip.AddLine = function(_, t) TIPL[#TIPL + 1] = t end')
ex('WatchXQuestUntrack:GetScript("OnEnter")(WatchXQuestUntrack)')
tip = ev('table.concat(TIPL, " / ")')
check(tip == "Untrack all / Click to take every quest off your tracker / Right-click to turn automatic tracking off / Automatic tracking is on",
      "its tooltip: what a click and a right-click do (%s)" % tip)
# its switch
ex('NS.QuestZones.SetUntrack(false)')
check(not ev('WatchXQuestUntrack:IsShown()') and ev(PT + '(WatchXQuestReadyButton)') == "RIGHT tools RIGHT -40", "switched off: gone, the rest as before")
ex('NS.QuestZones.SetUntrack(true)')
check(ev('WatchXQuestUntrack:IsShown()'), "…on again: back")
src = ui_source()
check('"Quest log: untrack all"' in src and 'questUntrack' in open(ROOT + "/SetupGuide.lua", encoding="utf-8").read(),
      "in What's new, the settings and the setup guide")
check("takes every quest off your tracker" in open(ROOT + "/README.md", encoding="utf-8").read(), "in the README")
check(__import__("os").path.exists(ROOT + "/Media/UI/i_eyeoff.tga"), "its icon is there")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("quest untrack:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
