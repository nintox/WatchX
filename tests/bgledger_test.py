# The journal's Battlegrounds tab (/wx games): each game the planner sees end is kept with its Honor, Rank Points,
# marks, your rank after it and your own scoreboard line; a game left early is kept too (the planner doesn't learn
# from it); the first time, the planner's games already known; the tab's tiles, rows, tooltip and menu; the cap.
import sys
from harness import load, errors

STUBS = r'''
function UnitLevel() return 60 end
function UnitClass() return "Rogue", "ROGUE" end
function UnitFactionGroup() return "Alliance" end
HONOR = 14820
C_CurrencyInfo = { GetCurrencyInfo = function(id) if id == 1792 then return { quantity = HONOR, maxQuantity = 25000, iconFileID = 463450 } end end }
RANK = { renownLevel = 7, renownReputationEarned = 950, renownLevelThreshold = 1800 }
C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) if id == 2800 then return RANK end end }
COUNTS = { [20558] = 12, [20559] = 10, [20560] = 3, [274895] = 6 }
C_Item.GetItemCount = function(id) return COUNTS[id] or 0 end
GetItemCount = C_Item.GetItemCount
INSTANCE = "none"
function IsInInstance() return INSTANCE ~= "none", INSTANCE end
WINNER = nil
function GetBattlefieldWinner() return WINNER end
function GetRealZoneText() return INSTANCE == "pvp" and "Warsong Gulch" or "Stormwind City" end
SCORES = {}
function GetNumBattlefieldScores() return #SCORES end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SCORES[i] end
ASKED = 0
function RequestBattlefieldScoreData() ASKED = ASKED + 1 end
'''

lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# ---- the first time: the planner's games already known
ex(r'''
P, J = NS.Plan, NS.Journal
P.Store().games = {
    { t = time() - 100000, secs = 900, honor = 800, rp = 300, marks = 1, mark = "AB", won = false, bg = "Arathi Basin" },
    { t = time() - 95000, secs = 1100, honor = 1500, rp = 520, marks = 3, mark = "WSG", won = true, bg = "Warsong Gulch" },
}
L = J.BGs()
''')
check(ev('L ~= nil and #L') == 2 and ev('L[1].bg') == "Arathi Basin" and ev('L[2].honor') == 1500, "the first time: the planner's 2 games are in it")
ex('P.Store().games[3] = { t = time(), honor = 1, won = true }')
check(ev('#J.BGs()') == 2, "…only the first time (its own list after)")
ex('P.Store().games[3] = nil')

# ---- a game: in, the scoreboard, won, out
ex(r'''
INSTANCE = "pvp"; fire("PLAYER_ENTERING_WORLD")
tick(600, 10)
HONOR = HONOR + 1240; COUNTS[20558] = 15; RANK.renownReputationEarned = 1410
SCORES = { { name = "Vexmora-Realm", guid = "Player-1-0099", killingBlows = 9, honorableKills = 30, deaths = 0 },
           { name = "Rikerud", guid = "Player-1-0001", killingBlows = 4, honorableKills = 17, deaths = 2 } }
fire("UPDATE_BATTLEFIELD_SCORE")
WINNER = 1; fire("PVP_MATCH_COMPLETE")
tick(10, 1)
INSTANCE = "none"; fire("PLAYER_ENTERING_WORLD")
tick(5, 0.5)
G = J.BGs()[#J.BGs()]
''')
check(ev('#J.BGs()') == 3, "the game is kept in the journal")
check(ev('G.bg') == "Warsong Gulch" and ev('G.won') is True and ev('G.secs') == 600, "…Warsong Gulch, won, 10 minutes to the end (%s)" % ev('G.secs'))
check(ev('G.honor') == 1240 and ev('G.rp') == 460 and ev('G.marks') == 3 and ev('G.mark') == "WSG", "…+1,240 Honor, +460 RP, 3 WSG marks")
check(ev('G.rank') == 7, "…your rank after it")
check(ev('G.hk') == 17 and ev('G.kb') == 4 and ev('G.deaths') == 2, "…your own line on the scoreboard (not the other player's)")
check(ev('ASKED') >= 1, "the match over: the last scoreboard asked for")
check(ev('#P.Store().games') == 3, "the planner learns from it too")

# by name when the guid isn't there (an older scoreboard)
ex(r'''
WINNER = nil
INSTANCE = "pvp"; fire("PLAYER_ENTERING_WORLD")
SCORES = { { name = "Rikerud-Realm", killingBlows = 1, honorableKills = 5, deaths = 6 } }
fire("UPDATE_BATTLEFIELD_SCORE")
WINNER = 0; fire("UPDATE_BATTLEFIELD_SCORE")
tick(300, 10)
INSTANCE = "none"; fire("PLAYER_ENTERING_WORLD")
tick(5, 0.5)
G = J.BGs()[#J.BGs()]
''')
check(ev('G.won') is False and ev('G.hk') == 5 and ev('G.deaths') == 6, "lost, your line found by name")

# left before the end: kept, as left; not learned from
ex(r'''
WINNER = nil; SCORES = {}
INSTANCE = "pvp"; fire("PLAYER_ENTERING_WORLD")
tick(120, 10)
INSTANCE = "none"; fire("PLAYER_ENTERING_WORLD")
tick(5, 0.5)
G = J.BGs()[#J.BGs()]
''')
check(ev('#J.BGs()') == 5 and ev('G.won') is None and ev('G.hk') is None, "left early: kept in the journal, as left, no scoreboard")
check(ev('#P.Store().games') == 4, "…the planner doesn't learn from it")

# ---- the tab
ex('SlashCmdList.WATCHX("games"); tick(1, 0.5)')
V = 'WatchXJournal.views.bgs'
check(ev('WatchXJournal:IsShown()') and ev('J.view') == "bgs" and ev(V + ':IsShown()') and not ev('WatchXJournal.views.runs:IsShown()'),
      "/wx games: the journal on Battlegrounds")
check(any(ev('WatchXJournal.tabs[%d].fs:GetText()' % i) == "Battlegrounds" for i in range(1, int(ev('#WatchXJournal.tabs')) + 1)), "…its tab")
check(ev(V + '.tiles.games.value:GetText()') == "5" and ev(V + '.tiles.games.sub:GetText()') == "2 won, 2 lost",
      "GAMES: 5, 2 won and 2 lost (%s, %s)" % (ev(V + '.tiles.games.value:GetText()'), ev(V + '.tiles.games.sub:GetText()')))
honor = 800 + 1500 + 1240 + int(ev('J.BGs()[4].honor'))
check(ev(V + '.tiles.honor.value:GetText()').replace(",", "") == str(honor), "HONOR: all of it (%s)" % ev(V + '.tiles.honor.value:GetText()'))
check("a game" in str(ev(V + '.tiles.rp.sub:GetText()')), "RANK POINTS: about how many a game (%s)" % ev(V + '.tiles.rp.sub:GetText()'))
check(ev(V + '.tiles.day.value:GetText()') == "3 games" and "Honor" in str(ev(V + '.tiles.day.sub:GetText()')),
      "LAST 24 HOURS: the 3 today, their Honor (%s, %s)" % (ev(V + '.tiles.day.value:GetText()'), ev(V + '.tiles.day.sub:GetText()')))
def cell(r, c): return str(ev(V + '.rows[%d].c[%d]:GetText()' % (r, c)))
check("Left" in cell(1, 4) and cell(1, 1) == "Warsong Gulch", "the latest first: left early (%s)" % cell(1, 4))
check("Won" in cell(3, 4) and cell(3, 5).replace(",", "") == "1240" and cell(3, 6) == "460" and cell(3, 7) == "3", "a won game: Won, its Honor, RP, marks")
check(cell(3, 8) == "17" and cell(3, 9) == "4" and cell(3, 10) == "2", "…its HK, KB and deaths")
check(cell(3, 3) == "10m", "…how long, short (%s)" % cell(3, 3))
check("Lost" in cell(5, 4) and "–" in cell(5, 8), "the planner's old games: no scoreboard, a dash")
check(not ev(V + '.rows[6]:IsShown()') and not ev(V + '.none:IsShown()'), "five rows, no 'none yet'")
ex('local r = WatchXJournal.views.bgs.rows[3]; TIP = nil; NS.Kit.Tip = function(o, title, ...) TIP = { title, ... } end; r:GetScript("OnEnter")(r)')
tip = " | ".join(str(v) for v in ev('TIP').values())
check(tip.startswith("Warsong Gulch") and "Won" in tip and "1240 Honor" in tip.replace(",", "") and "460 Rank Points" in tip, "its tooltip: won, Honor, RP")
check("3 Warsong Gulch marks" in tip and "Rank 7 after it" in tip and "17 honorable kills | 4 killing blows | 2 deaths" in tip, "…the marks, your rank, the scoreboard (%s)" % tip)
check(": " not in tip, "…no colon fragments in it")

# right-click: take it off
ex(r'''
NS.ShowMenu = function(o, title, items) MENU = items end
local r = WatchXJournal.views.bgs.rows[1]; r:GetScript("OnClick")(r, "RightButton")
''')
check(ev('MENU ~= nil and MENU[1][1]') == "Take this game off the journal", "right-click: take it off")
ex('MENU[1][2]()')
check(ev('#J.BGs()') == 4 and ev('J.BGs()[4].won') is False, "…it's gone")

# none yet
ex('BACK = NS.db.journal[J.Key()].bgs; NS.db.journal[J.Key()].bgs = {}; J.Paint()')
check(ev(V + '.none:IsShown()') and not ev(V + '.rows[1]:IsShown()') and ev(V + '.tiles.games.sub:GetText()') == "none yet", "no games: 'none yet'")
ex('NS.db.journal[J.Key()].bgs = BACK; J.Paint()')

# the cap
ex('for i = 1, 305 do J.AddBG({ t = time(), bg = "Alterac Valley", won = true, honor = 1 }) end')
check(ev('#J.BGs()') == ev('J.BGS_MAX') == 300, "kept: the last 300")
ex('SlashCmdList.WATCHX("games")')
check(not ev('WatchXJournal:IsShown()'), "/wx games again: shut")

# Settings > Journal says so; the guide; What's new
ex('NS.OpenSettings(); tick(0.3, 0.1); NS.OpenWindow("journal"); tick(0.3, 0.1)')
check(ev('WatchXJournalOptions:IsShown()'), "Settings > Journal")
src = open(__import__("os").path.join(__import__("os").path.dirname(__file__), "..", "Journal.lua")).read()
check("/wx games|r your battlegrounds" in src and "Battlegrounds:|r Each game you play" in src, "…its note: the battlegrounds and /wx games")
guide = open(__import__("os").path.join(__import__("os").path.dirname(__file__), "..", "SetupGuide.lua")).read()
check("/wx games|r lists each game" in guide, "the setup guide's Battlegrounds page: /wx games")
news = open(__import__("os").path.join(__import__("os").path.dirname(__file__), "..", "WhatsNew.lua")).read()
check('"Journal: every battleground you play"' in news.split('v = "2.52.11"')[0], "What's new under 2.52.12")

# the board asked again every few seconds: your row where it was looked at first, not the whole board each time
ex(r'''
SCORES = {}
for i = 1, 40 do SCORES[i] = { name = "Other" .. string.char(64 + (i % 26) + 1) .. "-Realm", guid = "Player-1-1" .. i, killingBlows = 0 } end
SCORES[30] = { name = "Rikerud", guid = "Player-1-0001", killingBlows = 3, honorableKills = 9, deaths = 1 }
local st = P.Store(); local was = st.cur; st.cur = { kb = 0 }
ASKED = 0
local oG = C_PvP.GetScoreInfo
C_PvP.GetScoreInfo = function(i) ASKED = ASKED + 1 return oG(i) end
P.MyScore(); FIRST = ASKED; ASKED = 0; P.MyScore(); KB = st.cur.kb
C_PvP.GetScoreInfo = oG; st.cur = was
''')
check(ev('KB') == 3 and ev('FIRST') <= 31, "your score found on the board (%s, %s rows asked)" % (ev('KB'), ev('FIRST')))
check(ev('ASKED') <= 1, "your score read again: your row first, not the whole board (%s, first %s)" % (ev('ASKED'), ev('FIRST')))
e = errors(ev)
check(not e, "no Lua errors " + str(e[:3]))
print("\n%d failed" % len(fails) if fails else "\nall passed")
sys.exit(1 if fails else 0)
