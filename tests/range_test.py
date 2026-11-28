# Range to your target, under its nameplate: melee (the game's swing range), about how many yards (your harmful spells
# that reach and those that don't), and whether your spells reach – green Melee, gold In range, red Out of range.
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
DIST = 3; TARGET = true
SPELLBOOK = { { id = 1752, name = "Sinister Strike", max = 5, min = 0 }, { id = 2764, name = "Throw", max = 30, min = 8 },
    { id = 1, name = "Fire Blast", max = 20, min = 0 }, { id = 2, name = "Frostbolt", max = 30, min = 0 },
    { id = 3, name = "Frostbolt", max = 30, min = 0 }, { id = 4, name = "Renew", max = 40, min = 0, helpful = true },
    { id = 5, name = "Stealth", max = 0, min = 0 } }
local BY = {} for i, s in ipairs(SPELLBOOK) do BY[s.id] = s end
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #SPELLBOOK } end,
    GetSpellBookItemInfo = function(i) return { spellID = SPELLBOOK[i].id, itemType = 1, isPassive = false } end }
C_Spell.GetSpellInfo = function(id) local s = BY[id]; if s then return { name = s.name, maxRange = s.max, minRange = s.min } end end
C_Spell.IsSpellHarmful = function(id) return BY[id] ~= nil and not BY[id].helpful end
C_Spell.IsSpellInRange = function(id, u) local s = BY[id]; if not s or not TARGET then return nil end return DIST >= s.min and DIST <= s.max end
C_SwingTimer = { EnableRangeCheck = function() end, IsTargetWithinSwingRange = function() return DIST <= 5 end }
local oE, oA = UnitExists, UnitCanAttack
UnitExists = function(u) if u == "target" then return TARGET end return oE(u) end
UnitCanAttack = function(a, u) if u == "target" then return TARGET end return oA(a, u) end
PLATE = CreateFrame("Frame", nil, UIParent); PLATE.UnitFrame = CreateFrame("Frame", nil, PLATE); PLATE.UnitFrame.healthBar = CreateFrame("StatusBar", nil, PLATE.UnitFrame)
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return PLATE end end
local function strip(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
function you() return WatchXRange and WatchXRange:IsShown() and strip(WatchXRange.you:GetText()) or "" end
function them() return WatchXRange and WatchXRange:IsShown() and WatchXRange.them:IsShown() and strip(WatchXRange.them:GetText()) or "" end
POWER = 1; PLAYER = nil
UnitPowerType = function(u) if u == "target" then return POWER end return 0 end
local oP, oC = UnitIsPlayer, UnitClass
UnitIsPlayer = function(u) if u == "target" then return PLAYER ~= nil end return oP(u) end
UnitClass = function(u) if u == "target" and PLAYER then return PLAYER, PLAYER end return oC(u) end
''')
check(ev('#NS.RangeSpells()') == 4, "your harmful spells with a range, one per range (helpful, no range, same range left out)")
ex('fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "in melee: Melee 0–5 yd: " + str(ev('you()')))
check(ev('WatchXRange:GetParent() == UIParent'), "its own box on the screen (not the nameplate)")
check(ev('them()') == "They can hit you", "in melee: they can hit you")
ex('DIST = 12; tick(0.3, 0.1)')
check(ev('you()') == "In range  8–20 yd", "12 yd: In range 8–20 yd (Throw from 8, Fire Blast to 20): " + str(ev('you()')))
check(ev('them()') == "Out of their reach", "a mob without mana at 12 yd: out of its reach: " + str(ev('them()')))
ex('POWER = 0; tick(0.3, 0.1)')
check(ev('them()') == "In their spell range", "a mob with mana (a caster) at 8–20: in its spell range: " + str(ev('them()')))
ex('POWER = 1; PLAYER = "WARRIOR"; tick(0.3, 0.1)')
check(ev('them()') == "Charge range", "a warrior at 8–20 yd: Charge range: " + str(ev('them()')))
ex('PLAYER = "HUNTER"; DIST = 6; tick(0.3, 0.1)')
check(ev('you()') == "In range  5–20 yd" and ev('them()') == "Dead zone – they can't shoot" or ev('them()') == "In their shot range?", "a hunter at 6 yd: " + str(ev('you()')) + " / " + str(ev('them()')))
ex('PLAYER = "MAGE"; DIST = 25; tick(0.3, 0.1)')
check(ev('you()') == "In range  20–30 yd" and ev('them()') == "In their spell range", "a mage at 25: in their spell range: " + str(ev('them()')))
ex('DIST = 40; tick(0.3, 0.1)')
check(ev('you()') == "Out of range  > 30 yd", "40 yd: Out of range > 30 yd: " + str(ev('you()')))
check(ev('them()') == "Out of their reach" or ev('them()') == "In their spell range?", "a mage at > 30: " + str(ev('them()')))
ex('PLAYER = "ROGUE"; DIST = 9; tick(0.3, 0.1)')
check(ev('them()') == "Out of their reach", "a rogue out of melee: out of reach (kite!)")
ex('PLAYER = nil; DIST = 3')
# no swing range from the game (or hidden): its event, else Auto Attack's range
ex('C_SwingTimer.IsTargetWithinSwingRange = function() return nil end; fire("PLAYER_SWING_RANGE_UPDATE", 0, false); tick(0.3, 0.1)')
check(ev('you()') != "Melee  0–5 yd", "the game's range event said out of melee: not Melee")
ex('fire("PLAYER_SWING_RANGE_UPDATE", 0, true); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "its event said in melee: Melee")
ex('C_SwingTimer = nil; tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "no swing range at all: a melee spell / Auto Attack's range")
ex('C_SwingTimer = { EnableRangeCheck = function() end, IsTargetWithinSwingRange = function() return DIST <= 5 end }')
# hidden in a fight: nothing rather than wrong
ex('issecretvalue = function(v) return v == "S" end; local oI, oS = C_Spell.IsSpellInRange, C_SwingTimer.IsTargetWithinSwingRange; C_Spell.IsSpellInRange = function() return "S" end; C_SwingTimer.IsTargetWithinSwingRange = function() return "S" end; fire("PLAYER_SWING_RANGE_UPDATE", "S", "S"); tick(0.3, 0.1); C_Spell.IsSpellInRange, C_SwingTimer.IsTargetWithinSwingRange = oI, oS; issecretvalue = nil')
check(not ev('WatchXRange:IsShown()'), "hidden by the game: nothing (not a wrong guess)")
ex('tick(0.3, 0.1)')
check(ev('WatchXRange:IsShown()'), "readable again: back")
# the game says "not in reach" while your weapon swings at them (seen in game): the swing wins
ex('PLAYER = nil; DIST = 10; C_SwingTimer.IsTargetWithinSwingRange = function() return false end; fire("PLAYER_SWING", 2.0, 0); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "swinging at them: Melee: " + str(ev('you()')))
check(ev('them()') == "They can hit you", "swinging at a mob: they can hit you: " + str(ev('them()')))
ex('tick(3, 0.1)')
check(ev('you()') != "Melee  0–5 yd", "stopped swinging, 10 yd away: not Melee: " + str(ev('you()')))
ex('DIST = 3; tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "the game's wrong answer ignored after that: Auto Attack's range: " + str(ev('you()')))
ex('C_SwingTimer.IsTargetWithinSwingRange = function() return DIST <= 5 end')
ex('TARGET = false; fire("PLAYER_TARGET_CHANGED"); tick(0.5, 0.1)')
check(not ev('WatchXRange:IsShown()'), "no target: gone")
ex('TARGET = true; NS.db.plateRange = false; fire("PLAYER_TARGET_CHANGED"); tick(0.5, 0.1)')
check(not ev('WatchXRange:IsShown()'), "switched off: gone")
ex('NS.db.plateRange = nil; TARGET = false; fire("PLAYER_TARGET_CHANGED"); NS.StartMove(true)')
check(ev('WatchXRange:IsShown()') and ev('WatchXRangeLabel and WatchXRangeLabel:IsShown()'), "unlocked: an example to place, with its label")
ex('NS.StopMove()')
check(not ev('WatchXRange:IsShown()'), "locked, no target: gone")
ex('TARGET = true; fire("PLAYER_TARGET_CHANGED"); CHATLINES = {}; SlashCmdList.WATCHX("range")')
check(any("swing range" in str(l) for l in ev('CHATLINES').values()), "/wx range: what the game answers")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("range:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
