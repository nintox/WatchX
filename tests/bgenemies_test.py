# Battleground enemies: the other team in a list, from the scoreboard (as long as their team: 10 in Warsong Gulch, 15 in
# Arathi Basin). Each row: class icon and colour, health from what the game shows (nameplates, targets, your team's
# targets; hidden values straight to the bar and its %), DEAD until the wave, the healer +, how many of your team
# target them, your target's gold edge. A click targets them (secure rows, set out of a fight). And the game's
# scoreboard: names in class colour.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, ROGUE = { r = 1, g = 0.96, b = 0.41 }, MAGE = { r = 0.41, g = 0.8, b = 0.94 },
  PRIEST = { r = 1, g = 1, b = 1 }, DRUID = { r = 1, g = 0.49, b = 0.04 }, HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
  WARLOCK = { r = 0.58, g = 0.51, b = 0.79 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, SHAMAN = { r = 0, g = 0.44, b = 0.87 } }
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
SCORES = {}
GetNumBattlefieldScores = function() return #SCORES end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SCORES[i] end
ASKED = 0
RequestBattlefieldScoreData = function() ASKED = ASKED + 1 end
U = {}
local oN, oC = UnitName, UnitClass
UnitName = function(u) if U[u] then return U[u][1], U[u][2] end return oN(u) end
UnitClass = function(u) if U[u] then return U[u][3], U[u][3] end return oC(u) end
UnitExists = function(u) return U[u] ~= nil end
UnitIsPlayer = function(u) return U[u] ~= nil end
UnitIsEnemy = function(a, u) return U[u] ~= nil and U[u].enemy == true end
UnitCanAttack = function(a, u) return U[u] ~= nil and U[u].enemy == true end
UnitHealth = function(u) if U[u] then return U[u].hp or 100 end return 3000 end
UnitHealthMax = function(u) if U[u] then return U[u].max or 100 end return 3000 end
UnitIsDeadOrGhost = function(u) return U[u] ~= nil and U[u].dead == true end
UnitPowerType = function(u) return 0 end
GROUP = 0
GetNumGroupMembers = function() return GROUP end
IsInRaid = function() return GROUP > 5 end
CurveConstants = { ScaleTo100 = "scale" }
UnitHealthPercent = function(u, p, c) local s = {}; SECRET[s] = true; return s end
function methods:SetValue(v) self.__v = v end
function methods:GetValue() return self.__v or 0 end
function methods:SetMinMaxValues(a, b) self.__mm = { a, b } end
function methods:SetFormattedText(fmt, v) if issecretvalue(v) then self.__text = "SECRET%" else self.__text = fmt:format(v) end end
function methods:EnableMouse(v) self.__mouse = v end
function methods:IsMouseEnabled() return self.__mouse end
-- the game's scoreboard: names as FontStrings in it
WorldStateScoreFrame = CreateFrame("Frame", "WorldStateScoreFrame", UIParent)
WorldStateScoreFrame:Hide()
BOARD = {}
WorldStateScoreFrame.GetRegions = function() return unpack(BOARD) end
function methods:SetColorTexture(r, g, b, a) self.__ct = { r, g, b, a } end
TIP = {}
GameTooltip.SetOwner = function() TIP = {} end
GameTooltip.AddLine = function(self, t) TIP[#TIP + 1] = t end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def shown(): return bool(ev('WatchXBGEnemies ~= nil and WatchXBGEnemies:IsShown()'))

ENEMIES = [("Brakk Stonefist", "WARRIOR"), ("Vexmora Ashgrave", "ROGUE"), ("Ilyra Dawnmere", "MAGE"), ("Thalen Brightwood", "PRIEST"),
           ("Morwen Oakhart", "DRUID"), ("Garrick Vale", "HUNTER"), ("Seraphine Dusk", "WARLOCK"), ("Aldric Hale", "PALADIN"),
           ("Korin Tidecaller", "SHAMAN"), ("Bram Ironside", "WARRIOR")]
def scores(n_enemies, extra=()):
    rows = ['{ name = "Rikerud", classToken = "MAGE", faction = 1 }'] + ['{ name = "Friend%d Mate", classToken = "WARRIOR", faction = 1 }' % i for i in range(4)]
    names = list(ENEMIES) + [("Extra%d Foe" % i, "ROGUE") for i in range(n_enemies - len(ENEMIES))] if n_enemies > len(ENEMIES) else ENEMIES[:n_enemies]
    rows += ['{ name = "%s", classToken = "%s", faction = 0 }' % (n, c) for n, c in names] + list(extra)
    ex('SCORES = { %s }' % ", ".join(rows))
def row_of(name): return ev('(function() for i, r in ipairs(NS.BGE.rows) do if r:IsShown() and r.e and r.e.name == "%s" then return i end end return 0 end)()' % name)

ex('fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown(), "out in the world: no list")

# Warsong Gulch: 10 of them, from the scoreboard
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(shown() and ev('WatchXBGEnemies.wait:IsShown() and WatchXBGEnemies.wait:GetText()') == "Waiting for the scoreboard", "in Warsong Gulch: the list, waiting for the scoreboard (%s)" % ev('WatchXBGEnemies.wait:GetText()'))
# (on a line of its own under the title, not at the title's end: there it ran over the team's name, seen in game)
check(ev('WatchXBGEnemies.count:GetText()') == "" and ev('select(5, WatchXBGEnemies.wait:GetPoint(1))') <= -ev('NS.BGE.TOP'),
      "…under the title, not over the team's name at its end (%s)" % ev('select(5, WatchXBGEnemies.wait:GetPoint(1))'))
scores(10)
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(not ev('WatchXBGEnemies.wait:IsShown()'), "…gone once the scoreboard has come")
n = ev('(function() local n = 0 for _, r in ipairs(NS.BGE.rows) do if r:IsShown() then n = n + 1 end end return n end)()')
check(n == 10, "10 enemies on the scoreboard: 10 rows, your own team not in it (%d)" % n)
h10 = ev('WatchXBGEnemies:GetHeight()')
check(ev('WatchXBGEnemies.title:GetText()') == "Horde" and ev('WatchXBGEnemies.count:GetText()') == "10/10", "their faction and how many are alive (%s %s)" % (ev('WatchXBGEnemies.title:GetText()'), ev('WatchXBGEnemies.count:GetText()')))
check(ev('NS.BGE.rows[1].e.class') == "WARRIOR" and ev('NS.BGE.rows[10].e.class') == "WARLOCK", "in class order (%s … %s)" % (ev('NS.BGE.rows[1].e.class'), ev('NS.BGE.rows[10].e.class')))
i = row_of("Vexmora Ashgrave")
mac = str(ev('NS.BGE.rows[%d]:GetAttribute("macrotext1")' % i))
check(i > 0 and "/targetexact Vexmora Ashgrave" in mac and ev('NS.BGE.rows[%d]:GetAttribute("type1")' % i) == "macro",
      "a click targets them: the game's secure button with their name (%s)" % mac.replace("\n", " | "))
check(abs(ev('(NS.BGE.rows[%d].hp:GetStatusBarColor())' % i) - 0.6) < 0.01 and abs(ev('(select(3, NS.BGE.rows[%d].hp:GetStatusBarColor()))' % i) - 0.41 * 0.6) < 0.01,
      "…the bar in their class colour, as the Enemies list's rows (60%)")
check(ev('NS.BGE.rows[%d].alpha' % i) == 0.55 and ev('NS.BGE.rows[%d].pct:GetText()' % i) == "", "nobody has seen them yet: dimmed, no %")
check(ev('NS.BGE.Ticking()'), "a light ticker while in the battleground")
# their PvP rank: in Forever the scoreboard's honorLevel (never hidden), its badge right of the class icon
ex('for _, s in ipairs(SCORES) do if s.name == "Vexmora Ashgrave" then s.honorLevel = 7 end if s.name == "Brakk Stonefist" then s.honorLevel = 0 end end')
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
r = 'NS.BGE.rows[%d]' % row_of("Vexmora Ashgrave")
check(ev(r + '.rank:IsShown()') and (ev(r + '.rank:GetAtlas()') == "UI-Character-Info-Honor-Icon-7" or ev(r + '.rank:GetTexture()') == "Interface\\PvPRankBadges\\PvPRank07"),
      "rank 7 on the scoreboard: its badge on their row (%s)" % (ev(r + '.rank:GetAtlas()') or ev(r + '.rank:GetTexture()')))
check(ev('select(4, %s.name:GetPoint(1))' % r) > ev('select(4, NS.BGE.rows[%d].name:GetPoint(1))' % row_of("Brakk Stonefist")),
      "…their name moved over for it")
check(not ev('NS.BGE.rows[%d].rank:IsShown()' % row_of("Brakk Stonefist")), "no rank (0): no badge")
check(ev('NS.BGE.RankName(7)') == "Rank 7, Blood Guard", "its name for their team in the row's tooltip (%s)" % ev('NS.BGE.RankName(7)'))
ex('C_Texture = C_Texture or {}; C_Texture.GetAtlasInfo = function(a) if a == "UI-Character-Info-Honor-Icon-9" then return { file = 1 } end end')
ex('for _, s in ipairs(SCORES) do if s.name == "Vexmora Ashgrave" then s.honorLevel = 9 end end; fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(ev(r + '.rank:GetAtlas()') == "UI-Character-Info-Honor-Icon-9", "the game's own badge where it has one (rank 9)")

# what the game shows: a nameplate (health), your team's targets (counted), your target (gold edge)
ex('U.nameplate1 = { "Vexmora", "Ashgrave", "ROGUE", enemy = true, hp = 1500, max = 3000 }; tick(0.5)')
check(ev('NS.BGE.rows[%d].pct:GetText()' % i) == "50%" and ev('NS.BGE.rows[%d].alpha' % i) == 1, "on a nameplate: their health, bright (%s)" % ev('NS.BGE.rows[%d].pct:GetText()' % i))
check(ev('NS.BGE.rows[%d].hp:GetValue()' % i) == 1500, "…the bar says it too")
ex('GROUP = 10; U.raid1 = { "Rikerud", nil, "MAGE" }; U.raid3target = U.nameplate1; U.raid7target = U.nameplate1; tick(0.5)')
check(ev('NS.BGE.rows[%d].tgt:GetText()' % i) == "2" and ev('NS.BGE.rows[%d].tbox:IsShown()' % i), "two of your team target them: 2 on red (%s)" % ev('NS.BGE.rows[%d].tgt:GetText()' % i))
ex('U.target = U.nameplate1; fire("PLAYER_TARGET_CHANGED"); tick(0.5)')
check(ev('NS.BGE.rows[%d].sel:IsShown()' % i) and ev('NS.BGE.rows[%d].tgt:GetText()' % i) == "2", "your own target: a gold edge (not counted twice in a raid)")
ex('U.raid3target = nil; U.raid7target = nil; U.target = nil; fire("PLAYER_TARGET_CHANGED"); tick(0.5)')
check(ev('NS.BGE.rows[%d].tgt:GetText()' % i) == "" and not ev('NS.BGE.rows[%d].sel:IsShown()' % i), "…nobody now: gone")
# hidden health: the bar and the % get the game's hidden values
j = row_of("Ilyra Dawnmere")
ex('local s = {}; SECRET[s] = true; U.nameplate2 = { "Ilyra", "Dawnmere", "MAGE", enemy = true, hp = s, max = 3000 }; tick(0.5)')
check(ev('NS.BGE.rows[%d].pct:GetText()' % j) == "SECRET%" and ev('issecretvalue(NS.BGE.rows[%d].hp:GetValue())' % j), "hidden health: the game writes the % and fills the bar")
# out of sight a while: dims again, keeps the last
ex('U.nameplate1 = nil; tick(7, 0.5)')
check(ev('NS.BGE.rows[%d].alpha' % i) == 0.55 and ev('NS.BGE.rows[%d].pct:GetText()' % i) == "50%", "not seen for a while: dimmed, the last health kept")
# dead: until seen alive or the wave
ex('U.nameplate2 = { "Ilyra", "Dawnmere", "MAGE", enemy = true, dead = true }; tick(0.5)')
check(ev('NS.BGE.rows[%d].pct:GetText()' % j) == "DEAD" and ev('WatchXBGEnemies.count:GetText()') == "9/10", "dead: DEAD, one less alive (%s)" % ev('WatchXBGEnemies.count:GetText()'))
ex('U.nameplate2 = nil; tick(34, 0.5)')
check(ev('NS.BGE.rows[%d].pct:GetText()' % j) != "DEAD" and ev('WatchXBGEnemies.count:GetText()') == "10/10", "…the spirit healer's wave: back")
# healers
k = row_of("Thalen Brightwood")
check(not ev('NS.BGE.rows[%d].heal:IsShown()' % k), "a priest not known as a healer: no +")
ex('NS.SetRole("Thalen-Brightwood", nil, "healer", "the battleground\'s scoreboard"); tick(0.5)')
check(ev('NS.BGE.rows[%d].heal:IsShown()' % k), "known as a healer: the green +")

# a new one in a fight: no row till it's over (secure rows), then one
ex('COMBAT = true; U.nameplate3 = { "Newcomer", "Late", "HUNTER", enemy = true, hp = 100, max = 100 }; tick(0.5)')
check(ev('NS.BGE.byKey["Newcomer-Late"] ~= nil') and row_of("Newcomer Late") == 0, "one who shows up in a fight: known, no row yet")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.5)')
check(row_of("Newcomer Late") > 0, "…after the fight: a row")

# Arathi Basin: 15 of them – the list grows
ex('INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; U = {}; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
scores(15)
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
n = ev('(function() local n = 0 for _, r in ipairs(NS.BGE.rows) do if r:IsShown() then n = n + 1 end end return n end)()')
check(n == 15 and ev('WatchXBGEnemies:GetHeight()') > h10 and ev('WatchXBGEnemies.count:GetText()') == "15/15", "Arathi Basin, 15 of them: 15 rows, a taller list (%d)" % n)
# one leaves: off the list
ex('table.remove(SCORES); fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(ev('WatchXBGEnemies.count:GetText()') == "14/14", "one left the game: off the list (%s)" % ev('WatchXBGEnemies.count:GetText()'))
# a new battleground: none of the old game's players
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; SCORES = {}; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(ev('#NS.BGE.list') == 0, "a new game: the old one's players gone")
# Alterac Valley (40 a side): too many for the list, it isn't there at all (asked for); by its map, its name or its size
ex('BAR = CreateFrame("Frame", "WatchXPlanBar", UIParent); BAR:SetSize(240, 16); BAR:Show()')
ex('INST = { "Alterac Valley", "pvp", 0, "", 40, 0, false, 30 }; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
scores(40)
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(not shown(), "Alterac Valley: no enemy team list")
check(ev('NS.BGE.Ticking()') and ev('#NS.BGE.list') == 40, "…but its light ticker, its 40 read for the grid (%s)" % ev('#NS.BGE.list'))
ex('INST = { "Korrak\'s Revenge", "pvp", 0, "", 40, 0, false, 2197 }; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown(), "…its other map too")
ex('INST = { "Some Big Field", "pvp", 0, "", 40, 0, false, 9999 }; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown(), "…any battleground of 40 a side")

# …a small grid there instead (asked for): a square in class colour for each enemy, rows of 20, grouped by class,
# under the PvP planner bar
def grid(): return bool(ev('WatchXBGEnemyGrid ~= nil and WatchXBGEnemyGrid:IsShown()'))
def cell(i, what): return ev('WatchXBGEnemyGrid.cells[%d].%s' % (i, what))
ex('INST = { "Alterac Valley", "pvp", 0, "", 40, 0, false, 30 }; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
scores(40)
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(grid() and ev('WatchXBGEnemyGrid.count') == 40, "Alterac Valley: the enemy grid, a square for each of their 40 (%s)" % ev('WatchXBGEnemyGrid and WatchXBGEnemyGrid.count'))
check(ev('(select(2, WatchXBGEnemyGrid:GetPoint(1))) == WatchXPlanBar and (select(3, WatchXBGEnemyGrid:GetPoint(1))) == "BOTTOMLEFT"')
      and ev('(select(2, WatchXBGEnemyGrid:GetPoint(2))) == WatchXPlanBar'), "…right under the planner bar, as wide as it")
check(cell(1, 'e.name') == "Brakk Stonefist" and cell(2, 'e.name') == "Bram Ironside" and cell(40, 'e.class') == "DRUID",
      "…grouped by class, by name in each (%s, %s … %s)" % (cell(1, 'e.name'), cell(2, 'e.name'), cell(40, 'e.class')))
check(abs(cell(1, 'tex.__ct[1]') - 0.78) < 0.01 and abs(cell(40, 'tex.__ct[2]') - 0.49) < 0.01, "…each square in its class colour")
check(cell(1, 'tex.__ct[4]') < 0.5, "…none near you yet: faded (%s)" % cell(1, 'tex.__ct[4]'))
# near you, out of range, dead (asked for): bright, faded, red
ex('U.nameplate1 = { "Brakk", "Stonefist", "WARRIOR", enemy = true, hp = 100, max = 100 }; U.nameplate2 = { "Bram", "Ironside", "WARRIOR", enemy = true, hp = 100, max = 100 }; tick(0.5)')
check(cell(1, 'tex.__ct[4]') == 1 and cell(2, 'tex.__ct[4]') == 1 and cell(3, 'tex.__ct[4]') < 0.5, "on a nameplate, near you: bright, the others still faded")
ex('U.nameplate2 = nil; tick(3, 0.5)')
check(cell(2, 'tex.__ct[4]') < 0.5 and cell(1, 'tex.__ct[4]') == 1, "…gone from the nameplates a while: faded again")
ex('U.nameplate1.dead = true; tick(0.5)')
check(abs(cell(1, 'tex.__ct[1]') - 0.85) < 0.01 and cell(1, 'tex.__ct[2]') < 0.2 and cell(1, 'tex.__ct[4]') == 1, "dead: red")
ex('U.nameplate1 = nil; tick(10, 0.5)')
check(abs(cell(1, 'tex.__ct[1]') - 0.85) < 0.01, "…red until the spirit healer's wave, out of sight too")
ex('tick(30, 0.5)')
check(abs(cell(1, 'tex.__ct[1]') - 0.78) < 0.01 and cell(1, 'tex.__ct[4]') < 0.5, "…the wave came: back, faded (not near you)")
check(abs(ev('(select(4, WatchXBGEnemyGrid.cells[11]:GetPoint(1)))')) < 0.01 and ev('(select(5, WatchXBGEnemyGrid.cells[11]:GetPoint(1)))') < 0
      and ev('(select(5, WatchXBGEnemyGrid.cells[10]:GetPoint(1)))') == 0
      and abs(ev('WatchXBGEnemyGrid:GetHeight()') - (4 * ev('WatchXBGEnemyGrid.cells[1]:GetWidth()') + 6)) < 0.01,
      "…four full rows of 10 (seen in game: 20 a row too small, 14 left the last row 2 short)")
check(abs(ev('(select(4, WatchXBGEnemyGrid.cells[10]:GetPoint(1))) + WatchXBGEnemyGrid.cells[10]:GetWidth()') - ev('WatchXBGEnemyGrid:GetWidth()')) < 0.5,
      "…a row as wide as the grid (%.1f of %.1f)" % (ev('(select(4, WatchXBGEnemyGrid.cells[10]:GetPoint(1))) + WatchXBGEnemyGrid.cells[10]:GetWidth()'), ev('WatchXBGEnemyGrid:GetWidth()')))
# two of theirs not there: still the whole team's 40, the two dark at the end
h40 = ev('WatchXBGEnemyGrid:GetHeight()')
scores(38)
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(ev('WatchXBGEnemyGrid.count') == 38 and ev('WatchXBGEnemyGrid.cells[40]:IsShown()') and ev('WatchXBGEnemyGrid.cells[39].e') is None
      and ev('WatchXBGEnemyGrid.cells[38].e') is not None and ev('WatchXBGEnemyGrid.cells[40].tex.__ct[1]') < 0.2
      and ev('WatchXBGEnemyGrid:GetHeight()') == h40 and not ev('WatchXBGEnemyGrid.cells[40]:IsMouseEnabled()'),
      "38 of them: still 40 squares, the last two dark, nothing to point at there")
scores(40)
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
ex('WatchXBGEnemyGrid.cells[1]:GetScript("OnEnter")(WatchXBGEnemyGrid.cells[1])')
check(ev('TIP[1]') == "Brakk Stonefist" and "warrior" in str(ev('TIP[2]')).lower(), "…point at a square: who it is (%s, %s)" % (ev('TIP[1]'), ev('TIP[2]')))
ex('BAR:Hide(); fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(grid() and ev('(select(2, WatchXBGEnemyGrid:GetPoint(1))) ~= WatchXPlanBar'), "…no planner bar: on its own spot")
ex('BAR:Show(); NS.db.bgEnemyGrid = false; fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(not grid() and not ev('NS.BGE.Ticking()'), "…switched off: none, no ticker")
ex('NS.db.bgEnemyGrid = nil; NS.BGE.GridRefresh(); fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(grid() and ev('NS.BGE.Ticking()'), "…on again: back")
# the list there too, when ticked (asked for: "the option to show it, gone when it's off")
ex('NS.db.bgEnemiesBig = true; NS.BGE.Refresh(); fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
n = ev('(function() local n = 0 for _, r in ipairs(NS.BGE.rows) do if r:IsShown() then n = n + 1 end end return n end)()')
check(shown() and n == 40 and grid(), "Enemy team list in Alterac Valley ticked: the list there too, all 40, and the grid (%d)" % n)
ex('NS.db.bgEnemiesBig = nil; NS.BGE.Refresh(); tick(0.5)')
check(not shown() and grid() and ev('NS.BGE.Ticking()'), "…unticked: the list gone, the grid stays")
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; SCORES = {}; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(shown() and ev('NS.BGE.Ticking()'), "back in Warsong Gulch: the list again")
check(not grid(), "…and no grid")
# out of the battleground: gone, no ticker
ex('INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; INSIDE = "none"; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown() and not ev('NS.BGE.Ticking()'), "out of the battleground: gone, no ticker")
# switched off
ex('NS.db.bgEnemies = false; INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown() and not ev('NS.BGE.Ticking()'), "switched off: none in a battleground either")
ex('NS.db.bgEnemies = nil; INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; INSIDE = "none"; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')

# the example (/wx bg, Show example) and Unlock bars
ex('NS.BGTest(); tick(0.5)')
check(shown() and ev('NS.BGE.rows[3].pct:GetText()') == "DEAD" and ev('NS.BGE.rows[4].heal:IsShown()') and ev('NS.BGE.rows[2].flag:IsShown()'),
      "/wx bg: an example team, with a dead one, a healer and the flag carrier")
check(ev('NS.BGE.rows[1]:GetAttribute("macrotext1")') == "", "…its rows target nobody")
ex('tick(31, 0.5)')
check(not shown(), "…gone after 30 seconds")
ex('NS.StartMove(); tick(0.3)')
check(shown() and ev('WatchXBGEnemies:IsMouseEnabled()') and not ev('NS.BGE.rows[1]:IsMouseEnabled()'), "Unlock bars: there to drag, the rows let it through")
check(grid() and ev('WatchXBGEnemyGrid.count') == 40 and not ev('WatchXBGEnemyGrid:IsMouseEnabled()')
      and ev('WatchXBGEnemyGridLabel ~= nil and WatchXBGEnemyGridLabel:IsShown()'), "…the enemy grid too, an example of 40 with its name, moved with the planner bar")
check(ev('WatchXBGEnemyGrid.cells[3].state') == "dead" and ev('WatchXBGEnemyGrid.cells[4].state') == "far" and ev('WatchXBGEnemyGrid.cells[1].state') == "near",
      "…the example with a dead one, some far off")
ex('NS.StopMove(); BAR:Hide(); NS.StartMove(); tick(0.3)')
check(grid() and ev('WatchXBGEnemyGrid:IsMouseEnabled()'), "…no planner bar: the grid itself to drag")
ex('BAR:Show()')
ex('NS.StopMove(); tick(0.3)')
check(not shown() and not grid(), "…locked: gone again")
ex('NS.BGE.GridTest(); tick(0.5)')
check(grid(), "What's new: the grid for a while")
ex('tick(31, 0.5)')
check(not grid(), "…gone after 30 seconds")
ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"WatchXBGEnemies", "WatchXBGEnemyGrid",' in ui and 'WatchXBGEnemies = { "Enemy team", "bg"' in ui
      and 'WatchXBGEnemyGrid = { "Enemy grid", "bg"' in ui, "list and grid snap with the others, their right-click menus")
check('check("Enemy team list in Alterac Valley", "The whole list there too, all 40 of them"' in ui
      and 'Tick("Enemy team list in Alterac Valley", "The whole list there too, all 40 of them"' in open(ROOT + "SetupGuide.lua", encoding="utf-8").read(),
      "the list in Alterac Valley: its switch in Settings > Battlegrounds and in the setup guide")

# the game's scoreboard in class colours
ex('''local a, b, c, d = UIParent:CreateFontString(), UIParent:CreateFontString(), UIParent:CreateFontString(), UIParent:CreateFontString()
a:SetText("Vexmora Ashgrave"); b:SetText("|cffff2020Thalen Brightwood|r"); c:SetText("Killing Blows"); local s = {}; SECRET[s] = true; d:SetText(s)
BOARD = { a, b, c, d }
NS.score.names["Vexmora-Ashgrave"] = "ROGUE"; NS.score.names["Thalen-Brightwood"] = "PRIEST"''')
ex('WorldStateScoreFrame:Show(); tick(0.2)')
check(abs(ev('(select(3, BOARD[1]:GetTextColor()))') - 0.41) < 0.01, "the scoreboard: a name in its class colour")
check(ev('BOARD[2]:GetText()') == "|cffffffffThalen Brightwood|r", "…one coloured by the game: in ours (%s)" % ev('BOARD[2]:GetText()'))
check(ev('(BOARD[3]:GetTextColor())') == 1 and ev('BOARD[3]:GetText()') == "Killing Blows", "…other words left alone")
check(ev('NS.BGE.BoardTicking()'), "…painted again while it's open (it scrolls)")
ex('WorldStateScoreFrame:Hide(); tick(0.6)')
check(not ev('NS.BGE.BoardTicking()'), "…closed: the ticker stops")
ex('BOARD[1]:SetTextColor(1, 0.1, 0.1); NS.db.bgScoreColors = false; WorldStateScoreFrame:Show(); tick(0.2)')
check(ev('(BOARD[1]:GetTextColor())') == 1 and ev('(select(2, BOARD[1]:GetTextColor()))') == 0.1, "switched off: the game's own colours")
ex('NS.db.bgScoreColors = nil; WorldStateScoreFrame:Hide(); tick(0.6)')
# a name the scoreboard doesn't class: one met before
ex('NS.db.enemies["Olaf-Grimm"] = { name = "Olaf Grimm", class = "HUNTER" }')
check(ev('NS.BGE.ClassByName("Olaf Grimm")') == "HUNTER" and ev('NS.BGE.ClassByName("Olaf - Grimm")') == "HUNTER", "…one met before: their class from then")

# settings, the guide, What's new, README
check('check("Enemy team list", "Everyone on their team with health, healers and how many of yours target them"' in ui
      and 'check("Class colours on the scoreboard", "Each name on the game\'s scoreboard in its class colour, your own row in gold"' in ui
      and 'heading("THE ENEMY TEAM")' in ui, "its switches in Settings > Battlegrounds")
check("D().bgEnemies ~= false" in ui and "ns.BGEnemiesMove(true)" in ui and "ns.BGEnemiesMove(false)" in ui, "…the page's dot counts it, Unlock moves it")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("Enemy team list"' in sg and "the whole enemy team with their health" in sg, "the setup guide: its tick, its line")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.16"')[0]
check('"Battlegrounds: the enemy team"' in news and '"Class colours on the scoreboard"' in news, "What's new under 2.52.17")
readme = open(ROOT + "README.md", encoding="utf-8").read()
check("**Enemy team**" in readme and "scoreboard shows names in class colour" in readme, "a README line")
# a healer whose role was kept without how it was learnt: "Healer", never "Healer (nil)"
ex('''local old = NS.Role; NS.Role = function() return "healer", nil end
local r = NS.BGE.rows[1]; r:GetScript("OnEnter")(r); NS.Role = old''')
tip = [str(v) for v in (ev('TIP') or {}).values()]
check("Healer" in tip and not any("nil" in t for t in tip), "a healer, how not known: \"Healer\", no (nil) (%s)" % tip)
check("BGEnemies.lua" in open(ROOT + "WatchX.toc", encoding="utf-8").read(), "in the TOC")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("battleground enemies:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
