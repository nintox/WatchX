# Forever's scoreboard (the game's Blizzard_PVPMatch): it draws its rows again many times a second while open, each
# name in its team's colour, so WatchX's class colours came only at its next look, up to half a second on (seen in
# game: on opening the names turned late). Now WatchX colours each name right after the game draws it, from the class
# the scoreboard gives, and puts a gold band on your own row. Your row is the one the game writes white: your name
# alone can't find it, as the game gives nothing after your name for you yourself (seen in game: "Rikerud Gg" on the
# scoreboard, a plain "Rikerud" from the game). Switched off: the game's own look.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
-- a real post-hook on a table's function (the harness's does nothing)
local nohook = hooksecurefunc
hooksecurefunc = function(a, b, c)
  if type(a) == "table" and (a == PVPCellNameMixin or a == PVPRowMixin) then local o = a[b]; a[b] = function(...) o(...); c(...) end
  elseif a == "ToggleGameMenu" then local o = _G[a]; _G[a] = function(...) o(...); b(...) end
  else return nohook(a, b, c) end
end
-- the game's Esc (loaded before WatchX): what it does here is set by each check
ESC_DID = function() end
ToggleGameMenu = function() ESC_DID() end
-- the game's pieces, loaded before WatchX: each row and name cell takes their functions when it's made. The name cell
-- writes the name, then the game's colour: white on your own row (the game knows you by a hidden id, here "mine"), else
-- its team's colour
PVPCellNameMixin = { Populate = function(self, row)
  self.text:SetText(row.name)
  if row.mine then self.text:SetVertexColor(1, 1, 1) else self.text:SetVertexColor(0.4, 0.6, 1) end
end }
PVPRowMixin = { Populate = function(self, row) self.populated = (self.populated or 0) + 1 end }
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
-- as the game gives them (seen in game): your name with nothing after it, and no realm name
UnitName = function(u) if u == "player" then return "Rikerud" end return nil end
GetRealmName = function() return "" end
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, MAGE = { r = 0.41, g = 0.8, b = 0.94 } }
function CELL() local c = CreateFrame("Button"); Mixin(c, PVPCellNameMixin); c.text = c:CreateFontString(); return c end
function ROW() local r = CreateFrame("Frame"); Mixin(r, PVPRowMixin); return r end
-- as the game's table does it: the row filled, then at once its cells
function ADD(r, c, data) r.rowData = data; r:Populate(data); c.rowData = data; c:Populate(data) end
ME = { name = "Rikerud Gg", classToken = "MAGE", mine = true }
BRAKK = { name = "Brakk Stonefist", classToken = "WARRIOR" }
C1, C2, R1, R2 = CELL(), CELL(), ROW(), ROW()
ADD(R2, C2, BRAKK)
ADD(R1, C1, ME)
''')
check(abs(ev('(C2.text:GetTextColor())') - 0.78) < 0.01 and abs(ev('(select(3, C2.text:GetTextColor()))') - 0.43) < 0.01,
      "a name the game draws: in its class colour at once, from the class the scoreboard gives")
check(ev('C2.text:GetText()') == "Brakk Stonefist", "…its text the game's")
check(ev('R1.populated') == 1 and ev('R1.wxMe ~= nil and R1.wxMe:IsShown() and R1.wxMe.TOP:IsShown()'),
      "your own row, found by the game's white though your name doesn't say it: a gold band, gold edges")
check(abs(ev('(C1.text:GetTextColor())') - 0.41) < 0.01, "…your name in your class colour")
check(ev('R2.wxMe == nil or not R2.wxMe:IsShown()'), "someone else's row: none")
# the row drawn again for someone else (the game reuses its rows as the list scrolls): the band goes
ex('ADD(R1, C1, BRAKK)')
check(not ev('R1.wxMe:IsShown()') and not ev('R1.wxMe.BOTTOM:IsShown()'), "your row reused for someone else: the band gone")
ex('ADD(R1, C1, ME)')
check(ev('R1.wxMe:IsShown()'), "…back on you: back")
# the game's mark hidden from addons: no band from it, no error
ex('issecretvalue = function(v) return v == 1 end; ADD(R1, C1, ME); issecretvalue = nil')
check(not ev('R1.wxMe:IsShown()'), "the game's white hidden from WatchX: no band, no error")
ex('ADD(R1, C1, ME)')
# your name as the scoreboard may write it, when the game gives the part after it: with it after a space or a dash, or alone
ex('UnitName = function(u) if u == "player" then return "Rikerud", "Gg" end return nil end')
check(ev('NS.BGE.IsMe("Rikerud Gg") and NS.BGE.IsMe("Rikerud-Gg") and NS.BGE.IsMe("Rikerud")'), "your own name: with the part after it or without")
check(not ev('NS.BGE.IsMe("Rikerud-Other") or NS.BGE.IsMe("Brakk Stonefist")'), "…another Rikerud isn't you")
ex('UnitName = function(u) if u == "player" then return "Rikerud" end return nil end')
# switched off: the game's own look
ex('NS.db.bgScoreColors = false; C3 = CELL(); ADD(ROW(), C3, BRAKK); ADD(R1, C1, ME)')
check(ev('C3.text.__tc == nil'), "switched off: the game's team colour")
check(not ev('R1.wxMe:IsShown()'), "…no band")
ex('NS.db.bgScoreColors = nil')

# Esc and the scoreboard (seen in game: Esc left it open till it was clicked): what Esc changed, for /wx bg check
ex('''PVPMatchScoreboard = CreateFrame("Frame", "PVPMatchScoreboard"); PVPMatchScoreboard:Show()
GameMenuFrame = CreateFrame("Frame", "GameMenuFrame"); GameMenuFrame:Hide()
PANEL = PVPMatchScoreboard; GetUIPanel = function(a) if a == "center" then return PANEL end end
HAS_TARGET = true; UnitExists = function(u) return u == "target" and HAS_TARGET end
E = NS.BGE''')
check(ev('E.EscLine()') is None, "nothing noted before any Esc")
check("/wx bg check says what took it" in open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.27"')[0], "What's new: bg check and Esc")
# the game thinks a gamepad is in use: Esc clears the target first
ex('ESC_DID = function() HAS_TARGET = false end; E.BoardTick(); ToggleGameMenu()')
check("the scoreboard, it cleared your target first" in (ev('E.EscLine()') or ""), "Esc clearing your target instead: said (%s)" % ev('E.EscLine()'))
# the game didn't count the scoreboard as open: Esc goes past it to the game menu
ex('PANEL = nil; HAS_TARGET = false; ESC_DID = function() GameMenuFrame:Show() end; E.BoardTick(); ToggleGameMenu(); GameMenuFrame:Hide()')
check("didn't count it as an open window" in ev('E.EscLine()') and "opened the game menu" in ev('E.EscLine()'), "…the game not counting it as open: said")
# something else took it: nothing changed
ex('PANEL = PVPMatchScoreboard; ESC_DID = function() end; E.BoardTick(); ToggleGameMenu()')
check("such as a menu or another addon" in ev('E.EscLine()'), "…something else: said")
# Esc closing it as it should: nothing new noted
ex('E.escNote = nil; ESC_DID = function() PVPMatchScoreboard:Hide() end; E.BoardTick(); ToggleGameMenu()')
check(ev('E.EscLine()') is None, "Esc closing it: nothing noted")
# a text box with the keyboard while it's open: Esc goes to it before the game's steps
ex('''PVPMatchScoreboard:Show(); BOX = CreateFrame("EditBox", "SomeChatBox"); GetCurrentKeyBoardFocus = function() return BOX end
E.BoardTick(); GetCurrentKeyBoardFocus = nil''')
check("a text box (SomeChatBox) had the keyboard" in (ev('E.EscLine()') or ""), "…a text box with the keyboard: said, by its name")
ex('''PRINTS = {}; local oP = NS.Print; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("bg check"); NS.Print = oP
SAID = table.concat(PRINTS, " | ")''')
check("a text box (SomeChatBox) had the keyboard" in ev('SAID'), "/wx bg check says it")
ex('PVPMatchScoreboard:Hide(); E.escNote, E.escFocus, E.escWas = nil, nil, nil')

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.27"')[0]
check("your own row" in news and "scoreboard" in news, "What's new under 2.52.28")
ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"Each name on the game\'s scoreboard in its class colour, your own row in gold"' in ui, "the setting says so")
check("your own row in gold" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("scoreboard:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
