# Alterac Valley's bar (asked for: "in AV we should get towers, bunkers and boss healths"): its towers and bunkers from
# the game's map pins, each with its icon, white while held, in the attacker's colour with the time till it burns while
# under attack (the game's own seconds where it gives them, else 4 minutes from when WatchX saw the attack start, or as
# long as the last one took), grey when burnt. Its bosses' health from whoever shows them (target, nameplates, your
# team's targets), dimmed when not seen for a while, Dead, ? before anyone has seen them. Shown only there, an example
# with /wx bg and Unlock bars.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() if INSIDE == "pvp" then return 1459 end return 1429 end
POIS, LEFT = {}, {}
C_AreaPoiInfo = {
  GetAreaPOIForMap = function(map) local t = {} if map == 1459 then for id in pairs(POIS) do t[#t + 1] = id end end return t end,
  GetAreaPOIInfo = function(map, id) local p = POIS[id] if p then return { areaPoiID = id, name = p[1], textureIndex = p[2], description = p[3] } end end,
  GetAreaPOISecondsLeft = function(id) return LEFT[id] or 0 end,
}
-- the towers as the game's map has them at the start: the Alliance's bunkers (11), the Horde's towers (10)
function START()
  POIS = { [1] = { "Stonehearth Bunker", 11 }, [2] = { "Icewing Bunker", 11 }, [3] = { "Dun Baldar South Bunker", 11 }, [4] = { "Dun Baldar North Bunker", 11 },
           [5] = { "Iceblood Tower", 10 }, [6] = { "Tower Point", 10 }, [7] = { "East Frostwolf Tower", 10 }, [8] = { "West Frostwolf Tower", 10 },
           [20] = { "Snowfall Graveyard", 7 } }
  LEFT = {}
end
START()
U = {}
local oN = UnitName
UnitName = function(u) if U[u] then return U[u][1] end return oN(u) end
UnitExists = function(u) return U[u] ~= nil end
UnitIsPlayer = function(u) return U[u] ~= nil and U[u].player == true end
UnitHealth = function(u) if U[u] then return U[u].hp or 100 end return 3000 end
UnitHealthMax = function(u) if U[u] then return U[u].max or 100 end return 3000 end
UnitIsDeadOrGhost = function(u) return U[u] ~= nil and U[u].dead == true end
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
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def shown(): return bool(ev('WatchXAV ~= nil and WatchXAV:IsShown()'))
def row(name): return 'WatchXAV.towers[(function() for i, r in ipairs(WatchXAV.towers) do if r.name == "%s" then return i end end end)()]' % name
def boss(name): return 'NS.AV.bossRow["%s"]' % name
def red(fs): return ev('(function() local r, g, b = %s:GetTextColor() return r > 0.9 and g < 0.5 end)()' % fs)
def white(fs): return ev('(function() local r, g, b = %s:GetTextColor() return r == 1 and g == 1 and b == 1 end)()' % fs)
def grey(fs): return ev('(function() local r, g, b = %s:GetTextColor() return r < 0.6 and g < 0.6 and b < 0.6 end)()' % fs)
def blue(fs): return ev('(function() local r, g, b = %s:GetTextColor() return b > 0.9 and r < 0.5 end)()' % fs)

ex('fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown() and not ev('NS.AV.Ticking()'), "out in the world: no bar, no ticker")
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown() and not ev('NS.AV.Ticking()'), "Warsong Gulch: none either")

# Alterac Valley: the bar, its 8 towers and bunkers held, its bosses not seen yet
ex('INST = { "Alterac Valley", "pvp", 0, "", 40, 0, false, 30 }; START(); fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
check(shown() and ev('NS.AV.Ticking()') and ev('#WatchXAV.towers') == 8, "Alterac Valley: the bar, its ticker, 8 towers and bunkers")
check(ev(row("Stonehearth Bunker") + '.label:GetText()') == "Stonehearth" and white(row("Stonehearth Bunker") + '.label')
      and ev(row("Stonehearth Bunker") + '.left:GetText()') == "" and ev(row("Iceblood Tower") + '.tex') == 10,
      "…each held: white, no time, the map's icon (%s)" % ev(row("Iceblood Tower") + '.tex'))
check(ev('(select(1, WatchXAV.towers[1]:GetPoint(1)))') == "TOPLEFT" and ev('WatchXAV.towers[1].side') == "Alliance" and ev('WatchXAV.towers[5].side') == "Horde",
      "…the Alliance's bunkers on the left, the Horde's towers on the right")
check(ev(boss("Drek'Thar") + '.pct:GetText()') == "?" and ev(boss("Vanndar Stormpike") + '.pct:GetText()') == "?", "…bosses nobody has seen: ?")

# the Horde attacks Icewing Bunker: red, 4:00 from now, counting down
ex('POIS[2][2] = 12; fire("AREA_POIS_UPDATED"); tick(1, 0.5)')
check(red(row("Icewing Bunker") + '.label') and ev(row("Icewing Bunker") + '.left:GetText()') in ("4:00", "3:59", "3:58"),
      "Icewing Bunker attacked by the Horde: red, the time till it burns (%s)" % ev(row("Icewing Bunker") + '.left:GetText()'))
ex('tick(30, 0.5)')
check(ev(row("Icewing Bunker") + '.left:GetText()') in ("3:29", "3:28", "3:27"), "…counting down (%s)" % ev(row("Icewing Bunker") + '.left:GetText()'))
ex('%s:GetScript("OnEnter")(%s)' % (row("Icewing Bunker"), row("Icewing Bunker")))
check("Under attack by the Horde, it burns in 3:2" in str(ev(row("Icewing Bunker") + '.what')), "…its tooltip says so (%s)" % ev(row("Icewing Bunker") + '.what'))
# the game's own seconds where it gives them
ex('LEFT[2] = 100; tick(1, 0.5)')
check(ev(row("Icewing Bunker") + '.left:GetText()') in ("1:40", "1:39"), "…the game's own seconds where it gives them (%s)" % ev(row("Icewing Bunker") + '.left:GetText()'))
ex('LEFT[2] = nil')
# retaken: white again, no time
ex('POIS[2][2] = 11; fire("AREA_POIS_UPDATED"); tick(1, 0.5)')
check(white(row("Icewing Bunker") + '.label') and ev(row("Icewing Bunker") + '.left:GetText()') == "", "…retaken: white again, no time")

# the Alliance attacks Iceblood Tower: blue; it burns after 250 s, learnt for the next
ex('POIS[5][2] = 9; fire("AREA_POIS_UPDATED"); tick(1, 0.5)')
check(blue(row("Iceblood Tower") + '.label') and ev(row("Iceblood Tower") + '.left:GetText()') in ("4:00", "3:59", "3:58"),
      "Iceblood Tower attacked by the Alliance: blue, its time (%s)" % ev(row("Iceblood Tower") + '.left:GetText()'))
ex('tick(249, 1); POIS[5][2] = 6; fire("AREA_POIS_UPDATED"); tick(1, 0.5)')
check(grey(row("Iceblood Tower") + '.label') and ev(row("Iceblood Tower") + '.left:GetText()') == "" and ev(row("Iceblood Tower") + '.what') == "Burnt",
      "…burnt: grey, no time")
check(ev('NS.db.avDur') in (249, 250, 251), "…how long it took kept for the next (%s)" % ev('NS.db.avDur'))
ex('POIS[6][2] = 9; fire("AREA_POIS_UPDATED"); tick(1, 0.5)')
check(ev(row("Tower Point") + '.left:GetText()') in ("4:10", "4:09", "4:08"), "…the next one counts from that (%s)" % ev(row("Tower Point") + '.left:GetText()'))
# by its description's words too
ex('POIS[7] = { "East Frostwolf Tower", 99, "In Conflict" }; fire("AREA_POIS_UPDATED"); tick(1, 0.5)')
check(blue(row("East Frostwolf Tower") + '.label'), "a pin whose icon isn't known, its description In Conflict: under attack, by the Alliance (a Horde tower)")

# a new game where one is under attack already: its colour, no time (its start not seen)
ex('START(); POIS[1][2] = 12; fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
check(red(row("Stonehearth Bunker") + '.label') and ev(row("Stonehearth Bunker") + '.left:GetText()') == "", "a new game, one under attack when you come in: red, no time")

# the bosses: whoever shows them
ex('U.target = { "Drek\'Thar", hp = 72, max = 100 }; tick(1, 0.5)')
check(ev(boss("Drek'Thar") + '.pct:GetText()') == "72%" and ev(boss("Drek'Thar") + '.bar:GetValue()') == 72 and ev(boss("Drek'Thar") + ':GetAlpha()') == 1,
      "Drek'Thar in your target: 72%, the bar too, bright")
ex('U.target = nil; tick(11, 0.5)')
check(ev(boss("Drek'Thar") + '.pct:GetText()') == "72%" and ev(boss("Drek'Thar") + ':GetAlpha()') < 1, "…not seen for a while: the last health kept, dimmed")
ex('GROUP = 20; U.raid3target = { "Vanndar Stormpike", hp = 50, max = 100 }; tick(1, 0.5)')
check(ev(boss("Vanndar Stormpike") + '.pct:GetText()') == "50%", "Vanndar in your team's target: 50%")
ex('U.raid3target = nil; U.nameplate4 = { "Captain Galvangar", dead = true, hp = 0, max = 100 }; tick(1, 0.5)')
check(ev(boss("Captain Galvangar") + '.pct:GetText()') == "Dead" and red(boss("Captain Galvangar") + '.pct'), "Galvangar dead on a nameplate: Dead, in red")
ex('U.nameplate4 = nil; local s = {}; SECRET[s] = true; U.focus = { "Captain Balinda Stonehearth", hp = s, max = 100 }; tick(1, 0.5)')
check(ev(boss("Captain Balinda Stonehearth") + '.pct.__text') == "SECRET%" and ev('issecretvalue(%s.bar:GetValue())' % boss("Captain Balinda Stonehearth")),
      "Balinda's health hidden: the game fills the bar and writes the %")
ex('U.focus = nil; U.target = { "Drek\'Thar", player = true, hp = 10, max = 100 }; tick(1, 0.5)')
check(ev(boss("Drek'Thar") + '.pct:GetText()') == "72%", "a player named like a boss: not read")
ex('U.target = nil')

# /wx bg check there
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("bg check")')
said = str(ev('table.concat(PRINTS, " ")'))
check("the game's map has 8 of its 8 towers and bunkers" in said and "Stonehearth 12" in said and "Bosses seen:" in said and "Drek'Thar" in said,
      "/wx bg check: the map's towers with their icons, the bosses seen (%s)" % said[:200])

# switched off
ex('NS.db.bgAvStatus = false; NS.AV.Refresh(); tick(1)')
check(not shown() and not ev('NS.AV.Ticking()'), "switched off: none, no ticker")
ex('NS.db.bgAvStatus = nil; NS.AV.Refresh(); tick(1)')
check(shown(), "…on again: back")

# out of it, the example (/wx bg) and Unlock bars
ex('INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; INSIDE = "none"; fire("PLAYER_ENTERING_WORLD"); tick(1)')
check(not shown() and not ev('NS.AV.Ticking()'), "out of the battleground: gone")
ex('NS.BGTest(); tick(1.5)')
check(shown() and grey(row("Stonehearth Bunker") + '.label') and red(row("Icewing Bunker") + '.label') and ev(row("Icewing Bunker") + '.left:GetText()') == "2:41"
      and ev(boss("Captain Balinda Stonehearth") + '.pct:GetText()') == "Dead", "/wx bg: an example with a burnt one, one under attack, a dead captain")
ex('tick(31, 0.5)')
check(not shown(), "…gone after 30 seconds")
ex('NS.StartMove(); tick(0.5)')
check(shown() and ev('WatchXAV:IsMouseEnabled()') and not ev('WatchXAV.towers[1]:IsMouseEnabled()') and ev('WatchXAVLabel ~= nil and WatchXAVLabel:IsShown()'),
      "Unlock bars: there to drag with its name, the rows let it through")
ex('NS.StopMove(); tick(0.5)')
check(not shown(), "…locked: gone again")

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"WatchXBGEnemyGrid", "WatchXAV" }' in ui and 'WatchXAV = { "Alterac Valley", "bg"' in ui and "ns.AVMove(true)" in ui and "ns.AVMove(false)" in ui,
      "it snaps with the others, its right-click menu, Unlock bars")
check('check("Alterac Valley towers and bosses", "Its towers and bunkers with the time till they burn, and its bosses\' health"' in ui, "its switch in Settings > Battlegrounds")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("Alterac Valley towers and bosses"' in sg, "a tick in the setup guide")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read()
check('"Alterac Valley towers and bosses"' in news, "in What's new")
check("BGAV.lua" in open(ROOT + "WatchX.toc", encoding="utf-8").read(), "in the TOC")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("alterac valley:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
