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
function txt() return WatchXRange and WatchXRange:IsShown() and tostring(WatchXRange.text:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "" end
''')
check(ev('#NS.RangeSpells()') == 4, "your harmful spells with a range, one per range (helpful, no range, same range left out)")
ex('fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('txt()') == "Melee  0–5 yd", "in melee: Melee 0–5 yd: " + str(ev('txt()')))
check(ev('WatchXRange:GetParent() == PLATE') and ev('select(2, WatchXRange:GetPoint(1)) == PLATE.UnitFrame.healthBar'), "under the target's health bar")
ex('DIST = 12; tick(0.3, 0.1)')
check(ev('txt()') == "In range  8–20 yd", "12 yd: In range 8–20 yd (Throw from 8, Fire Blast to 20): " + str(ev('txt()')))
ex('DIST = 25; tick(0.3, 0.1)')
check(ev('txt()') == "In range  20–30 yd", "25 yd: 20–30: " + str(ev('txt()')))
ex('DIST = 40; tick(0.3, 0.1)')
check(ev('txt()') == "Out of range  > 30 yd", "40 yd: Out of range > 30 yd: " + str(ev('txt()')))
# combo points showing: under them
ex('WatchXComboPoints = WatchXComboPoints or CreateFrame("Frame", "WatchXComboPoints", PLATE); WatchXComboPoints:SetParent(PLATE); WatchXComboPoints:Show(); DIST = 3; tick(0.3, 0.1)')
check(ev('select(2, WatchXRange:GetPoint(1)) == WatchXComboPoints'), "combo points showing: under them")
ex('WatchXComboPoints:Hide()')
# hidden in a fight: nothing rather than wrong
ex('issecretvalue = function(v) return v == "S" end; local oI, oS = C_Spell.IsSpellInRange, C_SwingTimer.IsTargetWithinSwingRange; C_Spell.IsSpellInRange = function() return "S" end; C_SwingTimer.IsTargetWithinSwingRange = function() return "S" end; tick(0.3, 0.1); C_Spell.IsSpellInRange, C_SwingTimer.IsTargetWithinSwingRange = oI, oS; issecretvalue = nil')
check(not ev('WatchXRange:IsShown()'), "hidden by the game: nothing (not a wrong guess)")
ex('tick(0.3, 0.1)')
check(ev('WatchXRange:IsShown()'), "readable again: back")
ex('TARGET = false; fire("PLAYER_TARGET_CHANGED"); tick(0.5, 0.1)')
check(not ev('WatchXRange:IsShown()'), "no target: gone")
ex('TARGET = true; NS.db.plateRange = false; fire("PLAYER_TARGET_CHANGED"); tick(0.5, 0.1)')
check(not ev('WatchXRange:IsShown()'), "switched off: gone")
ex('NS.db.plateRange = nil')
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("range:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
