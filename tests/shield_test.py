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
function bar() return WatchXShield and WatchXShield:IsShown() and WatchXShield.name:GetText() .. " | " .. WatchXShield.amount:GetText() or "" end
function extra() return WatchXShield and WatchXShield.extra:IsShown() and WatchXShield.extra:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "" end
''')
ex('AURAS = { S("Arcane Intellect", 1459, 1) }; TIPS[1] = "Increases Intellect by 31."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('not (WatchXShield and WatchXShield:IsShown())'), "no shield: nothing")
ex('AURAS = { S("Arcane Intellect", 1459, 1), S("Power Word: Shield", 10901, 2) }; TIPS[2] = "Absorbs 942 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Power Word: Shield | 942", "Power Word: Shield from its text: " + str(ev('bar()')))
ex('TIPS[2] = "Absorbs 500 damage."; tick(0.3, 0.1)')
print("    bar:", ev('tostring(select(2, WatchXShield.bar:GetMinMaxValues()))'), ev('tostring(WatchXShield.bar:GetValue())'))
check(ev('bar()') == "Power Word: Shield | 500", "hit: it drains (500 of 942): " + str(ev('bar()')))
ex('AURAS[3] = S("Ice Barrier", 13033, 3, 818); AURAS[4] = S("Fire Ward", 10225, 4); TIPS[3] = "Absorbs 818 damage."; TIPS[4] = "Absorbs 523 Fire damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier + Power Word: Shield | 1318", "two shields: both, added up: " + str(ev('bar()')))
check(ev('extra()') == "+523 Fire", "a Fire Ward under it: " + str(ev('extra()')))
ex('AURAS = { S("Fire Ward", 10225, 4) }; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Fire Ward (Fire) | 523", "only a ward: on the bar: " + str(ev('bar()')))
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
# time left: on its icon, from the buff (On the icon: Time left); pulses in its last 5 s; kept (or its usual length) in a fight
ex('NS.db.shieldIconTime = "left"; NS.db.shieldAlways = nil; AURAS = { S("Ice Barrier", 13033, 20) }; AURAS[1].expirationTime = T + 42; TIPS[20] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('WatchXShield.time:IsShown() and WatchXShield.time:GetText()') == "42", "time left from the buff: " + str(ev('WatchXShield.time:GetText()')))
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
ex('NS.db.shieldIconTime = "none"; tick(0.3, 0.25)')
check(not ev('WatchXShield.time:IsShown()'), "On the icon: Nothing – no timer")
ex('NS.db.shieldIconTime = nil; NS.db.shieldTimer = false; tick(0.3, 0.25)')
check(not ev('WatchXShield.time:IsShown()') and not ev('WatchXShield.cd:IsShown()'), "the old 'Time left' tick off: still nothing")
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
# When you can cast it again (the usual on the icon): the game's swipe and numbers, from its cooldown
ex(r'''
CDS = {}
C_Spell.GetSpellCooldown = function(s)
    local c = CDS[s]
    if c == nil then return nil end           -- (not your spell)
    if c == "hidden" then return { startTime = "SEC", duration = "SEC", isActive = HIDDENACTIVE } end
    if T < c[1] + c[2] then return { startTime = c[1], duration = c[2], isActive = true } end
    return { startTime = 0, duration = 0, isActive = false }
end
C_Spell.GetSpellCooldownDuration = function(s, noGCD) return "DUROBJ" end
function cd() local c = WatchXShield.cd; return c:IsShown() and (c.__cdObj or (c.__cd and (math.floor(c.__cd[1] + c.__cd[2] - T + 0.5) .. "/" .. c.__cd[2]))) or "off" end
''')
ex('CDS["Ice Barrier"] = { T - 2, 24 }; AURAS = { S("Ice Barrier", 13033, 30) }; AURAS[1].expirationTime = T + 58; TIPS[30] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Ice Barrier | 445", "Ice Barrier up: " + str(ev('bar()')))
check(ev('cd()') == "22/24", "its icon: when you can cast it again (22 of 24 s), not how long it lasts: " + str(ev('cd()')))
check(not ev('WatchXShield.time:IsShown()'), "no 'time left' on it")
check(ev('NS.db.shieldCd and NS.db.shieldCd["Ice Barrier"]') == 24, "its cooldown learnt (24 s, talents and all)")
ex('AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier" and ev('WatchXShield.amount:GetText()') == "" and ev('cd()') in ("21/24", "22/24"),
      "it broke, not ready yet: the bar stays, empty, counting down: " + str(ev('bar()')) + " " + str(ev('cd()')))
ex('tick(22.5, 0.25)')
check(not ev('WatchXShield:IsShown()'), "ready: gone")
ex('CDS["Ice Barrier"] = { T, 24 }; AURAS = { S("Ice Barrier", 13033, 31) }; TIPS[31] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('NS.db.shieldCdStay = false; AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "'Stays while it cools down' off: gone when it breaks")
ex('NS.db.shieldCdStay = nil; tick(25, 0.5)')
# Cold Snap: ready again at once
ex('CDS["Ice Barrier"] = { T, 24 }; AURAS = { S("Ice Barrier", 13033, 32) }; TIPS[32] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1); AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown()'), "(broke: stays)")
ex('CDS["Ice Barrier"] = { T - 30, 24 }; fire("SPELL_UPDATE_COOLDOWN"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "Cold Snap (ready again): gone")
# only the global cooldown: nothing on the icon; not yours (a priest's shield on a mage): nothing
ex('CDS["Ice Barrier"] = { T, 1.5 }; AURAS = { S("Ice Barrier", 13033, 33) }; TIPS[33] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('cd()') == "off", "the global cooldown only: nothing on the icon: " + str(ev('cd()')))
ex('AURAS = { S("Power Word: Shield", 10901, 34) }; TIPS[34] = "Absorbs 942 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('bar()') == "Power Word: Shield | 942" and ev('cd()') == "off", "a priest's shield on you (not your spell): no cooldown")
ex('AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "it goes: gone (nothing of yours cooling)")
# a fight: Forever hides the cooldown – the game's own timer on the icon, the bar stays its learnt 24 s
ex('COMBAT = true; HIDDENACTIVE = true; issecretvalue = function(v) return v == "SEC" end; UnitGetTotalAbsorbs = function() return "SEC" end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; AURAS = { { name = "SEC", spellId = "SEC", auraInstanceID = "SEC" } }; CDS["Ice Barrier"] = "hidden"')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 95, expirationTime = GetTime() + 60 } } }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier" and ev('cd()') == "DUROBJ",
      "cast in a fight, the cooldown hidden: the game's own timer on the icon: " + str(ev('cd()')))
ex('fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 95 } }); tick(0.3, 0.1)')
check(ev('WatchXShield:IsShown() and WatchXShield.name:GetText()') == "Ice Barrier" and ev('cd()') == "DUROBJ", "it broke: the bar stays, the game's timer on it")
ex('tick(10, 0.5)')
check(ev('WatchXShield:IsShown()'), "still cooling 10 s on")
ex('HIDDENACTIVE = false; tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()'), "the game says it's not on cooldown any more: gone")
ex('HIDDENACTIVE = true; fire("UNIT_AURA", "player", { addedAuras = { { spellId = 13033, auraInstanceID = 96, expirationTime = GetTime() + 60 } } }); tick(0.3, 0.1); fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 96 } }); tick(0.3, 0.1)')
ex('tick(25, 0.5)')
check(not ev('WatchXShield:IsShown()'), "the game won't say (the global cooldown keeps it 'on'): gone after its 24 s")
ex('COMBAT = false; HIDDENACTIVE = nil; CDS = {}; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; UnitGetTotalAbsorbs = nil; AURAS = {}; issecretvalue = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# On the icon: Time left – no cooldown on it
ex('NS.db.shieldIconTime = "left"; CDS["Ice Barrier"] = { T, 24 }; AURAS = { S("Ice Barrier", 13033, 35) }; AURAS[1].expirationTime = T + 60; TIPS[35] = "Absorbs 445 damage."; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('cd()') == "off" and ev('WatchXShield.time:IsShown()'), "On the icon: Time left – the buff's time, no cooldown")
ex('NS.db.shieldIconTime = nil; CDS = {}; AURAS = {}; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# the page's example: a cooldown on its icon
ex('NS.OpenWindow("shield")')
check(ev('WatchXShield:IsShown() and WatchXShield.cd:IsShown()'), "the Shield page's example: a cooldown on its icon")
ex('WatchXSettings:Hide(); WatchXShieldOptions:Hide(); tick(0.3, 0.1)')
check(not ev('WatchXShield:IsShown()') and not ev('WatchXShield.cd:IsShown()'), "page closed: gone")
ex('CHATLINES = {}; SlashCmdList.WATCHX("shield why")')
check(not ev('#SAFEERRS > 0'), "no errors caught by WatchX either " + (str(ev('SAFEERRS[1]')) if ev('#SAFEERRS > 0') else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("shield:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
