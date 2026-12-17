# Low health: a quiet pulsing icon – amber under 20 %, red under 10 %; hidden health (a fight): the game's curves
# set how visible each icon is; gone above 20 % and when dead.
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
HP, HPMAX, DEAD = 1000, 1000, false
UnitHealth = function(u) return HP end
UnitHealthMax = function(u) return HPMAX end
UnitIsDeadOrGhost = function(u) return DEAD end
-- curves like the game's: steps (or straight lines), evaluated at your %
Enum = Enum or {}; Enum.LuaCurveType = { Step = 1, Linear = 2 }
C_CurveUtil = { CreateCurve = function() local c = { p = {} }
  function c:SetType(t) self.t = t end
  function c:AddPoint(x, y) self.p[#self.p + 1] = { x, y } end
  function c:Eval(x)
    if self.t == 2 then
      for i = 2, #self.p do local a, b = self.p[i - 1], self.p[i]
        if x <= b[1] then return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]) end end
      return self.p[#self.p][2]
    end
    local v = self.p[1][2] for _, q in ipairs(self.p) do if x >= q[1] then v = q[2] end end return v end
  return c end }
CurveConstants = { ScaleTo100 = { Eval = function(_, x) return x * 100 end } }
UnitHealthPercent = function(u, pred, curve) local x = (RAWHP or HP) / HPMAX; return curve and curve:Eval(x) or x end
function hp(v) HP = v; fire("UNIT_HEALTH", "player") end
function shown() return WatchXLowHP and WatchXLowHP:IsShown() end
function level() if not shown() then return "none" end
  local w, d = WatchXLowHP.warn:GetAlpha(), WatchXLowHP.danger:GetAlpha()
  return (d > 0.5 and "danger") or (w > 0.5 and "warn") or "none" end
''')
ex('hp(500)')
check(ev('level()') == "none", "50%: nothing")
ex('hp(180)')
check(ev('level()') == "warn" and ev('WatchXLowHP.pct:GetText()') == "18%", "18%: the amber one, 18% under it: " + str(ev('level()')))
check(ev('WatchXLowHP.warn.pulse:IsPlaying()'), "it pulses (the game's animation)")
ex('hp(80)')
check(ev('level()') == "danger" and ev('WatchXLowHP.pct:GetText()') == "8%", "8%: the red one: " + str(ev('level()')))
ex('hp(900)')
check(ev('not shown()'), "healed: gone")
ex('hp(50); DEAD = true; fire("PLAYER_DEAD")')
check(ev('not shown()'), "dead: nothing")
ex('DEAD = false; hp(1000)')
# hidden health (a fight): curves
ex('WatchXLowHP.pct.SetFormattedText = function(self, f, ...) self:SetText(f:format(...)) end')
ex('issecretvalue = function(v) return v == "S" end; UnitHealth = function() return "S" end; RAWHP = 150; fire("UNIT_HEALTH", "player")')
check(ev('level()') == "warn", "hidden, 15%: the amber one by the game's curve: " + str(ev('level()')))
check(ev('WatchXLowHP.pct:GetText()') == "15%", "the % written by the game: " + str(ev('WatchXLowHP.pct:GetText()')))
ex('RAWHP = 60; fire("UNIT_HEALTH", "player")')
check(ev('level()') == "danger" and ev('WatchXLowHP.pct:GetAlpha()') == 1, "hidden, 6%: the red one, the % shows")
ex('RAWHP = 700; fire("UNIT_HEALTH", "player")')
check(ev('level()') == "none" and ev('WatchXLowHP.pct:GetAlpha()') == 0, "hidden, 70%: nothing visible")
# a fight: the game's word of your health doesn't come – looked at 5 times a second, the % follows
ex('COMBAT = true; fire("PLAYER_REGEN_DISABLED"); RAWHP = 120; tick(0.5, 0.1)')
check(ev('WatchXLowHP.pct:GetText()') == "12%", "a fight, no word from the game: the % follows anyway: " + str(ev('WatchXLowHP.pct:GetText()')))
# no scale of the game's: a curve of WatchX's own writes the %
ex('oCC = CurveConstants; CurveConstants = nil; RAWHP = 90; tick(0.5, 0.1)')
check(ev('WatchXLowHP.pct:GetText()') == "9%", "without the game's 0–100 scale: WatchX's own curve: " + str(ev('WatchXLowHP.pct:GetText()')))
ex('CurveConstants = oCC; COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
ex('issecretvalue = nil; RAWHP = nil; UnitHealth = function() return HP end; hp(1000)')
# levels of your own; off; unlocked; the test
ex('NS.db.lowHpWarn = 35; hp(300)')
check(ev('level()') == "warn", "warn at 35%: 30% is amber")
ex('NS.db.lowHpWarn = nil; NS.db.lowHp = false; hp(50)')
check(ev('not shown()'), "switched off: nothing")
ex('NS.db.lowHp = nil; hp(1000); NS.StartMove(); tick(0.2, 0.1)')
check(ev('shown() and WatchXLowHPLabel and WatchXLowHPLabel:IsShown()'), "unlocked: an example to place")
ex('NS.StopMove(); tick(0.2, 0.1)')
check(ev('not shown()'), "locked, full health: gone")
ex('SlashCmdList.WATCHX("hp"); tick(0.2, 0.1)')
check(ev('level()') == "warn", "/wx hp: amber first")
ex('tick(4.1, 0.1)')
check(ev('level()') == "danger", "then red")
ex('tick(4.1, 0.1)')
check(ev('not shown()'), "then gone")
# as text: the words LOW HEALTH 18% in the icon's place (the main page's button, the setup guide, unlocked: right-click)
ex('NS.LowHPStyle("text"); hp(180)')
check(ev('level()') == "warn" and ev('WatchXLowHP.warn.text:IsShown()') and ev('WatchXLowHP.warn.text:GetText()') == "LOW HEALTH 18%",
      "as text, 18%%: LOW HEALTH 18%% in amber (%s)" % ev('WatchXLowHP.warn.text:GetText()'))
check(not ev('WatchXLowHP.warn.icon:IsShown()') and not ev('WatchXLowHP.warn.edge:IsShown()') and not ev('WatchXLowHP.pct:IsShown()'),
      "…no icon, no edge, no % under it")
check(ev('WatchXLowHP:GetWidth()') == 230, "the frame as wide as the words (to drag it, to line it up)")
ex('hp(80)')
check(ev('level()') == "danger" and ev('WatchXLowHP.danger.text:GetText()') == "LOW HEALTH 8%", "8%: in red")
ex('WatchXLowHP.warn.text.SetFormattedText = function(self, f, ...) self:SetText(f:format(...)) end; WatchXLowHP.danger.text.SetFormattedText = WatchXLowHP.warn.text.SetFormattedText')
ex('issecretvalue = function(v) return v == "S" end; UnitHealth = function() return "S" end; RAWHP = 150; fire("UNIT_HEALTH", "player")')
check(ev('level()') == "warn" and ev('WatchXLowHP.warn.text:GetText()') == "LOW HEALTH 15%", "hidden health: the game writes the %% in the words (%s)" % ev('WatchXLowHP.warn.text:GetText()'))
ex('issecretvalue = nil; RAWHP = nil; UnitHealth = function() return HP end; hp(1000)')
ex('NS.LowHPStyle("icon"); hp(180)')
check(ev('WatchXLowHP.warn.icon:IsShown()') and not ev('WatchXLowHP.warn.text:IsShown()') and ev('WatchXLowHP.pct:IsShown()') and ev('WatchXLowHP:GetWidth()') == 48,
      "as icon again: the icon, the % under it")
ex('hp(1000)')
check(ev('NS.MOVE_MENUS.WatchXLowHP.extra ~= nil'), "unlocked, right-click it: icon / text")
ex('NS.MOVE_MENUS.WatchXLowHP.extra[2]()')
check(ev('NS.db.lowHpStyle') == "text", "…switches it to text")
ex('NS.MOVE_MENUS.WatchXLowHP.extra[2]()')
check(ev('NS.db.lowHpStyle') is None, "…and back")
check(not ev('#SAFEERRS > 0'), "no errors caught by WatchX either " + (str(ev('SAFEERRS[1]')) if ev('#SAFEERRS > 0') else ""))
# full health, or switched off: each change of your health asks nothing more (the icon's already away)
ex('HIDES = 0; local oH = methods.Hide; methods.Hide = function(f) if f == WatchXLowHP then HIDES = HIDES + 1 end return oH(f) end; WatchXLowHP:Hide(); HIDES = 0; for i = 1, 10 do fire("UNIT_HEALTH", "player") end; methods.Hide = oH')
check(ev('HIDES') == 0, "already away: not put away again on each change of your health (%s)" % ev('HIDES'))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("lowhp:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
