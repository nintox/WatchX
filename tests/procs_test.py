# Class procs: one glowing icon per proc that's up, side by side (two at once both show), each staying while it's up,
# with its stacks; reactive abilities (only usable now), proc buffs (by spell ID, works in a fight), Freeze on the
# target; not shouted at login; no enemy targeted: reactive ones off the screen.
import sys
from harness import load, errors

lua, ex, ev = load()
ex('function methods:SetFrameStrata(v) self.__strata = v end; function methods:GetFrameStrata() return self.__strata or "MEDIUM" end')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.potionPlate = false   -- (the potion alert's own container: potionalert_test)
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
USABLE, BUFF, KNOWN = {}, {}, { Overpower = true, Revenge = true, Execute = true }
UnitClass = function() return "Warrior", "WARRIOR" end
C_Spell.GetSpellInfo = function(n) if type(n) == "number" or KNOWN[n] then return { name = n } end end
C_Spell.IsSpellUsable = function(n) return USABLE[n] == true, false end
C_UnitAuras.GetPlayerAuraBySpellID = function(id) local b = BUFF[id]; if b then return { spellId = id, applications = type(b) == "number" and b or 0 } end end
FOE = true
UnitExists = function(u) return u == "target" and FOE end
UnitCanAttack = function(a, b) return b == "target" and FOE end
UnitIsDead = function() return false end
UnitIsDeadOrGhost = function() return false end
PLAYED = 0
NS.PlayChoice = function() PLAYED = PLAYED + 1; return true end
function up() if not (WatchXProc and WatchXProc:IsShown()) then return "" end return table.concat(NS.ProcActive(), " + ") end
''')
ex('USABLE.Execute = true; fire("PLAYER_ENTERING_WORLD"); tick(0.2, 0.1)')
check(ev('up()') == "Execute", "at login: what's up shows: " + str(ev('up()')))
ex('NS.db.sounds = { proc = "raid" }; PLAYED = 0; USABLE.Revenge = true; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
check(ev('up()') == "Execute + Revenge", "Revenge too: both, side by side: " + str(ev('up()')))
check(ev('PLAYED') == 1, "the sound once, for the new one")
ex('tick(3, 0.25)')
check(ev('up()') == "Execute + Revenge", "they stay while they're up")
ex('USABLE.Execute = false; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
check(ev('up()') == "Revenge", "Execute gone: just Revenge")
ex('PLAYED = 0; FOE = false; fire("PLAYER_TARGET_CHANGED"); tick(0.2, 0.1)')
check(ev('up()') == "", "no enemy targeted: off the screen")
ex('FOE = true; fire("PLAYER_TARGET_CHANGED"); tick(0.2, 0.1)')
check(ev('up()') == "Revenge" and ev('PLAYED') == 0, "an enemy again: back, not shouted again")
ex('USABLE.Revenge = false; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
# in a fight, asked 4 times a second
ex('fire("PLAYER_REGEN_DISABLED"); USABLE.Execute = true; tick(0.4, 0.1)')
check(ev('up()') == "Execute", "a fight: Execute found by the ticker")
ex('USABLE.Execute = false; tick(0.4, 0.1); fire("PLAYER_REGEN_ENABLED")')
# a mage: two procs at once, and stacks
ex('UnitClass = function() return "Mage", "MAGE" end; fire("SPELLS_CHANGED"); tick(0.2, 0.1)')
ex('BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1); BUFF[400589] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Fingers of Frost + Missile Barrage", "a double proc: both icons: " + str(ev('up()')))
ex('BUFF[400670] = 2; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('NS.ProcCount("Fingers of Frost")') == 2, "Fingers of Frost x2: its stacks on the icon")
ex('BUFF[400670] = nil; BUFF[400589] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "used up: gone")
# Heating Up only at 3; Freeze on the target
ex('BUFF[400625] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "Heating Up, 1 stack: not yet")
ex('BUFF[400625] = 3; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Heating Up", "Heating Up at 3")
# (like Forever's: the list's third argument is how many, not a spell – every debuff comes back; each one compared)
ex('''BUFF[400625] = nil; FROZEN = false; CHILLED = true
C_UnitAuras.GetUnitAuraInstanceIDs = function(u, f, n) local t = {} if u == "target" and f == "HARMFUL" then if CHILLED then t[#t + 1] = 6 end if FROZEN then t[#t + 1] = 7 end end return t end
local oGI = C_UnitAuras.GetAuraDataByAuraInstanceID
C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, i) if u == "target" and i == 6 then return { spellId = 116 } end if u == "target" and i == 7 then return { spellId = 122 } end if oGI then return oGI(u, i) end end
fire("UNIT_AURA", "target"); tick(0.2, 0.1)''')
check(ev('up()') == "", "a Frostbolt's chill on the target: not frozen (%s)" % ev('up()'))
ex('FROZEN = true; fire("UNIT_AURA", "target"); tick(0.2, 0.1)')
check(ev('up()') == "Frost Nova / Freeze", "Frost Nova on the target: Frost Nova / Freeze: " + str(ev('up()')))
ex('FROZEN = false; CHILLED = false; fire("UNIT_AURA", "target"); tick(0.2, 0.1); C_UnitAuras.GetUnitAuraInstanceIDs = nil')
# one unticked on its page; the game's own glows (until the game puts them out), can be off
ex('NS.db.procOff = { Clearcasting = true }; BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "Clearcasting unticked: not shown")
ex('NS.db.procOff = nil; BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
ex('C_Spell.GetSpellName = function(id) return id == 99 and "Arcane Surge" or nil end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('up()') == "", "the game's own glows: off by default (it lights shields up too)")
ex('NS.db.procGame = true; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('up()') == "Arcane Surge", "ticked: the game's proc glow shown")
ex('fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 99)')
check(ev('up()') == "", "and gone when the game puts it out")
# Battle Shout (a 2-minute buff on you) lit up by the game, or under a proc's ID: not a proc
ex('oGet = C_UnitAuras.GetPlayerAuraBySpellID; C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 6673 or id == 1289681 then return { spellId = id, duration = 120, applications = 0 } end return oGet(id) end')
ex('C_Spell.GetSpellName = function(id) if id == 6673 then return "Battle Shout" end return id == 99 and "Arcane Surge" or nil end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 6673)')
check(ev('up()') == "", "the game lights Battle Shout up (a 2-minute buff on you): not shown")
ex('UnitClass = function() return "Warrior", "WARRIOR" end; fire("SPELLS_CHANGED"); fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "a long buff under a proc's ID: not shown: " + str(ev('up()')))
# Ice Armor: seen on you once out of a fight (30 min) – remembered; the game lighting it up when it's gone: not shown
ex('oIdx = C_UnitAuras.GetAuraDataByIndex; C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "player" and i == 1 and f == "HELPFUL" then return { name = "Ice Armor", spellId = 7302, duration = 1800 } end end; fire("UNIT_AURA", "player"); tick(0.6, 0.1)')
check(ev('NS.db.procLong["Ice Armor"]') == 1800, "Ice Armor (30 min) remembered as an ordinary buff")
ex('C_UnitAuras.GetAuraDataByIndex = oIdx; C_Spell.GetSpellName = function(id) if id == 7302 then return "Ice Armor" end end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 7302)')
check(ev('up()') == "", "the game lights Ice Armor up after it ran out: not shown")
ex('C_UnitAuras.GetPlayerAuraBySpellID = oGet; UnitClass = function() return "Mage", "MAGE" end; fire("SPELLS_CHANGED"); tick(0.2, 0.1)')
# Mana Shield (in the list of ordinary ones) and a 60-second buff seen on you, lit up in a fight: not shown
ex('C_Spell.GetSpellName = function(id) return ({ [1463] = "Mana Shield", [11426] = "Ice Barrier", [77] = "Frost Shield", [99] = "Arcane Surge", [30455] = "Ice Lance" })[id] end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 1463); fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 11426)')
check(ev('up()') == "", "Mana Shield and Ice Barrier lit up in a fight: not shown: " + str(ev('up()')))
ex('NS.db.procLong["Frost Shield"] = 60; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 77)')
check(ev('up()') == "", "a 60-second buff of yours lit up: not shown")
ex('BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1); fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 30455)')
check(ev('up()') == "Fingers of Frost", "Ice Lance lit up with Fingers of Frost up: not twice: " + str(ev('up()')))
ex('BUFF[400670] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
ex('NS.db.procGame = false; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('up()') == "", "the game's own off: not shown")
ex('NS.db.procGame = nil')
# the look: just the glowing icon by default; the name beside it is a tick
ex('BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('WatchXProc:IsShown()') and not ev('NS.ProcSlot(1).name:IsShown()'), "default: just the icon, no name")
check(ev('NS.ProcSlot(1).pulses[1]:IsPlaying()'), "with a pulsing glow")
ex('NS.db.procText = true; NS.ProcLayout()')
check(ev('NS.ProcSlot(1).press:GetText()') == "» Ice Lance", "name on: what to press under it")
ex('NS.db.procText = nil; BUFF[400670] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
# off
ex('NS.db.procs = false; BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "switched off: nothing")
ex('NS.db.procs = nil; BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
ex('CHATLINES = {}; SlashCmdList.WATCHX("procs"); tick(1, 0.1)')
check(ev('up()') == "Missile Barrage + Clearcasting" and any("Class procs" in str(l) for l in ev('CHATLINES').values()), "/wx procs: one after another: " + str(ev('up()')))
ex('tick(0.5, 0.1)')
check(ev('#NS.ProcActive(1)') == 3 and ev('NS.ProcSlot(1).order:GetText()') == "1" and ev('NS.ProcSlot(3).order:GetText()') == "3",
      "…three, numbered 1, 2, 3 in the order they line up")
check(ev('NS.ProcSlot(3).pop:IsPlaying()'), "each slides in")
ex('tick(5, 0.25)')
check(ev('up()') == "", "the test ends")
ex('NS.StartMove(true)')
check(ev('WatchXProc:IsShown()') and ev('#NS.ProcActive(1)') == 3 and ev('NS.ProcSlot(2).order:GetText()') == "2", "unlocked: three numbered examples to place")
check(ev('WatchXProc3 and WatchXProc3:IsShown() and WatchXProc3.bg:IsShown()') and ev('WatchXProc3.tag:GetText()') == "Buffs & procs",
      "…and Buffs & procs, to place too")
ex('NS.StopMove()')
check(ev('not WatchXProc:IsShown()'), "locked: gone")
ex('NS.OpenProcSettings()')
check(ev('WatchXProcOptions and WatchXProcOptions:IsShown()'), "its page opens (General > Class procs)")
ex('tick(1, 0.1)')
check(ev('#NS.ProcActive(1)') == 3 and ev('NS.ProcSlot(1).order:GetText()') == "1", "while it's open: three numbered examples where they'd be")
x0 = ev('({NS.ProcSlot(3):GetPoint()})[5]')
ex('NS.db.procGap = 30; NS.ProcLayout()')
x1 = ev('({NS.ProcSlot(3):GetPoint()})[5]')
check(x1 != x0, "Space between changed: they move apart at once (%s -> %s)" % (x0, x1))
ex('NS.db.procGap = nil; NS.ProcLayout(); WatchXProcOptions:Hide(); if WatchXSettings then WatchXSettings:Hide() end')
check(ev('#NS.ProcActive()') == 0, "page closed: the examples gone")

# your own buffs: by name (the ID learnt out of a fight), then by ID in a fight; on your target too
# (Buffs & procs off here: then they go to spot 1 or 2, as before it came)
ex('NS.db.procBuffs = false')
ex(r"""
NAMED = {}
C_UnitAuras.GetAuraDataBySpellName = function(u, n, f) local a = NAMED[u .. "|" .. n .. "|" .. f]; if a then return a end end
C_Spell.GetSpellName = function(id) if id == 2825 then return "Bloodlust" end if id == 99 then return "Arcane Surge" end end
""")
check(ev('NS.AddProcBuff("Power Word: Shield")') == True, "add your own buff by name")
ex('NAMED["player|Power Word: Shield|HELPFUL"] = { spellId = 10901, applications = 0 }; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Power Word: Shield", "on you: shown: " + str(ev('up()')))
check(ev('NS.db.procCustom[1].ids[1]') == 10901, "its spell ID learnt")
ex('NAMED = {}; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "gone: off")
ex('BUFF[10901] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Power Word: Shield", "in a fight (by the learnt ID): shown")
ex('BUFF[10901] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('NS.AddProcBuff("2825")') == True and ev('NS.db.procCustom[2].name') == "Bloodlust", "add by spell ID: its name")
check(ev('NS.AddProcBuff("99999")') == False, "a wrong ID: not added")
ex('NS.AddProcBuff("Hunter\'s Mark", true); FOE = true; NAMED["target|Hunter\'s Mark|HARMFUL"] = { spellId = 14325 }; fire("UNIT_AURA", "target"); tick(0.2, 0.1)')
check(ev('up()') == "Hunter's Mark", "on your target: shown: " + str(ev('up()')))
ex('NAMED = {}; fire("UNIT_AURA", "target"); tick(0.2, 0.1)')
check(ev('up()') == "", "off the target: gone")
# where and how: spot 2, the way they grow, order, one at a time, size
ex('BUFF[10901] = true; BUFF[2825] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Power Word: Shield + Bloodlust", "two of your own up")
def pt(i, s=1): return ev('({NS.ProcSlot(%d, %d):GetPoint()})[4]' % (i, s)), ev('({NS.ProcSlot(%d, %d):GetPoint()})[5]' % (i, s))
check(pt(1) == (0, 0) and pt(2)[1] < 0 and pt(2)[0] == 0, "spot 1 (right of you, as standard) grows downwards: " + str(pt(2)))
check(ev('({WatchXProc:GetPoint()})[4]') > 0, "as standard: spot 1 to your right")
ex('NS.db.procGrow = "center"; NS.ProcLayout()')
check(pt(1)[0] < 0 and pt(2)[0] > 0, "out from the middle, if you like")
ex('NS.db.procGrow = "down"; NS.ProcLayout()')
ex('NS.db.procOrder = "first"; NS.ProcLayout()')
check(ev('NS.ProcSlot(1).key') == "ownBloodlust", "newest first")
ex('NS.db.procOne = true; NS.ProcLayout()')
check(ev('NS.ProcSlot(1).key') == "ownBloodlust" and not ev('NS.ProcSlot(2):IsShown()'), "one at a time: just the newest")
ex('NS.db.procOne = nil; NS.db.procOrder = nil; NS.db.procGrow = nil; NS.db.procSize = 80; NS.ProcLayout()')
check(ev('NS.ProcSlot(1):GetWidth()') == 80, "size: bigger")
ex('NS.db.procSize = nil; NS.db.procSpot = { Bloodlust = 2 }; NS.ProcLayout()')
check(ev('WatchXProc2 and WatchXProc2:IsShown()') and ev('table.concat(NS.ProcActive(2), ",")') == "Bloodlust"
      and ev('table.concat(NS.ProcActive(1), ",")') == "Power Word: Shield", "Bloodlust sent to spot 2: its own place")
check(ev('({WatchXProc2:GetPoint()})[5]') > 0, "as standard: spot 2 above you")
ex('NS.StartMove(true)')
check(ev('WatchXProc2:IsShown() and WatchXProc2.bg:IsShown()'), "unlocked: spot 2 to place too")
ex('NS.StopMove()')
# the page: a row each, remove your own
ex('NS.OpenProcSettings()')
check(ev('WatchXProcAdd ~= nil'), "the page: a box to add your own")
ex('WatchXProcOptions:Hide(); if WatchXSettings then WatchXSettings:Hide() end')
ex('NS.RemoveProcBuff("Bloodlust"); tick(0.2, 0.1)')
check(ev('up()') == "Power Word: Shield" and ev('#NS.db.procCustom') == 2, "removed: gone")
ex('if WatchXSettings then WatchXSettings:Hide() end; BUFF[10901] = nil; NS.db.procCustom = nil; NS.db.procSpot = nil; NS.db.procBuffs = nil; fire("SPELLS_CHANGED"); tick(0.2, 0.1)')
# Buffs & procs: your own buffs and your trinkets' procs – icons in a place of their own, the game's proc art or not
ex(r"""
function up3() if not (WatchXProc3 and WatchXProc3:IsShown()) then return "" end return table.concat(NS.ProcActive(3), " + ") end
NAMED = {}
C_UnitAuras.GetAuraDataBySpellName = function(u, n, f) local a = NAMED[u .. "|" .. n .. "|" .. f]; if a then return a end end
""")
ex('NS.AddProcBuff("Power Word: Shield"); NAMED["player|Power Word: Shield|HELPFUL"] = { spellId = 10901, applications = 0 }; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up3()') == "Power Word: Shield" and ev('#NS.ProcActive(1)') == 0, "your own buff: in Buffs & procs, not with your class's procs: " + str(ev('up3()')))
check(ev('({WatchXProc3:GetPoint()})[4]') < 0, "as standard: left of you")
ex('NS.db.procLook = "art"; NS.ProcLayout()')
check(ev('up3()') == "Power Word: Shield" and not ev('NS.ProcSlot(1, 3).wxArt'), "with the game's proc art: still an icon, in its own place")
ex('NS.db.procLook = nil; NS.ProcLayout()')
ex('NS.db.procSpot = { ["Power Word: Shield"] = 1 }; NS.ProcLayout()')
check(ev('table.concat(NS.ProcActive(1), ",")') == "Power Word: Shield" and ev('up3()') == "", "sent to spot 1 (on the page): there instead")
ex('NS.db.procSpot = nil; NS.db.procBuffs = false; NS.ProcLayout()')
check(ev('table.concat(NS.ProcActive(1), ",")') == "Power Word: Shield", "Buffs & procs off: in spot 1, as before")
ex('NS.db.procBuffs = nil; NS.db.procs = false; NS.ProcLayout(); fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up3()') == "Power Word: Shield", "Class procs off: Buffs & procs still shows yours")
ex('NS.StartMove(true)')
check(ev('WatchXProc3:IsShown() and WatchXProc3.bg:IsShown()') and not ev('WatchXProc:IsShown()'), "…and is there to place, alone")
ex('NS.StopMove(); NS.db.procs = nil')
ex('NAMED = {}; NS.RemoveProcBuff("Power Word: Shield"); NS.db.procCustom = nil; tick(0.2, 0.1)')
# a trinket's proc, by itself: Mark of the Chosen (no Use:: its buff named as it is) – its ID learnt, then in a fight
ex(r"""
WORNP = { [13] = 17774, [14] = 11122 }
GetInventoryItemID = function(u, s) return WORNP[s] end
C_Item.GetItemNameByID = function(id) return ({ [17774] = "Mark of the Chosen", [11122] = "Carrot on a Stick", [21180] = "Earthstrike" })[id] end
C_Item.GetItemSpell = function(id) if id == 21180 then return "Earthstrike", 25891 end end
fire("PLAYER_EQUIPMENT_CHANGED", 13); tick(0.2, 0.1)
""")
names = ev('(function() local t = {} for _, w in ipairs(NS.ProcWatch()) do if w.gear then t[#t + 1] = w.name end end return table.concat(t, ",") end)()')
check(names == "Mark of the Chosen", "your trinkets' procs watched: Mark of the Chosen (Carrot on a Stick: none) – " + str(names))
ex('NAMED["player|Mark of the Chosen|HELPFUL"] = { spellId = 1321970, applications = 0 }; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up3()') == "Mark of the Chosen", "it lights up: shown in Buffs & procs – " + str(ev('up3()')))
check(1321970 in list(ev('NS.db.procGear["Mark of the Chosen"].ids').values()), "…Forever's ID for it learnt (kept)")
ex('NAMED = {}; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up3()') == "", "…gone when it runs out")
ex('fire("PLAYER_REGEN_DISABLED"); BUFF[1321970] = true; tick(0.6, 0.1)')
check(ev('up3()') == "Mark of the Chosen", "…in a fight too, by that ID")
ex('BUFF[1321970] = nil; tick(0.6, 0.1); fire("PLAYER_REGEN_ENABLED")')
# a trinket you press: its Use:'s buff
ex('WORNP[14] = 21180; fire("PLAYER_EQUIPMENT_CHANGED", 14); tick(0.2, 0.1); BUFF[25891] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up3()') == "Earthstrike", "a trinket you press: its buff shown (by its Use:'s ID) – " + str(ev('up3()')))
ex('BUFF[25891] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
# your weapon's procs by themselves: its Chance on hit: (Felstriker) and its enchant's (Crusader: Holy Strength) – and your race's own
ex(r"""
WORNP[16] = 12590; WORNP[17] = 9999
C_Item.GetItemNameByID = function(id) return ({ [17774] = "Mark of the Chosen", [11122] = "Carrot on a Stick", [21180] = "Earthstrike", [12590] = "Felstriker", [9999] = "Big Sword" })[id] end
GetInventoryItemLink = function(u, s) if s == 16 then return "|cff0070dd|Hitem:12590:1900:0:0:0:0:0:0:60:0:0:0:0|h[Felstriker]|h|r" end if s == 17 then return "|cffffffff|Hitem:9999::::::::60:::::|h[Big Sword]|h|r" end end
oRace = UnitRace; UnitRace = function() return "Orc", "Orc" end
fire("PLAYER_EQUIPMENT_CHANGED", 16); tick(0.2, 0.1)
""")
gear = ev('(function() local t = {} for _, w in ipairs(NS.ProcWatch()) do if w.gear then t[#t + 1] = w.name .. "=" .. tostring(w.gear) end end return table.concat(t, ",") end)()') or ""
print("    watched:", gear)
check("Felstriker=weapon" in gear and "Holy Strength=weapon" in gear, "a weapon swapped in: its proc and its Crusader's watched – " + gear)
check("Big Sword" not in gear, "…a weapon with no proc: not watched by its name")
check("Blood Fury=race" in gear and "Cannibalize" not in gear, "your race's own: Blood Fury (an Orc)")
for bid, nm in ((16551, "Felstriker"), (20007, "Holy Strength"), (20572, "Blood Fury")):
    ex('BUFF[%d] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)' % bid)
    check(ev('up3()') == nm, "%s lights up: shown in Buffs & procs – %s" % (nm, ev('up3()')))
    ex('BUFF[%d] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)' % bid)
ex('fire("PLAYER_REGEN_DISABLED"); BUFF[20007] = true; tick(0.6, 0.1)')
check(ev('up3()') == "Holy Strength", "…in a fight too, by its ID")
ex('BUFF[20007] = nil; tick(0.6, 0.1); fire("PLAYER_REGEN_ENABLED")')
ex('NS.db.procRaceOn = false; NS.ProcRewatch(); tick(0.2, 0.1); BUFF[20572] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up3()') == "", "Your race's own off: not watched")
ex('BUFF[20572] = nil; NS.db.procRaceOn = nil; NS.ProcRewatch(); tick(0.2, 0.1)')
ex('NS.db.procGearOn = false; NS.ProcRewatch(); tick(0.2, 0.1); BUFF[25891] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up3()') == "", "Your trinkets' procs off: not watched")
ex('BUFF[25891] = nil; NS.db.procGearOn = nil; NS.ProcRewatch(); tick(0.2, 0.1)')
ex('NS.db.procGearOn = nil; NS.ProcRewatch(); tick(0.2, 0.1)')
ex('NS.OpenProcSettings(); tick(0.2, 0.1)')
ex('for _, f in ipairs(FRAMES) do if f.nameFS and f.nameFS:GetText() == "Your gear\'s procs" then GSW = f end end; GSW:SetChecked(false); GSW:GetScript("OnClick")(GSW)')
check(ev('NS.db.procGearOn') == False, "its switch on the page: off")
ex('GSW:SetChecked(true); GSW:GetScript("OnClick")(GSW)')
check(ev('NS.db.procGearOn') is None, "…and on again")
page = ev('(function() local t = {} for _, f in ipairs(FRAMES) do if type(f.__text) == "string" and f.__text:find("Mark of the Chosen") then t[#t + 1] = f.__text end end return table.concat(t, "|") end)()') or ""
check("Mark of the Chosen" in page and "your trinket's" in page, "the page: your trinket's proc in the list, to tick off")
page = ev('(function() local t = {} for _, f in ipairs(FRAMES) do if type(f.__text) == "string" and (f.__text:find("your weapon") or f.__text:find("your race")) then t[#t + 1] = f.__text end end return table.concat(t, "|") end)()') or ""
check("your weapon's" in page and "your race's" in page, "…and your weapon's and your race's")
ex('for _, f in ipairs(FRAMES) do if f.nameFS and f.nameFS:GetText() == "Your race\'s own" then RSW = f end end; RSW:SetChecked(false); RSW:GetScript("OnClick")(RSW)')
check(ev('NS.db.procRaceOn') == False, "Your race's own: a switch on the page")
ex('RSW:SetChecked(true); RSW:GetScript("OnClick")(RSW)')
ex('WatchXProcOptions:Hide(); if WatchXSettings then WatchXSettings:Hide() end')
ex('WORNP = {}; fire("PLAYER_EQUIPMENT_CHANGED", 13); fire("PLAYER_EQUIPMENT_CHANGED", 14); NS.db.procGear = nil; GetInventoryItemID = nil; GetInventoryItemLink = nil; UnitRace = oRace; tick(0.2, 0.1)')
ex('CHATLINES = {}; NS.db.procGame = true; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99); SlashCmdList.WATCHX("procs why")')
why = " | ".join(str(l) for l in ev('CHATLINES').values())
print("    why:", why[:400])
check("on the screen" in why and "your buffs" in why.lower() and "watched" in why and "Arcane Surge (99)" in why, "/wx procs why: what it sees")
ex('NS.db.procGame = nil; fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 99)')
# Forever's own ID for Clearcasting (not in the list): seen on you out of a fight – learnt; then found in a fight
ex('oIdx2 = C_UnitAuras.GetAuraDataByIndex; C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "player" and i == 1 and f == "HELPFUL" then return { name = "Clearcasting", spellId = 1300123, duration = 15 } end end; fire("UNIT_AURA", "player"); tick(0.6, 0.1)')
check(ev('NS.db.procIds and NS.db.procIds["Clearcasting"] and NS.db.procIds["Clearcasting"][1]') == 1300123, "Forever's Clearcasting ID learnt out of a fight")
ex('C_UnitAuras.GetAuraDataByIndex = oIdx2; BUFF[1300123] = true; fire("PLAYER_REGEN_DISABLED"); tick(0.6, 0.1)')
check("Clearcasting" in str(ev('up()')), "and found by it in a fight: " + str(ev('up()')))
ex('BUFF[1300123] = nil; tick(0.6, 0.1); fire("PLAYER_REGEN_ENABLED"); NS.db.procIds = nil; fire("SPELLS_CHANGED")')
# in a fight Forever won't answer "do you have buff X?" – but UNIT_AURA says what was added and what went (as
# SpellActivationOverlay reads it): Fingers of Frost found that way, its stacks, gone when it's removed
ex('oGet2 = C_UnitAuras.GetPlayerAuraBySpellID; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; COMBAT = true; fire("PLAYER_REGEN_DISABLED")')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 400670, auraInstanceID = 55, applications = 1, expirationTime = GetTime() + 15 } } }); tick(0.3, 0.1)')
check(ev('up()') == "Fingers of Frost", "in a fight: Fingers of Frost from the game's news: " + str(ev('up()')))
ex('C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, i) if i == 55 then return { applications = 2 } end end; fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 55 } }); tick(0.3, 0.1)')
check(ev('NS.ProcCount("Fingers of Frost")') == 2, "its stacks updated: 2")
ex('fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 55 } }); tick(0.3, 0.1)')
check(ev('up()') == "", "removed: gone")
ex('fire("UNIT_AURA", "target", { addedAuras = { { spellId = 122, auraInstanceID = 77 } } }); tick(0.3, 0.1)')
check(ev('up()') == "Frost Nova / Freeze", "Frost Nova on the target, heard in a fight")
ex('fire("PLAYER_TARGET_CHANGED"); fire("UNIT_AURA", "target", { addedAuras = { { spellId = 33395, auraInstanceID = 78 } } }); tick(0.3, 0.1)')
check(ev('up()') == "Frost Nova / Freeze", "the Water Elemental's Freeze: the same one, Frost Nova / Freeze")
ex('fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('up()') == "", "a new target: its old news forgotten")
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 400670, auraInstanceID = 56 } } }); tick(0.3, 0.1)')
check(ev('up()') == "Fingers of Frost", "no end time given: shown")
ex('tick(61, 1)')
check(ev('up()') == "", "and dropped after a minute without news")
ex('C_UnitAuras.GetPlayerAuraBySpellID = oGet2; COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.3, 0.1)')
# "In a fight too" (on as standard): the game's AuraContainer, as SpellActivationOverlay and ForeverAuras – one aura
# group per spot for your procs and one for your target's freezes: the game puts up a button for each one that's on
# (its own icon, close together the way the spot grows); WatchX dresses it, the game writes its stacks and time
ex(r"""
GROUPS = {}
C_Secrets = { GetSpellAuraSecrecy = function() return 0 end }
AnchorUtil = { FlowLayoutAxis = { Horizontal = 1, Vertical = 2 }, FlowDirection = { Left = 1, Right = 2, Up = 3, Down = 4 } }
local oCF = CreateFrame
CreateFrame = function(kind, name, parent, tmpl)
    local f = oCF(kind, name, parent, tmpl)
    if kind == "AuraContainer" then
        f.SetUnit = function(self, u) self.unit = u end
        f.AddAuraGroup = function(self, key, filter, o)
            local spot = (self:GetParent() and self:GetParent():GetName() == "WatchXProc2") and 2 or 1
            local g = { c = self, unit = self.unit, filter = filter, ids = o.candidateFilters.includeSpellIDs, max = o.maxFrameCount }
            self.g = g
            GROUPS[self.unit .. spot] = g
            local b = oCF("Button", nil, self)
            b.SetIcon = function(_, tex) b.gotIcon = tex end
            b.SetApplicationCount = function(_, fs) b.gotCount = fs end
            b.ClearApplicationCount = function() b.gotCount = nil end
            b.SetApplicationBar = function(_, bar, o) b.bar, b.barMin = bar, o.minApplications end
            b.SetDurationBar = function(_, bar, o) b.tbar, b.tdir = bar, o.direction end
            b.ClearDurationBar = function() b.tbar = nil end
            b.SetDurationText = function(_, fs) b.gotTime = fs end
            b.SetDurationCooldown = function(_, cd) b.gotCd = cd end
            b.SetSpellName = function(_, fs) b.gotName = fs end
            b.AddAuraAssignedAnimation = function(_, g) b.slideAnim = g end
            b.AddAuraShownAnimation = function(_, g) b.shownAnims = (b.shownAnims or 0) + 1 end
            g.b = b
            g.init = o.initializeFrame
            o.initializeFrame(b)
        end
        f.SetAuraGroupEnabled = function(self, key, on) self.g.enabled = on end
        f.SetAuraGroupCandidateFilters = function(self, key, cf) self.g.ids = cf.includeSpellIDs end
        f.SetAuraGroupLayout = function(self, key, l) self.g.layout = l end
        f.SetAuraGroupMaxFrameCount = function(self, key, n) self.g.max = n end
    end
    return f
end
UnitClass = function() return "Mage", "MAGE" end
""")
ex('fire("SPELLS_CHANGED"); fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('NS.ProcSlotsOn() and GROUPS.player1 ~= nil and GROUPS.player1.enabled == true and GROUPS.player1.filter == "HELPFUL" and GROUPS.player1.ids[400670] == true'),
      "on as standard: one group for your procs (Fingers of Frost among them), on you")
check(ev('GROUPS.target1 ~= nil and GROUPS.target1.filter == "HARMFUL" and GROUPS.target1.ids[122] == true and GROUPS.target1.ids[12494] == true'),
      "one for your target: Frost Nova, Frostbite / Freeze")
check(ev('GROUPS.player1.ids[400625] == nil'), "not Heating Up (only from 3 stacks: the game can't be told that)")
check(ev('WatchXProc:IsShown()'), "the spot holding them is shown (they show only inside it)")
b = 'GROUPS.player1.b'
check(ev(b + '.edge ~= nil and ' + b + '.gotIcon ~= nil and ' + b + '.gotIcon == ' + b + '.icon and ' + b + '.icon:IsShown()'),
      "the game's button dressed: the game draws the proc's icon in WatchX's own texture (its buttons come without one), WatchX's gold edge")
check(ev(b + '.gotCount == ' + b + '.count and ' + b + '.gotTime == ' + b + '.time and ' + b + '.gotName == ' + b + '.name and ' + b + '.gotCd ~= nil'),
      "the game writes its stacks, time left and name in WatchX's texts, and runs the sweep")
check(ev('GROUPS.player1.layout.elementWidth') == 52 and ev('GROUPS.player1.layout.elementSpacing') == 8, "close together: size 52, 8 apart as standard (Space between)")
check(ev(b + '.slideAnim ~= nil') and ev(b + '.shownAnims') == 2, "the game told to slide it in when a proc comes, and to play its light while shown")
check(ev('({GROUPS.target1.c:GetPoint()})[2] == GROUPS.player1.c'), "your target's after yours")
ex('NS.db.procGap = -4; NS.db.procSize = 80; NS.db.procAlpha = 1; NS.db.procGlow = false; NS.db.procTime = "sweep"; NS.db.procOne = true; NS.ProcLayout()')
check(ev('GROUPS.player1.layout.elementSpacing') == -4 and ev('GROUPS.player1.layout.elementWidth') == 80 and ev(b + ':GetWidth()') == 80, "Tight and Huge: the game's group follows")
check(ev('GROUPS.player1.c:GetAlpha()') == 1 and not ev(b + '.glow2:IsShown()') and not ev(b + '.time:IsShown()') and ev('GROUPS.player1.max') == 1,
      "full, no glow, a sweep not seconds, one at a time")
ex('NS.db.procGap = nil; NS.db.procSize = nil; NS.db.procAlpha = nil; NS.db.procGlow = nil; NS.db.procTime = nil; NS.db.procOne = nil; NS.ProcLayout()')
check(ev('GROUPS.player1.c:GetAlpha()') == 0.85 and ev(b + '.time:IsShown()'), "back: a little faded, the seconds")
ex('C_UnitAuras.GetPlayerAuraBySpellID = oGet2 or C_UnitAuras.GetPlayerAuraBySpellID; BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check("Fingers of Frost" not in ev('up()'), "the old way doesn't show it too (the game's group does): " + str(ev('up()')))
ex('CHATLINES = {}; SlashCmdList.WATCHX("procs fight"); tick(0.3, 0.1)')
check(not ev('NS.ProcSlotsOn()') and ev('NS.db.procSlots') == False and ev('GROUPS.player1.enabled') == False
      and "only out of a fight" in " ".join(str(l) for l in ev('CHATLINES').values()), "/wx procs fight: off (remembered), the groups off")
check("Fingers of Frost" in ev('up()'), "(off: the old way shows it again): " + str(ev('up()')))
ex('SlashCmdList.WATCHX("procs fight"); BUFF[400670] = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('NS.ProcSlotsOn() and GROUPS.player1.enabled') == True, "again: on")
ex('NS.db.procOff = { ["Missile Barrage"] = true }; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('GROUPS.player1.ids[400589] == nil and GROUPS.player1.ids[400670] == true'), "ticked off: out of the group (the game told)")
ex('NS.db.procOff = nil; NS.db.procSpot = { ["Fingers of Frost"] = 2 }; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('GROUPS.player2 ~= nil and GROUPS.player2.ids[400670] == true and GROUPS.player1.ids[400670] == nil'), "sent to spot 2: in a group there")
ex('NS.db.procSpot = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('GROUPS.player2.enabled') == False, "back: spot 2's group off")
# Forever's own Frost Nova ID: seen on your target out of a fight – learnt, the game's group told
ex('oIdx3 = C_UnitAuras.GetAuraDataByIndex; C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "target" and i == 1 and f == "HARMFUL" then return { name = "Frost Nova", spellId = 990122, duration = 8 } end return oIdx3(u, i, f) end; fire("UNIT_AURA", "player"); tick(0.5, 0.1); fire("UNIT_AURA", "player"); tick(0.5, 0.1)')
check(ev('NS.db.procIds and NS.db.procIds["Frost Nova / Freeze"] and NS.db.procIds["Frost Nova / Freeze"][1]') == 990122 and ev('GROUPS.target1.ids[990122]') == True,
      "Forever's own Frost Nova ID learnt from your target, the group told")
ex('C_UnitAuras.GetAuraDataByIndex = oIdx3')
ex('CHATLINES = {}; SlashCmdList.WATCHX("procs why")')
check("shows them itself" in " ".join(str(l) for l in ev('CHATLINES').values()), "/wx procs why: the groups on, the game showing them itself")
# --- found in review: kept from coming back ---
# your own buff on the target (an enemy's Ice Block – its buff): not put in the harmful group, the old way shows it
ex('C_Spell.GetSpellName = function(id) if id == 45438 then return "Ice Block" end end')
check(ev('NS.AddProcBuff("45438", true)') == True, "your own: Ice Block on your target")
ex('fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('GROUPS.target1.ids[45438] == nil'), "not in the game's harmful group for the target (it's a buff there)")
ex('NS.RemoveProcBuff("Ice Block"); fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# the game lights one up again after putting it out: the first lighting's 20 s drop doesn't take the new one
ex('fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 99); tick(0.3, 0.1)')
check("Arcane Surge" not in ev('up()'), "(put out first: " + str(ev('up()')) + ")")
ex('NS.db.procGame = true; C_Spell.GetSpellName = function(id) if id == 99 then return "Arcane Surge" end end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99); tick(5, 0.5); fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 99); tick(10, 0.5); fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99); tick(6, 0.5)')
check("Arcane Surge" in ev('up()'), "lit, out, lit again: still shown past the first one's 20 s: " + str(ev('up()')))
ex('fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 99); NS.db.procGame = nil; tick(0.3, 0.1)')
# a proc's news: a nil answer in a fight for one that's on isn't "gone"; a refresh survives the old one's removal
ex('COMBAT = true; oInst = C_UnitAuras.GetAuraDataByAuraInstanceID; C_UnitAuras.GetAuraDataByAuraInstanceID = function() return nil end; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end')
ex('fire("UNIT_AURA", "target", { addedAuras = { { spellId = 12494, auraInstanceID = 301, expirationTime = GetTime() + 5 } } })')
ex('fire("UNIT_AURA", "target", { addedAuras = { { spellId = 12494, auraInstanceID = 302, expirationTime = GetTime() + 5 } }, removedAuraInstanceIDs = { 301 } })')
check("target 12494" in ev('table.concat(NS.AuraHeldList(), ",")'), "Frostbite put on again (a new instance, the old one removed with it): still held")
ex('fire("UNIT_AURA", "target", { updatedAuraInstanceIDs = { 302 } })')
check("target 12494" in ev('table.concat(NS.AuraHeldList(), ",")'), "an update the game answers nil for in a fight: still held")
ex('C_UnitAuras.GetAuraDataByAuraInstanceID = oInst; fire("PLAYER_TARGET_CHANGED")')
ex('COMBAT = false; C_UnitAuras.GetPlayerAuraBySpellID = oGet2 or C_UnitAuras.GetPlayerAuraBySpellID; tick(0.3, 0.1)')
# the game's proc art: each proc its own group of the game's (so its button knows its picture), the pictures round
# the spot; the ones WatchX shows itself (Heating Up at 3) wear it too; back to icons: the groups off, the icon back
ex(r"""
ARTG = {}
local oCF2 = CreateFrame
CreateFrame = function(kind, ...)
    local f = oCF2(kind, ...)
    if kind == "AuraContainer" then
        local oA = f.AddAuraGroup
        f.AddAuraGroup = function(self, key, filter, o) oA(self, key, filter, o); ARTG[#ARTG + 1] = self.g end
    end
    return f
end
function artg(id) for _, g in ipairs(ARTG) do if g.ids[id] then return g end end end
""")
ex('NS.db.procPoint = { "TOPLEFT", "CENTER", 152, 32 }; NS.ProcLookSet("art"); fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('artg(400670) ~= nil and artg(400589) ~= nil and artg(400670) ~= artg(400589) and artg(400670).max == 1 and artg(400670).enabled == true'),
      "the game's proc art: Fingers of Frost and Missile Barrage each in a group of their own")
check(ev('artg(400670).b.wxFace.p.a:GetTexture()') == 449489 and ev('artg(400589).b.wxFace.p.a:GetTexture()') == 449486,
      "each button: its own picture (Frozen Fingers, Arcane Missiles)")
check(ev('artg(400670).b.wxFace.p.b:IsShown() and artg(400670).b.shownAnims == 2'), "a side one on both sides, breathing (the game plays it)")
check(ev('artg(400670).b.barMin') == 2 and ev('artg(400670).b.wxFace.p.b:GetParent():GetParent() == artg(400670).b.bar') and ev('artg(400670).b.gotCount == nil'),
      "Fingers of Frost in a fight: the right one shown by the game from 2 stacks, no number")
check(ev('artg(400589).b.barMin') == 0 and ev('artg(400589).b.gotCount ~= nil'), "Missile Barrage: both sides always, its stacks as they are")
check(ev('artg(122) ~= nil and artg(122).filter == "HARMFUL" and artg(122).b.wxFace.p.a:GetTexture() == 449489 and not artg(122).b.wxFace.p.b:IsShown()'),
      "Frost Nova on your target: Fingers of Frost's ice turned to lie above")
check(ev('(select(4, WatchXProc:GetPoint()))') == 0 and ev('(select(5, WatchXProc:GetPoint()))') == 0, "the art: the middle of the screen, as the game – even with the icons' spot placed (its own place)")
check(abs(ev('(select(4, artg(400670).b.wxFace.p.a:GetPoint()))') + 102.4) < 0.01 and abs(ev('(select(4, artg(400589).b.wxFace.p.a:GetPoint()))') + 102.4) < 0.01,
      "two side ones: the same place, as the game (not wider for each)")
check(abs(ev('(select(5, artg(122).b.wxFace.p.a:GetPoint()))') - 102.4) < 0.01, "a top one: on top of the middle, as the game (102.4: the game's 256 at 0.8, halved)")
ex('BUFF[400625] = 3; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('artg(400625).b.wxFace.p.a:GetTexture()') == 449490 and abs(ev('(select(4, artg(400625).b.wxFace.p.a:GetPoint()))') + 204.8) < 0.01,
      "Hot Streak: outside Fingers of Frost, as the game showed them together (%s)" % ev('(select(4, artg(400625).b.wxFace.p.a:GetPoint()))'))
ex('BUFF[400625] = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
h0 = ev('artg(400670).b.wxFace.p.a:GetHeight()')
ex('NS.db.procArtSize = 200; NS.ProcLayout()')
check(abs(ev('artg(400670).b.wxFace.p.a:GetHeight()') - 2 * h0) < 0.01, "Proc art size 200 %%: twice as big (%s -> %s)" % (h0, ev('artg(400670).b.wxFace.p.a:GetHeight()')))
ex('NS.db.procArtSize = nil; NS.ProcLayout()')
ex('PICKED = "-"; NS.ProcArt.Pick("Fingers of Frost", function(a) PICKED = a end)')
check(ev('WatchXProcArt:IsShown() and WatchXProcArt.std:IsShown()') and "Fingers of Frost" in str(ev('WatchXProcArt.hint:GetText()')),
      "Picture for a proc: the pictures to pick from, Standard too")
ex('WatchXProcArt.cells[9]:GetScript("OnClick")(WatchXProcArt.cells[9])')
check(ev('PICKED') == "Sword_and_Board" and not ev('WatchXProcArt:IsShown()'), "a click: that one, the window closes: " + str(ev('PICKED')))
ex('NS.db.procArtFor = { ["Fingers of Frost"] = "Sword_and_Board" }; NS.ProcScan(); NS.ProcLayout()')
check(ev('artg(400670).b.wxFace.p.a:GetTexture()') == 449494 and not ev('artg(400670).b.wxFace.p.b:IsShown()'),
      "picked: Fingers of Frost shows Sword and Board (a top one: above)")
ex('NS.db.procArtFor = nil; NS.ProcScan(); NS.ProcLayout()')
ex('BUFF[400625] = 3; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('artg(400625) ~= nil and artg(400625).enabled == true and artg(400625).b.barMin') == 3
      and ev('artg(400625).b.wxFace.p.a:GetParent():GetParent() == artg(400625).b.bar and artg(400625).b.wxFace.p.b:GetParent():GetParent() == artg(400625).b.bar')
      and ev('artg(400625).b.gotCount ~= nil') and "Heating Up" not in ev('up()'),
      "Heating Up with the art: a group of its own, all of it in the bar the game shows from 3 stacks – in a fight too")
check(ev('artg(400670).b.wxFace.p.a:GetParent():GetParent() == artg(400670).b.wxFace'), "…Fingers of Frost's left one still outside the bar")
F = 'artg(400670).b.wxFace'
check(ev('artg(400670).b.tbar == %s.tbar and artg(400670).b.tdir == 1' % F) and ev('%s.p.a.__masks and %s.p.a.__masks[%s.drain.mL] and %s.p.b.__masks[%s.drain.mR] and not %s.clipL.__clips' % (F, F, F, F, F, F))
      and ev('%s.dim.a:IsShown() and %s.dim.b:IsShown()' % (F, F)),
      "the count down: the game's time left drives a hidden bar, the pictures cut to it, a faint copy behind")
check(ev('%s.tbar.__fill' % F) in (2, "CENTER") and ev('%s.tbar.__orient' % F) == "VERTICAL" and ev('artg(122).b.wxFace.tbar.__orient') == "HORIZONTAL",
      "…emptying toward the middle: a side one from both ends, a top one from both sides")
ex('NS.db.procTime = "off"; NS.ProcLayout()')
check(ev('artg(400670).b.tbar == nil and not %s.p.a.__masks[%s.drain.mL] and not %s.dim.a:IsShown()' % (F, F, F)), "Time left Off: no count down, the whole pictures")
ex('NS.db.procTime = nil; NS.ProcLayout()')
check(ev('artg(400670).b.tbar ~= nil'), "…and back")
# in a battleground the game hides your buffs' time left too, and the pictures hung on it got locked: an error each
# look, no procs at all there (seen in game, ProcArt.lua:273 from here). There: whole pictures, nothing hung on it.
ex('oInI = IsInInstance; IsInInstance = function() return true, "pvp" end; fire("PLAYER_ENTERING_WORLD", false, false)')
check(ev('not %s.p.a.__masks[%s.drain.mL] and not %s.p.b.__masks[%s.drain.mR] and not %s.dim.a:IsShown()' % (F, F, F, F, F)),
      "into a battleground: the pictures taken off the time left before a proc comes, whole")
check(ev('artg(400670).b.tbar == nil and not %s.timed' % F), "…the game's time left off the hidden bar too (hidden there, and it locked what hung on it)")
ex('NS.ProcLayout()')
check(ev('not %s.p.a.__masks[%s.drain.mL] and %s.p.a:GetTexture() == 449489' % (F, F, F)), "…and kept off it there")
# locked all the same: no error, new pictures in their place, whole
ex(r"""OLDFACE = artg(400670).b.wxFace; LOCKED = OLDFACE.p.a
LOCKED.IsForbidden = function() return true end
for _, m in ipairs({ "SetTexture", "ClearAllPoints", "SetSize", "SetPoint", "Show", "Hide", "SetTexCoord", "SetShown",
    "AddMaskTexture", "RemoveMaskTexture", "SetParent", "SetAllPoints", "SetAlpha", "SetVertexColor", "IsShown" }) do
  LOCKED[m] = function() error("Attempt to access forbidden object from code tainted by an AddOn") end
end
SAFEERRS = {}; NS.ProcLayout(); fire("UNIT_AURA", "player"); tick(0.3, 0.1)""")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "a picture the game locked anyway: no error " + (str(serrs[0])[:200] if serrs else ""))
check(ev('%s ~= OLDFACE and %s.p.a ~= LOCKED and %s.p.a:GetTexture() == 449489 and %s.p.a:IsShown()' % (F, F, F, F)),
      "…new pictures for it, shown")
check(ev('not (%s.p.a.__masks and %s.p.a.__masks[%s.drain.mL]) and NS.ProcArt.noDrain == true' % (F, F, F)), "…whole, no count down for the rest of the session")
check(ev('artg(400670).b.tbar == nil'), "…no time left hung on the new one there")
# locked without the game saying so (IsForbidden says no, a touch is an error all the same – seen in game in Alterac
# Valley: 154 errors at ProcArt.lua:273 and the proc gone): no error, new pictures
ex(r"""OLDFACE = artg(400670).b.wxFace
OLDFACE.p.a.SetTexture = function() error("Attempt to access forbidden object from code tainted by an AddOn") end
SAFEERRS = {}; NS.ProcLayout(); fire("UNIT_AURA", "player"); tick(0.3, 0.1)""")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "a picture locked without the game saying so: no error " + (str(serrs[0])[:200] if serrs else ""))
check(ev('%s ~= OLDFACE and %s.p.a:GetTexture() == 449489 and %s.p.a:IsShown()' % (F, F, F)), "…new pictures for it, shown")
# locked again and again: that button lost – its group made anew out of a fight, a fresh button from the game
ex(r"""function artgl(id) local last for _, g in ipairs(ARTG) do if g.ids[id] then last = g end end return last end
OLDG = artgl(400670)
local oFit = NS.ProcArt.Fit
NS.ProcArt.Fit = function(p, at, art, top) if BREAK and art == "Frozen_Fingers" then error("Attempt to access forbidden object from code tainted by an AddOn") end return oFit(p, at, art, top) end
BREAK = true; SAFEERRS = {}; NS.ProcLayout(); BREAK = false""")
check(ev('OLDG.b.wxLost == true and OLDG.b.wxFace == nil'), "locked three times over: that button left without pictures")
ex('fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('artgl(400670) ~= OLDG and OLDG.enabled == false and artgl(400670).enabled == true'), "…its group made anew out of a fight, the old one off")
check(ev('artgl(400670).b.wxFace ~= nil and artgl(400670).b.wxFace.p.a:GetTexture() == 449489 and artgl(400670).b.wxFace.p.a:IsShown()'),
      "…a fresh button from the game, its pictures on it: the proc shows again")
check(len(list(ev('SAFEERRS').values())) == 0, "…and no error on the way")
ex('PR = {}; local oP = NS.Print; NS.Print = function(m) PR[#PR + 1] = m end; NS.ProcsWhy(); NS.Print = oP')
why = " ".join(str(v) for v in ev('PR').values())
check("locked the proc pictures" in why and "groups anew" in why, "/wx procs why says it (%s)" % why[why.find("locked") - 30:why.find("locked") + 90])
# the game's button itself locked once made (a battleground: dressing it again is refused – seen in game, an error at
# each try at Procs.lua:1058): given up without an error
ex(r"""LB = artgl(400670)
local oCF2 = CreateFrame
CreateFrame = function(kind, name, parent, ...) if LOCKBTN and parent == LB.b then error("Attempt to access forbidden object from code tainted by an AddOn") end return oCF2(kind, name, parent, ...) end
local oFit2 = NS.ProcArt.Fit
NS.ProcArt.Fit = function(p, at, art, top) if LOCKBTN and art == "Frozen_Fingers" then error("Attempt to access forbidden object from code tainted by an AddOn") end return oFit2(p, at, art, top) end
LB.b.wxMends = 0
LOCKBTN = true; SAFEERRS = {}; NS.ProcLayout(); LOCKBTN = false; CreateFrame = oCF2; NS.ProcArt.Fit = oFit2""")
lerrs = list(ev('SAFEERRS').values())
check(len(lerrs) == 0, "the game's button locked once made: no error " + (str(lerrs[0])[:160] if lerrs else ""))
check(ev('LB.b.wxLost == true and LB.b.wxFace == nil'), "…that button given up")
ex('fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('artgl(400670) ~= LB and artgl(400670).b.wxFace ~= nil and artgl(400670).b.wxFace.p.a:IsShown()'), "…its group made anew out of a fight, the proc shows again")
ex('artg = artgl')   # (from here on: the group made anew)
ex('IsInInstance = oInI; NS.ProcArt.noDrain = nil; fire("PLAYER_ENTERING_WORLD", false, false); NS.ProcLayout()')
check(ev('%s.p.a.__masks ~= nil and %s.p.a.__masks[%s.drain.mL] ~= nil' % (F, F, F)), "out of it (and a new session's worth): the count down again")
ex('NS.db.procHad = { ["Missile Barrage"] = 100, ["Fingers of Frost"] = 200 }')
ex('C_DurationUtil = { CreateDuration = function() return { SetTimeFromStart = function(self, s, d) self.s, self.d = s, d end } end }')
ex('BUFF[400625] = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1); NS.ProcsDemo(); tick(1, 0.1)')
check("Fingers of Frost" in ev('up()') and "Frost Nova / Freeze" in ev('up()') and "Missile Barrage" not in ev('up()'),
      "the test with the art: one in each place, the ones you've had first (Fingers of Frost, not Missile Barrage): " + str(ev('up()')))
S1 = 'NS.ProcSlot(1).wxTime'
check(ev('%s ~= nil and %s.timed and %s.bar.__timer.d == 4 and NS.ProcSlot(1).wxArt.a.__masks[%s.mL]' % (S1, S1, S1, S1)) and ev('%s.dim.a:IsShown()' % S1),
      "the Test counts down too: a duration of WatchX's own (the round's 4 s) on the hidden bar, the pictures cut to it")
ex('T1 = %s.bar.__timer; NS.ProcLayout()' % S1)
check(ev('%s.bar.__timer == T1' % S1), "a redraw while it runs: left to run, not started over (it stuttered)")
ex('FS = NS.ProcSlot(1); NS.ProcArt.Wear(FS, WatchXProc, "Fingers of Frost", { art = "Frozen_Fingers" }, 44, true, 1)')
check(ev('FS.wxArt.a:IsShown() and not FS.wxArt.b:IsShown() and not FS.count:IsShown()'), "Fingers of Frost, 1 stack: the left one alone, no number")
ex('NS.ProcArt.Wear(FS, WatchXProc, "Fingers of Frost", { art = "Frozen_Fingers" }, 44, true, 2)')
check(ev('FS.wxArt.b:IsShown() and not FS.count:IsShown()'), "2 stacks: both sides, no number")
ex('NS.ProcArt.Wear(FS, WatchXProc, "Heating Up", { art = "Hot_Streak" }, 44, true, 3)')
check(ev('FS.wxArt.b:IsShown() and FS.count:IsShown()'), "another one: both sides, its stacks shown")
ex('tick(3.2, 0.1)')
check("Missile Barrage" in ev('up()') and "Fingers of Frost" not in ev('up()'), "…then the next round: Missile Barrage in that place – " + str(ev('up()')))
ex('tick(3, 0.1); NS.StartMove()')
check(ev('WatchXProc.tag:GetText()') == "Class procs – their middle", "Unlock with the art: the spot named for what it is – " + str(ev('WatchXProc.tag:GetText()')))
check(ev('WatchXProc2 == nil or not WatchXProc2.tag:IsShown()'), "…and no spot 2 to grab")
ex('NS.StopMove()')
ex('tick(4, 0.5); BUFF[400625] = 3; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('NS.ProcLookSet("icons"); fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('artg(400670).enabled') == False and ev('NS.ProcSlot(1).icon:IsShown()') and not ev('NS.ProcSlot(1).wxArt.a:IsShown()'),
      "back to icons: the art groups off, the icon back")
check(ev('(select(4, WatchXProc:GetPoint()))') == 152, "and spot 1 where the icons were again")
ex('BUFF[400625] = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
# Cooldown ready: last on the page – under the list of what shows (it grows), after everything about the proc icons
ex('NS.OpenProcSettings()')
ex(r"""function fs(text) for _, f in ipairs(FRAMES) do if f.__text == text then return f end end end
function topY(f) local _, _, _, _, y = f:GetPoint(1); local p = f.__parent
    while p and p ~= WatchXProcOptions do local _, _, _, _, py = p:GetPoint(1); y = y + (py or 0); p = p.__parent end return y end""")
cd, what, line = ev('topY(fs("COOLDOWN READY"))'), ev('topY(fs("WHAT SHOWS"))'), ev('topY(fs("PROC ICONS: HOW THEY LINE UP"))')
print("    COOLDOWN READY at %s, WHAT SHOWS at %s, HOW THEY LINE UP at %s" % (cd, what, line))
check(cd < what < line, "Cooldown ready: last on the page, under the list")
check(ev('WatchXProcOptions:GetHeight()') >= -cd + 300, "…and the page tall enough for it")
ex('WatchXProcOptions:Hide(); if WatchXSettings then WatchXSettings:Hide() end')
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
# the proc spots: under the game's windows and bags (a proc never covers a bag you opened) – above them while unlocked
ex('NS.StartMove(true)')
check(ev('WatchXProc and WatchXProc:GetFrameStrata()') == "HIGH", "unlocked: the proc spot above everything (to grab it)")
ex('NS.StopMove()')
check(ev('WatchXProc:GetFrameStrata()') == "LOW", "locked: under the game's windows and bags")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
# one of the game's buttons it has locked away (forbidden – any touch an error, "Attempt to access forbidden object"):
# left alone, no error – given to WatchX to dress, or looked at again on a change of the page
ex(r'''
FORB = setmetatable({}, { __index = function(t, k)
    if k == "IsForbidden" then return function() return true end end
    error("Attempt to access forbidden object from code tainted by an AddOn")
end })
CHATLINES = {}
for _, g in pairs(GROUPS) do if g.init then g.init(FORB) end end
NS.ProcLayout()
''')
said = " ".join(str(l) for l in ev('CHATLINES').values())
check("forbidden" not in said and "error (procs)" not in said, "a button the game has locked away (forbidden): left alone, no error (%s)" % said[:200])
# a button whose name and time texts the game has locked (in a battleground, seen in game: "Procs.lua:831: calling
# 'GetFont' on bad self"): no error on a look at the page again, and the rest of that button still dressed
ex(r'''
CHATLINES = {}
LOCKB = nil
for _, g in pairs(GROUPS) do if not LOCKB and g.b and g.b.face and g.b.face.name then LOCKB = g.b end end
if LOCKB then
    local bad = function() error("Attempt to access forbidden object from code tainted by an AddOn - Usage: local fontFile, fontHeight, flags = self:GetFont()") end
    for _, k in ipairs({ "GetFont", "SetFont", "SetShown", "Show", "Hide" }) do LOCKB.face.name[k] = bad; LOCKB.face.time[k] = bad end
    NS.Safe("procs", NS.ProcBoxLook)
    NS.db.procGlow = false; NS.Safe("procs", NS.ProcBoxLook)
    DARK = not LOCKB.face.glow2:IsShown()
    -- its light locked too as you switch it on again, then free: put right at the next look
    LOCKB.face.glow2.SetShown = bad
    NS.db.procGlow = nil; NS.Safe("procs", NS.ProcBoxLook)
    LOCKB.face.glow2.SetShown = nil
    STILL = not LOCKB.face.glow2:IsShown()
    NS.Safe("procs", NS.ProcBoxLook)
end
''')
check(ev('LOCKB ~= nil'), "a box button dressed by WatchX to lock")
said = " ".join(str(l) for l in ev('CHATLINES').values())
check("forbidden" not in said and "error (procs)" not in said, "its name and time locked by the game (battleground): no error on a look again (%s)" % said[:200])
check(ev('LOCKB ~= nil and DARK and STILL and LOCKB.face.glow2:IsShown()'), "…the rest of that button still dressed (its light)")
# the game's aura data locked away (forbidden: in a fight it can hand back a table that can't even be read – seen in
# game with a trinket's buff, Mark of the Chosen): read as hidden, no error
ex(r'''
FORBA = setmetatable({}, { __index = function() error("Attempt to access forbidden object from code tainted by an AddOn") end })
local oG = C_UnitAuras.GetPlayerAuraBySpellID
C_UnitAuras.GetPlayerAuraBySpellID = function(id) return FORBA end
local oN = C_UnitAuras.GetAuraDataBySpellName
C_UnitAuras.GetAuraDataBySpellName = function() return FORBA end
CHATLINES = {}
fire("PLAYER_REGEN_DISABLED"); fire("UNIT_AURA", "player"); tick(0.6, 0.1); fire("PLAYER_REGEN_ENABLED")
C_UnitAuras.GetPlayerAuraBySpellID = oG; C_UnitAuras.GetAuraDataBySpellName = oN
F1, F2 = NS.ProcField(FORBA, "spellId")
''')
said = " ".join(str(l) for l in ev('CHATLINES').values())
check("forbidden" not in said and "error (procs)" not in said, "the game's aura data locked away (forbidden) in a fight: read as hidden, no error (%s)" % said[:200])
check(ev('F1') is None and ev('F2') is True, "…a field of it: nil, hidden")
# light to run: mana or energy ticking out of a fight (the game's "usable" news, many a second) doesn't make the game's
# groups again; your buffs changing does; the buffs read through for learning: twice a second at most, however many
# changes came
ex('fire("PLAYER_REGEN_ENABLED"); tick(0.3, 0.1); SYNCS = NS.ProcSyncs and NS.ProcSyncs() or 0; for i = 1, 20 do fire("ACTIONBAR_UPDATE_USABLE"); fire("SPELL_UPDATE_USABLE"); tick(0.1) end')
check(ev('NS.ProcSyncs ~= nil and NS.ProcSyncs() == SYNCS'), "mana or energy ticking out of a fight (40 times): the game's groups not made again (%s)" % ev('NS.ProcSyncs and NS.ProcSyncs() - SYNCS'))
ex('fire("UNIT_AURA", "player"); tick(0.1)')
check(ev('NS.ProcSyncs and NS.ProcSyncs() == SYNCS + 1'), "…your buffs changing: made again, once")
reads = ev('(function() local n = 0; local o = C_UnitAuras.GetAuraDataByIndex; C_UnitAuras.GetAuraDataByIndex = function(...) n = n + 1 return o(...) end; for i = 1, 10 do fire("UNIT_AURA", "player") end; tick(0.7, 0.1); C_Unit = nil; C_UnitAuras.GetAuraDataByIndex = o; return n end)()')
check(0 < reads <= 3 * 41, "your buffs changing 10 times at once: read through once for learning, not 10 times (%d reads)" % reads)
print("procs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
