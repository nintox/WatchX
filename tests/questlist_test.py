# Quests on screen: the quests you track in a panel of their own, each with what's left to do, and the item a quest
# gives you as a button beside it (the game's guarded kind: a click uses it, in a fight too). A quest with an item is
# on it untracked too. A usable quest item in your bags goes to the quest that names it; one no quest names, to a row
# of its own at the top. In a fight only the words change; a new quest waits for its end. Click a name: its page;
# right-click: off your tracker. Moves with Unlock bars. Off until ticked (Settings > XP boosts), in the setup guide,
# What's new and the README.
import sys
from harness import load, errors, ui_source, ROOT

STUBS = r'''
LOG = {
    { isHeader = true, title = "Elwynn Forest" },
    { questID = 11, title = "Candles", level = 10 },
    { questID = 12, title = "Burn the Nest", level = 11 },
    { questID = 13, title = "Holy Flame", level = 12 },
    { isHeader = true, title = "Westfall" },
    { questID = 14, title = "Report Back", level = 9 },
    { questID = 15, title = "Untracked", level = 12 },
}
WATCHED = { [11] = 0, [14] = 0 }
ONMAP = {}
-- where you are: out in the world, or inside (its kind, its name)
INST = { false, "none", nil }
function IsInInstance() return INST[1], INST[2] end
function GetInstanceInfo() return INST[3] end
DONE = { [14] = true }
OBJ = {
    [11] = { { text = "4/10 Kobold Candle", finished = false }, { text = "1/1 Map Piece", finished = true } },
    [12] = { { text = "0/1 Nest burned", finished = false } },
    [13] = { { text = "0/3 Spirits freed", finished = false } },
    [15] = { { text = "0/8 Wolf Meat", finished = false } },
}
TEXT = { [4] = { "Take the Torch of Holy Flame to the shrine.", "Free the spirits." } }   -- (by place in the log: 13 is 4th, a header first)
C_QuestLog = {
    GetNumQuestLogEntries = function() return #LOG end,
    GetInfo = function(i) local e = LOG[i]; if not e then return nil end
        return { isHeader = e.isHeader or false, title = e.title, questID = e.questID or 0, level = e.level, isHidden = false,
            isOnMap = ONMAP[e.questID or 0] == true } end,
    IsComplete = function(id) return DONE[id] == true end, IsFailed = function() return false end,
    GetNumQuestObjectives = function(id) return OBJ[id] and #OBJ[id] or 0 end,
    GetQuestObjectives = function(id) return OBJ[id] or {} end,
    GetQuestWatchType = function(id) return WATCHED[id] end,
    RemoveQuestWatch = function(id) WATCHED[id] = nil end,
}
-- the game's own item for quest 12
function GetQuestLogSpecialItemInfo(i) if LOG[i] and LOG[i].questID == 12 then return "|cffffffff|Hitem:5001::::|h[Nest Torch]|h|r", 5001, 1, false end end
function GetQuestLogQuestText(i) local t = TEXT[i] if t then return t[1], t[2] end return "", "" end
-- your bags: a torch the Holy Flame quest names, an orb no quest names, candles to collect (no Use:)
BAG = { [1] = 6001, [2] = 6002, [3] = 6003 }
ITEMS = { [6001] = { "Torch of Holy Flame", 12, true }, [6002] = { "Strange Orb", 12, true }, [6003] = { "Kobold Candle", 12, false },
          [5001] = { "Nest Torch", 12, true } }
C_Container.GetContainerItemInfo = function(b, s) if b == 0 and BAG[s] then return { itemID = BAG[s], iconFileID = "icon" .. BAG[s] } end end
C_Item.GetItemInfoInstant = function(id) local i = ITEMS[id] return id, nil, nil, nil, "icon" .. id, i and i[2] or 0 end
C_Item.GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end
C_Item.GetItemSpell = function(id) if ITEMS[id] and ITEMS[id][3] then return "Use", 1 end end
C_Item.GetItemCount = function(id) return id == 6002 and 3 or 1 end
function GetQuestDifficultyColor(l) return { r = 1, g = 1, b = 0 } end
QXP = { [11] = 850, [12] = 1200, [13] = 1450, [14] = 300 }
function GetQuestLogRewardXP(id) return QXP[id] or 0 end
OPENED = nil
function QuestMapFrame_OpenToQuestDetails(id) OPENED = id end
COMBAT = false
function InCombatLockdown() return COMBAT end
-- where you are (a map 1000 yards a side: its x east, its y south; the world's yards north and west), which way you face,
-- the quests' marks on it, the quest you follow
MAP, PX, PY, FACING = nil, 0.5, 0.5, 0
MARKS = { [11] = { 0.5, 0.4 }, [14] = { 0.7, 0.5 } }   -- (11: 100 yards north, 14: 200 yards east)
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetPlayerMapPosition = function(m) if m == MAP then return CreateVector2D(PX, PY) end end
C_Map.GetWorldPosFromMapPos = function(m, v) return 0, CreateVector2D((1 - v.y) * 1000, (1 - v.x) * 1000) end
C_QuestLog.GetQuestsOnMap = function(m) local t = {} for id, p in pairs(MARKS) do t[#t + 1] = { questID = id, x = p[1], y = p[2] } end return t end
function GetPlayerFacing() return FACING end
FOLLOW = 0
C_SuperTrack = { GetSuperTrackedQuestID = function() return FOLLOW end, SetSuperTrackedQuestID = function(id) FOLLOW = id end }
CTRL = false
function IsControlKeyDown() return CTRL end
-- dead: "dead" (on your body), "ghost" (released)
DEAD = nil
function UnitIsGhost() return DEAD == "ghost" end
function UnitIsDeadOrGhost() return DEAD ~= nil end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

def shown(): return bool(ev('WatchXQuestList ~= nil and WatchXQuestList:IsShown()'))
def rowq(): return ev('(function() local t = {} for _, k in ipairs(NS.QuestList.rows) do if k.q and k:IsShown() then t[#t + 1] = k.q.id end end '
                      'table.sort(t) return table.concat(t, ",") end)()')
def row(id): return 'select(2, (function() for _, k in ipairs(NS.QuestList.rows) do if k.q and k.q.id == %d and k:IsShown() then return true, k end end end)())' % id
# the order shown, top to bottom
def order(): return ev('(function() local t = {} for _, k in ipairs(NS.QuestList.rows) do if k.q and k:IsShown() then t[#t + 1] = k end end '
                       'table.sort(t, function(a, b) return a.top > b.top end) local o = {} for i, k in ipairs(t) do o[i] = k.q.id end return table.concat(o, ",") end)()')
# a right-click's menu: its rows; pick one by its words
ex('MENU = nil; NS.ShowMenu = function(anchor, title, items) MENU = { title = title, items = items } end')
def menu(): return ev('(function() if not MENU then return "" end local t = {} for _, it in ipairs(MENU.items) do if not it.head then t[#t + 1] = it[1] end end return table.concat(t, "|") end)()')
def pick(words): ex('for _, it in ipairs(MENU.items) do if not it.head and it[1]:find(%r, 1, true) then it[2]() end end; MENU = nil' % words)
def btn(item): return ev('(function() for i = 1, 9 do local b = _G["WatchXQuestItem" .. i] if b and b:IsShown() and b:GetAttribute("item") == "item:%d" then return b:GetName() end end end)()' % item)

ex('fire("PLAYER_ENTERING_WORLD"); tick(0.5, 0.1)')
check(not shown(), "off to begin with: no panel")
ex('NS.QuestList.Set(true); tick(0.5, 0.1)')
check(shown(), "ticked: the panel")
check(rowq() == "11,12,13,14", "the quests you track, and those with an item to use – not one with neither (%s)" % rowq())
check(ev(row(11) + '.title:GetText()') == "[10] Candles", "a quest's name, its level before it")
check(ev(row(11) + '.xp:GetText()') == "850 XP" and ev(row(12) + '.xp:GetText()') == "1.2k XP", "…its XP on the right")
check("Quests (4)" in ev('WatchXQuestList.head:GetText()') and "3.8k XP" in ev('WatchXQuestList.head:GetText()'),
      "its top: how many quests, and their XP in all (%s)" % ev('WatchXQuestList.head:GetText()'))
ex('C_QuestLog.GetMaxNumQuestsCanAccept = function() return 25 end; NS.QuestList.Refresh()')
check(ev('WatchXQuestList.head:GetText()').startswith("Quests 5/25"), "…the quests in your log, of the most you can have (%s)" % ev('WatchXQuestList.head:GetText()'))
ex('C_QuestLog.GetMaxNumQuestsCanAccept = function() return 5 end; NS.QuestList.Refresh()')
check("|cffff6060" + "5/5" in ev('WatchXQuestList.head:GetText()'), "…red when it's full")
ex('C_QuestLog.GetMaxNumQuestsCanAccept = nil; NS.QuestList.Refresh()')
check(ev(row(11) + '.lines[1]:GetText()') == "- 4/10 Kobold Candle" and ev('(%s.lines[2]:GetTextColor())' % row(11)) == 0.5,
      "…what's left to do under it, a part that's done grey")
check(ev(row(14) + '.lines[1]:GetText()') == "Ready to hand in" and ev('(select(2, %s.title:GetTextColor()))' % row(14)) == 0.9,
      "a quest that's done: green, Ready to hand in")
b12, b13, b6002 = btn(5001), btn(6001), btn(6002)
check(b12 is not None and ev('%s:GetAttribute("type")' % b12) == "item", "the game's item for a quest: a button to use it (%s)" % b12)
check(b13 is not None and ev('(select(5, %s:GetPoint(1)))' % b13) == ev('(select(5, %s:GetPoint(1)))' % row(13)),
      "…a usable quest item in your bags that the quest names: its button beside that quest")
check(b6002 is not None and ev('WatchXQuestList.loose:IsShown()'), "…one no quest names: in a row of its own, Quest items")
check(btn(6003) is None, "…a quest item with no Use: (one to collect): no button")
check(ev('%s.count:GetText()' % b6002) == "3", "…how many you carry on it")
ex('''COLLECT0 = NS.QuestList.Collect
NS.QuestList.Collect = function() local l, loose = COLLECT0(); local out = {} for _, q in ipairs(l) do if not q.item then out[#out+1] = q end end return out, loose end
NS.QuestList.Refresh()''')
check(ev('WatchXQuestList.loose:IsShown()') and ev('(select(4, %s:GetPoint(1)))' % row(11)) == ev('(select(4, WatchXQuestList.loose:GetPoint(1)))'),
      "…loose quest items only, no quest with one: the quests not pushed in for them (%s)" % ev('(select(4, %s:GetPoint(1)))' % row(11)))
ex('NS.QuestList.Collect = COLLECT0; NS.QuestList.Refresh()')
y12 = ev('(select(5, %s:GetPoint(1)))' % b12)
yr12 = ev('(select(5, %s:GetPoint(1)))' % row(12))
check(y12 == yr12, "…beside its quest, level with its name (%s, %s)" % (y12, yr12))

# in a fight: the words change; a new quest waits for its end
ex('COMBAT = true; OBJ[11][1].text = "5/10 Kobold Candle"; WATCHED[15] = 0; fire("QUEST_LOG_UPDATE"); tick(0.5, 0.1)')
check(ev(row(11) + '.lines[1]:GetText()') == "- 5/10 Kobold Candle", "a fight: what's left to do still counts")
check(rowq() == "11,12,13,14" and ev('NS.QuestList.later') is True, "…a quest tracked in it waits for the fight to end")
ex('''function btnOf(id) for _, b in ipairs(NS.QuestList.btns) do if b:IsShown() and b.item and b.item.id == id then return b end end end
C_Item.GetItemCount = function(id) return id == 6002 and 2 or 1 end; fire("BAG_UPDATE_DELAYED"); tick(0.5, 0.1)''')
check(ev('btnOf(6002) and btnOf(6002).count:GetText()') == "2", "…an item used up in it: its count still true (%s)" % ev('btnOf(6002) and btnOf(6002).count:GetText()'))
ex('''CD_AT = nil; GetQuestLogSpecialItemCooldown = function(i) CD_AT = i return 0, 0 end
C_QuestLog.GetLogIndexForQuestID = function(id) if id == 12 then return 9 end end; fire("BAG_UPDATE_COOLDOWN")''')
check(ev('CD_AT') == 9, "…the game's item: its cooldown from where its quest is in the log now (a quest above it gone: %s)" % ev('CD_AT'))
ex('C_QuestLog.GetLogIndexForQuestID = nil; GetQuestLogSpecialItemCooldown = nil; C_Item.GetItemCount = function(id) return id == 6002 and 3 or 1 end; fire("BAG_UPDATE_DELAYED")')
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.5, 0.1)')
check(rowq() == "11,12,13,14,15" and not ev('NS.QuestList.later'), "…and is on it after")
check(ev('btnOf(6002).count:GetText()') == "3", "…its count after the fight")
# a quest's text (to find a bag item's quest) fetched once, not at every look
ex('''TEXTS = 0; local gt = GetQuestLogQuestText
GetQuestLogQuestText = function(...) TEXTS = TEXTS + 1 return gt(...) end
NS.QuestList.Refresh(); TEXTS_ONE = TEXTS; NS.QuestList.Refresh(); NS.QuestList.Refresh(); GetQuestLogQuestText = gt''')
check(ev('TEXTS') == ev('TEXTS_ONE'), "a quest's text: fetched once, not at every look (%s, then %s)" % (ev('TEXTS_ONE'), ev('TEXTS')))

# click a name: the arrow to it (not its page); right-click: a menu – off your tracker one pick in it
ex('local r = %s; r:GetScript("OnClick")(r, "LeftButton")' % row(13))
check(ev('FOLLOW') == 13 and ev('OPENED') is None, "click a quest's name: the arrow to it, not its page")
ex('FOLLOW = 0')
ex('local r = %s; r:GetScript("OnClick")(r, "RightButton"); tick(0.5, 0.1)' % row(15))
m = menu()
check(ev('WATCHED[15]') == 0 and ev('MENU.title') == "Untracked", "right-click: still tracked – a menu, the quest's name over it")
check("Follow it with the arrow" in m and "Open it in the quest log" in m and "Link it in chat" in m and "Stop tracking it" in m,
      "…follow it, its page, its link, stop tracking it (%s)" % m)
pick("Stop tracking it"); ex('tick(0.5, 0.1)')
check(ev('WATCHED[15]') is None and rowq() == "11,12,13,14", "…Stop tracking it: off your tracker, and off the panel")
ex('COMBAT = true; local r = %s; r:GetScript("OnClick")(r, "RightButton")' % row(11)); pick("Stop tracking it"); ex('COMBAT = false')
check(ev('WATCHED[11]') == 0, "…not in a fight")
ex('local r = %s; r:GetScript("OnClick")(r, "RightButton")' % row(12)); pick("Open it in the quest log")
check(ev('OPENED') == 12, "…Open it in the quest log")
ex('OPENED = nil')

# handed in: off the panel at once, though the log lists it a moment more; taken again: back
ex('''REFRESHES = 0; ORIG_RF = NS.QuestList.Refresh
NS.QuestList.Refresh = function(...) REFRESHES = REFRESHES + 1 return ORIG_RF(...) end
fire("QUEST_TURNED_IN", 13, 1000, 0); fire("QUEST_REMOVED", 13)''')
check("13" not in rowq().split(","), "handed in: off the panel at once (%s)" % rowq())
check(ev('REFRESHES') == 1, "…once, though the game tells it twice (handed in, removed) (%s)" % ev('REFRESHES'))
ex('REFRESHES = 0; fire("QUEST_REMOVED", 999)')
check(ev('REFRESHES') == 0, "…a bonus objective left (not on the panel): not rebuilt at once, only soon")
ex('NS.QuestList.Refresh = ORIG_RF')
ex('tick(1.5, 0.1)')
check("13" not in rowq().split(","), "…not back while the log lags behind")
ex('fire("QUEST_ACCEPTED", 13); tick(0.5, 0.1)')
check("13" in rowq().split(","), "…taken again: back on it (%s)" % rowq())

# the button at its top: every quest in your log, by zone – the ones you don't track faded; right-click one: tracked
ex('local b = WatchXQuestList.all; b:GetScript("OnClick")(b, "LeftButton"); tick(0.5, 0.1)')
check(rowq() == "11,12,13,14,15" and ev('NS.db.questListAll') is True, "All: every quest in your log (%s)" % rowq())
zs = ev('(function() local t = {} for _, z in ipairs(NS.QuestList.zones) do if z:IsShown() then t[#t + 1] = z:GetText() end end return table.concat(t, ",") end)()')
check(zs == "Elwynn Forest,Westfall", "…by zone, each zone's name over its quests (%s)" % zs)
check(ev(row(15) + ':GetAlpha()') == 0.5 and ev(row(11) + ':GetAlpha()') == 1, "…the ones you don't track faded")
ex('C_QuestLog.AddQuestWatch = function(id) WATCHED[id] = 0 end; local r = %s; r:GetScript("OnClick")(r, "RightButton")' % row(15))
check("Track it" in menu() and "Stop tracking" not in menu(), "…right-click one you don't track: Track it in its menu")
pick("Track it"); ex('tick(0.5, 0.1)')
check(ev('WATCHED[15]') == 0 and ev(row(15) + ':GetAlpha()') == 1, "…tracked")
check(ev('WatchXQuestList.all:GetText()') == "Tracked", "…the button says Tracked, to go back (%s)" % ev('WatchXQuestList.all:GetText()'))
ex('local b = WatchXQuestList.all; b:GetScript("OnClick")(b, "LeftButton"); WATCHED[15] = nil; NS.QuestList.Refresh()')
check(rowq() == "11,12,13,14" and ev('NS.db.questListAll') is None and ev('WatchXQuestList.all:GetText()') == "All", "…again: only those you track, the button All")

# drag its top to move it, without Unlock bars – not in a fight
ex('NS.db.questListPoint = nil; local bar = WatchXQuestList.bar; bar:GetScript("OnDragStart")(bar); bar:GetScript("OnDragStop")(bar)')
check(ev('NS.db.questListPoint ~= nil'), "drag its top: moved, its place kept (no Unlock bars)")
ex('NS.db.questListPoint = nil; COMBAT = true; local bar = WatchXQuestList.bar; bar:GetScript("OnDragStart")(bar); bar:GetScript("OnDragStop")(bar); COMBAT = false')
check(ev('NS.db.questListPoint') is None, "…not in a fight (its item buttons are the game's guarded kind)")
# the lock beside the cog: shut, neither the panel nor its arrow moves; Unlock bars still moves them
L = 'WatchXQuestList.lock'
check(ev(L + '.icon:GetTexture()').endswith("Icons\\unlock") and not ev('NS.QuestList.Locked()'), "a lock at its top: open at first")
ex('local b = %s; b:GetScript("OnClick")(b, "LeftButton")' % L)
check(ev('NS.QuestList.Locked()') and ev('NS.db.questListLocked') is True and ev(L + '.icon:GetTexture()').endswith("Icons\\lock")
      and ev('(select(2, %s.icon:GetVertexColor()))' % L) == 0.82, "…a click: shut, gold")
ex('NS.db.questListPoint = nil; local bar = WatchXQuestList.bar; bar:GetScript("OnDragStart")(bar); bar:GetScript("OnDragStop")(bar)')
check(ev('NS.db.questListPoint') is None and not ev('WatchXQuestList.dragging'), "…locked: its top doesn't drag it")
ex('NS.QuestList.Arrow(); local a = WatchXQuestArrow; if a then a.dragging = nil; a:GetScript("OnDragStart")(a) end')
check(not ev('WatchXQuestArrow and WatchXQuestArrow.dragging'), "…nor its arrow")
ex('NS.QuestListMove(true); NS.db.questListPoint = nil; local bar = WatchXQuestList.bar; bar:GetScript("OnDragStart")(bar); bar:GetScript("OnDragStop")(bar)')
check(ev('NS.db.questListPoint ~= nil'), "…Unlock bars still moves it")
ex('NS.QuestListMove(false); local b = %s; b:GetScript("OnClick")(b, "LeftButton")' % L)
check(not ev('NS.QuestList.Locked()') and ev('NS.db.questListLocked') is None and ev(L + '.icon:GetTexture()').endswith("Icons\\unlock"), "…a click again: open")
import os
check(all(os.path.exists(ROOT + "Media/Icons/%s.tga" % n) for n in ("lock", "unlock")), "…its pictures in Media/Icons (Media/make_arrow.py)")
# its background: as solid as you like
ex('NS.QuestList.SetAlpha(0.4)')
check(ev('NS.db.questListAlpha') == 0.4 and ev('NS.QuestList.AlphaText()') == "40%" and abs((ev('WatchXQuestList.wxBgA') or 0) - 0.4) < 1e-9,
      "its background: 40%% solid (%s)" % ev('WatchXQuestList.wxBgA'))
ex('NS.QuestList.SetAlpha(-1)')
check(ev('NS.db.questListAlpha') == 0, "…not below 0%")
ex('NS.QuestList.SetAlpha(1)')

# the arrow: none in a dungeon (no place told); none while you follow none; to the one you follow, turning as you do
ex('tick(1.2, 0.05)')
check(ev('WatchXQuestArrow ~= nil and WatchXQuestArrow:IsShown()') and not ev('WatchXQuestArrow.body:IsShown()'),
      "the arrow: on with the panel – none drawn where the game tells no place (a dungeon)")
ex('MAP = 1429; tick(1.2, 0.05)')
check(ev('NS.QuestList.aim.id') is None and not ev('WatchXQuestArrow.body:IsShown()'),
      "…out in the world, following none: no arrow – not one to a quest you only track (%s)" % ev('NS.QuestList.aim.id'))
ex('FOLLOW = 11; fire("SUPER_TRACKING_CHANGED"); tick(1.2, 0.05)')
check(ev('NS.QuestList.aim.id') == 11 and ev('WatchXQuestArrow.body:IsShown()'), "…one you follow: the arrow to it (%s)" % ev('NS.QuestList.aim.id'))
turn, yd = ev('(function() local t, d = NS.QuestList.Way() return t .. "," .. d end)()').split(",")
check(abs(float(turn)) < 1e-6 and abs(float(yd) - 100) < 1e-6 and ev('WatchXQuestArrow.dist:GetText()') == "100 yd"
      and ev('WatchXQuestArrow.name:GetText()') == "Candles", "…facing north: straight ahead, 100 yd, its name (%s, %s)" % (turn, yd))
ex('FACING = math.pi / 2; tick(0.1, 0.05)')
turn = float(ev('(NS.QuestList.Way())'))
check(abs(turn + 3.14159265 / 2) < 1e-6, "…facing west: a quarter turn to the right (%s)" % turn)
ex('FACING = 0; local r = %s; r:GetScript("OnClick")(r, "LeftButton"); tick(0.1, 0.05)' % row(14))
turn = float(ev('(NS.QuestList.Way())'))
check(ev('FOLLOW') == 14 and ev('NS.QuestList.aim.id') == 14 and abs(turn + 3.14159265 / 2) < 1e-6 and ev('WatchXQuestArrow.dist:GetText()') == "200 yd",
      "click a quest's name: the arrow points to it (east: to the right, 200 yd)")
check(ev('OPENED') is None, "…its page not opened")
ex('tick(0.5, 0.1)')
check(order().startswith("14,") and ev(row(14) + '.pin:IsShown()') and ev('NS.QuestList.list[1].pinned') and ev(row(11) + '.pin:IsShown()') is False,
      "…the one you follow: at the very top, a gold arrow before its name (%s)" % order())
check(ev('(select(4, %s.title:GetPoint(1)))' % row(14)) == 15, "…its name after the arrow")
ex('local r = %s; r:GetScript("OnClick")(r, "RightButton")' % row(14))
check("Stop following it" in menu() and "Follow it" not in menu(), "…its menu: Stop following it")
ex('MENU = nil')
ex('local r = %s; r:GetScript("OnClick")(r, "LeftButton"); tick(0.5, 0.1)' % row(14))
check(ev('FOLLOW') == 0 and not order().startswith("14,") and ev('OPENED') is None, "…clicked again (the same button): not followed any more (%s)" % order())
ex('local r = %s; r:GetScript("OnClick")(r, "LeftButton"); tick(0.5, 0.1)' % row(14))
check(ev('FOLLOW') == 14 and order().startswith("14,"), "…and again: followed")
def marked(): return ev('WatchXQuestList.mark:IsShown() and WatchXQuestList.markBar:IsShown() and (select(5, WatchXQuestList.mark:GetPoint(1)))')
check(marked() == ev(row(14) + '.top') + 3, "…marked on the panel: a gold band and line at the quest it points to (%s)" % marked())
check(ev('WatchXQuestArrow.tex:GetTexture()') == "Interface\\AddOns\\WatchX\\Media\\Icons\\arrow", "…WatchX's own arrow (not the minimap's)")
import os
check(os.path.exists(ROOT + "Media/Icons/arrow.tga") and os.path.exists(ROOT + "Media/make_arrow.py"), "…its picture in Media/Icons, with the script that draws it")
ex('CTRL = true; local r = %s; r:GetScript("OnClick")(r, "LeftButton"); CTRL = false' % row(11))
check(ev('OPENED') == 11, "Ctrl-click: its page in the quest log")
ex('PX = 0.7; tick(0.1, 0.05)')
check("You're there" in ev('WatchXQuestArrow.dist:GetText()'), "…at its mark: You're there")
ex('local r = %s; r:GetScript("OnClick")(r, "LeftButton"); tick(0.1, 0.05)' % row(12))
check(ev('NS.QuestList.aim.id') == 12 and not ev('WatchXQuestArrow.body:IsShown()') and not ev('WatchXQuestArrow:IsMouseEnabled()'),
      "one with no mark on your map: no arrow (not one to another quest)")
check(marked() == ev(row(12) + '.top') + 3, "…still marked on the panel")
ex('local r = %s; r:GetScript("OnClick")(r, "LeftButton"); tick(0.1, 0.05)' % row(14))
# held and dragged over it: the camera you turned – not a click
ex('PX = 0.5; CUR = {0, 0}; GetCursorPosition = function() return CUR[1], CUR[2] end')
ex('local a = WatchXQuestArrow; a:GetScript("OnMouseDown")(a, "RightButton"); CUR = {120, 10}; tick(0.6, 0.1); a:GetScript("OnMouseUp")(a, "RightButton"); tick(0.2, 0.1)')
check(ev('NS.QuestList.aim.id') == 14 and ev('FOLLOW') == 14, "right-button held and dragged over the arrow (turning the camera): its quest kept")
ex('CUR = {0, 0}; GetCursorPosition = function() return 0, 0 end')
ex('function rclick(f) f:GetScript("OnMouseDown")(f, "RightButton"); f:GetScript("OnMouseUp")(f, "RightButton") end')
ex('rclick(WatchXQuestArrow); tick(0.5, 0.1)')
check(ev('FOLLOW') == 0 and ev('NS.QuestList.aim.id') is None and not ev('WatchXQuestArrow.body:IsShown()'),
      "right-click the arrow: not followed any more – no arrow (not one to another quest)")
check(not order().startswith("14,") and ev('NS.QuestList.list[1].pinned') is None, "…off the top of the panel too (%s)" % order())
check(not ev('WatchXQuestList.mark:IsShown()'), "…and its mark")
ex('NS.QuestList.SetArrow(false)')
check(not ev('WatchXQuestArrow:IsShown()') and ev('NS.db.questArrow') is False and not ev('WatchXQuestList.mark:IsShown()'), "the arrow off: gone, and its mark")
ex('OPENED = nil; local r = %s; r:GetScript("OnClick")(r, "LeftButton")' % row(12))
check(ev('OPENED') == 12, "…a click on a name opens its page again")
ex('NS.QuestList.SetArrow(true); MAP = nil; tick(1.2, 0.05)')
# cheap: quest progress (a kill) doesn't look through the bags again; a change in them does
ex('''LOOKS = 0; ORIG_BI = NS.QuestList.BagItems
NS.QuestList.BagItems = function() LOOKS = LOOKS + 1 return ORIG_BI() end
NS.QuestList.bags = nil; NS.QuestList.Refresh()
for i = 1, 5 do fire("QUEST_LOG_UPDATE"); tick(0.25, 0.05) end''')
check(ev('LOOKS') == 1, "quest progress: the bags not looked through again (%s looks for 6 updates)" % ev('LOOKS'))
ex('fire("BAG_UPDATE_DELAYED"); tick(0.3, 0.05)')
check(ev('LOOKS') == 2, "…the bags changed: looked through once more (%s)" % ev('LOOKS'))
ex('tick(5.5, 0.5); fire("QUEST_LOG_UPDATE"); tick(0.3, 0.05)')
check(ev('LOOKS') == 3, "…and after five seconds anyway (an item the game hadn't loaded) (%s)" % ev('LOOKS'))
ex('NS.QuestList.BagItems = ORIG_BI')

# cheap: standing still for a second, the arrow asks where you are about a dozen times (not fifty) and writes nothing new
ex('''MAP, PX, PY, FACING = 1429, 0.5, 0.5, 0; FOLLOW = 14; tick(1.2, 0.05)
POS_N, SETS = 0, 0
local gp = C_Map.GetPlayerMapPosition
C_Map.GetPlayerMapPosition = function(...) POS_N = POS_N + 1 return gp(...) end
local d = WatchXQuestArrow.dist; local st = d.SetText
d.SetText = function(self, ...) SETS = SETS + 1 return st(self, ...) end
tick(0.5, 0.02)''')
check(ev('NS.QuestList.aim.id') == 14 and 0 < ev('POS_N') <= 10 and ev('SETS') == 0,
      "the arrow, standing still: where you are asked %s times in half a second (drawn 25), its yards written %s times" % (ev('POS_N'), ev('SETS')))
ex('FACING = 1; tick(0.04, 0.02)')
check(abs(float(ev('(NS.QuestList.Way())')) + 3.14159265 / 2 + 1) < 1e-6, "…turning: the arrow follows every frame (east of you, facing 1: -pi/2 - 1)")
ex('PX = 0.45; tick(0.2, 0.02)')
check(ev('SETS') >= 1 and ev('WatchXQuestArrow.dist:GetText()') != "", "…walking: the yards written again (%s)" % ev('WatchXQuestArrow.dist:GetText()'))
ex('C_Map.GetPlayerMapPosition = nil; C_Map.GetPlayerMapPosition = function(m) if m == MAP then return CreateVector2D(PX, PY) end end; FACING = 0; FOLLOW = 0; tick(1.2, 0.05)')

# in a city (its own map, no quest marks on it): the quest's mark on its own zone's map, or on the continent's
ex('''ORIG_QOM = C_QuestLog.GetQuestsOnMap
C_QuestLog.GetQuestsOnMap = function(m) if m == 2000 then return { { questID = 14, x = 0.9, y = 0.5 } } end
    if m == 3000 then return { { questID = 11, x = 0.5, y = 0.1 } } end return {} end
function GetQuestUiMapID(id) if id == 14 then return 2000 end end
MAPINFO = { [1429] = { mapType = 3, parentMapID = 3000 }, [3000] = { mapType = 2, parentMapID = 947 } }
C_Map.GetMapInfo = function(m) return MAPINFO[m] end
MAP, PX, PY, FACING = 1429, 0.5, 0.5, 0; FOLLOW = 14; tick(1.2, 0.05)''')
check(ev('NS.QuestList.aim.id') == 14 and ev('WatchXQuestArrow.body:IsShown()') and ev('WatchXQuestArrow.dist:GetText()') == "400 yd",
      "in a city: the arrow to the quest's mark on its own zone's map (%s)" % ev('WatchXQuestArrow.dist:GetText()'))
ex('FOLLOW = 11; tick(1.2, 0.05)')
check(ev('NS.QuestList.aim.id') == 11 and ev('WatchXQuestArrow.dist:GetText()') == "400 yd", "…or on the continent's map (%s)" % ev('WatchXQuestArrow.dist:GetText()'))
ex('C_QuestLog.GetQuestsOnMap = ORIG_QOM; GetQuestUiMapID = nil; C_Map.GetMapInfo = nil; FOLLOW = 0; MAP = nil; tick(1.2, 0.05)')

# dead: released, the arrow back to your corpse – where you died, or the game's own mark for it; alive: the quest again
ex('MAP = 1429; PX, PY, FACING = 0.5, 0.5, 0; FOLLOW = 14; tick(1.2, 0.05)')
check(ev('NS.QuestList.aim.id') == 14, "(the arrow on a quest)")
ex('DEAD = "dead"; fire("PLAYER_DEAD"); tick(0.1, 0.05)')
check(not ev('WatchXQuestArrow.body:IsShown()'), "dead, not released: no arrow (you're on your body)")
ex('DEAD = "ghost"; PX, PY = 0.5, 0.2; fire("PLAYER_ALIVE"); tick(0.1, 0.05)')
turn = float(ev('(NS.QuestList.Way())'))
check(ev('NS.QuestList.aim.corpse') and ev('WatchXQuestArrow.name:GetText()') == "Your corpse" and ev('WatchXQuestArrow.dist:GetText()') == "300 yd"
      and abs(abs(turn) - 3.14159265) < 1e-6, "released, at the graveyard: back to where you died (behind you, 300 yd)")
ex('C_DeathInfo = { GetCorpseMapPosition = function(m) if m == MAP then return CreateVector2D(0.6, 0.2) end end }; tick(1.2, 0.05)')
turn = float(ev('(NS.QuestList.Way())'))
check(abs(turn + 3.14159265 / 2) < 1e-6 and ev('WatchXQuestArrow.dist:GetText()') == "100 yd", "…the game's own mark for your corpse, when it has one (to the right, 100 yd)")
ex('PX = 0.59; tick(0.1, 0.05)')
check("You're there" in ev('WatchXQuestArrow.dist:GetText()'), "…close enough to come back to life: You're there")
ex('rclick(WatchXQuestArrow); tick(0.1, 0.05)')
check(ev('NS.QuestList.aim.corpse'), "…a right-click doesn't take it off your corpse")
ex('DEAD = nil; fire("PLAYER_UNGHOST"); tick(0.1, 0.05)')
check(ev('NS.QuestList.aim.id') == 14 and not ev('NS.QuestList.aim.corpse') and ev('WatchXQuestArrow.name:GetText()') == "Report Back"
      and ev('NS.QuestList.died') is None, "alive again: to your quest again")
ex('C_DeathInfo = nil; MAP = nil; PX, PY = 0.5, 0.5; FOLLOW = 0; tick(1.2, 0.05)')

# the cog at its top: Settings > XP boosts, at QUEST LOG
ex('local c = WatchXQuestList.cog; c:GetScript("OnClick")(c, "LeftButton")')
check(ev('NS.SettingsShown()') == "level" and ev('WatchXLevelOptions.questHead ~= nil')
      and ev('WatchXLevelOptions.questHead:GetText()') == "QUEST LOG", "the cog at its top: Settings > XP boosts, at QUEST LOG")
ex('if NS.CloseWindow then NS.CloseWindow() end')

# never past the edge of your screen: as many as fit, a line for the rest; the wheel or a click: the next ones
ex('ROOM_ORIG = NS.QuestList.Room; ROOM = 200; NS.QuestList.Room = function() return ROOM end; NS.QuestList.SetAll(true)')
n = ev('#NS.QuestList.list')
fl = lambda: (ev('NS.QuestList.first'), ev('NS.QuestList.last'))
check(fl()[1] < n and ev('WatchXQuestList.down:IsShown()') and not ev('WatchXQuestList.up:IsShown()'),
      "more quests than fit: as many as fit (%s of %s), a line at the bottom" % (fl()[1], n))
check(ev("WatchXQuestList:GetHeight()") <= 200, "…the panel no taller than the room it has (%s)" % ev('WatchXQuestList:GetHeight()'))
below = n - fl()[1]
dt = ev('WatchXQuestList.down.text:GetText()')
check(dt.startswith("%d more quest" % below) and ("1 ready" in dt) == bool(ev('(function() for i = NS.QuestList.last + 1, #NS.QuestList.list do if NS.QuestList.list[i].done then return true end end return false end)()')),
      "…it says how many, and how many of them are ready (%s)" % dt)
vis = lambda: ev('(function() local t = {} for i, r in ipairs(NS.QuestList.rows) do if r:IsShown() then t[#t + 1] = i end end return table.concat(t, ",") end)()')
check(vis() == ",".join(str(i) for i in range(1, fl()[1] + 1)), "…only those rows shown (%s)" % vis())
ex('WatchXQuestList:GetScript("OnMouseWheel")(WatchXQuestList, -1)')
check(fl()[0] == 2 and ev('WatchXQuestList.up:IsShown()') and ev('WatchXQuestList.up.text:GetText()') == "1 above",
      "the wheel: one on, a line at the top for the one above (%s)" % ev('WatchXQuestList.up.text:GetText()'))
ex('COMBAT = true; WatchXQuestList:GetScript("OnMouseWheel")(WatchXQuestList, -1); COMBAT = false')
check(fl()[0] == 2, "…not in a fight (its item buttons can't move in one)")
for _ in range(10):
    if not ev('WatchXQuestList.down:IsShown()'): break
    ex('WatchXQuestList.down:GetScript("OnClick")(WatchXQuestList.down, "LeftButton")')
check(fl()[1] == n and not ev('WatchXQuestList.down:IsShown()'), "a click on the bottom line: the next ones, to the last (%s-%s)" % fl())
f0 = fl()[0]
ex('WatchXQuestList:GetScript("OnMouseWheel")(WatchXQuestList, -1)')
check(fl()[0] == f0, "…the last one shown: no further")
ex('WatchXQuestList.up:GetScript("OnClick")(WatchXQuestList.up, "LeftButton")')
check(fl()[0] < f0, "a click on the top line: back up (%s)" % fl()[0])
# the one you follow: at the top, however far down you scroll
ex('FOLLOW = 15; fire("SUPER_TRACKING_CHANGED"); tick(0.5, 0.1)')
check(ev('NS.QuestList.list[1].id') == 15 and order().startswith("15,") and ev('NS.QuestList.pin') == 1, "…the one you follow at the top, the rest under it (%s)" % order())
for _ in range(10): ex('WatchXQuestList:GetScript("OnMouseWheel")(WatchXQuestList, -1)')
check(order().startswith("15,") and fl()[1] == n and ev('WatchXQuestList.up.text:GetText()') == "%d above" % (fl()[0] - 2),
      "…scrolled to the end: still at the top, the line above counts the others (%s; %s)" % (order(), ev('WatchXQuestList.up.text:GetText()')))
for _ in range(10): ex('WatchXQuestList:GetScript("OnMouseWheel")(WatchXQuestList, 1)')
check(fl()[0] == 2 and not ev('WatchXQuestList.up:IsShown()'), "…scrolled back: no line above")
ex('FOLLOW = 0; fire("SUPER_TRACKING_CHANGED"); tick(0.5, 0.1)')
ex('ROOM = 2000; NS.QuestList.Refresh()')
check(fl() == (1, n) and not ev('WatchXQuestList.up:IsShown()') and not ev('WatchXQuestList.down:IsShown()'),
      "room for them all: all, from the first, no lines")
# every quest you track: no cap (it scrolls)
ex('for k = 1, 14 do LOG[#LOG + 1] = { questID = 100 + k, title = "More " .. k, level = 15 }; WATCHED[100 + k] = 0 end; NS.QuestList.SetAll(false)')
ids_on = ev('(function() local t = {} for _, q in ipairs(NS.QuestList.list) do t[q.id] = true end local n = 0 for k = 1, 14 do if t[100 + k] then n = n + 1 end end return n end)()')
check(ids_on == 14 and ev('#NS.QuestList.list') > 12, "every quest you track on it, however many – not only 12 (%s)" % ev('#NS.QuestList.list'))
ex('for k = 1, 14 do LOG[#LOG] = nil; WATCHED[100 + k] = nil end; NS.QuestList.SetAll(true)')
n = ev('#NS.QuestList.list')
# …or as many as you set (from All: 10, then down to 3)
ex('NS.QuestList.StepMax(-1)')
check(ev('NS.QuestList.MaxShown()') == 10 and ev('NS.QuestList.MaxText()') == "10", "…quests at once: down from All, 10")
for _ in range(9): ex('NS.QuestList.StepMax(-1)')
check(ev('NS.QuestList.MaxShown()') == 3 and fl() == (1, 3) and ev('WatchXQuestList.down:IsShown()'),
      "…3: three shown with room for all, the rest below (%s-%s)" % fl())
ex('WatchXQuestList:GetScript("OnMouseWheel")(WatchXQuestList, -1)')
check(fl() == (2, 4), "…the wheel: the next one (%s-%s)" % fl())
for _ in range(27): ex('NS.QuestList.StepMax(1)')
check(ev('NS.QuestList.MaxShown()') == 30, "…up to 30")
ex('NS.QuestList.StepMax(1)')
check(ev('NS.QuestList.MaxShown()') == 0 and ev('NS.db.questListMax') is None and fl() == (1, n), "…then All again: as many as fit")
ex('NS.QuestList.Room = ROOM_ORIG; NS.QuestList.SetAll(false)')
# the room: from its top down to the bars under it (side by side with it), else the bottom of the screen
ex('''P = WatchXQuestList
P.GetTop = function() return 700 end; P.GetBottom = function() return 600 end
P.GetLeft = function() return 1000 end; P.GetRight = function() return 1260 end
P.GetPoint = function() return "TOPRIGHT", UIParent, "TOPRIGHT", -60, -68 end
P.GetEffectiveScale = function() return 1 end
UIParent.GetHeight = function() return 768 end; UIParent.GetEffectiveScale = function() return 1 end
BAR = CreateFrame("Frame", "MultiBarBottomRight", UIParent)
BAR.IsVisible = function() return true end; BAR.GetEffectiveScale = function() return 1 end
BAR.GetTop = function() return 180 end; BAR.GetLeft = function() return 900 end; BAR.GetRight = function() return 1300 end''')
check(ev('NS.QuestList.Room()') == 700 - 180 - 6, "…stops above an action bar under it (%s)" % ev('NS.QuestList.Room()'))
ex('BAR.GetLeft = function() return 300 end; BAR.GetRight = function() return 700 end')
check(ev('NS.QuestList.Room()') == 700 - 6, "…one off to the side: down to the bottom of the screen (%s)" % ev('NS.QuestList.Room()'))
ex('BAR.IsVisible = function() return false end; BAR.GetLeft = function() return 900 end; BAR.GetRight = function() return 1300 end')
check(ev('NS.QuestList.Room()') == 700 - 6, "…a bar hidden: not in the way")
# WatchX's own bars down there too: Trinkets you wear, Racials, Gear sets, Rebuff icons
for name in ["WatchXGearTrinkets", "WatchXGearRacials", "WatchXGearSetBar", "WatchXRebuff", "WatchXRebuffGroup2"]:
    ex('''OLDBAR = _G["%s"]; local b = CreateFrame("Frame", nil, UIParent); _G["%s"] = b
b.IsVisible = function() return true end; b.GetEffectiveScale = function() return 1 end
b.GetTop = function() return 240 end; b.GetLeft = function() return 1100 end; b.GetRight = function() return 1200 end''' % (name, name))
    check(ev('NS.QuestList.Room()') == 700 - 240 - 6, "…stops above %s too (%s)" % (name, ev('NS.QuestList.Room()')))
    ex('_G["%s"] = OLDBAR' % name)
ex('P.GetTop, P.GetBottom, P.GetLeft, P.GetRight, P.GetPoint, P.GetEffectiveScale = nil, nil, nil, nil, nil, nil; UIParent.GetHeight, UIParent.GetEffectiveScale = nil, nil; _G.MultiBarBottomRight = nil')

# in a dungeon: only its quests (under its name in your log, or with their mark on its map), tracked or not
def ids(): return ev('(function() local t = {} for _, r in ipairs(NS.QuestList.rows) do if r:IsShown() and r.q then t[#t + 1] = r.q.id end end return table.concat(t, ",") end)()')
world = ids()
ex('ONMAP[12] = true; INST = { true, "party", "Westfall" }; NS.QuestList.Refresh()')
check(ids() == "12,14,15" and ev('WatchXQuestList:IsShown()'), "in a dungeon: only its quests, tracked or not (%s)" % ids())
check(ev('WatchXQuestList.head:GetText()').startswith("Westfall (3)") and not ev('WatchXQuestList.all:IsShown()'),
      "…its name at the top, no All (%s)" % ev('WatchXQuestList.head:GetText()'))
check(not ev('NS.QuestList.ArrowOn()') and not ev('WatchXQuestArrow:IsShown()'), "…no arrow there")
ex('fire("QUEST_TURNED_IN", 15, 100, 0)')
check(ids() == "12,14", "…one handed in there: off at once too (%s)" % ids())
ex('fire("QUEST_ACCEPTED", 15); NS.QuestList.Refresh()')
# the game's "on its map" not trusted where its map is outdoors, or where it marks every quest (seen in game in Ruins of
# Lordaeron: 16 of 16 marked, every quest shown)
ex('MAP = 5001; C_Map.GetMapInfo = function(m) return { mapType = 3 } end; NS.QuestList.Refresh()')
check(ids() == "14,15", "…the map the game means an outdoor one: its marks not trusted, those under its name only (%s)" % ids())
ex('C_Map.GetMapInfo = function(m) return { mapType = 4 } end; NS.QuestList.Refresh()')
check(ids() == "12,14,15", "…the dungeon's own map: its marks trusted (%s)" % ids())
ex('LOG[#LOG + 1] = { isHeader = true, title = "Duskwood" }; LOG[#LOG + 1] = { questID = 16, title = "Far Away", level = 12 }; ONMAP = { [11] = true, [12] = true, [13] = true, [14] = true, [15] = true, [16] = true }; NS.QuestList.Refresh()')
check(ids() == "14,15", "…every one of 6 quests marked: not trusted (%s)" % ids())
ex('LOG[#LOG] = nil; LOG[#LOG] = nil; ONMAP = { [12] = true }; MAP = nil; C_Map.GetMapInfo = nil; NS.QuestList.Refresh()')
ex('INST = { true, "party", "The Stockade" }; ONMAP = {}; NS.QuestList.Refresh()')
check(not ev('WatchXQuestList:IsShown()'), "…a dungeon you have no quests for: hidden")
ex('INST = { true, "party", "Westfall" }; NS.QuestList.SetDungeon("hide")')
check(not ev('WatchXQuestList:IsShown()') and ev('NS.db.questDungeon') == "hide", "…set to Hidden: hidden in every dungeon")
ex('NS.QuestList.SetDungeon("all")')
check(ids() == world and ev('WatchXQuestList.all:IsShown()'), "…set to As anywhere: as out in the world (%s)" % ids())
for kind in ("raid", "pvp", "arena"):
    ex('INST = { true, "%s", "X" }; NS.QuestList.Refresh(); NS.QuestList.Arrow()' % kind)
    check(not ev('WatchXQuestList:IsShown()') and not ev('WatchXQuestArrow:IsShown()'), "in %s: hidden, the arrow too" % {"pvp": "a battleground", "arena": "an arena", "raid": "a raid"}[kind])
ex('NS.QuestList.SetDungeon("only"); INST = { false, "none", nil }; NS.QuestList.Refresh(); NS.QuestList.Arrow()')
check(ev('WatchXQuestList:IsShown()') and ev('WatchXQuestArrow:IsShown()') and ids() == world, "out again: back, the arrow too")

# a quest's item that its text doesn't name: Tharnariun's Hope, the trap Plagued Lands hands you ("…bring it back to
# Tharnariun"). The one quest that names Tharnariun gets it; two that do: no guess. Learned as you take a quest: an
# item that comes with it is its own. Apostrophes alike however they're written.
def beside(item, qid):
    b = btn(item)
    return b is not None and ev('(select(5, %s:GetPoint(1)))' % b) == ev('(select(5, %s:GetPoint(1)))' % row(qid))
ex(r'''ITEMS[6010] = { "Tharnariun's Hope", 12, true }; ITEMS[6011] = { "Elune\226\128\153s Tear", 12, true }
ITEMS[6012] = { "Glowing Trap", 12, true }; ITEMS[6013] = { "Old Lantern", 12, true }
LOG0, TEXT0, WATCHED0, DONE0 = LOG, TEXT, WATCHED, DONE
NS.QuestList.accepted = nil; NS.db.questItemOf = {}
LOG = { { isHeader = true, title = "Darkshore" }, { questID = 11, title = "Plagued Lands", level = 14 },
        { questID = 12, title = "Burn the Nest", level = 11 }, { questID = 13, title = "Holy Flame", level = 12 },
        { questID = 15, title = "Untracked", level = 12 } }
WATCHED, DONE = { [11] = 0, [12] = 0, [13] = 0 }, {}
TEXT = { [2] = { "The bears are sick.", "Capture a bear and bring it back to Tharnariun. Elune watches." },   -- (quest 11)
         [4] = { "Take Elune's Tear to the shrine.", "Free the spirits by Elune's light." } }                  -- (quest 13)
BAG = { [1] = 6010, [2] = 6011 }; NS.QuestList.texts = {}; NS.QuestList.bags = nil; NS.QuestList.Refresh()''')
check(beside(6010, 11), "Tharnariun's Hope: beside the one quest that names Tharnariun (%s)" % btn(6010))
check(beside(6011, 13), "Elune’s Tear (a curly apostrophe): beside the quest that names Elune's Tear (%s)" % btn(6011))
ex('''TEXT[5] = { "Tharnariun needs wolf meat.", "" }; NS.QuestList.texts = {}; NS.QuestList.bags = nil; NS.QuestList.Refresh()''')
check(btn(6010) is not None and not beside(6010, 11) and ev('WatchXQuestList.loose:IsShown()'),
      "…two quests name Tharnariun: no guess, in Quest items")
TEXT_RESET = 'TEXT[5] = nil; NS.QuestList.texts = {}'
ex(TEXT_RESET)
# taken: the trap it hands you is its own, kept (quest 15, untracked: on the panel for its item)
ex('''NS.QuestList.bags = nil; NS.QuestList.Refresh()
fire("QUEST_ACCEPTED", 15); BAG[3] = 6012; fire("BAG_UPDATE_DELAYED"); tick(0.5, 0.1)''')
check(beside(6012, 15), "an item that came as you took a quest: beside it, though its text doesn't name it (%s)" % btn(6012))
check(ev('NS.db.questItemOf[6012]') == 15, "…kept (%s)" % ev('NS.db.questItemOf[6012]'))
# an item that came long before you took a quest (not looked at since: a fight): not that quest's
ex('''BAG[4] = 6013; NS.QuestList.bags = nil; NS.QuestList.bagsAt = GetTime() - 40; NS.QuestList.bagsChangedAt = GetTime() - 30
fire("QUEST_ACCEPTED", 12); tick(6, 0.5)''')
check(ev('NS.db.questItemOf[6013]') is None, "an item from before you took a quest: not that quest's (%s)" % ev('NS.db.questItemOf[6013]'))
ex('''LOG, TEXT, WATCHED, DONE = LOG0, TEXT0, WATCHED0, DONE0
BAG = { [1] = 6001, [2] = 6002, [3] = 6003 }; NS.QuestList.texts = {}; NS.QuestList.bags = nil; NS.QuestList.Refresh()''')

# Unlock bars: drag it, its place kept
ex('WatchXQuestList.EnableMouse = function(s, v) s.__m = v end; WatchXQuestList.IsMouseEnabled = function(s) return s.__m == true end')   # (the stub keeps none)
ex('NS.QuestListMove(true)')
check(ev('WatchXQuestList:IsMouseEnabled()') and ev('WatchXQuestList:GetScript("OnDragStop") ~= nil'), "Unlock bars: there to drag")
ex('WatchXQuestList.dragging = true; WatchXQuestList:GetScript("OnDragStop")(WatchXQuestList); NS.QuestListMove(false)')
check(ev('NS.db.questListPoint ~= nil') and not ev('WatchXQuestList:IsMouseEnabled()'), "…dragged: its place kept; locked: no mouse on the panel")
# none: hidden (Unlock bars: a line to see it by)
ex('WATCHED = {}; DONE = {}; BAG = {}; GetQuestLogSpecialItemInfo = function() end; NS.QuestList.bags = nil; NS.QuestList.Refresh()')
check(not shown(), "nothing tracked, no items: no panel")
ex('NS.QuestListMove(true)')
check(shown() and ev('WatchXQuestList.empty:IsShown()'), "…in Unlock bars: there, a line saying what goes there")
ex('NS.QuestListMove(false); NS.QuestList.Set(false)')
check(not shown(), "unticked: gone")

ui = ui_source()
src = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"…background", "How solid the panel is' in src and 'check("…arrow to the quest"' in src, "Settings > XP boosts: its background, how solid; the arrow")
check('"…in a dungeon", "Always hidden in battlegrounds, arenas and raids"' in src and 'ns.QuestList.SetDungeon(v)' in src,
      "Settings > XP boosts: …in a dungeon (only its quests, hidden, as anywhere)")
check('"…quests at once",' in src and 'ns.QuestList.StepMax(d)' in src, "Settings > XP boosts: …quests at once")
check('"WatchXQuestArrow",' in src and 'WatchXQuestArrow = { "Quest arrow", "level"' in src, "the arrow in Unlock bars")
check('check("Quests on screen"' in src and 'Tick("Quests on screen"' in ui and '{ "Quests on screen",' in ui,
      "its switch in Settings > XP boosts, the setup guide and What's new")
check('"WatchXQuestList",' in src and 'WatchXQuestList = { "Quests on screen", "level"' in src
      and "ns.QuestListMove(true)" in src and "ns.QuestListMove(false)" in src, "in Unlock bars: lines up with the others, a right-click menu")
check("QuestList.lua" in open(ROOT + "WatchX.toc", encoding="utf-8").read(), "in the TOC")
check("**Quests on screen**" in open(ROOT + "README.md", encoding="utf-8").read(), "in the README")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("quests on screen:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
