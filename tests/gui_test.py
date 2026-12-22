# The settings' look: long hints wrap (two lines, the row taller – never past the page's edge or cut to "…" on one
# line), notes push what's under them down, a choice beside a part stays inside its box, buttons to a page say ».
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# 1) a setting's row: its hint wraps onto two lines when long, the row taller by one line
ex('''P = CreateFrame("Frame", nil, UIParent); methods.SetWordWrap = function(self, v) self.__wrap = v end
local gsh = methods.GetStringHeight
methods.GetStringHeight = function(self) return #(tostring(self.__text or "")) > 80 and 24 or 12 end
CB1, N1, H1 = NS.SwitchRow(P, 10, -10, "Short", "a short hint")
CB2, N2, H2 = NS.SwitchRow(P, 10, -60, "Long", string.rep("a long hint ", 12))
methods.GetStringHeight = gsh''')
check(ev('H1') == 40 and ev('H2') == 52, "a short hint: one line (40) – a long one: two lines, the row taller (%s, %s)" % (ev('H1'), ev('H2')))
check(ev('N2.hint:GetWidth()') == 544, "…a page that gives no width: 544, the switch inside the card (%s)" % ev('N2.hint:GetWidth()'))
check(ev('N2.hint.__wrap ~= false'), "…it wraps (not one line cut short)")

# 2) the first page: a part's button to its page says so (»), and a choice beside a part ends where they do
ex('NS.OpenSettings(); tick(0.3, 0.1)')
texts = ev('''(function() local t = {} for _, f in ipairs(FRAMES) do if f.GetText and f.__shown ~= false then local s = f:GetText(); if s == "Settings" or s == "Settings »" then t[#t + 1] = s end end end return table.concat(t, ",") end)()''')
check("Settings »" in str(texts) and "Settings," not in (str(texts) + ","), "a part's button to its page: 'Settings »' (%s…)" % str(texts)[:40])
pt = ev('''(function() for _, f in ipairs(FRAMES) do if f.Paint and f.GetText and tostring(f:GetText()):find("An icon") or (f.Paint and f.GetText and tostring(f:GetText()):find("The words")) then local p = f.__points[1]; return p and (p[1] .. " " .. p[3]) end end return "none" end)()''')
check(pt == "TOPRIGHT TOPLEFT", "Low health's choice beside it: by its right edge, inside the box (%s)" % pt)

# 3) the first page: PvP first, then your bars …; "Settings open where you left them" with the look
heads = ev('''(function() local t = {} for _, f in ipairs(FRAMES) do local s = f.__text and tostring(f.__text)
  if s == "PVP" or s == "YOUR BARS" or s == "YOUR CLASS" or s == "LOOK" or s == "MINIMAP & THE GAME" or s == "Settings open where you left them" then t[#t + 1] = s end end return table.concat(t, ",") end)()''')
order = str(heads).split(",")
check(order.index("PVP") < order.index("YOUR BARS") < order.index("YOUR CLASS"), "the first page: PvP first (%s)" % heads)
check(order.index("LOOK") < len(order) - 1 - order[::-1].index("Settings open where you left them"), "…where the settings open: with the look")
# 4) the minimap button's tooltip: the rare scan off – nothing of it said
ex('''TT = {}; local tt = { AddLine = function(self, s) TT[#TT + 1] = tostring(s) end, AddDoubleLine = function(self, a) TT[#TT + 1] = tostring(a) end }
NS.db.scanOn = false
local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local o = LDB and LDB:GetDataObjectByName("WatchX")
if o and o.OnTooltipShow then o.OnTooltipShow(tt) end''')
tt = " | ".join(str(v) for v in ev('TT').values())
check("Rare scan" not in tt and "watch list" not in tt and "Click:" in tt, "the minimap tooltip, the scan off: nothing of it (%s)" % tt[:80])
# 5) /wx killboard: the Killboard
ex('SlashCmdList.WATCHX("killboard"); tick(0.3)')
check(ev('NS.HistoryShown and NS.HistoryShown() or (WatchXHistory and WatchXHistory:IsShown())'), "/wx killboard: the Killboard")

# 6) the phone set up where its alerts are: Alerts & scan (not the first page)
where = ev('''(function() for _, f in ipairs(FRAMES) do if f.__text == "Send test" or (f.GetText and f:GetText() == "Send test") then
  local p = f; for i = 1, 8 do p = p and p.GetParent and p:GetParent(); if p == WatchXOptions.alerts then return "alerts" elseif p == WatchXOptions then return "main" end end
end end return "none" end)()''')
check(where == "alerts", "the phone's link and Send test: on Alerts & scan, with the phone alerts (%s)" % where)

# 7) the big target button: an enemy gone and back – its click puts the skull on again
ex('''NS.db.enemyPlayers = true; NS.lastEnemy = { name = "Gorm", at = time() }; NS.UpdateTargetButton()
WatchXTargetButton:SetAttribute("macrotext1", "/targetexact Gorm")   -- (as after a click that put the skull on)
NS.lastEnemy = nil; NS.UpdateTargetButton(); GONE = WatchXTargetButton:IsShown()
NS.lastEnemy = { name = "Gorm", at = time() }; NS.UpdateTargetButton()''')
check(ev('GONE') is False and "/tm 8" in str(ev('WatchXTargetButton:GetAttribute("macrotext1")')),
      "the same enemy back: its button marks it with the skull again (%s)" % ev('WatchXTargetButton:GetAttribute("macrotext1")'))
ex('NS.lastEnemy = nil; NS.db.enemyPlayers = nil; NS.UpdateTargetButton()')

# 8) /wx size in a fight: said once, nothing claimed; /wx respawn with a word: not cleared unasked
ex('''SAID = {}; local p, a = NS.Print, DEFAULT_CHAT_FRAME.AddMessage; NS.Print = function(m) SAID[#SAID + 1] = tostring(m) end
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) SAID[#SAID + 1] = tostring(m) end
local c = InCombatLockdown; InCombatLockdown = function() return true end
SlashCmdList.WATCHX("size 150"); InCombatLockdown = c; NS.Print = p; DEFAULT_CHAT_FRAME.AddMessage = a''')
said = [str(v) for v in ev('SAID').values()]
check(len(said) == 1 and "fight" in said[0], "/wx size in a fight: said once that it can't (%s)" % said)
ex('''NS.SetManualRespawn("Prince Nazjak", 30); SAID = {}; local p, a = NS.Print, DEFAULT_CHAT_FRAME.AddMessage; NS.Print = function(m) SAID[#SAID + 1] = tostring(m) end
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) SAID[#SAID + 1] = tostring(m) end
SlashCmdList.WATCHX("respawn abc"); NS.Print = p; DEFAULT_CHAT_FRAME.AddMessage = a''')
said = [str(v) for v in ev('SAID').values()]
check(any("Type /wx respawn <minutes> [name]" in x for x in said), "/wx respawn abc: how to use it, the time not cleared (%s)" % said)

# a choice whose value isn't in its list (a size set with the mouse wheel): shown as it is, not as the first one
ex(r'''PB = CreateFrame("Button", nil, UIParent)
NS.PickButton(PB, "Size", { { 40, "Small (40)" }, { 80, "Big (80)" } }, function() return 60 end, function() end)''')
check(ev('PB:GetText()') == "60", "a size between the choices: shown as 60, not 'Small (40)' (%s)" % ev('PB:GetText()'))

errs = errors(ev)
check(not errs, "no Lua errors " + str(errs))
print("gui:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
