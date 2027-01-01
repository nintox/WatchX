# Shield: how much your shields still soak up – a bar draining as they're hit (amount from the buff, else its text,
# else the game's total), one-kind wards under it, gone when they are.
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
AURAS = {}
TIPS = {}
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "player" then return AURAS[i] end end
C_TooltipInfo.GetUnitBuffByAuraInstanceID = function(u, inst) local t = TIPS[inst]; if t then return { lines = { { leftText = "x" }, { leftText = t } } } end end
C_Spell.GetSpellDescription = function(id) return nil end
UnitGetTotalAbsorbs = nil
function S(name, id, inst, points) return { name = name, spellId = id, auraInstanceID = inst, points = points and { points } or nil } end
function bar() return WatchXShield and WatchXShield:IsShown() and (WatchXShield.name:GetText() .. " | " .. WatchXShield.amount:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "" end
function lines() local n = 0 for _, l in ipairs(WatchXShield.lines or {}) do if l:IsShown() then n = n + 1 end end return n end
function segs() local n = 0 for _, t in ipairs(WatchXShield.segs or {}) do if t:IsShown() then n = n + 1 end end return n end
function extra() return WatchXShield and WatchXShield.extra:IsShown() and WatchXShield.extra:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "" end
''')
ex('AURAS = { S("Arcane Intellect", 1459, 1) }; TIPS[1] = "Increases Intellect by 31."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('not (WatchXShield and WatchXShield:IsShown())'), "no shield: nothing")
ex(r'''
TIPN = 0
local g = C_TooltipInfo.GetUnitBuffByAuraInstanceID
C_TooltipInfo.GetUnitBuffByAuraInstanceID = function(u, inst) if inst == 77 then TIPN = TIPN + 1 end return g(u, inst) end
AURAS = { S("Arcane Intellect", 1459, 1), S("Odd Buff", 4242, 77) }
for i = 1, 20 do fire("UNIT_AURA", "player"); tick(0.05, 0.05) end
C_TooltipInfo.GetUnitBuffByAuraInstanceID = g
AURAS = { S("Arcane Intellect", 1459, 1) }; fire("UNIT_AURA", "player"); tick(0.3, 0.1)
''')
check(ev('TIPN') <= 8, "a buff whose text never comes: asked a few times, then let be (%s)" % ev('TIPN'))
ex('AURAS = { S("Arcane Intellect", 1459, 1), S("Power Word: Shield", 10901, 2) }; TIPS[2] = "Absorbs 942 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Power Word: Shield | 942", "Power Word: Shield from its text: " + str(ev('bar()')))
ex('TIPS[2] = "Absorbs 500 damage."; tick(0.3, 0.1)')
print("    bar:", ev('tostring(select(2, WatchXShield.bar:GetMinMaxValues()))'), ev('tostring(WatchXShield.bar:GetValue())'))
check(ev('bar()') == "Power Word: Shield | 500", "hit: it drains (500 of 942): " + str(ev('bar()')))
ex('AURAS[3] = S("Ice Barrier", 13033, 3, 818); AURAS[4] = S("Fire Ward", 10225, 4); TIPS[3] = "Absorbs 818 damage."; TIPS[4] = "Absorbs 523 Fire damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier + Power Word: Shield | 1318 +523", "two shields added up, and the Fire Ward's beside: " + str(ev('bar()')))
check(ev('segs()') == 1 and ev('lines()') == 0 and ev('extra()') == "", "the Fire Ward: in the bar itself after the shields, no line under it (" + str(ev('segs()')) + ")")
check(ev('({WatchXShield.segs[1]:GetVertexColor()})[1]') > 0.9, "in fire's colour")
ex('NS.db.shieldWardStyle = "lines"; NS.ShieldLook(); tick(0.3, 0.1)')
check(ev('lines()') == 1 and ev('segs()') == 0 and ev('extra()') == "", "Wards as: Lines – a thin line under the bar (no text): " + str(ev('lines()')))
check(ev('({WatchXShield.lines[1]:GetStatusBarColor()})[1]') > 0.9, "in fire's colour")
# the effect (Glow, normal): crisp – one clean run of colour, the edge's glow, heating up as it's eaten
check(ev('WatchXShield.fx.glow:IsShown() and WatchXShield.fx.hi:IsShown() and not WatchXShield.bar.shade:IsShown()'), "the usual look: Glow – crisp, its edge glowing (no soft shade on it)")
check(ev('WatchXShield.bar.fxFill:IsShown() and select(4, WatchXShield.bar:GetStatusBarColor()) == 0'), "Glow: drawn on a fill of its own (the status bar's own unseen), like the cast bar")
check(ev('select(2, WatchXShield.bar.fxFill:GetPoint(1)) == WatchXShield.bar:GetStatusBarTexture()'), "…on the bar's fill: it follows the amount")
ex('local l = WatchXShield.lastPaint; l[2], l[3] = 25, 100; NS.ShieldRepaint()')
check(abs(ev('WatchXShield.fx.heat:GetAlpha()') - 0.75) < 0.01, "…heating up as it's eaten: 3/4 gone, 3/4 hot")
ex('NS.db.shieldFX = "plain"; NS.ShieldLook(); tick(0.3, 0.1)')
check(ev('WatchXShield.bar.shade:IsShown() and WatchXShield.lines[1].shade:IsShown()') and not ev('WatchXShield.fx.glow:IsShown()'), "Effect: Plain – matte (a soft shade, no gloss), the line too, as before")
check(not ev('WatchXShield.bar.fxFill:IsShown()') and ev('select(4, WatchXShield.bar:GetStatusBarColor())') == 1, "Plain: the bar's own fill in its colour, as before")
ex('NS.db.shieldTexture = "shiny"; NS.ShieldLook(); tick(0.3, 0.1)')
check(not ev('WatchXShield.bar.shade:IsShown()'), "Bar: Shiny – the game's bar, no shade")
ex('NS.db.shieldTexture = nil; NS.db.shieldFlat = true; NS.ShieldLook(); tick(0.3, 0.1)')
check(not ev('WatchXShield.bar.shade:IsShown()'), "the old 'Flat colour' tick: still flat")
ex('NS.db.shieldFlat = nil; NS.db.shieldFX = nil; NS.ShieldLook()')
ex('NS.db.shieldSegments = 10; NS.ShieldLook(); tick(0.3, 0.1)')
check(ev('WatchXShield.lines[1].gaps and #WatchXShield.lines[1].gaps') == 9, "segments: the line has the same gaps (dashed)")
ex('NS.db.shieldSegments = nil; NS.db.shieldWardStyle = "text"; NS.ShieldLook(); tick(0.3, 0.1)')
check(ev('extra()') == "+523 Fire" and ev('lines()') == 0 and ev('bar()') == "Ice Barrier + Power Word: Shield | 1318", "Wards as: Text – \"+523 Fire\" under it, as before: " + str(ev('extra()')))
ex('NS.db.shieldWardStyle = "lines"; NS.ShieldLook()')
ex('AURAS = { S("Fire Ward", 10225, 4) }; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Fire Ward (Fire) | 523", "only a ward: on the bar: " + str(ev('bar()')))
check(ev('lines()') == 0, "…and no line for it")
ex('AURAS = { S("Shadow Protection", 976, 5) }; TIPS[5] = "Increases Shadow resistance by 60."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('not WatchXShield:IsShown()'), "the priest's Shadow Protection (resistance) isn't a shield")
ex('AURAS = { S("Shadow Protection", 17548, 6) }; TIPS[6] = "Absorbs 2,343 shadow damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Shadow Protection (Shadow) | 2343", "the potion's (absorbs, lower case, a comma): " + str(ev('bar()')))
# the game's total hidden even out of a fight (seen in game): your buffs say there's none – gone
ex('AURAS = { S("Ice Barrier", 13033, 9) }; TIPS[9] = "Absorbs 818 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('issecretvalue = function(v) return v == "SECT" end; UnitGetTotalAbsorbs = function() return "SECT" end; AURAS = { S("Arcane Intellect", 1459, 1) }; tick(0.3, 0.1)')
check(ev('not WatchXShield:IsShown()'), "Ice Barrier gone, the game's total hidden: no 'Ice Barrier 0' left behind")
ex('issecretvalue = nil; UnitGetTotalAbsorbs = nil')
# Mana Shield, other wordings
ex('AURAS = { S("Mana Shield", 10193, 10) }; TIPS[10] = "Absorbs up to 570 damage, draining 2 mana per damage absorbed."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Mana Shield | 570", "Mana Shield ('Absorbs up to 570 damage'): " + str(ev('bar()')))
ex('AURAS = { S("Frost Protection", 17544, 11) }; TIPS[11] = "Absorbs 1950 to 3250 frost damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Frost Protection (Frost) | 1950", "a potion's range: its first number, frost: " + str(ev('bar()')))
# Forever's Ice Barrier: "frost" further on in its text isn't its kind
ex('AURAS = { S("Ice Barrier", 13031, 13) }; TIPS[13] = "Absorbs 442 damage. While the shield holds, your Frost damage is increased."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | 442", "Ice Barrier: all damage, not Frost: " + str(ev('bar()')))
# no amount anywhere on the buff (Mana Shield on Forever): what the spell says it holds, with a "?"
ex('C_Spell.GetSpellDescription = function(id) if id == 10191 then return "Absorbs 480 physical damage, draining mana instead." end end; AURAS = { S("Mana Shield", 10191, 12) }; TIPS[12] = "Absorbs physical damage, draining mana instead."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Mana Shield (Physical) | 480?", "Forever's Mana Shield (physical, no value): the spell's 480, with a ?: " + str(ev('bar()')))
ex('C_Spell.GetSpellDescription = function() return nil end')
# a fight: the buffs can't be read – the game's total (hidden too: still drawn)
ex('AURAS = { S("Power Word: Shield", 10901, 7) }; TIPS[7] = "Absorbs 942 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return 640 end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }; tick(0.3, 0.1)')
check(ev('bar()') == "Power Word: Shield | 640" or not ev('WatchXShield:IsShown()'), "(no aura asked yet)")
ex('C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 10901 then return { name = "SEC" } end end; C_Spell.GetSpellName = function(id) if id == 10901 then return "Power Word: Shield" end end; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Power Word: Shield | 640", "a fight: the shield's aura is there – the game's total: " + str(ev('bar()')))
ex('C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('not WatchXShield:IsShown()'), "a fight, the shield gone (its aura isn't there): no empty bar")
ex('NS.db.shieldAlways = true; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "No shield | 0", "…unless 'Show it with no shield': " + str(ev('bar()')))
ex('NS.db.shieldAlways = nil; C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 10901 then return { name = "SEC" } end end; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('UnitGetTotalAbsorbs = function() return 0 end; AURAS = {}; tick(0.3, 0.1)')
check(ev('not WatchXShield:IsShown()'), "used up: gone")
ex('issecretvalue = nil; UnitGetTotalAbsorbs = nil')
# off; unlocked: an example to place; the test
ex('AURAS = { S("Power Word: Shield", 10901, 8) }; TIPS[8] = "Absorbs 942 damage."; NS.db.shieldBar = false; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('not WatchXShield:IsShown()'), "switched off: nothing")
ex('NS.db.shieldBar = nil; NS.db.shieldAlways = true; AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "No shield | 0", "shown with no shield: an empty bar: " + str(ev('bar()')))
ex('NS.db.shieldAlways = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('not WatchXShield:IsShown()'), "that off: gone again")
ex('NS.db.shieldBar = nil; AURAS = {}; fire("UNIT_AURA", "player"); NS.StartMove(); tick(0.2, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShieldLabel and WatchXShieldLabel:IsShown()'), "unlocked: an example to place")
ex('NS.StopMove(); tick(0.2, 0.1)')
check(ev('not WatchXShield:IsShown()'), "locked, no shield: gone")
ex('SlashCmdList.WATCHX("shield"); tick(0.2, 0.1)')
check(ev('WatchXShield:IsShown()'), "/wx shield: a test")
ex('tick(10, 0.5)')
check(ev('not WatchXShield:IsShown()'), "the test ends")
# the settings page (PvP): the bar shows; upright, segments, no frame, see-through, one colour
ex('NS.OpenWindow("shield")')
check(ev('WatchXShieldOptions:IsShown() and WatchXShield:IsShown()'), "the Shield page: the bar shows (an example)")
ex('NS.db.shieldVertical = true; NS.db.shieldSegments = 15; NS.db.shieldFrame = "none"; NS.db.shieldAlpha = 0.5; NS.db.shieldOwnColor = true; NS.ShieldLook()')
check(ev('WatchXShield:GetHeight() > WatchXShield:GetWidth()'), "upright: taller than wide")
check(ev('#WatchXShield.gaps == 14 and WatchXShield.gaps[14]:IsShown()'), "15 segments: 14 gaps")
check(ev('WatchXShield:GetAlpha() == 0.5'), "opacity 50%")
check(ev('not WatchXShield.name:IsShown()'), "upright: no names")
ex('NS.db.shieldSegments = 0; NS.ShieldLook()')
check(ev('not WatchXShield.gaps[1]:IsShown()'), "segments off: smooth")
ex('NS.db.shieldVertical = nil; NS.db.shieldFrame = nil; NS.db.shieldAlpha = nil; NS.db.shieldOwnColor = nil; NS.ShieldLook(); WatchXSettings:Hide(); WatchXShieldOptions:Hide(); tick(0.3, 0.1)')
check(ev('not WatchXShield:IsShown()'), "page closed, no shield: gone")
# the curved shape: 20 blocks on a curve, each filled for its part of the amount, a thin line for its time
# (the stand-in game's bars: here they remember what they're given, as the game's do)
ex('''
function methods:SetMinMaxValues(a, b) self.__mm = { a, b } end
function methods:GetMinMaxValues() local m = self.__mm or { 0, 100 } return m[1], m[2] end
function methods:SetValue(v) self.__val = v end
function methods:GetValue() return self.__val or 0 end
''')
ex('NS.db.shieldShape = "arc"; NS.db.shieldWards = false; NS.ShieldLook(); NS.OpenWindow("shield"); NS.ShieldPreview(true)')
check(ev('WatchXShield.arc:IsShown() and #WatchXShield.arc.blocks') == 20, "Shape: Curved blocks – 20 of them")
check(ev('WatchXShield:GetHeight() > WatchXShield:GetWidth()') and not ev('WatchXShield.name:IsShown()') and not ev('WatchXShield.bg:IsShown()'), "…upright, no names, no back")
def bx(i): return ev('(select(4, WatchXShield.arc.blocks[%d]:GetPoint(1)))' % i)
check(bx(10) > bx(1) + 10 and abs(bx(1) - bx(20)) < 0.01, "…the middle standing out, both ends alike (%s, %s)" % (bx(1), bx(10)))
check(abs(ev('(select(2, WatchXShield.arc.blocks[20].own:GetMinMaxValues()))') - 818) < 0.01 and ev('(WatchXShield.arc.blocks[1].own:GetMinMaxValues())') == 0,
      "…from nothing to all it holds, a part each")
check(ev('WatchXShield.arc.blocks[7].own:GetValue()') == 448, "…each given the whole amount: the game fills its part, a hidden amount too")
check(ev('WatchXShield.arc.line:IsShown()') and abs(ev('WatchXShield.arc.line:GetHeight()') - 180 * 41 / 60) < 2, "…the thin line: 41 of 60 s left")
check(not ev('WatchXShield.bar.fxFill:IsShown()') and ev('(select(4, WatchXShield.bar:GetStatusBarColor()))') == 0, "…the straight bar not drawn")
ex('NS.db.shieldSegments = 10; NS.ShieldLook(); NS.ShieldPreview(true)')
check(ev('WatchXShield.arc.blocks[10]:IsShown()') and not ev('WatchXShield.arc.blocks[11]:IsShown()'), "…Segments 10: ten blocks")
ex('NS.db.shieldShape = nil; NS.db.shieldSegments = nil; NS.db.shieldWards = nil; NS.ShieldLook()')
check(not ev('WatchXShield.arc:IsShown()') and ev('WatchXShield.bg:IsShown()') and ev('WatchXShield:GetWidth()') == 180, "…Straight bar: as before")
ex('WatchXSettings:Hide(); WatchXShieldOptions:Hide(); tick(0.3, 0.1)')
check(__import__("os").path.exists(__import__("os").path.join(__import__("os").path.dirname(__file__), "..", "Media", "UI", "shield_arc.tga")), "…its pictures there")
# time left: on its icon, from the buff; pulses in its last 5 s; kept (or its usual length) in a fight
ex('NS.db.shieldAlways = nil; AURAS = { S("Ice Barrier", 13033, 20) }; AURAS[1].expirationTime = T + 42; TIPS[20] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('WatchXShield.time:IsShown() and WatchXShield.time:GetText()') == "42", "time left from the buff: " + str(ev('WatchXShield.time:GetText()')))
check(ev('WatchXShield.iconBox:IsShown() and WatchXShield.iconBox:GetHeight()') == 18, "the icon: a framed square as tall as the bar")
check(ev('WatchXShield.swipe:IsShown() and WatchXShield.swipe.__cd and WatchXShield.swipe.__cd[2]') == 60, "a dark sweep over it: Ice Barrier's 60 s")
check(not ev('WatchXShield.pulses[1]:IsPlaying()'), "no pulse with time to spare")
ex('tick(38, 0.25)')
check(ev('WatchXShield.time:GetText()') in ("3.7", "3.6", "3.8") and ev('WatchXShield.pulses[1]:IsPlaying()'), "last seconds: tenths, and it pulses: " + str(ev('WatchXShield.time:GetText()')))
# a fight: the buffs hidden – what was seen before the fight
ex('C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 13033 then return { name = "SEC", expirationTime = "SEC" } end end; C_Spell.GetSpellName = function(id) if id == 13033 then return "Ice Barrier" end end; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC", expirationTime = "SEC" } }; tick(0.5, 0.25)')
check(ev('WatchXShield:IsShown() and WatchXShield.time:GetText()') in ("3.2", "3.1", "3.3"), "in a fight: the time seen before it: " + str(ev('WatchXShield.time:GetText()')))
# cast in the fight (none known): its usual length
ex('tick(4, 0.25)')
check(ev('WatchXShield.time:GetText()') in ("59", "60"), "still up after that ran out (cast again): Ice Barrier's 60 s from then: " + str(ev('WatchXShield.time:GetText()')))
check(not ev('WatchXShield.pulses[1]:IsPlaying()'), "and no pulse")
ex('NS.db.shieldTimer = false; tick(0.3, 0.25)')
check(not ev('WatchXShield.time:IsShown()'), "Time left off: no timer")
ex('NS.db.shieldTimer = nil; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()') and not ev('WatchXShield.pulses[1]:IsPlaying()'), "gone: no bar, no pulse")
# Ice Barrier cast in a fight: Forever won't answer "do you have it?" then – the game's UNIT_AURA news says it came
ex('COMBAT = true; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; C_Spell.GetSpellName = function(id) if id == 13033 then return "Ice Barrier" end end; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC", expirationTime = "SEC" } }')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 91, expirationTime = GetTime() + 60 } } }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier" and ev('WatchXShield.time:GetText()') in ("59", "60"),
      "Ice Barrier cast in a fight: shown from the game's news, 60 s: " + str(ev('WatchXShield.name:GetText()')) + " " + str(ev('WatchXShield.time:GetText()')))
ex('fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 91 } }); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "it breaks (removed): gone")
ex('COMBAT = false; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# a fight with a Fire Ward on too: Ice Barrier on the bar (its time on the icon), the ward a line under it
ex('AURAS = { S("Ice Barrier", 13033, 40), S("Fire Ward", 10225, 41) }; AURAS[1].expirationTime = T + 50; AURAS[2].expirationTime = T + 13; TIPS[40] = "Absorbs 448 damage."; TIPS[41] = "Absorbs 175 Fire damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | 448 +175" and ev('lines()') == 1, "out of a fight: Ice Barrier 448 +175, a line: " + str(ev('bar()')))
ex('COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return 623 end; C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 13033 or id == 10225 then return { name = "SEC", expirationTime = "SEC" } end end; C_Spell.GetSpellName = function(id) return ({ [13033] = "Ice Barrier", [10225] = "Fire Ward" })[id] end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC", expirationTime = "SEC" } }; tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | 448 +175", "in a fight, the game's total readable (623): Ice Barrier's and the ward's, as out of one: " + str(ev('bar()')))
check(ev('lines()') == 1, "…the Fire Ward a line under it, as out of one")
check(ev('WatchXShield.time:GetText()') in ("49", "50"), "…and Ice Barrier's time on the icon, not the ward's 13: " + str(ev('WatchXShield.time:GetText()')))
ex('UnitGetTotalAbsorbs = function() return 500 end; tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | 325 +175", "hit for 123: the total 500 – the ward's 175 kept, the shield's the rest: " + str(ev('bar()')))
# the game gives each one's amount (hidden, it can show it): exact
ex('C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 13033 then return { name = "SEC", points = { "SEC401" } } elseif id == 10225 then return { name = "SEC", points = { "SEC99" } } end end; issecretvalue = function(v) return type(v) == "string" and v:sub(1, 3) == "SEC" end; tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | SEC401 +SEC99", "the game gives each one's amount (hidden): shown as it gives them: " + str(ev('bar()')))
# nothing per shield, the total hidden too: the total only
ex('C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 13033 or id == 10225 then return { name = "SEC" } end end; UnitGetTotalAbsorbs = function() return "SECT" end; tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | SECT · 175 Fire" and ev('lines()') == 1, "nothing per shield, the total hidden: the total, the ward's part in it, the ward a line: " + str(ev('bar()')))
# Wards as: In the bar (the default) – the total has the ward in it: not drawn after it again (seen in game: Ice Barrier
# 623 with the Fire Ward's 175 drawn on past the bar's end)
ex('local o = NS.db.shieldWardStyle; NS.db.shieldWardStyle = nil; OLDSTYLE = o; tick(0.3, 0.1)')
check(ev('segs()') == 1 and ev('bar()') == "Ice Barrier | SECT · 175 Fire", "in the bar, only the hidden total: the ward's part shown in it, '623 incl. 175': " + str(ev('segs()')) + " " + str(ev('bar()')))
p = ev('(function() local a, rel, b = WatchXShield.segs[1]:GetPoint(1) return a .. " " .. b .. " " .. tostring(rel == WatchXShield.bar:GetStatusBarTexture()) end)()')
check(p == "TOPRIGHT TOPRIGHT true", "…drawn inside the fill, at its end – not after it, off the bar: " + str(p))
# the game lets a hidden number be worked with: the shield's own worked out – "448 +175", as out of a fight
ex('issecretvalue = function(v) return v == 623 or (type(v) == "string" and v:sub(1, 3) == "SEC") end; UnitGetTotalAbsorbs = function() return 623 end; tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | 448 +175" and ev('segs()') == 1, "a hidden total that can be worked with: 448 +175: " + str(ev('bar()')))
ex('issecretvalue = function(v) return type(v) == "string" and v:sub(1, 3) == "SEC" end')
# the hidden amount can't be joined to text: the wards' part beside it, a text of its own
ex('NOJOIN = setmetatable({}, { __concat = function() error("a secret") end, __tostring = function() return "SECT" end }); issecretvalue = function(v) return v == NOJOIN or (type(v) == "string" and v:sub(1, 3) == "SEC") end; UnitGetTotalAbsorbs = function() return NOJOIN end; tick(0.3, 0.1)')
check(ev('tostring(WatchXShield.amount:GetText())') == "SECT" and "· 175 Fire" in __import__("re").sub(r"\|c[0-9a-fA-F]{8}|\|r", "", str(ev('WatchXShield.amount2:GetText()'))), "…a hidden amount that can't be joined to text: '· 175 Fire' beside it, a text of its own: " + str(ev('WatchXShield.amount2:GetText()')))
ex('issecretvalue = function(v) return type(v) == "string" and v:sub(1, 3) == "SEC" end; UnitGetTotalAbsorbs = function() return "SECT" end; tick(0.3, 0.1)')
check(ev('WatchXShield.amount2:GetText()') == "", "joined again: nothing beside it")
ex('UnitGetTotalAbsorbs = function() return 623 end; tick(0.3, 0.1)')
check(ev('segs()') == 1 and ev('bar()') == "Ice Barrier | 448 +175", "the total readable: each its own again – the ward after the shield, in the bar: " + str(ev('bar()')))
ex('NS.db.shieldWardStyle = OLDSTYLE; UnitGetTotalAbsorbs = function() return "SECT" end; tick(0.3, 0.1)')
ex('NOJOIN = nil')
# Fire Ward cast in the fight (seen in game: the bar said only "Ice Barrier 623"): your own cast tells it – the spell
# hidden, its GUID has it; Fire and Frost Ward's shared cooldown can't
ex('wardsBefore = nil; COMBAT = false; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('AURAS = { S("Ice Barrier", 13033, 140) }; AURAS[1].expirationTime = T + 50; TIPS[140] = "Absorbs 448 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | 448", "Ice Barrier up before the fight: 448: " + str(ev('bar()')))
ex('COMBAT = true; issecretvalue = function(v) return v == "SEC" or v == "SECT" end; UnitGetTotalAbsorbs = function() return "SECT" end; C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 13033 then return { name = "SEC" } end end; C_Spell.GetSpellName = function(id) return ({ [13033] = "Ice Barrier", [8458] = "Fire Ward" })[id] end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }; tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | SECT", "in a fight, only Ice Barrier: its hidden total: " + str(ev('bar()')))
ex('C_Spell.GetSpellDescription = function(id) if id == 8458 then return "Absorbs 175 Fire damage." end end; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-4170-0-7-8458-0000ABCDEF", "SEC"); tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | SECT · 175 Fire" and ev('lines()') == 1, "Fire Ward cast in the fight (spell hidden, read from the cast): 'incl. 175' in orange, in the bar: " + str(ev('bar()')))
ex('C_Spell.GetSpellDescription = function(id) return nil end')
ex('CHATLINES = {}; SlashCmdList.WATCHX("shield why")')
check("won't say what's in it" in ev('table.concat(CHATLINES, " | ")'), "/wx shield why in a fight: what the game says of each one")
ex('COMBAT = false; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "all gone: no bar (its lines go with it)")
# a fight: Ice Barrier breaks, the Fire Ward is left – the game answers for neither, its total says something holds:
# the ward seen before the fight on the bar (not gone)
ex('AURAS = { S("Ice Barrier", 13033, 60), S("Fire Ward", 10225, 61) }; AURAS[1].expirationTime = T + 50; AURAS[2].expirationTime = T + 25; TIPS[60] = "Absorbs 448 damage."; TIPS[61] = "Absorbs 175 Fire damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return 175 end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; C_Spell.GetSpellName = function(id) return ({ [13033] = "Ice Barrier", [10225] = "Fire Ward" })[id] end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }; tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and bar()') == "Fire Ward (Fire) | 175", "Ice Barrier broke in a fight, the Fire Ward left: the ward on the bar, not gone: " + str(ev('bar()')))
ex('COMBAT = false; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# a fight: Ice Barrier breaks with no word of it going (seen in game: "Ice Barrier 0" left with 31 s) – asked by its
# instance (the game gave it while it held), it's gone: no empty bar left
ex('COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; C_Spell.GetSpellName = function(id) if id == 13033 then return "Ice Barrier" end end; LIVE = { [97] = true }; C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, inst) if LIVE[inst] then return { name = "SEC" } end end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 97, expirationTime = GetTime() + 60 } } }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier", "cast in a fight: shown")
ex(r'''
ASKED, MAXASK = {}, 0
local f = C_UnitAuras.GetPlayerAuraBySpellID
C_UnitAuras.GetPlayerAuraBySpellID = function(id) ASKED[id] = (ASKED[id] or 0) + 1 return f(id) end
fire("UNIT_AURA", "player"); tick(0.01, 0.01)
C_UnitAuras.GetPlayerAuraBySpellID = f
for id, n in pairs(ASKED) do if id ~= 13033 then MAXASK = math.max(MAXASK, n) end end
''')
# (Ice Barrier, the one shown, is asked once more – for what it holds)
check(ev('MAXASK') == 1 and ev('ASKED[13033]') == 2 and ev('WatchXShield.name:GetText()') == "Ice Barrier",
      "…a change in the fight: each shield asked for once, not twice (%s, Ice Barrier %s)" % (ev('MAXASK'), ev('ASKED[13033]')))
ex(r'''
ASKED, MAXASK = {}, 0
local f = C_UnitAuras.GetPlayerAuraBySpellID
C_UnitAuras.GetPlayerAuraBySpellID = function(id) ASKED[id] = (ASKED[id] or 0) + 1 return f(id) end
for i = 1, 5 do fire("UNIT_AURA", "player"); fire("UNIT_ABSORB_AMOUNT_CHANGED", "player") end
tick(0.11, 0.01)  -- (in a fight: one look per 0.1 s from the game's news – this burst comes right after the last)
C_UnitAuras.GetPlayerAuraBySpellID = f
for id, n in pairs(ASKED) do if id ~= 13033 then MAXASK = math.max(MAXASK, n) end end
''')
check(ev('ASKED[-13033]') is None, "…only shields asked for (not the notes kept beside them)")
check(ev('MAXASK') == 1 and ev('WatchXShield.name:GetText()') == "Ice Barrier",
      "…a burst of ten (a hit, its absorb, the buff's news): looked at once (%s)" % ev('MAXASK'))
ex('LIVE[97] = nil; tick(0.5, 0.25)')
check(not ev('WatchXShield:IsShown()'), "it broke, no word of it going: the game has no such aura now – gone, not 'Ice Barrier 0' for 30 s")
ex('COMBAT = false; C_UnitAuras.GetAuraDataByAuraInstanceID = nil; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# once it's gone: when you can cast it again – the bar stays, empty, the game's swipe and numbers on the icon
ex(r"""
CDS = {}
C_Spell.GetSpellCooldown = function(s)
    local c = CDS[s]
    if c == nil then return nil end
    if c == "hidden" then return { startTime = "SEC", duration = "SEC", isActive = HIDDENACTIVE } end
    if T < c[1] + c[2] then return { startTime = c[1], duration = c[2], isActive = true } end
    return { startTime = 0, duration = 0, isActive = false }
end
C_Spell.GetSpellCooldownDuration = function(s, noGCD) return "DUROBJ" end
function cd() local c = WatchXShield.cd; return c:IsShown() and (c.__cdObj or (c.__cd and (math.floor(c.__cd[1] + c.__cd[2] - T + 0.5) .. "/" .. c.__cd[2]))) or "off" end
""")
# normal: gone with it (an empty "Ice Barrier 0" left there – seen in game – said nothing)
ex('CDS["Ice Barrier"] = { T - 2, 24 }; AURAS = { S("Ice Barrier", 13033, 49) }; TIPS[49] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1); AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "normal: the shield gone – the bar gone (no empty 'Ice Barrier 0')")
ex('tick(25, 0.5); NS.db.shieldCdStay = true')
ex('CDS["Ice Barrier"] = { T - 2, 24 }; AURAS = { S("Ice Barrier", 13033, 50) }; AURAS[1].expirationTime = T + 58; TIPS[50] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | 445" and ev('WatchXShield.time:GetText()') in ("57", "58") and ev('cd()') == "off",
      "up: its time left on the icon (as before), no cooldown: " + str(ev('WatchXShield.time:GetText()')))
ex('AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier" and ev('WatchXShield.amount:GetText()') == "" and ev('cd()') in ("21/24", "22/24")
      and not ev('WatchXShield.time:IsShown()'), "it broke, not ready yet: the bar stays, empty, the icon counting down its cooldown: " + str(ev('cd()')))
check(ev('NS.db.shieldCd and NS.db.shieldCd["Ice Barrier"]') == 24, "its cooldown learnt (24 s, talents and all)")
ex('tick(22.5, 0.25)')
check(not ev('WatchXShield:IsShown()'), "ready: gone")
ex('CDS["Ice Barrier"] = { T, 24 }; AURAS = { S("Ice Barrier", 13033, 51) }; TIPS[51] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('NS.db.shieldCdStay = false; AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "'Then when you can cast it again' off: gone when it breaks")
ex('NS.db.shieldCdStay = true; tick(25, 0.5)')
ex('CDS["Ice Barrier"] = { T, 24 }; AURAS = { S("Ice Barrier", 13033, 52) }; TIPS[52] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1); AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('CDS["Ice Barrier"] = { T - 30, 24 }; fire("SPELL_UPDATE_COOLDOWN"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "Cold Snap (ready again): gone")
ex('AURAS = { S("Power Word: Shield", 10901, 53) }; TIPS[53] = "Absorbs 942 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1); AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "a priest's shield on you (not your spell): gone when it goes")
# a fight hiding the cooldown: the game's own timer on the icon, the bar for the learnt 24 s – or till the game says ready
ex('COMBAT = true; HIDDENACTIVE = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; CDS["Ice Barrier"] = "hidden"; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 98, expirationTime = GetTime() + 60 } } }); tick(0.3, 0.1); fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 98 } }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier" and ev('cd()') == "DUROBJ", "a fight, it broke: the bar stays, the game's own timer on the icon: " + str(ev('cd()')))
ex('HIDDENACTIVE = false; tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown()') and ev('cd()') == "off" and ev('WatchXShield.amount:GetText()') == "SEC",
      "the game says it's ready: no countdown – the bar on the game's own total till the fight's over (one cast again shows)")
ex('UnitGetTotalAbsorbs = function() return 0 end; tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "the total readable again and nothing holds: gone")
# seen in game: Ice Barrier cast again in a fight, no word of it from the game, while WatchX still counted its
# cooldown – the bar sat empty. Now the game's own total is on it (it draws what's really there)
ex('HIDDENACTIVE = true; UnitGetTotalAbsorbs = function() return "SEC" end')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 97, expirationTime = GetTime() + 60 } } }); tick(0.3, 0.1); fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 97 } }); tick(0.3, 0.1)')
print("    shown:", ev('WatchXShield:IsShown()'), ev('WatchXShield.amount:GetText()'), ev('WatchXShield.name:GetText()'))
check(ev('WatchXShield:IsShown() and WatchXShield.amount:GetText()') == "SEC",
      "it broke in a fight: the bar on the game's own total (a new one cast unheard of shows), the countdown on the icon")
ex('COMBAT = false; HIDDENACTIVE = nil; CDS = {}; C_Spell.GetSpellCooldown = nil; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')

# a fight: the game hands over your buffs with the shield just left out (readable, not hidden – seen in game: a new
# Ice Barrier not seen) – its news says it came: shown
ex('COMBAT = true; UnitGetTotalAbsorbs = function() return 500 end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; C_Spell.GetSpellName = function(id) if id == 13033 then return "Ice Barrier" end end; AURAS = { S("Arcane Intellect", 1459, 70) }; TIPS[70] = "Increases Intellect by 31."')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 99, expirationTime = GetTime() + 60 } } }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier", "a new Ice Barrier in a fight, the buffs readable but without it: seen from the game's news: " + str(ev('bar()')))
ex('fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 99 } }); COMBAT = false; UnitGetTotalAbsorbs = nil; AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# a fight, Ice Barrier cast with no news of it (seen in game: sometimes not seen) – its cooldown starting says so
# (the cooldown after it's gone shown elsewhere: off here)
ex('NS.db.shieldCdStay = false; COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; C_Spell.GetSpellName = function(id) if id == 13033 then return "Ice Barrier" end end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }')
ex('CD2 = { ["Ice Barrier"] = { startTime = T, duration = 24, isActive = true } }; C_Spell.GetSpellCooldown = function(s) return CD2[s] end; fire("SPELL_UPDATE_COOLDOWN"); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier", "cast in a fight, no news: its cooldown starting says so – shown: " + str(ev('bar()')))
ex('UnitGetTotalAbsorbs = function() return 0 end; tick(0.3, 0.1); UnitGetTotalAbsorbs = function() return "SEC" end; C_Spell.GetSpellCooldown = nil; tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "the game's total says nothing holds: gone")
# the cooldown's numbers hidden: on, and still on past the global cooldown – cast (once the last one's long over)
ex('tick(25, 1)')
ex('CD2 = { ["Ice Barrier"] = { startTime = "SEC", duration = "SEC", isActive = true } }; C_Spell.GetSpellCooldown = function(s) return CD2[s] end; fire("SPELL_UPDATE_COOLDOWN"); tick(0.5, 0.1)')
check(not ev('WatchXShield:IsShown()'), "numbers hidden, just on: could be the global cooldown – not yet")
ex('tick(1.5, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier", "still on past the global cooldown: it was cast – shown")
ex('C_Spell.GetSpellCooldown = nil; UnitGetTotalAbsorbs = function() return 0 end; tick(0.3, 0.1)')
# only the global cooldown: not taken for a cast
ex('tick(25, 1)')
ex('UnitGetTotalAbsorbs = function() return "SEC" end; CD2 = { ["Ice Barrier"] = { startTime = "SEC", duration = "SEC", isActive = true } }; C_Spell.GetSpellCooldown = function(s) return CD2[s] end; fire("SPELL_UPDATE_COOLDOWN"); tick(0.5, 0.1); CD2["Ice Barrier"].isActive = false; tick(1.5, 0.1)')
check(not ev('WatchXShield:IsShown()'), "only the global cooldown (off again within it): not taken for a cast")
# Fire Ward and Frost Ward share a cooldown: both start together – which was cast can't be told, neither taken
ex('tick(31, 1); UnitGetTotalAbsorbs = function() return "SEC" end; CD2 = { ["Fire Ward"] = { startTime = T, duration = 30, isActive = true }, ["Frost Ward"] = { startTime = T, duration = 30, isActive = true } }; C_Spell.GetSpellCooldown = function(s) return CD2[s] end; fire("SPELL_UPDATE_COOLDOWN"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "Fire Ward and Frost Ward's shared cooldown starting: no Frost Ward made up for a Fire Ward")
ex('NS.db.shieldCdStay = true; COMBAT = false; C_Spell.GetSpellCooldown = nil; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# --- found in review: kept from coming back ---
# the game's news: a nil answer in a fight for a shield that's on isn't "gone"; a refresh's new instance isn't
# wiped by the old one's late removal
ex('COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; C_Spell.GetSpellName = function(id) if id == 13033 then return "Ice Barrier" end end; C_UnitAuras.GetAuraDataByAuraInstanceID = function() return nil end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 101, expirationTime = GetTime() + 60 } } }); tick(0.3, 0.1)')
ex('fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 101 } }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier", "hit in a fight, the game answering nil for it: still up")
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 102, expirationTime = GetTime() + 60 } } }); fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 101 } }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier", "cast again, the old one's removal coming after: the new one stays")
ex('fire("UNIT_AURA", "player", { isFullUpdate = true }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown()'), "a full update in a fight: what was heard is kept")
ex('fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 102 } }); COMBAT = false; C_UnitAuras.GetAuraDataByAuraInstanceID = nil; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# a ward the game doesn't answer for in a fight: still there when Ice Barrier breaks
ex('AURAS = { S("Ice Barrier", 13033, 80), S("Fire Ward", 10225, 81) }; AURAS[1].expirationTime = T + 50; AURAS[2].expirationTime = T + 25; TIPS[80] = "Absorbs 448 damage."; TIPS[81] = "Absorbs 175 Fire damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return 623 end; C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 13033 then return { name = "SEC" } end end; C_Spell.GetSpellName = function(id) return ({ [13033] = "Ice Barrier", [10225] = "Fire Ward" })[id] end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }; tick(0.5, 0.1)')
check(ev('bar()') == "Ice Barrier | 623", "a fight, the game answering for Ice Barrier only: " + str(ev('bar()')))
ex('C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; UnitGetTotalAbsorbs = function() return 175 end; tick(0.5, 0.1)')
check(ev('bar()') == "Fire Ward (Fire) | 175", "Ice Barrier broke, the total says 175 still holds: the ward on the bar, not 'gone': " + str(ev('bar()')))
ex('UnitGetTotalAbsorbs = function() return 0 end; tick(0.3, 0.1); COMBAT = false; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# what a ward held once isn't carried into the next fight
ex('AURAS = { S("Ice Barrier", 13033, 82), S("Fire Ward", 10225, 83) }; TIPS[82] = "Absorbs 448 damage."; TIPS[83] = "Absorbs 40 Fire damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1); AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return 971 end; C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 13033 or id == 10225 then return { name = "SEC" } end end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }; tick(0.5, 0.1)')
check(ev('bar()') == "Ice Barrier + Fire Ward | 971", "a new fight: the ward's old 40 not used (unknown now: the total only, named for both): " + str(ev('bar()')))
ex('COMBAT = false; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# the settings page's example stays while it's open (UNIT_AURA coming)
ex('NS.OpenWindow("shield"); fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier" and "523" in ev('WatchXShield.amount:GetText()'), "the page's example stays when the game's news comes")
ex('WatchXShieldOptions:Hide(); if WatchXSettings then WatchXSettings:Hide() end; tick(0.3, 0.1)')
# just the global cooldown, then the real cast soon after: seen
ex('NS.db.shieldCdStay = false; tick(40, 1); COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }')
ex('CD3 = { ["Ice Barrier"] = { startTime = "SEC", duration = "SEC", isActive = true } }; C_Spell.GetSpellCooldown = function(s) return CD3[s] end; fire("SPELL_UPDATE_COOLDOWN"); tick(1, 0.1); CD3["Ice Barrier"].isActive = false; tick(1, 0.1)')
check(not ev('WatchXShield:IsShown()'), "just the global cooldown: nothing")
ex('CD3["Ice Barrier"].isActive = true; fire("SPELL_UPDATE_COOLDOWN"); tick(2, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier", "the real cast right after: seen")
ex('NS.db.shieldCdStay = true; C_Spell.GetSpellCooldown = nil; UnitGetTotalAbsorbs = function() return 0 end; tick(0.3, 0.1); COMBAT = false; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# Mana Shield cast in the fight, then used up early (seen in game: an empty "Mana Shield 0" stayed for its 60 s):
# gone when the game's news says the buff went – or its combat text "<Mana Shield> fades"
ex(r"""
tick(70, 1)
COMBAT = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end
C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; C_UnitAuras.GetAuraDataByAuraInstanceID = function() return nil end
C_Spell.GetSpellName = function(id) return ({ [13033] = "Ice Barrier", [1463] = "Mana Shield" })[id] end
C_Spell.GetSpellCooldown = nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-4170-0-7-1463-0000ABCD01", "SEC")
fire("UNIT_AURA", "player", { addedAuras = { { spellId = 1463, auraInstanceID = 501 } } })
tick(0.3, 0.1)
""")
check(str(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()')).startswith("Mana Shield"), "Mana Shield cast in the fight: on the bar")
ex('fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 501 } }); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "used up early – the game's news says it went: the bar gone (no empty 'Mana Shield 0' for its 60 s)")
ex(r"""
tick(2, 0.5)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-4170-0-7-1463-0000ABCD02", "SEC"); tick(0.3, 0.1)
GetCurrentCombatTextEventInfo = function() return "Mana Shield" end
""")
check(ev('WatchXShield:IsShown()'), "cast again (no news of the buff this time): on the bar")
ex('fire("COMBAT_TEXT_UPDATE", "AURA_END"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "…the game's combat text '<Mana Shield> fades': gone")
ex('GetCurrentCombatTextEventInfo = nil; COMBAT = false; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('CHATLINES = {}; SlashCmdList.WATCHX("shield why")')
check(not ev('#SAFEERRS > 0'), "no errors caught by WatchX either " + (str(ev('SAFEERRS[1]')) if ev('#SAFEERRS > 0') else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))


# when your shield runs out, for the line on the health bar – its own bar on or not; a ward only when it's all there is
ex(r'''
local P = { name = "Power Word: Shield", spellId = 10901, auraInstanceID = 21, expirationTime = T + 22, duration = 30 }
local W = { name = "Fire Ward", spellId = 10225, auraInstanceID = 22, expirationTime = T + 9, duration = 30 }
AURAS = { P, W }; TIPS[21] = "Absorbs 942 damage."; TIPS[22] = "Absorbs 600 fire damage."
NS.db.shieldBar = false
''')
e, d = ev('(function() local e, d = NS.ShieldEnds() return (e or 0) - T, d end)()')
check(abs(e - 22) < 1e-6 and d == 30, "when your shield runs out: Power Word: Shield's 22 s of 30 – not the Fire Ward's sooner end (%s, %s)" % (e, d))
ex('AURAS = { AURAS[2] }')
e, d = ev('(function() local e, d = NS.ShieldEnds() return (e or 0) - T, d end)()')
check(abs(e - 9) < 1e-6 and d == 30, "…only a ward up: the ward's (%s)" % e)
ex('AURAS = {}')
check(ev('NS.ShieldEnds()') is None, "…none up: none")
ex('NS.db.shieldBar = nil; AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')

# a buff learnt as a shield before that isn't one (it only said "absorb" in passing): let go at the first look – no error
lua, ex, ev = load(extra_stubs='WatchXDB = { wizardSeen = true, shieldIDs = { [99001] = true } }')
ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
local gn = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) if id == 99001 then return "Frigid Power" end return gn(id) end
C_Spell.GetSpellDescription = function(id) if id == 99001 then return "Increases your frost damage by 5%." end return "" end
C_UnitAuras.GetAuraDataByIndex = function() return nil end
COMBAT = true; fire("UNIT_AURA", "player"); tick(0.3, 0.1); COMBAT = false
''')
check(ev('NS.db.shieldIDs[99001]') is None, "a buff once taken for a shield but not one: let go")
check(not ev('#SAFEERRS > 0'), "…without an error " + (str(ev('SAFEERRS[1]')) if ev('#SAFEERRS > 0') else ""))
# the shield bar off: the game says the cooldowns changed all fight long – none of them read for it
ex(r'''
CDREADS = 0
C_Spell.GetSpellCooldown = function(s) CDREADS = CDREADS + 1 return nil end
NS.db.shieldBar = false
for i = 1, 40 do fire("SPELL_UPDATE_COOLDOWN") end
tick(2, 0.1)
NS.db.shieldBar = nil; C_Spell.GetSpellCooldown = nil
''')
check(ev('CDREADS') == 0, "the shield bar off: 40 cooldown updates, no cooldown read (%s)" % ev('CDREADS'))
print("shield:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
