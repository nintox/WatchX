# Who's online on the world map (GuildMap.lua): a button beside WatchX's; its list – your guild and friends online
# who run WatchX (Battle.net friends in this game too; anyone without WatchX left out), guild first, a search on top
# (a name or a zone), a click beside it closes it; name in class colour, level, zone; offline, the phone app and you
# left out, a friend in your guild once. Click a name: the map turns to them – a WatchX member: their own map, their dot
# pulses; anyone else: the zone the game says (the zone, not a same-named cave; a dungeon: the zone it's in); a zone with
# no map: said so. Right-click: whisper. Fresh from the game as it opens, and while it's open. Off: no button.
import sys
from harness import load, errors

STUBS = r'''
WatchXDB = { wizardSeen = true }
function IsInGuild() return true end
-- name, rank, rankIndex, level, class, zone, note, officer note, online, status, class key, points, rank, phone app
ROSTER = {
  { "Fyar-Stone", "", 0, 60, "Shaman", "Orgrimmar", "", "", true, 0, "SHAMAN", 0, 0, false },
  { "Bram-Stone", "", 0, 40, "Warrior", "Dustwallow Marsh", "", "", true, 0, "WARRIOR", 0, 0, false },
  { "Goggen-Stone", "", 0, 52, "Shaman", "Zul'Farrak", "", "", true, 0, "SHAMAN", 0, 0, false },
  { "Akton-Stone", "", 0, 60, "Rogue", "Tanaris", "", "", false, 0, "ROGUE", 0, 0, false },
  { "Phone-Stone", "", 0, 60, "Mage", "Remote Chat", "", "", true, 0, "MAGE", 0, 0, true },
  { "Rikerud-Berg", "", 0, 48, "Mage", "Dustwallow Marsh", "", "", true, 0, "MAGE", 0, 0, false },
  { "Odd-Stone", "", 0, 30, "Priest", "Somewhere Odd", "", "", true, 0, "PRIEST", 0, 0, false },
  { "Plain-Stone", "", 0, 50, "Hunter", "Tanaris", "", "", true, 0, "HUNTER", 0, 0, false },   -- (no WatchX)
}
function GetNumGuildMembers() return #ROSTER, #ROSTER end
function GetGuildRosterInfo(i) local r = ROSTER[i] if r then return unpack(r, 1, 14) end end
ASKED = { roster = 0, friends = 0 }
C_GuildInfo = C_GuildInfo or {}
C_GuildInfo.GuildRoster = function() ASKED.roster = ASKED.roster + 1 end
FRIENDS = {
  { name = "Lys", level = 44, className = "Priest", area = "Tanaris", connected = true },
  { name = "Fyar", level = 60, className = "Shaman", area = "Orgrimmar", connected = true },   -- (in the guild too)
  { name = "Sovende", level = 20, className = "Druid", area = "Darnassus", connected = false },
  { name = "Nils", level = 25, className = "Mage", area = "Tanaris", connected = true },   -- (no WatchX)
}
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end,
  ShowFriends = function() ASKED.friends = ASKED.friends + 1 end }
WOW_PROJECT_ID, BNET_CLIENT_WOW = 99, "WoW"
BNET = {
  { gameAccountInfo = { isOnline = true, clientProgram = "WoW", wowProjectID = 99, characterName = "Kari", characterLevel = 33, className = "Hunter", areaName = "Tanaris" } },
  { gameAccountInfo = { isOnline = true, clientProgram = "WoW", wowProjectID = 1, characterName = "Retail", characterLevel = 80, className = "Hunter", areaName = "Dornogal" } },
}
function BNGetNumFriends() return #BNET, #BNET end
C_BattleNet = { GetFriendAccountInfo = function(i) return BNET[i] end }
-- the world: Azeroth › Kalimdor › Dustwallow Marsh (and a cave of the same name), Tanaris › Zul'Farrak; Orgrimmar
MAPS = {
  [947] = { name = "Azeroth", mapType = 1, parentMapID = 0 },
  [1414] = { name = "Kalimdor", mapType = 2, parentMapID = 947 },
  [1445] = { name = "Dustwallow Marsh", mapType = 3, parentMapID = 1414 },
  [2001] = { name = "Dustwallow Marsh", mapType = 5, parentMapID = 1445 },
  [1446] = { name = "Tanaris", mapType = 3, parentMapID = 1414 },
  [219] = { name = "Zul'Farrak", mapType = 4, parentMapID = 1446 },
  [1454] = { name = "Orgrimmar", mapType = 3, parentMapID = 1414 },
}
C_Map.GetBestMapForUnit = function() return 1445 end
C_Map.GetMapInfo = function(m) local i = MAPS[m] if i then return { name = i.name, mapType = i.mapType, parentMapID = i.parentMapID, mapID = m } end end
C_Map.GetMapChildrenInfo = function(root)
  local t = {} for id, i in pairs(MAPS) do if id ~= root then t[#t + 1] = { name = i.name, mapID = id, mapType = i.mapType } end end
  table.sort(t, function(a, b) return a.mapID > b.mapID end) return t end
WorldMapFrame.ScrollContainer = NewFrame("Frame", nil, WorldMapFrame); WorldMapFrame.ScrollContainer.__h = 600
function WorldMapFrame.ScrollContainer:GetTop() return 700 end
function WorldMapFrame.ScrollContainer:GetBottom() return 100 end
MAPID = nil
function WorldMapFrame:SetMapID(m) MAPID = m end
TOLD = nil
function ChatFrame_SendTell(n) TOLD = n end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
local HBDP = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
if HBDP then HBDP.AddWorldMapIconMap = function() return true end; HBDP.AddMinimapIconMap = function() return true end end
function hear(m, from) fire("CHAT_MSG_ADDON", "WatchXPos", m, "GUILD", from) end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
SAID = {}
C_ChatInfo.SendAddonMessage = function(p, msg, chan, to) table.insert(SAID, chan .. "|" .. tostring(to) .. "|" .. msg) end
function wax(from, chan, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), chan or "GUILD", from) end
function sent(s) local n = 0 for _, m in ipairs(SAID) do if m:find(s, 1, true) then n = n + 1 end end return n end
''')
W = 'NS.GuildMap.Who'
# Bram runs WatchX: his spot came by the guild channel
ex('hear("P\\t1445\\t4000\\t6000\\tWARRIOR\\t40\\tabcdef", "Bram-Stone")')
# who else runs WatchX: heard on the guild channel (an answer to a hello), and friends by whisper
ex('wax("Fyar-Stone", "GUILD", "I", "2.48.1"); wax("Goggen-Stone", "GUILD", "I", "2.48.0"); wax("Odd-Stone", "GUILD", "I", "2.48.1")')
ex('wax("Akton-Stone", "GUILD", "I", "2.48.1"); wax("Kari-Fjell", "WHISPER", "I", "2.48.1")')
# a friend's hello: "here too" back to them alone (once a minute) – a stranger's: nothing
ex('SAID = {}; wax("Lys", "WHISPER", "H", "987", "2.48.1"); tick(2, 0.5)')
check(ev('sent("WHISPER|Lys|W1~I~")') == 1, "a friend's hello by whisper: 'here too' back to them alone")
ex('SAID = {}; wax("Lys", "WHISPER", "H", "988", "2.48.1"); wax("Stranger-Far", "WHISPER", "H", "989", "2.48.1"); tick(2, 0.5)')
check(ev('sent("~I~")') == 0, "…again within the minute, or a stranger's: no answer")
# the map opens
ex('WorldMapFrame:Hide(); WorldMapFrame:Show(); tick(0.5, 0.1)')
check(ev('WatchXWhoButton ~= nil and WatchXWhoButton:IsShown()'), "the map opened: a Who's online button on it")
check(ev('WatchXMapButton == nil or (WatchXWhoButton:GetPoint(1)) == "TOPLEFT" and select(2, WatchXWhoButton:GetPoint(1)) == WatchXMapButton'),
      "…beside WatchX's own button (it goes where that one goes)")
check(ev('WatchXWhoButton.count:GetText()') == 6, "…its count: 6 online with WatchX (no WatchX, offline, the phone app and you left out)")
# the list
ex('WatchXWhoButton:GetScript("OnClick")(WatchXWhoButton, "LeftButton"); tick(0.3, 0.1)')
check(ev('WatchXWhoList:IsShown()'), "click: the list")
check(ev('ASKED.roster') >= 1 and ev('ASKED.friends') >= 1, "…the game's roster and friends list asked for fresh")
check("With WatchX" in str(ev('WatchXWhoList.title:GetText()')) and "4 guild · 2 friends" in str(ev('WatchXWhoList.title:GetText()')),
      "…'With WatchX 4 guild · 2 friends' (a friend in your guild counted once)")
ex(r'''
function shown() local t = {}
  for _, f in ipairs(FRAMES) do if f.__parent == WatchXWhoList and f.head and f.__shown then
    t[#t + 1] = f.e and f.e.name or ("#" .. (f.head:GetText() or "")) end end return table.concat(t, ",") end
function row(n) for _, f in ipairs(FRAMES) do if f.__parent == WatchXWhoList and f.e and f.e.name == n and f.__shown then return f end end end
''')
lst = ev('shown()')
print("    " + str(lst))
check(lst == "#GUILD · 4,Bram-Stone,Fyar-Stone,Goggen-Stone,Odd-Stone,#FRIENDS · 2,Kari,Lys",
      "…guild first, then friends (Battle.net in this game too, not another game), by name; Plain and Nils (no WatchX) left out")
# the search: a name or a zone
ex('local s = WatchXWhoList.search; s:SetText("tanar"); s:GetScript("OnTextChanged")(s); tick(0.3, 0.1)')
check(ev('shown()') == "#FRIENDS · 2,Kari,Lys", "search 'tanar': those in Tanaris – " + str(ev('shown()')))
ex('local s = WatchXWhoList.search; s:SetText("GOG"); s:GetScript("OnTextChanged")(s); tick(0.3, 0.1)')
check(ev('shown()') == "#GUILD · 1,Goggen-Stone", "search 'GOG': Goggen (a name, any case)")
ex('local s = WatchXWhoList.search; s:SetText("zzz"); s:GetScript("OnTextChanged")(s); tick(0.3, 0.1)')
check(ev('WatchXWhoList.empty:IsShown()') and "No one by that name" in str(ev('WatchXWhoList.empty:GetText()')), "…no match: said so")
ex('local s = WatchXWhoList.search; s:SetText(""); s:GetScript("OnTextChanged")(s); tick(0.3, 0.1)')
check(ev('shown()') == lst, "…emptied: everyone again")
# a click beside the list closes it; on it, or on its button, not
ex('WatchXWhoList.IsMouseOver = function() return true end; fire("GLOBAL_MOUSE_DOWN", "LeftButton")')
check(ev('WatchXWhoList:IsShown()'), "a click on the list: it stays")
ex('WatchXWhoList.IsMouseOver = nil; WatchXWhoButton.IsMouseOver = function() return true end; fire("GLOBAL_MOUSE_DOWN", "LeftButton")')
check(ev('WatchXWhoList:IsShown()'), "a click on its button: left to the button (it toggles)")
ex('WatchXWhoButton.IsMouseOver = nil; fire("GLOBAL_MOUSE_DOWN", "LeftButton")')
check(not ev('WatchXWhoList:IsShown()'), "a click beside it: closed")
ex('fire("GLOBAL_MOUSE_DOWN", "LeftButton"); WatchXWhoButton:GetScript("OnClick")(WatchXWhoButton, "LeftButton"); tick(0.3, 0.1)')
check(ev('WatchXWhoList:IsShown()') and ev('shown()') == lst, "…opened again with its button")
check(ev('(WatchXWhoList:GetPoint(1))') == "TOPLEFT" and ev('select(2, WatchXWhoList:GetPoint(1)) == WatchXWhoButton'),
      "…hanging beside the button (not over the game's buttons in the map's corner)")
check(ev('row("Bram-Stone").zone:GetText()') == "Dustwallow Marsh" and "40" in str(ev('row("Bram-Stone").name:GetText()')),
      "…a row: name, level, zone")
check(ev('row("Bram-Stone").dot:IsShown()') and not ev('row("Fyar-Stone").dot:IsShown()'), "…a green dot: WatchX knows their exact spot")
# click: the map turns to them
ex('MAPID = nil; local r = row("Bram-Stone"); r:GetScript("OnClick")(r, "LeftButton")')
check(ev('MAPID') == 1445, "click a WatchX member: the map turns to their map")
check(ev('NS.GuildMap.members["Bram-Stone"].pins.world.ping ~= nil') and ev('NS.GuildMap.members["Bram-Stone"].pins.world.pingAnim:IsPlaying()'),
      "…their dot pulses")
check("pulses" in str(ev('WatchXWhoList.foot:GetText()')), "…and the list says so")
ex('tick(5, 0.5)')
check(not ev('NS.GuildMap.members["Bram-Stone"].pins.world.pingAnim:IsPlaying()'), "…for a few seconds")
ex('MAPID = nil; local r = row("Fyar-Stone"); r:GetScript("OnClick")(r, "LeftButton")')
check(ev('MAPID') == 1454 and "somewhere in Orgrimmar" in str(ev('WatchXWhoList.foot:GetText()')),
      "no spot shared: the zone the game says ('somewhere in Orgrimmar')")
ex('MAPID = nil; local r = row("Goggen-Stone"); r:GetScript("OnClick")(r, "LeftButton")')
check(ev('MAPID') == 1446, "in a dungeon (Zul'Farrak): the zone it's in (Tanaris)")
ex('NS.GuildMap.members["Bram-Stone"] = nil; MAPID = nil; local r = row("Bram-Stone"); r:GetScript("OnClick")(r, "LeftButton")')
check(ev('MAPID') == 1445, "a zone and a cave of the same name: the zone")
ex('MAPID = nil; local r = row("Odd-Stone"); r:GetScript("OnClick")(r, "LeftButton")')
check(ev('MAPID') is None and "no map for it" in str(ev('WatchXWhoList.foot:GetText()')), "a zone with no map: said so, the map left as it is")
ex('local r = row("Kari"); r:GetScript("OnClick")(r, "RightButton")')
check(ev('TOLD') == "Kari", "right-click: whisper")
# in a fight: the map isn't turned (the game blocks its pins then) – it turns when the fight's over
ex('hear("P\\t1446\\t4000\\t6000\\tWARRIOR\\t40\\tabcdef", "Bram-Stone"); MAPID = nil; COMBAT = true; local r = row("Bram-Stone"); r:GetScript("OnClick")(r, "LeftButton")')
check(ev('MAPID') is None and "when it's over" in str(ev('WatchXWhoList.foot:GetText()')), "in a fight: the map left as it is, and it says so")
ex('tick(1, 0.1); COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.5, 0.1)')
check(ev('MAPID') == 1446 and ev('NS.GuildMap.members["Bram-Stone"].pins.world.pingAnim:IsPlaying()'), "…the fight over: the map turns to them, the dot pulses")
ex('MAPID = nil; COMBAT = true; NS.TurnMap(1454); WorldMapFrame:Hide(); COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.5, 0.1); WorldMapFrame:Show()')
check(ev('MAPID') is None, "…the map closed meanwhile: nothing")
# the game blocks something of WatchX's: said once, logged with what WatchX was doing
ex('CHATLINES = {}; fire("ADDON_ACTION_BLOCKED", "WatchX", "Button:SetPassThroughButtons()"); fire("ADDON_ACTION_BLOCKED", "WatchX", "Button:SetPassThroughButtons()")')
check(sum(1 for l in ev('CHATLINES').values() if "The game blocked" in str(l)) == 1, "a block: said once a session, not a line each time")
# while it's open: the game's news comes in
ex('ROSTER[4][9] = true; fire("GUILD_ROSTER_UPDATE"); tick(1.2, 0.1)')
check("Akton-Stone" in str(ev('shown()')), "someone logs on while it's open: in the list within a second")
# closed and opened with the map
ex('WorldMapFrame:Hide()')
check(ev('WatchXWhoList:IsShown()'), "(the list stays open with the map closed – the game hides it with the map)")
# /wx online
ex('CHATLINES = {}; SlashCmdList.WATCHX("online")')
check(ev('said("5 in your guild and 2 friends are online with WatchX")') and ev('said("Bram")') and ev('said("Orgrimmar")')
      and ev('said("2 online without it")') and not ev('said("Plain")'), "/wx online: the list in the chat (without WatchX: a count)")
# off
ex('WorldMapFrame:Show(); NS.SetWhoButton(false); tick(0.5, 0.1)')
check(not ev('WatchXWhoButton:IsShown()') and not ev('WatchXWhoList:IsShown()'), "switched off: no button, no list")
ex('NS.SetWhoButton(true); WorldMapFrame:Hide(); WorldMapFrame:Show(); tick(0.5, 0.1)')
check(ev('WatchXWhoButton:IsShown()'), "…on: back")
# no guild, no friends: an empty list says so
ex('ROSTER, FRIENDS, BNET = {}, {}, {}; WatchXWhoList:Hide(); WatchXWhoList:Show(); tick(0.3, 0.1)')
check(ev('WatchXWhoList.empty:IsShown()') and "0 guild · 0 friends" in str(ev('WatchXWhoList.title:GetText()')), "no one online: said so")
ex('ROSTER = { { "Plain-Stone", "", 0, 50, "Hunter", "Tanaris", "", "", true, 0, "HUNTER", 0, 0, false } }; WatchXWhoList:Hide(); WatchXWhoList:Show(); tick(0.3, 0.1)')
check("1 online without it" in str(ev('WatchXWhoList.empty:GetText()')), "only some without WatchX: '(1 online without it)'")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("who's online: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
