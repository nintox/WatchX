# Forever's scoreboard (the game's Blizzard_PVPMatch): it draws its rows again many times a second while open, each
# name in its team's colour, so WatchX's class colours came only at its next look, up to half a second on (seen in
# game: on opening the names turned late). Now WatchX colours each name right after the game draws it, from the class
# the scoreboard gives, and puts a gold band on your own row. Switched off: the game's own look.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
-- a real post-hook on a table's function (the harness's does nothing)
local nohook = hooksecurefunc
hooksecurefunc = function(a, b, c)
  if type(a) == "table" and (a == PVPCellNameMixin or a == PVPRowMixin) then local o = a[b]; a[b] = function(...) o(...); c(...) end
  else return nohook(a, b, c) end
end
-- the game's pieces, loaded before WatchX: each row and name cell takes their functions when it's made
PVPCellNameMixin = { Populate = function(self, row) self.text:SetText(row.name); self.text:SetTextColor(0.4, 0.6, 1) end }
PVPRowMixin = { Populate = function(self, row) self.populated = (self.populated or 0) + 1 end }
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
-- as the game gives them: no realm for you yourself, the realm you play on from GetRealmName
UnitName = function(u) if u == "player" then return "Rikerud" end return nil end
GetRealmName = function() return "Gg" end
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, MAGE = { r = 0.41, g = 0.8, b = 0.94 } }
function CELL() local c = CreateFrame("Button"); Mixin(c, PVPCellNameMixin); c.text = c:CreateFontString(); return c end
function ROW() local r = CreateFrame("Frame"); Mixin(r, PVPRowMixin); return r end
C1, R1, R2 = CELL(), ROW(), ROW()
C1:Populate({ name = "Brakk Stonefist", classToken = "WARRIOR" })
R1:Populate({ name = "Rikerud Gg", classToken = "MAGE" })
R2:Populate({ name = "Brakk Stonefist", classToken = "WARRIOR" })
''')
check(abs(ev('(C1.text:GetTextColor())') - 0.78) < 0.01 and abs(ev('(select(3, C1.text:GetTextColor()))') - 0.43) < 0.01,
      "a name the game draws: in its class colour at once, from the class the scoreboard gives")
check(ev('C1.text:GetText()') == "Brakk Stonefist", "…its text the game's")
check(ev('R1.populated') == 1 and ev('R1.wxMe ~= nil and R1.wxMe:IsShown() and R1.wxMe.TOP:IsShown()'), "your own row: a gold band, gold edges")
check(ev('R2.wxMe == nil or not R2.wxMe:IsShown()'), "someone else's row: none")
# the row drawn again for someone else (the game reuses its rows as the list scrolls): the band goes
ex('R1:Populate({ name = "Brakk Stonefist", classToken = "WARRIOR" })')
check(not ev('R1.wxMe:IsShown()') and not ev('R1.wxMe.BOTTOM:IsShown()'), "your row reused for someone else: the band gone")
ex('R1:Populate({ name = "Rikerud Gg", classToken = "MAGE" })')
check(ev('R1.wxMe:IsShown()'), "…back on you: back")
# your name as the scoreboard may write it: with your realm after a space or a dash, or alone; not someone of the same name elsewhere
check(ev('NS.BGE.IsMe("Rikerud Gg") and NS.BGE.IsMe("Rikerud-Gg") and NS.BGE.IsMe("Rikerud")'), "your own name: with your realm or without")
check(not ev('NS.BGE.IsMe("Rikerud-Other") or NS.BGE.IsMe("Brakk Stonefist")'), "…a Rikerud on another realm isn't you")
# switched off: the game's own look
ex('NS.db.bgScoreColors = false; C1:Populate({ name = "Brakk Stonefist", classToken = "WARRIOR" }); R1:Populate({ name = "Rikerud Gg", classToken = "MAGE" })')
check(abs(ev('(C1.text:GetTextColor())') - 0.4) < 0.01, "switched off: the game's team colour")
check(not ev('R1.wxMe:IsShown()'), "…no band")
ex('NS.db.bgScoreColors = nil')

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.27"')[0]
check("your own row" in news and "scoreboard" in news, "What's new under 2.52.28")
ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"Each name on the game\'s scoreboard in its class colour, your own row in gold"' in ui, "the setting says so")
check("your own row in gold" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("scoreboard:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
