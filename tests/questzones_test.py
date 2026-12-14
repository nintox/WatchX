# The quest log by zone: at its top the quests you have of the most you can (the game's own count, shown always –
# else WatchX's own on the search row): "Quests: 3/25", orange with 3 places or fewer left, red when full; an area's
# task doesn't count. Each zone's header in the game's quest log says its quests, then the XP of those ready to
# hand in / of all of them – "2 quests · 450/1.7k" – green when one there is ready to hand in (a quest with nothing to
# do counts as ready); at max level (no XP) just the quests. Every zone shut as you log in (from the bottom), a new one
# as it comes – one you opened stays open; never in a fight (after it). Each off on its own.
import sys
from harness import load, errors, ROOT, ui_source

STUBS = r'''
function hooksecurefunc(a, b, c)
    local t, k, fn = a, b, c
    if type(a) == "string" then t, k, fn = _G, a, b end
    local orig = type(t) == "table" and t[k]
    if type(orig) ~= "function" then return end
    t[k] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
-- the log: Elwynn (a quest done, one not), Westfall (one with nothing to do: ready), …
LOG = {
    { isHeader = true, title = "Elwynn Forest" },
    { questID = 11 }, { questID = 12 },
    { isHeader = true, title = "Westfall" },
    { questID = 21 },
}
XP = { [11] = 450, [12] = 1200, [21] = 2700, [31] = 900 }
DONE = { [11] = true }
GOALS = { [11] = 1, [12] = 2, [21] = 0, [31] = 1 }
C_QuestLog = {
    GetNumQuestLogEntries = function() return #LOG end,
    GetInfo = function(i) local e = LOG[i]; if not e then return nil end
        return { isHeader = e.isHeader or false, title = e.title or ("Quest " .. tostring(e.questID)), questID = e.questID or 0,
                 isCollapsed = e.isCollapsed or false, isHidden = false, isTask = e.isTask or false } end,
    GetMaxNumQuestsCanAccept = function() return MAXQ end,
    IsComplete = function(id) return DONE[id] == true end,
    IsFailed = function() return false end,
    GetNumQuestObjectives = function(id) return GOALS[id] or 1 end,
}
function GetQuestLogRewardXP(id) return XP[id] or 0 end
SHUT = {}
function CollapseQuestHeader(i) SHUT[#SHUT + 1] = i; LOG[i].isCollapsed = true end
-- the quest log's list: a header button for each zone (the game's pool)
QuestScrollFrame = CreateFrame("Frame", "QuestScrollFrame", UIParent)
local active = {}
QuestScrollFrame.headerFramePool = { EnumerateActive = function() local i = 0 return function() i = i + 1 return active[i] end end }
function QuestLogQuests_Update()
    for i = #active, 1, -1 do active[i] = nil end
    for i, e in ipairs(LOG) do if e.isHeader then
        local b = HEADERS[i]
        if not b then
            b = CreateFrame("Button", nil, QuestScrollFrame)
            b.ButtonText = b:CreateFontString(); b.ButtonText:SetPoint("LEFT", b, "LEFT", 20, 0)
            b.CollapseButton = CreateFrame("Button", nil, b); b.CollapseButton:SetPoint("RIGHT", b, "RIGHT", -4, 0)
            HEADERS[i] = b
        end
        b.questLogIndex = i
        b.ButtonText:SetText(e.title)
        active[#active + 1] = b
    end end
end
HEADERS = {}
MAXQ = 25
-- the game's own count (hidden until the log is nearly full)
QuestLogCount = CreateFrame("Frame", "QuestLogCount", QuestScrollFrame); QuestLogCount.Text = QuestLogCount:CreateFontString(); QuestLogCount:Hide()
-- the search box on the list's top row; who to take a quest to (the game's words for one that's done)
QuestScrollFrame.SearchBox = CreateFrame("EditBox", nil, QuestScrollFrame)
QuestScrollFrame.SearchBox:SetPoint("TOPLEFT", QuestScrollFrame, "TOPLEFT", 4, -4)
WHERE = { [11] = "Return to Marshal McBride in Northshire.", [21] = "Report to Gryan Stoutmantle at Sentinel Hill." }
function GetQuestLogCompletionText(i) local e = LOG[i] return e and WHERE[e.questID] end
SHOWN = nil; function QuestMapFrame_ShowQuestDetails(id) SHOWN = id end
C_SuperTrack = { SetSuperTrackedQuestID = function(id) TRACKED = id end }
function GetQuestLink(id) return "|cffffff00|Hquest:" .. id .. ":10|h[Quest " .. id .. "]|h|r" end
function ChatEdit_InsertLink(l) INSERTED = l return true end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

def shut(i): return ev('LOG[%d].isCollapsed == true' % i)
def tag(i): return ev('HEADERS[%d] and HEADERS[%d].wxZone and HEADERS[%d].wxZone:IsShown() and HEADERS[%d].wxZone:GetText()' % (i, i, i, i))

# 1) logged in: every zone shut, from the bottom up
check(shut(1) and shut(4), "logged in: every zone shut")
check(list(ev('SHUT').values()) == [4, 1], "…from the bottom up (the ones above keep their place)")

# 2) the quest log shown: each zone's line
ex('QuestLogQuests_Update()')
print("    Elwynn: %r · Westfall: %r" % (tag(1), tag(4)))
check(tag(1) == "|cff40ff402 quests  ·  450/1.7k|r", "Elwynn: 2 quests, 450 of 1.7k XP ready – green (one done)")
check(tag(4) == "|cff40ff401 quest  ·  2.7k/2.7k|r", "Westfall: a quest with nothing to do counts as ready – green")
DONE_NONE = 'GOALS[21] = 1; QuestLogQuests_Update()'
ex(DONE_NONE)
check(tag(4) == "|cffc8c8c81 quest  ·  0/2.7k|r", "…none ready: grey, 0 of 2.7k")
p = ev('{ HEADERS[1].wxZone:GetPoint(1) }')
check(p[1] == "RIGHT" and ev('select(2, HEADERS[1].wxZone:GetPoint(1)) == HEADERS[1].CollapseButton'), "the line left of the game's +/-")
ex('HEADERS[4].CollapseButton:ClearAllPoints(); HEADERS[4].CollapseButton:SetPoint("LEFT", HEADERS[4], "LEFT", 2, 0); HEADERS[4].wxZone.by = nil; QuestLogQuests_Update()')
check(ev('select(2, HEADERS[4].wxZone:GetPoint(1)) == HEADERS[4]'), "…a +/- on the left (another look): the line by the right edge")
check(ev('(function() for i = 1, HEADERS[1].ButtonText:GetNumPoints() do local p, r = HEADERS[1].ButtonText:GetPoint(i) if p == "RIGHT" and r == HEADERS[1].wxZone then return true end end end)()'),
      "…the zone's name ends where the line starts")

# 2b) the quests in all, of the most: in the game's own count, shown
check(ev('QuestLogCount:IsShown()') and ev('QuestLogCount.Text:GetText()') == "Quests: |cffffffff3|r/25", "the top: Quests: 3/25 – in the game's own count, shown")
ex('table.insert(LOG, 3, { questID = 13, isTask = true }); QuestLogQuests_Update()')
check(ev('QuestLogCount.Text:GetText()') == "Quests: |cffffffff3|r/25", "…an area's task doesn't take a place")
ex('table.remove(LOG, 3); MAXQ = 6; QuestLogQuests_Update()')
check(ev('QuestLogCount.Text:GetText()') == "Quests: |cffffa5003|r/6", "…3 places left: orange")
ex('MAXQ = 3; QuestLogQuests_Update()')
check(ev('QuestLogCount.Text:GetText()') == "Quests: |cffff40403|r/3", "…full: red")
ex('MAXQ = 25; SAVEDCOUNT = QuestLogCount; QuestLogCount = nil; QuestLogQuests_Update()')
check(ev('(function() for _, f in ipairs(FRAMES) do if f.__parent == QuestScrollFrame and f.__kind == "FontString" and f:IsShown() and f:GetText() == "Quests: |cffffffff3|r/25" then return true end end end)()'),
      "no count in the game: WatchX's own, at the top of the list")
ex('QuestLogCount = SAVEDCOUNT; QuestLogQuests_Update()')

# 3) you open a zone: it stays open as the log changes
ex('LOG[1].isCollapsed = false; SHUT = {}; fire("QUEST_LOG_UPDATE"); tick(1, 0.1)')
check(not shut(1) and len(ev('SHUT')) == 0, "a zone you opened: stays open as the log changes")

# 4) a new zone: shut as it comes; the open one left open
ex('table.insert(LOG, { isHeader = true, title = "Redridge Mountains" }); table.insert(LOG, { questID = 31 }); fire("QUEST_LOG_UPDATE"); tick(1, 0.1)')
check(shut(6) and not shut(1), "a new zone: shut as it comes – the one you opened left open")

# 5) in a fight: not then – after it
ex('COMBAT = true; table.insert(LOG, { isHeader = true, title = "Duskwood" }); table.insert(LOG, { questID = 41 }); fire("QUEST_LOG_UPDATE"); tick(1, 0.1)')
check(not shut(8), "in a fight: a new zone left as it is")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(1, 0.1)')
check(shut(8), "…shut after the fight")

# 6) a /reload: as they were (nothing shut)
ex('LOG[4].isCollapsed = false; SHUT = {}; fire("PLAYER_ENTERING_WORLD", false, true); tick(1, 0.1)')
check(not shut(4) and len(ev('SHUT')) == 0, "a /reload: the zones as they were")

# 7) at max level (no XP): just the quests
ex('XP = {}; QuestLogQuests_Update()')
check(tag(1) == "|cff40ff402 quests|r", "no XP (max level): just the quests")

# 7b) ready to hand in: a gold ? in the search box – pressed, only those, by zone, who to take each to
ex('XP = { [11] = 450, [12] = 1200, [21] = 2700, [31] = 900 }; GOALS[21] = 0; QuestLogQuests_Update()')
check(ev('WatchXQuestReadyButton ~= nil and WatchXQuestReadyButton:IsShown()'), "the quest log: a ? for the ones ready to hand in")
check(ev('WatchXQuestTools:GetParent() == QuestScrollFrame.SearchBox and WatchXQuestReadyButton:GetParent() == WatchXQuestTools'
         ' and WatchXQuestReadyButton:GetFrameLevel() > QuestScrollFrame.SearchBox:GetFrameLevel()'),
      "…in the search box's right end, drawn over it (never under the box)")
ex('QuestScrollFrame.SearchBox:SetFrameLevel(40); QuestLogQuests_Update()')
check(ev('WatchXQuestReadyButton:GetFrameLevel() > 40 and WatchXQuestCollapse:GetFrameLevel() > 40'), "…the box raised later (the game, another addon): the buttons over it again")
# the ? gold when one is ready, grey when none; the collapse and expand buttons left to right: ?, -, +
check(abs(ev('(select(1, WatchXQuestReadyButton.q:GetTextColor()))') - ev('NS.C.accent[1]')) < 0.01, "…gold: one is ready to hand in")
PT = '(function(b) local p, rel, rp, x = b:GetPoint(1) return table.concat({ p, rel == WatchXQuestTools and "tools" or "?", rp, x }, " ") end)'
check(ev(PT + '(WatchXQuestExpand)') == "RIGHT tools RIGHT 0" and ev(PT + '(WatchXQuestCollapse)') == "RIGHT tools RIGHT -20"
      and ev(PT + '(WatchXQuestReadyButton)') == "RIGHT tools RIGHT -40", "the ?, collapse all and expand all in a row, expand at the right end (%s, %s, %s)"
      % (ev(PT + '(WatchXQuestReadyButton)'), ev(PT + '(WatchXQuestCollapse)'), ev(PT + '(WatchXQuestExpand)')))
check(ev('(select(2, QuestScrollFrame.SearchBox:GetTextInsets()))') >= 58, "…what you type stops left of them (%s)" % ev('(select(2, QuestScrollFrame.SearchBox:GetTextInsets()))'))
check('"Quest log: the gold ? on top again"' in ui_source(), "the ? on top: in What's new")
check(not ev('WatchXQuestReady ~= nil and WatchXQuestReady:IsShown()'), "…not pressed: the game's list as always")
ex('WatchXQuestReadyButton:GetScript("OnClick")(WatchXQuestReadyButton)')
check(ev('WatchXQuestReady:IsShown()') and ev('NS.db.questReadyOnly') is True, "…pressed: WatchX's list over the game's (kept)")
ex('WatchXQuestReady.list:SetHeight(400); NS.QuestZones.ReadyPaint()')
def rrows():
    out = []
    for i in range(1, 12):
        if ev('WatchXQuestReady.rows[%d] ~= nil and WatchXQuestReady.rows[%d]:IsShown()' % (i, i)):
            out.append((str(ev('WatchXQuestReady.rows[%d].name:GetText()' % i)), str(ev('WatchXQuestReady.rows[%d].sub:GetText()' % i))))
    return out
rr = rrows()
names = [n for n, _ in rr]
check(len(rr) == 4 and "Elwynn Forest" in names[0] and "Quest 11" in names[1] and "Westfall" in names[2] and "Quest 21" in names[3],
      "…only the ready ones, under their zones (%s)" % names)
check(not any("Quest 12" in n for n in names), "…one not done yet: not there")
check(rr[1][1] == "Return to Marshal McBride in Northshire." and "Gryan" in rr[3][1], "…who to take each to")
ex('WatchXQuestReady.list:SetHeight(60); NS.QuestZones.ReadyPaint()')
check(len(rrows()) == 2 and "2 more" in str(ev('WatchXQuestReady.more:GetText()')), "…more than fits: the wheel for the rest (%s)" % ev('WatchXQuestReady.more:GetText()'))
ex('WatchXQuestReady:GetScript("OnMouseWheel")(WatchXQuestReady, -1)')
check("Westfall" in rrows()[0][0], "…the wheel: on down")
ex('WatchXQuestReady:GetScript("OnMouseWheel")(WatchXQuestReady, 1); WatchXQuestReady.list:SetHeight(400); NS.QuestZones.ReadyPaint()')
check("1 ready" in str(ev('WatchXQuestReady.rows[1].right:GetText()')) and "450" in str(ev('WatchXQuestReady.rows[1].right:GetText()')), "…each zone: how many ready, their XP")
ex('local r = WatchXQuestReady.rows[2]; r:GetScript("OnClick")(r)')
check(ev('SHOWN') == 11 and ev('TRACKED') == 11, "click one: its page in the log, tracked (the map shows where)")
# in a fight: tracked now, its page (which turns the map – blocked from an addon then) after the fight
ex('SHOWN, TRACKED = nil, nil; COMBAT = true; local r = WatchXQuestReady.rows[2]; r:GetScript("OnClick")(r)')
check(ev('TRACKED') == 11 and ev('SHOWN') is None, "clicked in a fight: tracked, the map not turned (%s)" % ev('SHOWN'))
ex('WorldMapFrame = WorldMapFrame or CreateFrame("Frame", "WorldMapFrame"); WorldMapFrame:Show(); COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.5, 0.1)')
check(ev('SHOWN') == 11, "…the fight over, the map still open: its page")
ex('IsShiftKeyDown = function() return true end; local r = WatchXQuestReady.rows[2]; r:GetScript("OnClick")(r); IsShiftKeyDown = function() return false end')
check("Hquest:11" in str(ev('INSERTED')), "…shift-click: its link")
ex('QuestScrollFrame.SearchBox:SetText("gryan"); QuestScrollFrame.SearchBox:GetScript("OnTextChanged")(QuestScrollFrame.SearchBox, true)')
names = [n for n, _ in rrows()]
check(len(names) == 2 and "Westfall" in names[0] and "Quest 21" in names[1], "the search box narrows it – by who to take it to too (%s)" % names)
ex('QuestScrollFrame.SearchBox:SetText(""); QuestScrollFrame.SearchBox:GetScript("OnTextChanged")(QuestScrollFrame.SearchBox, true)')
ex('DONE[11] = nil; fire("QUEST_LOG_UPDATE"); tick(1, 0.1)')
names = [n for n, _ in rrows()]
check(len(names) == 2 and "Westfall" in names[0], "the log's news: the list again (one no longer ready gone) (%s)" % names)
ex('GOALS[21] = 1; fire("QUEST_LOG_UPDATE"); tick(1, 0.1)')
check(len(rrows()) == 0 and ev('WatchXQuestReady.none:IsShown()') and "Nothing ready" in str(ev('WatchXQuestReady.none:GetText()')), "…none ready: said so")
ex('WatchXQuestReadyButton:GetScript("OnClick")(WatchXQuestReadyButton)')
check(not ev('WatchXQuestReady:IsShown()') and ev('NS.db.questReadyOnly') is None, "the ? again: all your quests")
ex('WatchXQuestReadyButton:GetScript("OnClick")(WatchXQuestReadyButton); NS.QuestZones.SetReady(false)')
check(not ev('WatchXQuestReadyButton:IsShown()') and not ev('WatchXQuestReady:IsShown()'), "off (Settings): no ?, the game's list")
ex('NS.QuestZones.SetReady(true); NS.QuestZones.SetOnly(false); DONE[11] = true')
ui = ui_source()
check('Tick("Quest log: ready to hand in"' in ui and 'check("Quest log: ready to hand in"' in ui and '"Quest log: only the ones ready to hand in"' in ui,
      "a tick in the setup guide, a switch in Settings, a line in What's new")
check("only the ones ready to hand in" in open(ROOT + "README.md", encoding="utf-8").read(), "…and in the README")

# 8) off: the lines gone; zones not shut
ex('NS.QuestZones.Set(false); QuestLogQuests_Update()')
check(not tag(1) and not tag(4), "XP by zone off: the lines gone")
ex('QuestLogCount:Hide(); QuestLogQuests_Update()')
check(not ev('QuestLogCount:IsShown()'), "…the game's count left as the game has it")
ex('NS.QuestZones.SetShut(false); table.insert(LOG, { isHeader = true, title = "Wetlands" }); table.insert(LOG, { questID = 51 }); fire("QUEST_LOG_UPDATE"); tick(1, 0.1)')
check(not shut(10), "zones shut off: a new zone left open")
ex(r'''NINFO, INSHUT = 0, false
local gi, sh = C_QuestLog.GetInfo, NS.QuestZones.Shut
C_QuestLog.GetInfo = function(i) if INSHUT then NINFO = NINFO + 1 end return gi(i) end
NS.QuestZones.Shut = function(...) INSHUT = true; local r = sh(...); INSHUT = false; return r end
for i = 1, 5 do fire("QUEST_LOG_UPDATE"); tick(0.5, 0.1) end
C_QuestLog.GetInfo, NS.QuestZones.Shut = gi, sh''')
check(ev('NINFO') == 0, "…the quest log changing: not gone through for it (%s looks)" % ev('NINFO'))
ex('NS.QuestZones.SetShut(true)')
check(shut(1) and shut(4) and shut(10), "…on again: every zone shut at once")

# collapse all, expand all: every zone, from the bottom; in a fight, after it; off in the settings: no buttons
ex("""OPENED = {}
function ExpandQuestHeader(i) OPENED[#OPENED + 1] = i; LOG[i].isCollapsed = false end
for _, e in ipairs(LOG) do if e.isHeader then e.isCollapsed = false end end
SHUT = {}; QuestLogQuests_Update()
WatchXQuestCollapse:GetScript("OnClick")(WatchXQuestCollapse)""")
heads = [i for i in range(1, int(ev('#LOG')) + 1) if ev('LOG[%d].isHeader' % i)]
check(all(shut(i) for i in heads) and list(ev('SHUT').values()) == sorted(heads, reverse=True), "collapse all: every zone, from the bottom (%s)" % list(ev('SHUT').values()))
ex('WatchXQuestExpand:GetScript("OnClick")(WatchXQuestExpand)')
check(not any(shut(i) for i in heads) and list(ev('OPENED').values()) == sorted(heads, reverse=True), "expand all: every zone open")
ex('CHATLINES = {}; COMBAT = true; InCombatLockdown = function() return COMBAT end; WatchXQuestCollapse:GetScript("OnClick")(WatchXQuestCollapse)')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check(not any(shut(i) for i in heads) and "collapse after the fight" in said, "in a fight: after it, and the chat says so (%s)" % said)
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(1, 0.1)')
check(all(shut(i) for i in heads), "…the fight over: collapsed")
ex('NS.QuestZones.SetFold(false)')
check(not ev('WatchXQuestCollapse:IsShown()') and not ev('WatchXQuestExpand:IsShown()'), "off in the settings: no collapse and expand buttons")
ex('NS.QuestZones.SetFold(true)')

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("quest zones:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
