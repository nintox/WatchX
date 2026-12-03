# Where they are: every sighting (or fight) keeps the map and spot; KOS / WANTED ones a history of places, shared with
# guild and friends (at most once a minute each); on the world map and minimap where they were last seen, the last 10 minutes.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
SAID = {}
C_ChatInfo.SendAddonMessage = function(p, msg, chan, to) table.insert(SAID, chan .. "|" .. msg) end
IsInGuild = function() return true end
function hear(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "GUILD", from) end
function sent(s) local n = 0 for _, m in ipairs(SAID) do if m:find(s, 1, true) then n = n + 1 end end return n end
MAPID, PX, PY = 1424, 0.452, 0.621
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function(u) return MAPID end
C_Map.GetPlayerMapPosition = function(m, u) return { x = PX, y = PY } end
GetZoneText = function() return "Hillsbrad Foothills" end
GetSubZoneText = function() return "Tarren Mill" end
function pinned(k) for _, x in ipairs(NS.SeenPins()) do if x == k then return true end end return false end
''')
ex('NS.EnemyRecord("Grim-Hex", "Grim Hex").class = "ROGUE"; NS.SetKOS("Grim-Hex", true); tick(2); SAID = {}; NS.NoteWhere("Grim-Hex", "seen"); tick(1)')
check(ev('NS.db.enemies["Grim-Hex"].seenAt.m') == 1424 and abs(ev('NS.db.enemies["Grim-Hex"].seenAt.x') - 0.452) < 0.0005, "seen: the map and the spot kept")
check(ev('#NS.db.enemies["Grim-Hex"].where') == 1 and ev('NS.db.enemies["Grim-Hex"].where[1].z') == "Tarren Mill, Hillsbrad Foothills", "a KOS player: a history of places, with the place's name")
check(ev('sent("GUILD|W1~S~Grim-Hex~Grim Hex~ROGUE~Rikerud~")') == 1, "a KOS player seen: told to the guild, with the spot")
ex('SAID = {}; tick(10, 1); NS.NoteWhere("Grim-Hex", "seen"); tick(1)')
check(ev('sent("~S~Grim-Hex~")') == 0 and ev('#NS.db.enemies["Grim-Hex"].where') == 1, "seen again at once, same spot: not told again, the same place")
ex('PX, PY = 0.30, 0.80; GetSubZoneText = function() return "Southshore" end; tick(55, 5); NS.NoteWhere("Grim-Hex", "seen"); tick(1)')
check(ev('#NS.db.enemies["Grim-Hex"].where') == 2 and ev('sent("~S~Grim-Hex~")') == 1, "a minute on, somewhere else: a new place, told again")
# theirs: Kari saw him later
ex('hear("Kari-Berg", "S", "Grim-Hex", "Grim Hex", "ROGUE", "Kari-Berg", time() + 5, 1424, 455, 610, "Tarren Mill, Hillsbrad Foothills"); tick(1)')
check(ev('NS.db.enemies["Grim-Hex"].seenAt.by') == "Kari-Berg" and abs(ev('NS.db.enemies["Grim-Hex"].seenAt.y') - 0.61) < 0.0005, "Kari saw him later: where she did")
ex('hear("Ola-Nord", "S", "Grim-Hex", "Grim Hex", "ROGUE", "Kari-Berg", time() + 9, 1424, 100, 100, "")')
check(ev('NS.db.enemies["Grim-Hex"].seenAt.by') == "Kari-Berg", "a sighting told for someone else: not taken")
usual = ev('(function() local t = {} for _, u in ipairs(NS.UsualPlaces("Grim-Hex", 3)) do t[#t + 1] = u[1] .. "=" .. u[2] end return table.concat(t, ";") end)()')
check(usual.startswith("Tarren Mill, Hillsbrad Foothills=2"), "where he usually is: Tarren Mill twice, then Southshore: " + usual)
# the map
ex('NS.RefreshSeenPins()')
check(ev('pinned("Grim-Hex")'), "on the map: where he was last seen")
ex('NS.EnemyRecord("Plain-Joe", "Plain Joe"); NS.NoteWhere("Plain-Joe", "seen"); NS.RefreshSeenPins()')
check(not ev('pinned("Plain-Joe")') and ev('NS.db.enemies["Plain-Joe"].seenAt ~= nil') and ev('NS.db.enemies["Plain-Joe"].where') is None,
      "an ordinary player: his last spot kept, no history, not on the map")
check(ev('sent("~S~Plain-Joe~")') == 0, "…and not told")
ex('NS.db.kosMap = false; NS.RefreshSeenPins()')
check(not ev('pinned("Grim-Hex")'), "'KOS and WANTED on the map' off: none")
ex('NS.db.kosMap = nil; NS.RefreshSeenPins()')
check(ev('pinned("Grim-Hex")'), "back on")
# his tooltip in the lists: the last sighting, lately, usually
ex('TIPL = {}; local al = GameTooltip.AddLine; GameTooltip.AddLine = function(self, t, ...) TIPL[#TIPL + 1] = t end; NS.AddEnemyHistoryLines("Grim-Hex"); GameTooltip.AddLine = al')
tip = "\n".join(str(ev('TIPL[%d]' % i)) for i in range(1, int(ev('#TIPL')) + 1))
print("    " + tip.replace("\n", "\n    "))
check("Last seen" in tip and "(" in tip, "tooltip: last seen, where (with the spot)")
check("Lately: Tarren Mill 1 min · Southshore 1 min" in tip and "Usually: Tarren Mill 2× · Southshore 1×" in tip, "tooltip: lately and usually")
ex('tick(500, 100); NS.RefreshSeenPins()')
check(ev('pinned("Grim-Hex")'), "8 minutes on: still on the map (fainter)")
ex('tick(200, 100); NS.RefreshSeenPins()')
check(not ev('pinned("Grim-Hex")'), "10 minutes on: gone from the map")
ex('NS.db.kosMapMin = 30; NS.RefreshSeenPins()')
check(ev('pinned("Grim-Hex")') and ev('NS.MapPinMinutes()') == 30, "set to 30 minutes: back on")
ex('tick(1200, 100); NS.RefreshSeenPins()')
check(not ev('pinned("Grim-Hex")'), "…and gone after 30")
ex('NS.db.kosMapMin = 45')
check(ev('NS.MapPinMinutes()') == 10, "anything else: 10")
# the world map's own WatchX button: how many are on it; "Every one's last spot" shows them however old
ex('NS.db.kosMapMin = nil; fire("PLAYER_ENTERING_WORLD"); tick(4, 0.5)')
check(ev('WatchXMapButton ~= nil'), "a WatchX button on the world map")
check(not ev('pinned("Grim-Hex")'), "Grim seen long ago: not on it (the last 10 minutes)")
ex('NS.db.kosMapAll = true; NS.RefreshSeenPins()')
check(ev('pinned("Grim-Hex")'), "Every one's last spot: Grim too, however old")
check(str(ev('WatchXMapButton.count:GetText()')) != "", "the button says how many: " + str(ev('WatchXMapButton.count:GetText()')))
MENU = []
ex('MENUI = nil; local m = NS.ShowMenu; NS.ShowMenu = function(_, title, items) MENUI = items end; WatchXMapButton:GetScript("OnClick")(WatchXMapButton); NS.ShowMenu = m')
check(ev('#MENUI') == 7 and "Every one's last spot" in str(ev('MENUI[5][1]')) and "Guild on the map" in str(ev('MENUI[6][1]'))
      and "Share my position" in str(ev('MENUI[7][1]')),
      "its menu: on/off, 10 / 20 / 30 minutes, every one's last spot, your guild on the map, share my position")
ex('MENUI[6][2]()')
check(ev('NS.db.guildMap') == False, "…the guild line switches your guild's dots off")
ex('NS.SetGuildMap(true)')
ex('MENUI[7][2]()')
check(ev('NS.db.guildShare') == False, "…the share line hides your own spot")
ex('NS.SetGuildShare(true)')
ex('MENUI[2][2](); tick(0.1, 0.1)')
check(not ev('NS.db.kosMapAll') and not ev('pinned("Grim-Hex")'), "back to the last 10 minutes: Grim gone again")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("where:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
