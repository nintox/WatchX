# The PvP planner (/wx plan): the sums (what's missing, how many battlegrounds), the season's week moving on at the
# weekly reset, what a battleground gave (won, ranked up, left early), the window, the bar (snaps when unlocked),
# its settings page and /wx plan.
import sys
from harness import load, errors, ROOT

STUBS = r'''
function UnitLevel() return 60 end
function UnitClass() return "Rogue", "ROGUE" end
function UnitFactionGroup() return "Alliance" end
HONOR = 14820
C_CurrencyInfo = { GetCurrencyInfo = function(id) if id == 1792 then return { quantity = HONOR, maxQuantity = 25000, iconFileID = 463450 } end end }
RANK = { renownLevel = 7, renownReputationEarned = 950, renownLevelThreshold = 1800 }
C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) if id == 2800 then return RANK end end }
-- marks: WSG 12, AB 10, AV 3, DI 6; owned: the leather bracers, gauntlets and belt, the insignia, the cloak
COUNTS = { [20558] = 12, [20559] = 10, [20560] = 3, [274895] = 6, [272706] = 1, [272708] = 1, [272710] = 1, [274445] = 1, [272698] = 1 }
C_Item.GetItemCount = function(id) return COUNTS[id] or 0 end
GetItemCount = C_Item.GetItemCount
-- weapon kinds: the Longsword a one-hand sword, the Aegis a shield, a tome held in the off-hand, the Dirk a dagger
KINDS = { [272693] = { 2, 7 }, [272838] = { 4, 6 }, [278157] = { 4, 0 }, [272843] = { 2, 15 } }
C_Item.GetItemInfoInstant = function(id) local k = KINDS[id] if k then return id, nil, nil, nil, 1, k[1], k[2] end return id, nil, nil, nil, 1, 0, 0 end
RESET_AT = 1700000000 + 1000 + 3 * 86400
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() local r = RESET_AT while r <= time() do r = r + 604800 end return r - time() end }
INSTANCE = "none"
function IsInInstance() return INSTANCE ~= "none", INSTANCE end
WINNER = nil
function GetBattlefieldWinner() return WINNER end
function GetRealZoneText() return INSTANCE == "pvp" and "Warsong Gulch" or "Stormwind City" end
'''

lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# the look's pieces reach the planner
missing = ev('(function() local t = {} for _, k in ipairs({ "Flat", "Window", "CloseX", "Button", "Tip", "SavePoint", "LoadPoint", '
             '"ClampScale", "Rescale", "MakeLabel", "EDGE" }) do if NS.Kit[k] == nil then t[#t + 1] = k end end return table.concat(t, ",") end)()')
check(missing == "", "ns.Kit has the look's pieces " + str(missing))
check(ev('NS.PVP_GEAR ~= nil and #NS.PVP_GEAR.sets.Alliance.ROGUE == 1 and #NS.PVP_GEAR.sets.Horde.DRUID == 3'), "the gear data is loaded (sets per class and side)")

# ---- the sums: the mockup's rogue, week 5, 20 games of 1,150 Honor and 420 RP, 11 won, 18 min each
ex(r'''
P = NS.Plan
P.SetWeek(5)
local st = P.Store()
st.games = {}
for i = 1, 20 do st.games[i] = { t = 0, secs = 1080, honor = 1150, rp = 420, marks = i <= 11 and 3 or 1, won = i <= 11 } end
function ROW(out, id) for _, g in ipairs(out.groups) do for _, r in ipairs(g.rows) do if r.row.id == id then return r end end end end
S, OUT = P.Now()
''')
check(ev('P.Week()') == 5, "the season's week is 5")
check(ev('ROW(OUT, 272727).status') == "Need 12 AV", "head: needs 12 AV marks")
check(ev('ROW(OUT, 272729).status') == "Buy now", "shoulders: buy now (6,350 Honor + 10 AB)")
check(ev('ROW(OUT, 272706).status') == "Owned", "bracers: owned")
check(ev('ROW(OUT, 275240).status') == "Rank 8, this week", "wrist seal: Rank 8, this week")
check(ev('ROW(OUT, 275241).status') == "Rank 13, week 9", "head seal: Rank 13, week 9")
check(ev('ROW(OUT, 272693).picked') == False, "the Rank 14 sword: not ticked to start")
check(ev('ROW(OUT, 272838) == nil and ROW(OUT, 278157) == nil and ROW(OUT, 272843) ~= nil'), "weapons: only the ones a rogue can use (a dagger, not a shield or a tome)")
check(ev('ROW(OUT, 272699).picked') == False, "the rank 3 cape: not ticked to start")
ex('P.Store().pick[272693] = true; S, OUT = P.Now(); L = P.Lines(S, OUT)')
check(ev('OUT.honorNeed') == 77350, "everything ticked costs 77,350 Honor (got %s)" % ev('OUT.honorNeed'))
check(ev('OUT.honorMiss') == 62530 and ev('OUT.honorGames') == 55, "62,530 Honor more: 55 games at 1,150")
check(ev('(function() local t = {} for _, m in ipairs(OUT.marks) do t[#t + 1] = m.key .. m.miss .. "/" .. m.games end return table.concat(t, " ") end)()')
      == "WSG3/2 AB15/8 AV12/6 DI24/12", "marks missing and the games for them (2.1 a game at 55 % won)")
check(ev('OUT.goalRank') == 14 and ev('OUT.rpMiss') == 15400 and ev('OUT.goalWeek') == 10, "Rank 14: 15,400 RP, week 10")
check(ev('OUT.games') == 55 and ev('OUT.hours') == 17, "55 battlegrounds, about 17 h")
check(ev('OUT.capRank') == 8 and ev('OUT.capLeft') == 850 and ev('OUT.toNext') == 850, "this week's cap Rank 8: 850 RP left")
check(ev('OUT.next and OUT.next.id') == 272729, "next step: the shoulders")
check(ev('#OUT.unlock') == 2, "Rank 8 unlocks the wrist and belt seals")
check("Honor takes the longest" in str(ev('L.bottleneck')), "Honor is what takes longest")
RANKTIP = " ".join(str(v) for v in ev('(function() for _, r in ipairs(L.rows) do if r[1]:find("Rank 14") then return r.tip end end end)()').values())
check("reach it in week 10, in 5 weeks." in RANKTIP, "the rank row's tooltip: the week, and how far off (%s)" % RANKTIP)
check("Marks:" not in str(ev('L.extra')) and "not before week" not in str(ev('L.extra')), "under the rows only what isn't on them (%s)" % ev('L.extra'))
# the marks: have / need, and what needs them
check("12" in str(ev('L.marks.WSG.count')) and "/ 15" in str(ev('L.marks.WSG.count')), "WSG marks: 12 / 15 (%s)" % ev('L.marks.WSG.count'))
check(str(ev('L.marks.WSG.sub')).endswith("2 games|r") and "about" not in str(ev('L.marks.WSG.sub')), "WSG: 2 games (short: it fits its column)")
check("/ 25" in str(ev('L.marks.AB.count')) and "/ 30" in str(ev('L.marks.DI.count')), "AB 10 / 25, DI 6 / 30")
tip = " ".join(str(v) for v in ev('L.markTips.WSG').values())
check("takes 15: Item272728 15" in tip and "You have 12 – 3 more." in tip and "1 win, or about 2 games at 55% won" in tip, "WSG's tooltip: what takes them, the wins and games")
rows = [str(ev('L.rows[%d][1]' % i)) + "|" + str(ev('L.rows[%d][3]' % i)) for i in range(1, int(ev('#L.rows')) + 1)]
check(any("Warsong Gulch marks" in r and r.endswith("|2 games") for r in rows), "the WSG row: 2 games")
check(not any("Field of Honor" in r for r in rows) and ev('L.foh.name') == "Field of Honor, week 1", "the weekly quest in its own box, not a row: week 1 to do")
check("buy as you go" in str(ev('L.extra')), "the Honor cap warning")

# ---- the season's week moves on at the weekly reset
ex('tick(7 * 86400, 3600)')
check(ev('P.Week()') == 6, "a week later: week 6 by itself")

# ---- a battleground: in, won, out
ex(r'''
CHATLINES = {}
INSTANCE = "pvp"; fire("PLAYER_ENTERING_WORLD")
''')
check(ev('P.Store().cur ~= nil and P.Store().cur.honor') == 14820, "into a battleground: what you had is kept")
ex(r'''
tick(1200, 10)
HONOR = 16060; COUNTS[20558] = 15; RANK.renownReputationEarned = 1410
WINNER = 1; fire("UPDATE_BATTLEFIELD_SCORE")
tick(30, 1)
INSTANCE = "none"; fire("PLAYER_ENTERING_WORLD")
tick(5, 0.5)
G = P.Store().games[#P.Store().games]
''')
check(ev('#P.Store().games') == 21, "the game is learned from")
check(ev('G.honor') == 1240 and ev('G.marks') == 3 and ev('G.mark') == "WSG" and ev('G.rp') == 460 and ev('G.won') == True,
      "it gave +1,240 Honor, +3 WSG marks, +460 RP, won")
check(ev('G.secs') == 1200, "it took 20 minutes (to the end)")
chat = " | ".join(str(v) for v in ev('CHATLINES').values())
check("You won Warsong Gulch and got +1,240 Honor, +3 WSG marks and +460 RP." in chat, "the chat line after it")
check("Ready to buy:" in chat and "Item272728" in chat, "the legguards (item 272728) are ready to buy now")

# the game's name: the instance's own, not the city you queued in (the zone's text can lag); who was in it, by the
# scoreboard, into the journal: your team and theirs
ex(r"""
REAL_ZONE = GetRealZoneText
GetRealZoneText = function() return "Stormwind City" end
GetInstanceInfo = function() if INSTANCE == "pvp" then return "Arathi Basin", "pvp", 0 end return "Stormwind City", "none", 0 end
UnitName = function(u) if u == "player" then return "Rikerud" end end
INSTANCE = "pvp"; fire("PLAYER_ENTERING_WORLD")
NS.score.rows = { { key = "Rikerud", token = "ROGUE", fac = 1 }, { key = "Healbot", token = "PRIEST", fac = 1 },
    { key = "Orcy-Other", token = "WARRIOR", fac = 0 } }
fire("UPDATE_BATTLEFIELD_SCORE")
NS.score.rows = { { key = "Late", token = "MAGE", fac = 0 } }   -- (one who came later; the others still kept)
fire("UPDATE_BATTLEFIELD_SCORE")
WINNER = 1; fire("UPDATE_BATTLEFIELD_SCORE")
INSTANCE = "none"; fire("PLAYER_ENTERING_WORLD")
tick(5, 0.5)
JG = NS.Journal.BGs()[#NS.Journal.BGs()]
GetRealZoneText = REAL_ZONE
""")
check(ev('JG.bg') == "Arathi Basin", "the game's name: the instance's own, not the city you queued in (%s)" % ev('JG.bg'))
team = list(ev('JG.team or {}').values()); foes = list(ev('JG.foes or {}').values())
check(team == ["Healbot|PRIEST"] and foes == ["Late|MAGE", "Orcy-Other|WARRIOR"],
      "who was in it, by the scoreboard: your team (you left out) and theirs, one who came late too (%s / %s)" % (team, foes))

# ranked up in one: the rest of rank 7 and into rank 8
ex(r'''
INSTANCE = "pvp"; fire("PLAYER_ENTERING_WORLD")
RANK = { renownLevel = 8, renownReputationEarned = 200, renownLevelThreshold = 1950 }
WINNER = 0; fire("PVP_MATCH_COMPLETE")
INSTANCE = "none"; fire("PLAYER_ENTERING_WORLD")
tick(5, 0.5)
G = P.Store().games[#P.Store().games]
''')
check(ev('G.rp') == 590 and ev('G.won') == False, "ranked up during it: 390 + 200 = 590 RP; lost")

# left before the end: no winner, no marks – not learned from
ex(r'''
WINNER = nil
INSTANCE = "pvp"; fire("PLAYER_ENTERING_WORLD")
INSTANCE = "none"; fire("PLAYER_ENTERING_WORLD")
tick(5, 0.5)
''')
check(ev('#P.Store().games') == 23, "left early: not learned from")

# ---- outside battlegrounds: a quest's Honor and Rank Points, kills; spending and battlegrounds not counted
ex(r'''
tick(2, 0.5)
C_QuestLog.GetTitleForQuestID = function(id) if id == 9001 then return "Field of Honor" end end
fire("QUEST_TURNED_IN", 9001, 0, 0)
HONOR = HONOR + 300; fire("CURRENCY_DISPLAY_UPDATE")
RANK.renownReputationEarned = RANK.renownReputationEarned + 500; fire("UPDATE_FACTION")
W = P.WeekLog(P.Store())
''')
check(ev('W ~= nil and W.honor') == 300 and ev('W.rp') == 500, "a quest outside: +300 Honor, +500 RP this week")
check(ev('W.quests[#W.quests].title') == "Field of Honor" and ev('W.quests[#W.quests].honor') == 300 and ev('W.quests[#W.quests].rp') == 500,
      "it's put on the quest by name")
ex('tick(10, 1); HONOR = HONOR - 1000; fire("CURRENCY_DISPLAY_UPDATE"); HONOR = HONOR + 50; fire("CURRENCY_DISPLAY_UPDATE")')
check(ev('W.honor') == 350 and ev('W.quests[#W.quests].honor') == 300, "spending isn't counted; a kill's +50 is (not on the quest)")
ex(r'''
INSTANCE = "pvp"; fire("PLAYER_ENTERING_WORLD")
HONOR = HONOR + 100; fire("CURRENCY_DISPLAY_UPDATE")
INSTANCE = "none"; fire("PLAYER_ENTERING_WORLD")
tick(6, 0.5)
HONOR = HONOR + 20; fire("CURRENCY_DISPLAY_UPDATE")
S, OUT = P.Now(); L = P.Lines(S, OUT)
''')
check(ev('W.honor') == 370, "a battleground's Honor isn't 'outside'; after it, it is again (%s)" % ev('W.honor'))
rows = [str(ev('L.rows[%d][1]' % i)) + "|" + str(ev('L.rows[%d][2]' % i)) + "|" + str(ev('L.rows[%d][3]' % i)) for i in range(1, int(ev('#L.rows')) + 1)]
check(any(r == "Outside battlegrounds|+370 Honor|+500 RP" for r in rows), "the row: outside battlegrounds this week " + str(rows[-1:]))
tip = " ".join(str(v) for v in ev('L.rows[#L.rows].tip').values())
check("Field of Honor: +300 Honor, +500 RP" in tip and "Kills and the rest: +70 Honor" in tip, "its tooltip: the quest, and the kills")

# ---- Field of Honor: the next step and what it asks, from what the game says is done or what was handed in
FOH = '(function() S, OUT = P.Now(); L = P.Lines(S, OUT); local q = L.foh return table.concat({ q.name, q.reward, q.state, q.task, q.where }, "|") end)()'
def fohtip(): return " ".join(str(v) for v in ev('L.foh.tip').values())
ex('DONE = {}; C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end')
q = str(ev(FOH))
check(q == "Field of Honor, week 1||cffff7a3d300 Honor|r, " + str(ev('(function() local a = NS.C.accent return ("|cff%02x%02x%02x"):format(a[1] * 255, a[2] * 255, a[3] * 255) end)()'))
      + "500 RP|r|6 steps open|Win 10 duels|From Wizzik Dustfizz by the arena in Gadgetzan, Tanaris", "Field of Honor: week 1 first, what it gives and asks, where (%s)" % q)
check("You have 6 steps open" in fohtip() and "a missed one stays open" in fohtip(), "…its tooltip: how many are open, and that missed ones stay")
ex('DONE[96912] = true; DONE[96913] = true')
q = str(ev(FOH))
check(q.startswith("Field of Honor, week 3|") and "|4 steps open|Kill 25 enemy players in Warsong Gulch|" in q, "weeks 1 and 2 done, the game says: week 3 next, 4 open (%s)" % q)
ex('fire("QUEST_TURNED_IN", 96914, 0, 0); tick(4, 1)')
q = str(ev(FOH))
check(q.startswith("Field of Honor, week 4||3 steps open|Finish 3 Arathi Basin battles|"), "week 3 handed in with the game not saying so: week 4 next, what it gives not known (%s)" % q)
check(ev('P.Store().foh[96914]') == True, "…kept as done")
ex('DONE[96915] = true; DONE[96916] = true; DONE[96917] = true')
q = str(ev(FOH))
check(q.startswith("Field of Honor||") and "|cff40ff40Done|r|You've done every step open so far.|The next one opens at the weekly reset, in " in q,
      "every open step done: done, the next at the reset (%s)" % q)
ex('P.Toggle(); tick(1, 0.5)')
check(ev('WatchXPlanner.qName:GetText()') == "Field of Honor" and ev('WatchXPlanner.qState:GetText()') == "|cff40ff40Done|r", "…in the window's quest box")
ex('P.Toggle()')
ex('C_QuestLog.IsQuestFlaggedCompleted = nil')

# ---- the window
ex('P.Toggle(); tick(2, 0.5)')
check(ev('WatchXPlanner ~= nil and WatchXPlanner:IsShown()'), "/wx plan opens the window")
shown = ev('(function() local n = 0 for _, r in ipairs(WatchXPlanner.rows) do if r:IsShown() then n = n + 1 end end return n end)()')
check(shown >= 22, "the goals are listed (%s rows)" % shown)
check(str(ev('WatchXPlanner.games:GetText()')).isdigit(), "the battlegrounds left are shown (%s)" % ev('WatchXPlanner.games:GetText()'))
check("/" in str(ev('WatchXPlanner.markCells.AB.count:GetText()')), "the marks show have / need (%s)" % ev('WatchXPlanner.markCells.AB.count:GetText()'))
check(ev('WatchXPlanner.lines[1].a:GetText()') == "|cffff7a3dHonor|r" and ev('WatchXPlanner.lines[1].tip ~= nil'), "the rows have their tooltips")
# untick a row from its check box
ex(r'''
for _, r in ipairs(WatchXPlanner.rows) do
  if r.item and r.item.row.id == 272843 then r.check:SetChecked(true); r.check:GetScript("OnClick")(r.check) end
end
''')
check(ev('P.Store().pick[272843]') == True, "ticking a weapon puts it in your goals")
ex('P.Toggle()')
check(ev('WatchXPlanner:IsShown()') == False, "again: closed")

# the season's week (6 by now): click this week's cap in the row under your rank – this one or an earlier one
ex('WatchXPlanner:Show(); WatchXPlanner.cells[5]:GetScript("OnClick")(WatchXPlanner.cells[5]); tick(1.5)')
check(ev('P.Week()') == 5, "a click on week 5's cap (R8): it's week 5")
check("week 5 of 10" in str(ev('WatchXPlanner.wkText:GetText()')), "the top says so (%s)" % ev('WatchXPlanner.wkText:GetText()'))
check(ev('WatchXPlanner.wkPlus == nil and WatchXPlanner.wkMinus == nil'), "no - / + at the top any more")
# a week still to come can't be picked; an earlier one can (one set too high, put right)
ex('WatchXPlanner.cells[8]:GetScript("OnClick")(WatchXPlanner.cells[8]); tick(1.5)')
check(ev('P.Week()') == 5, "week 8 (R12) hasn't come: can't be picked")
check(ev('WatchXPlanner.cells[6].future') == True and ev('WatchXPlanner.cells[5].future') == False, "the weeks to come are marked")
ex('TIPS = {}; GameTooltip.AddLine = function(_, t) TIPS[#TIPS + 1] = t end; GameTooltip.SetText = GameTooltip.AddLine')
ex('WatchXPlanner.cells[6]:GetScript("OnEnter")(WatchXPlanner.cells[6])')
tip = " ".join(str(v) for v in ev('TIPS').values())
check("if it's week 6 already" in tip, "the next one can be picked (the week one behind the game's, put right): its tooltip says so (%s)" % tip[:120])
ex('WatchXPlanner.cells[6]:GetScript("OnClick")(WatchXPlanner.cells[6]); tick(1.5)')
check(ev('P.Week()') == 6, "…a click on it: week 6 now (R9)")
ex('P.SetWeek(5); P.Refresh(); tick(1.5)')
ex('TIPS = {}; WatchXPlanner.cells[8]:GetScript("OnEnter")(WatchXPlanner.cells[8])')
tip = " ".join(str(v) for v in ev('TIPS').values())
check("Opens at a weekly reset – in 1" in tip and " d " in tip and "/wx plan week 8" in tip,
      "one further on: the exact time (two weeks and more), and how to set it if it's already (%s)" % tip[:140])
ex('WatchXPlanner.cells[4]:GetScript("OnClick")(WatchXPlanner.cells[4]); tick(1.5)')
check(ev('P.Week()') == 4, "an earlier week can be picked")
ex('P.SetWeek(5); WatchXPlanner:Hide()')

# Ctrl-click: try it on (WatchX's own window with your character, not the game's dressing room)
ex(r'''
CTRL = false; function IsControlKeyDown() return CTRL end
WatchXPlanner:Show(); tick(1.5)
for _, r in ipairs(WatchXPlanner.rows) do if r.item and r.item.row.id == 272727 then ROW1 = r end end
for _, r in ipairs(WatchXPlanner.rows) do if r.item and r.item.row.kind == "seal" then SEALROW = r break end end
CTRL = true; ROW1:GetScript("OnClick")(ROW1)
''')
check(ev('WatchXTryOn ~= nil and WatchXTryOn:IsShown()'), "Ctrl-click a piece: the Try on window")
check(ev('WatchXTryOn.tried[1]') == 272727, "…with that piece on you")
check(ev('P.Store().pick[272727]') is None, "…and it's not ticked off by it")
ex('SEALROW:GetScript("OnClick")(SEALROW)')
check(ev('WatchXTryOn.tried[1] == SEALROW.item.row.epic'), "an epic upgrade: the epic piece it makes")
ex('local h = WatchXPlanner.heads[1]; h:GetScript("OnClick")(h)')
check(ev('#WatchXTryOn.tried') == 8, "Ctrl-click a heading: the whole set (%s)" % ev('#WatchXTryOn.tried'))
# turn round: drag (like the game's dressing room), the < > buttons, the wheel
ex(r'''
CX = 100; GetCursorPosition = function() return CX, 0 end
M = WatchXTryOn.model; M.facing = 0
M:GetScript("OnMouseDown")(M, "LeftButton"); CX = 190; M:GetScript("OnUpdate")(M, 0.02)
''')
check(abs(ev('M.facing') - 1) < 0.01, "drag: turns round (90 px: a radian)")
ex('M:GetScript("OnMouseUp")(M)')
check(ev('M:GetScript("OnUpdate")') is None, "let go: no more work each frame")
ex('WatchXTryOn.right:GetScript("OnClick")(WatchXTryOn.right)')
check(abs(ev('M.facing') - 1.5) < 0.01, "> turns it on")
ex('M:GetScript("OnMouseWheel")(M, -1)')
check(abs(ev('M.facing') - 1.15) < 0.01, "the wheel too")
ex('CTRL = false; WatchXTryOn:Hide(); WatchXPlanner:Hide()')

# ---- the bar (level 60): shown, and it snaps when unlocked
ex('P.RefreshBar()')
check(ev('WatchXPlanBar ~= nil and WatchXPlanBar:IsShown()'), "the planner bar is shown")
check("BG" in str(ev('WatchXPlanBar.right:GetText()')) or "Buy" in str(ev('WatchXPlanBar.right:GetText()')), "the bar says what's left (%s)" % ev('WatchXPlanBar.right:GetText()'))
ex(r'''
SNAPPED = {}
local s = NS.Snap
NS.Snap = function(f) SNAPPED[#SNAPPED + 1] = f:GetName() or "?" return s(f) end
NS.StartMove(); tick(0.3, 0.1)
WatchXPlanBar.dragging = true; WatchXPlanBar:GetScript("OnDragStop")(WatchXPlanBar)
''')
check(ev('SNAPPED[1]') == "WatchXPlanBar", "unlocked: the bar lines up when you let go")
check(ev('NS.db.planBarPoint ~= nil'), "its spot is saved")
check(ev('NS.MOVE_MENUS.WatchXPlanBar ~= nil'), "unlocked, right-click: its menu")
ex('NS.StopMove()')
ex('NS.db.planBar = false; P.RefreshBar()')
check(ev('WatchXPlanBar:IsShown()') == False, "switched off: hidden")
ex('NS.db.planBar = nil; P.RefreshBar()')

# ---- its settings page, /wx plan
ex('NS.EnsureSettings()')   # (the settings' pages: made the first time they're wanted)
check(ev('WatchXPlannerOptions ~= nil'), "the settings page is built")
ex('NS.OpenWindow("planner"); tick(1, 0.5)')
ex('SlashCmdList.WATCHX("plan week 3")')
check(ev('P.Week()') == 3, "/wx plan week 3")
ex('CHATLINES = {}; SlashCmdList.WATCHX("plan why")')
check(any("Rank 8," in str(v) for v in ev('CHATLINES').values()), "/wx plan why: what the game says")
ex('SlashCmdList.WATCHX("plan")')
check(ev('WatchXPlanner:IsShown()'), "/wx plan: the window")
ex('NS.ResetSettings()')
check(ev('NS.db.pvpPlan ~= nil and NS.db.pvpSeason ~= nil'), "Start over keeps your battlegrounds and the season's week")

# the next rank: how many wins, or losses, it takes (by what a win and a loss gave of late)
ex(r"""
local st = P.Store()
st.games = {}
for i = 1, 20 do st.games[i] = { t = 0, secs = 600, honor = 500, rp = i <= 15 and 100 or 25, marks = i <= 15 and 3 or 1, won = i <= 15 } end
RANK = { renownLevel = 7, renownReputationEarned = 385, renownLevelThreshold = 1800 }
S, OUT = P.Now(); L = P.Lines(S, OUT)
""")
check("Rank 8 is 1,415 RP away (15 wins or 57 losses)" in str(ev('L.nextRank')), "the next rank: 15 wins or 57 losses (%s)" % ev('L.nextRank'))
# this week's cap: how many wins that is too (100 RP a win), in week 8 (cap Rank 12)
ex('SlashCmdList.WATCHX("plan week 8"); S, OUT = P.Now(); L = P.Lines(S, OUT)')
left = ev('OUT.capLeft')
want = "This week's cap is Rank %d, %s RP left (about %d wins)." % (ev('OUT.capRank'), "{:,}".format(left), -(-left // 100))
check(left > 100 and want in str(ev('L.cap')), "this week's cap: the RP left and how many wins (%s)" % ev('L.cap'))
ex('P.Store().games = {}; S, OUT = P.Now(); L = P.Lines(S, OUT)')
check(str(ev('L.cap')).endswith(" RP left.|r") and "about" not in str(ev('L.cap')), "…no games played yet: the RP alone (%s)" % ev('L.cap'))
# the step you're on is the game's own (2,500 to Rank 12, the guides' 2,400): 25 RP short is not "cap reached",
# and with nothing ticked the bar says the RP left, not "All set"
ex(r"""
RANK = { renownLevel = 11, renownReputationEarned = 2475, renownLevelThreshold = 2500 }
SlashCmdList.WATCHX("plan week 8")
local st = P.Store()
for k in pairs(st.pick) do st.pick[k] = false end
S, OUT = P.Now(); L = P.Lines(S, OUT)
""")
check(ev('S.rank') == 11 and ev('OUT.capRank') == 12 and ev('OUT.capLeft') == 25, "Rank 11 at 2,475 / 2,500, cap 12: 25 RP left (got %s)" % ev('OUT.capLeft'))
check("25 RP left" in str(ev('L.cap')), "…the tooltip says so (%s)" % ev('L.cap'))
ex('P.RefreshBar()')
txt = str(ev('WatchXPlanBar and WatchXPlanBar.right:GetText()'))
check(ev('OUT.games') != 0 or ("25 RP to R12" in txt and "All set" not in txt), "…the bar: 25 RP to R12, not All set (%s)" % txt)
# with games to go by: the wins on the bar, not the RP (that's under the mouse)
ex('P.Store().games = { { t = time(), won = true, rp = 10, honor = 1, secs = 600 } }; local oNow = P.Now; P.Now = function() local a, b = oNow(); b.games = 0; return a, b end; P.RefreshBar(); P.Now = oNow')
txt = str(ev('WatchXPlanBar.right:GetText()'))
check(txt == "3 wins to R12", "…a win gives 10 RP: 3 wins to R12 (%s)" % txt)
check("about how many wins the RP left is" in open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.27"')[0]
      and "about how many wins are left to this week's cap" in open(ROOT + "README.md", encoding="utf-8").read(), "What's new under 2.52.28, a README line")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("planner:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
