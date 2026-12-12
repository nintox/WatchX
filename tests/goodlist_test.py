# Good to play with: the other way round from Avoid – players on your side you'd gladly group with again. /wx good
# Name: note; right-click a player (the game's menu, WatchX's own): Good, a note right away; one list or the other
# (Good takes them off Avoid, Avoid off Good); a friendly player's record (no KOS, no fights). The Enemies window's Good
# tab beside Avoid: its tiles, the rows, the card with Invite and Whisper. Their tooltip: "Good to play with"; their
# chat lines a green [Good] (off: none). Kept when old players are pruned. Settings > Avoid & Good, the setup guide,
# a title button, What's new.
import sys
from harness import load, errors, ui_source

lua, ex, ev = load(extra_stubs=r'''
MENUFN = {}
Menu = { ModifyMenu = function(tag, fn) MENUFN[tag] = fn end }
TIPFN = {}
Enum = Enum or {}
Enum.TooltipDataType = Enum.TooltipDataType or { Unit = 2 }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) TIPFN[#TIPFN + 1] = fn end }
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
function gamemenu(ctx)
  local out = {}
  local root = { CreateDivider = function() end, CreateTitle = function() end,
    CreateButton = function(self, text, fn) out[#out + 1] = (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")); BTN = BTN or {}; BTN[out[#out]] = fn end }
  MENUFN["MENU_UNIT_PLAYER"](nil, root, ctx)
  return table.concat(out, " / ")
end
function rows() local t = {} for _, r in ipairs(WatchXHistory.lp.rows) do if r:IsShown() then t[#t + 1] = r.name:GetText() end end return table.concat(t, ",") end
function tiles() local t = {} for i, x in ipairs(WatchXHistory.lp.tiles) do t[#t + 1] = tostring(x.value:GetText()) .. " " .. tostring(x.label:GetText()) end return table.concat(t, " | ") end
function btns() local t = {} for _, b in ipairs(WatchXHistory.lp.card.btns) do if b:IsShown() then t[#t + 1] = (tostring(b:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end end return table.concat(t, ",") end
function press(text) for _, b in ipairs(WatchXHistory.lp.card.btns) do if b:IsShown() and tostring(b:GetText()):find(text, 1, true) then b:GetScript("OnClick")(b) return true end end end
POPUP = nil
StaticPopup_Show = function(which, a, b, c) POPUP = { which, a, c } end
''')

# /wx good Name: note
ex('SlashCmdList.WATCHX("good Kari Heal: great healer")')
check(ev('NS.db.enemies["Kari-Heal"] ~= nil and NS.db.enemies["Kari-Heal"].good') is True, "/wx good Kari Heal: on the good list")
check(ev('NS.db.enemies["Kari-Heal"].note') == "great healer", "…with the note")
check(ev('NS.IsEnemyRecord("Kari-Heal", NS.db.enemies["Kari-Heal"])') is False, "…a friendly player's record (not an enemy)")
check(ev('select(2, NS.Good("Kari Heal"))') == "Kari-Heal" and ev('select(2, NS.Good("Kari Heal-Firemaw"))') == "Kari-Heal",
      "found by the name chat gives – with its realm or not")
check(ev('(NS.Good("Ola Nord"))') is None, "…one not on it: nothing")
# one list or the other
ex('NS.SetAvoid("Kari-Heal", true)')
check(ev('NS.db.enemies["Kari-Heal"].avoid') is True and not ev('NS.db.enemies["Kari-Heal"].good') and ev('NS.Good("Kari Heal")') is None,
      "put on Avoid: off the good list")
ex('NS.SetGood("Kari-Heal", true)')
check(ev('NS.db.enemies["Kari-Heal"].good') is True and not ev('NS.db.enemies["Kari-Heal"].avoid') and ev('NS.Avoided("Kari Heal")') is None,
      "…Good again: off Avoid")

# their chat lines: a green [Good]
ex('_, M1 = NS.GoodChatFilter(nil, "CHAT_MSG_CHANNEL", "LF healer for Deadmines", "Kari Heal")')
check(str(ev('M1')).startswith("|cff40ff40[Good]|r LF healer"), "their chat line: a green [Good] in front (%s)" % ev('M1'))
ex('_, M2 = NS.GoodChatFilter(nil, "CHAT_MSG_CHANNEL", "LF healer", "Ola Nord")')
check(ev('M2') == "LF healer", "…someone else's: as it was")
ex('NS.db.goodChat = false; _, M3 = NS.GoodChatFilter(nil, "CHAT_MSG_CHANNEL", "hi", "Kari Heal"); NS.db.goodChat = nil')
check(ev('M3') == "hi", "…switched off: nothing in front")
ex('SECRET["Hidden Author"] = true; _, M4 = NS.GoodChatFilter(nil, "CHAT_MSG_SAY", "hi", "Hidden Author")')
check(ev('M4') == "hi", "…a hidden author (a secret): left alone, no error")

# the game's right-click menu: Good for a friendly player, before Avoid; a note right away
ex(r'''
FRIEND = {}
local oE, oP, oA, oN = UnitExists, UnitIsPlayer, UnitCanAttack, UnitName
UnitExists = function(u) return FRIEND[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return FRIEND[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) if FRIEND[u] ~= nil then return FRIEND[u] == "enemy" end return oA(a, u) end
UnitName = function(u) if FRIEND[u] ~= nil then return FRIEND[u .. "name"], FRIEND[u .. "last"] end return oN(u) end   -- (Forever: "First", "Last")
FRIEND.target = "friend"; FRIEND.targetname = "Tor"; FRIEND.targetlast = "Tank"
''')
g = str(ev('gamemenu({ unit = "target" })'))
print("    game menu, friendly:", g)
check("Good – good to play with" in g and g.index("Good") < g.index("Avoid"), "the game's menu on a friendly player: Good, before Avoid")
ex('BTN["Good – good to play with"]()')
check(ev('NS.db.enemies["Tor-Tank"] and NS.db.enemies["Tor-Tank"].good') is True and ev('POPUP and POPUP[1]') == "WATCHX_NOTE",
      "…click it: on the good list, a note asked for right away")
g = str(ev('gamemenu({ unit = "target" })'))
check("Take off Good" in g, "…again: Take off Good (%s)" % g)
ex('FRIEND.target = "enemy"; FRIEND.targetname = "Vex"; FRIEND.targetlast = "Ash"')
g = str(ev('gamemenu({ unit = "target" })'))
check("Good" not in g, "an enemy: no Good (%s)" % g)
# WatchX's own menu on a friendly record
ex(r'''
SHOWN = nil
local oS = NS.ShowMenu
NS.ShowMenu = function(anchor, title, items) SHOWN = {} for _, it in ipairs(items) do SHOWN[#SHOWN + 1] = (tostring(it[1]):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end end
NS.EnemyMenu(UIParent, "Tor-Tank")
NS.ShowMenu = oS
''')
m = " / ".join(str(x) for x in ev('SHOWN').values())
check("Take off Good" in m and "Avoid" in m, "WatchX's own menu on one: Take off Good, Avoid (%s)" % m)

# the tooltip
ex(r'''
TIPLINES = {}
GameTooltip.AddLine = function(self, t) TIPLINES[#TIPLINES + 1] = tostring(t) end
GameTooltip.GetUnit = function() return "Kari Heal", "mouseover" end
FRIEND.mouseover = "friend"; FRIEND.mouseovername = "Kari"; FRIEND.mouseoverlast = "Heal"
for _, fn in ipairs(TIPFN) do fn(GameTooltip) end
''')
tl = " | ".join(str(x) for x in ev('TIPLINES').values())
check("Good to play with" in tl and "great healer" in tl, "their tooltip: Good to play with, the note (%s)" % tl[:200])

# the Enemies window: the Good tab
ex('NS.ShowHistory("good"); tick(0.3, 0.1)')
check(ev('WatchXHistory.tab') == "good", "/wx good with no name: the Enemies window on Good")
check(ev('(function() for _, b in ipairs(WatchXHistory.tabs) do if b.key == "good" then return select(2, b:GetPoint(1)) == WatchXHistory.avoidTab end end end)()'),
      "…its tab beside Avoid (your side, apart)")
r = str(ev('rows()'))
check("Kari Heal" in r and "Tor Tank" in r and "Vex" not in r, "…the good ones only (%s)" % r)
check("GOOD TO PLAY WITH" in str(ev('tiles()')) and "IN YOUR GROUP NOW" in str(ev('tiles()')), "…its tiles (%s)" % ev('tiles()'))
check("2 players good to play with" in str(ev('WatchXHistory.count:GetText()')), "…how many (%s)" % ev('WatchXHistory.count:GetText()'))
ex('for _, r in ipairs(WatchXHistory.lp.rows) do if r.key == "Kari-Heal" then r:GetScript("OnClick")(r, "LeftButton") end end; tick(0.1, 0.1)')
b = str(ev('btns()'))
check("Invite" in b and "Whisper" in b and "Off Good" in b and "note" in b.lower(), "her card: Invite, Whisper, Off Good, Note (%s)" % b)
ex('INV = nil; C_PartyInfo = C_PartyInfo or {}; C_PartyInfo.InviteUnit = function(n) INV = n end; TELL = nil; ChatFrame_SendTell = function(n) TELL = n end; ChatFrameUtil = nil')
ex('press("Invite"); press("Whisper")')
check(ev('INV') == "Kari Heal" and ev('TELL') is None and ev('WatchXWhispers ~= nil and WatchXWhispers:IsShown()') and ev('NS.Whispers.sel') == "Kari-Heal",
      "…Invite invites her, Whisper: the whispers window on her talk (%s, %s)" % (ev('INV'), ev('NS.Whispers.sel')))
ex('WatchXWhispers:Hide(); NS.db.whispersOn = false; press("Whisper"); NS.db.whispersOn = nil')
check(ev('TELL') == "Kari Heal", "…the whispers window off: the game's whisper to her (%s)" % ev('TELL'))
ex('press("Off Good"); tick(0.3, 0.1)')
check(not ev('NS.db.enemies["Kari-Heal"].good') and "Kari Heal" not in str(ev('rows()')), "…Off Good: gone from the list")
ex('NS.SetGood("Kari-Heal", true)')

# kept when old players are pruned (no KOS, no fights – only on the good list)
ex('NS.db.enemies["Kari-Heal"].lastSeen = 1; NS.PruneEnemies()')
check(ev('NS.db.enemies["Kari-Heal"] ~= nil'), "kept when old players are pruned")

# Settings > Avoid & Good: its part; the setup guide; a title button; What's new
ex('NS.OpenSettings(); NS.OpenWindow("avoid")')
texts = str(ev('(function() local t = {} for _, f in ipairs(FRAMES) do if f.GetText and f:IsShown() then local x = f:GetText() if type(x) == "string" then t[#t + 1] = x end end end return table.concat(t, " | ") end)()'))
check("GOOD TO PLAY WITH" in texts and "Mark their chat lines" in texts, "Settings > Avoid & Good: its part, its switch")
check("Good player" in texts, "…a row to add one by name")
ui = ui_source()
check('Tick("Good list"' in ui, "the setup guide: a tick")
import re
check(re.search(r'key = "good",[^\n]*name = "Good list"', ui) is not None, "a title button for it, to pick")
check('"Good to play with: a list of your own"' in ui, "What's new: a line")

serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("good list:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
